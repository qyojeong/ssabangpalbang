#!/usr/bin/env bash
# Runs on the EC2 host from an unpacked source directory (infra/recovery/ci-setup.sh sends it).
# Restores Jenkins (f104-jenkins-v2) with its three jobs and connects CD to Jenkins SUCCESS commits only.
# Never touches the app, ai, postgres, redis or kafka containers, the database or .env.prod. Safe to run again.
set -euo pipefail
SRC=$(cd "$(dirname "$0")/../../.." && pwd)
REL=${1:?guard release sha}
[[ "$REL" =~ ^[0-9a-f]{40}$ ]]
CFG=/home/ubuntu/.config/ssabangpalbang-f104
CD=$CFG/cd
SEC=$CFG/jenkins/secrets
JK=f104-jenkins-v2
VOL=f104-jenkins-home-v2
IMG=f104-jenkins:services-v3
API=https://lab.ssafy.com/api/v4
J=http://127.0.0.1:8081
step() { echo; echo "=== $(date +%H:%M:%S) $* ==="; }
trap 'echo "CI_INSTALL_FAILED line=$LINENO"' ERR
dk() { sudo -n docker "$@"; }

step "1 pause automatic deployment until CI works"
sudo systemctl stop f104-auto-deploy.timer 2>/dev/null || true
while [ "$(systemctl is-active f104-auto-deploy.service || true)" = activating ]; do sleep 5; done
echo "timer=$(systemctl is-active f104-auto-deploy.timer || true)"

step "2 tokens"
mkdir -p "$SEC"; chmod 700 "$CFG/jenkins" "$SEC"
umask 077
python3 - "$CD/git-credentials" "$SEC" <<'PY'
import sys
from urllib.parse import unquote, urlsplit
u = urlsplit(open(sys.argv[1]).read().strip().splitlines()[0])
for name, value in (("F104_GIT_USER", u.username), ("F104_GIT_TOKEN", u.password)):
    open(f"{sys.argv[2]}/{name}", "w").write(unquote(value))
PY
[ -s "$SEC/F104_JENKINS_ADMIN_PASSWORD" ] || head -c 18 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$SEC/F104_JENKINS_ADMIN_PASSWORD"
user_id() { # prints the bot id of a token; the token is passed on stdin, never on a command line
  printf 'header = "PRIVATE-TOKEN: %s"\n' "$(cat "$SEC/$1")" | curl -s -m 20 -K - "$API/user" \
    | python3 -c 'import json,sys; print(json.load(sys.stdin).get("id") or "")' 2>/dev/null || true
}
GUARD_ID=$(user_id F104_GUARD_TOKEN); STATUS_ID=$(user_id F104_STATUS_TOKEN)
[ -n "$GUARD_ID" ] || { echo "TOKEN_REJECTED: flyway-guard token"; exit 1; }
[ -n "$STATUS_ID" ] || { echo "TOKEN_REJECTED: mr-verify token"; exit 1; }
printf '%s' "$GUARD_ID" > "$SEC/F104_GUARD_AUTHOR_ID"
# Jenkins runs as uid 1000, the same uid as ubuntu on this host.
sudo chown -R 1000:1000 "$SEC"; chmod 600 "$SEC"/*
echo "tokens OK"

step "3 Jenkins image (first build takes a few minutes)"
B=$(mktemp -d); mkdir "$B/guard"
cp "$SRC"/infra/ci/jenkins/{Dockerfile,casc.yaml} "$B/"
GUARD_FILES="migration_mr_gate.py migration_guard.py migration_sql_policy.py flyway_history_gate.py trigger_sql_policy.py"
for f in $GUARD_FILES; do cp "$SRC/infra/cd/$f" "$B/guard/"; done
dk build --build-arg "GUARD_RELEASE=$REL" -t "$IMG" "$B" > "$CFG/jenkins/build.log" 2>&1 || { tail -25 "$CFG/jenkins/build.log"; exit 1; }
rm -rf "${B:?}"
echo "image OK"

step "4 Flyway review exporter and CI network limits"
L=/usr/local/lib/f104-migration-guard
sudo install -d -o root -g root -m 755 "$L" "$L/releases" "$L/releases/$REL"
for f in $GUARD_FILES export_migration_reviews.py; do sudo install -o root -g root -m 644 "$SRC/infra/cd/$f" "$L/releases/$REL/$f"; done
sudo install -d -o root -g root -m 755 "$L/releases/$REL/ops"
sudo install -o root -g root -m 644 "$SRC/infra/cd/ops/migration_review.py" "$L/releases/$REL/ops/migration_review.py"
sudo ln -sfn "$L/releases/$REL" "$L/current"
sudo test -f /etc/f104-reviewed-migrations.sha256 || sudo install -o root -g root -m 644 /dev/null /etc/f104-reviewed-migrations.sha256
sudo install -o root -g root -m 644 "$SRC"/infra/cd/f104-migration-review-export.{service,timer} /etc/systemd/system/
sudo install -o root -g root -m 755 "$SRC/infra/ci/jenkins/f104-ci-firewall" /usr/local/sbin/f104-ci-firewall
sudo install -o root -g root -m 644 "$SRC/infra/ci/jenkins/f104-ci-firewall.service" /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable f104-ci-firewall.service >/dev/null 2>&1
sudo systemctl restart f104-ci-firewall.service
echo "network limits: $(systemctl is-active f104-ci-firewall.service)"

step "5 Jenkins jobs and container"
dk volume create "$VOL" >/dev/null
python3 - "$SRC" "$REL" "$CFG/jenkins/jobs" <<'PY'
import sys
from pathlib import Path
from xml.sax.saxutils import escape
src, rel, out = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
URL = "https://lab.ssafy.com/s15-final/S15P31F104.git"


def job(name, description, trigger, definition, params=""):
    xml = f"""<?xml version='1.1' encoding='UTF-8'?>
<flow-definition plugin="workflow-job">
  <description>{escape(description)}</description>
  <keepDependencies>false</keepDependencies>
  <properties>{params}
    <org.jenkinsci.plugins.workflow.job.properties.DisableConcurrentBuildsJobProperty/>
    <org.jenkinsci.plugins.workflow.job.properties.PipelineTriggersJobProperty>
      <triggers>{trigger}</triggers>
    </org.jenkinsci.plugins.workflow.job.properties.PipelineTriggersJobProperty>
  </properties>
  {definition}
  <triggers/>
  <disabled>false</disabled>
</flow-definition>
"""
    (out / name).mkdir(parents=True, exist_ok=True)
    (out / name / "config.xml").write_text(xml, encoding="utf-8")


def timer(spec):
    return f"<hudson.triggers.TimerTrigger><spec>{spec}</spec></hudson.triggers.TimerTrigger>"


def inline(text):
    return ('<definition class="org.jenkinsci.plugins.workflow.cps.CpsFlowDefinition" plugin="workflow-cps">'
            f"<script>{escape(text)}</script><sandbox>true</sandbox></definition>")


job("F104-backend-ci", "develop CI: backend test + JAR, admin web, AI syntax, then the CD queue",
    "<hudson.triggers.SCMTrigger><spec>H/5 * * * *</spec><ignorePostCommitHooks>false</ignorePostCommitHooks></hudson.triggers.SCMTrigger>",
    inline((src / "infra/ci/jenkins/F104-backend-ci.Jenkinsfile").read_text(encoding="utf-8")))
job("F104-flyway-guard", "S15P31F104-280 Flyway MR gate. Guard release " + rel, timer("* * * * *"),
    inline((src / "infra/cd/Jenkinsfile.migration-guard").read_text(encoding="utf-8").replace("__GUARD_RELEASE__", rel)))
# Same job definition as privateDocs/dev-loop/S15P31F104-278/h1-apply.ps1 created in November.
job("F104-mr-verify", "S15P31F104-278 MR verify. Definition from develop: infra/ci/mr-verify/Jenkinsfile", timer("H/5 * * * *"),
    f"""<definition class="org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition" plugin="workflow-cps">
    <scm class="hudson.plugins.git.GitSCM" plugin="git">
      <configVersion>2</configVersion>
      <userRemoteConfigs><hudson.plugins.git.UserRemoteConfig><url>{URL}</url><credentialsId>f104-gitlab-readonly</credentialsId></hudson.plugins.git.UserRemoteConfig></userRemoteConfigs>
      <branches><hudson.plugins.git.BranchSpec><name>*/develop</name></hudson.plugins.git.BranchSpec></branches>
      <doGenerateSubmoduleConfigurations>false</doGenerateSubmoduleConfigurations>
      <submoduleCfg class="empty-list"/>
      <extensions/>
    </scm>
    <scriptPath>infra/ci/mr-verify/Jenkinsfile</scriptPath>
    <lightweight>true</lightweight>
  </definition>""",
    """
    <hudson.model.ParametersDefinitionProperty><parameterDefinitions>
      <hudson.model.StringParameterDefinition><name>FORCE_MR_IID</name><defaultValue></defaultValue><trim>true</trim></hudson.model.StringParameterDefinition>
    </parameterDefinitions></hudson.model.ParametersDefinitionProperty>""")
PY
dk rm -f "$JK" >/dev/null 2>&1 || true
# The develop CI memory init script lives in the Jenkins home, as before (values: gradle-memory.init.gradle).
sed "s/F104_MR_VERIFY_MEMORY_INIT_APPLIED/F104_CI_MEMORY_INIT_APPLIED/" "$SRC/infra/ci/mr-verify/gradle-memory.init.gradle" > "$CFG/jenkins/f104-ci-memory.gradle"
tar -C "$CFG/jenkins" -cf - jobs f104-ci-memory.gradle | dk run --rm -i --user 1000:1000 -v "$VOL:/var/jenkins_home" \
  --entrypoint sh "$IMG" -c 'cd /var/jenkins_home && tar -xf - && mkdir -p .gradle/init.d && mv f104-ci-memory.gradle .gradle/init.d/'
dk run -d --name "$JK" --restart unless-stopped --memory 6g -p 127.0.0.1:8081:8080 \
  --group-add "$(getent group docker | cut -d: -f3)" \
  -v "$VOL:/var/jenkins_home" -v /var/run/docker.sock:/var/run/docker.sock -v "$SEC:/run/secrets:ro" \
  -e CASC_JENKINS_CONFIG=/usr/share/jenkins/f104/casc.yaml \
  -e JAVA_OPTS="-Xmx1g -Djenkins.install.runSetupWizard=false" "$IMG" >/dev/null
UP=no
for _ in $(seq 60); do
  if [ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$J/login" || true)" = 200 ]; then UP=yes; break; fi; sleep 5
done
[ "$UP" = yes ] || { echo "JENKINS_NOT_UP"; dk logs --tail 60 "$JK" 2>&1 | grep -E 'SEVERE|Exception|Caused|ERROR' | cut -c1-300 | tail -15; exit 1; }
sudo systemctl enable --now f104-migration-review-export.timer >/dev/null 2>&1
sudo systemctl start f104-migration-review-export.service
echo "Jenkins is up on 127.0.0.1:8081"

step "6 deploy controller: Jenkins SUCCESS commits only"
mkdir -p "$CD/status"
[ -s "$CD/status/last-sha" ] || dk inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' ssabangpalbang-prod-app-1 > "$CD/status/last-sha"
bash -n "$SRC/infra/cd/host/f104-auto-deploy"
sudo install -o root -g root -m 755 "$SRC/infra/cd/host/f104-auto-deploy" /usr/local/sbin/f104-auto-deploy
sudo install -o root -g root -m 644 "$SRC"/infra/cd/host/f104-auto-deploy.{service,timer} /etc/systemd/system/
sudo systemctl daemon-reload

step "7 first develop CI run (full backend tests)"
jcurl() { printf 'user = "admin:%s"\n' "$(cat "$SEC/F104_JENKINS_ADMIN_PASSWORD")" | curl -s -m 30 -K - "$@"; }
JAR=$(mktemp)
CRUMB=$(jcurl -c "$JAR" "$J/crumbIssuer/api/json" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["crumbRequestField"]+": "+d["crumb"])')
CODE=$(jcurl -b "$JAR" -H "$CRUMB" -X POST -o /dev/null -w '%{http_code}' "$J/job/F104-backend-ci/build")
rm -f "$JAR"
[ "$CODE" = 201 ] || { echo "CI_TRIGGER_FAILED HTTP $CODE"; exit 1; }
LOG=/var/jenkins_home/jobs/F104-backend-ci/builds
RESULT=""
for _ in $(seq 240); do
  sleep 15
  N=$(dk exec "$JK" sh -c "ls $LOG 2>/dev/null | grep -E '^[0-9]+\$' | sort -n | tail -1" || true)
  [ -n "$N" ] || continue
  RESULT=$(dk exec "$JK" sh -c "tail -n 5 $LOG/$N/log | grep -a -o 'Finished: [A-Z_]*' | cut -d' ' -f2" || true)
  STAGE=$(dk exec "$JK" sh -c "grep -a -o '\[Pipeline\] { ([^)]*' $LOG/$N/log | tail -1 | sed 's/.*(//'" || true)
  if [ "$STAGE" != "${SHOWN:-}" ]; then echo "$(date +%H:%M:%S) build #$N: $STAGE"; SHOWN=$STAGE; fi
  [ -z "$RESULT" ] || break
done
if [ "$RESULT" != SUCCESS ]; then
  echo "CI_BUILD_FAILED result=${RESULT:-TIMEOUT} (automatic deployment stays off)"
  dk exec "$JK" sh -c "grep -a -E 'FAILED|ERROR|error:|What went wrong|Exception' $LOG/$N/log | cut -c1-240 | tail -20" || true
  exit 1
fi

step "8 turn automatic deployment back on"
/usr/local/sbin/f104-auto-deploy --check
sudo systemctl enable --now f104-auto-deploy.timer >/dev/null 2>&1
echo "timer=$(systemctl is-active f104-auto-deploy.timer)"
echo "CI_CD_READY"
