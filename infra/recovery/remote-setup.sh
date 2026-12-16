#!/usr/bin/env bash
# Runs ON the EC2 host (started by infra/recovery/deploy.sh). Rebuilds a wiped F104 host with the original layout.
# Re-runnable: finished steps are skipped, an existing database is never overwritten.
# Never prints env values, keys or user rows.
set -euo pipefail
SRC=/home/ubuntu/apps/S15P31F104
CFG=/home/ubuntu/.config/ssabangpalbang-f104
INC=/home/ubuntu/f104-incoming
DOMAIN=k15f104.p.ssafy.io
DOMAIN2=ssabangpalbang.kr
PG=ssabangpalbang-prod-postgres-1
COMPOSE=/home/ubuntu/.local/bin/f104-compose
ENV_FILE=$SRC/infra/.env.prod
NOTES=()
SHA=${1:?commit sha}
# A host that already runs the service keeps its source and images (the CD timer moves them forward).
if [ -s "$SRC/.release-sha" ]; then SHA=$(cat "$SRC/.release-sha"); fi
[[ "$SHA" =~ ^[0-9a-f]{40}$ ]]
S12=${SHA:0:12}

exec 9>"$INC/.lock"; flock -n 9 || { echo "ANOTHER_RUN_IN_PROGRESS"; exit 1; }
step() { echo; echo "=== $(date +%H:%M:%S) $* ==="; }
trap 'echo "DEPLOY_FAILED line=$LINENO cmd=${BASH_COMMAND%% *}"' ERR
envv() { grep -m1 "^$1=" "$ENV_FILE" | cut -d= -f2- | tr -d "'\"" || true; }
ip4() { getent ahostsv4 "$1" | awk 'NR==1{print $1}' || true; }

step "1 packages"
if ! command -v docker >/dev/null || ! command -v nginx >/dev/null || ! command -v certbot >/dev/null; then
  APT="sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -y -qq"
  $APT update >/dev/null
  $APT install docker.io docker-buildx docker-compose-v2 nginx certbot > "$INC/apt.log" 2>&1 \
    || { tail -15 "$INC/apt.log"; false; }
fi
sudo systemctl enable --now docker nginx >/dev/null 2>&1
echo "docker=$(sudo docker version --format '{{.Server.Version}}') compose=$(sudo docker compose version --short)"
if sudo ufw status 2>/dev/null | grep -q '^Status: active'; then
  sudo ufw allow 80/tcp >/dev/null; sudo ufw allow 443/tcp >/dev/null; echo "ufw: 80,443 allowed"
fi

step "2 source and settings"
mkdir -p "$SRC" "$CFG/cd" /home/ubuntu/.local/bin; chmod 700 "$CFG"
if [ "$(cat "$SRC/.release-sha" 2>/dev/null)" != "$SHA" ]; then
  tar -xzf "$INC/src.tar.gz" -C "$SRC"; echo "$SHA" > "$SRC/.release-sha"
fi
if [ -f "$INC/env.prod" ]; then
  if [ -f "$ENV_FILE" ] && ! cmp -s "$INC/env.prod" "$ENV_FILE"; then
    cp -p "$ENV_FILE" "$ENV_FILE.before-$(date +%Y%m%dT%H%M%S)"
  fi
  install -m 600 "$INC/env.prod" "$ENV_FILE"; rm -f "$INC/env.prod"
fi
if [ -f "$INC/firebase-adminsdk.json" ]; then
  install -m 644 "$INC/firebase-adminsdk.json" "$CFG/firebase-adminsdk.json"; rm -f "$INC/firebase-adminsdk.json"
fi
{
  echo "services:"; echo "  app:"; echo "    secrets: !reset []"
  if [ -f "$CFG/firebase-adminsdk.json" ]; then
    echo "    volumes:"
    echo "      - $CFG/firebase-adminsdk.json:/run/secrets/firebase-service-account.json:ro"
  fi
} > "$CFG/firebase.override.yml"
printf 'services:\n  ai:\n    environment:\n      AI_READ_TIMEOUT: "45"\n      STT_MAX_AUDIO_SECONDS: !reset null\n' > "$CFG/stt-paused.override.yml"
# Keep existing pins: the auto-deploy timer may already run a newer commit.
[ -f "$CFG/cd/f104-image-pins.compose.yml" ] || printf 'services:\n  app:\n    image: ssabangpalbang-backend:f104-%s\n  ai:\n    image: ssabangpalbang-ai:f104-%s\n' \
  "$S12" "$S12" > "$CFG/cd/f104-image-pins.compose.yml"
cat > "$COMPOSE" <<'EOF'
#!/usr/bin/env bash
# F104 production compose with the server-only override files (same file order as before the wipe).
set -euo pipefail
SRC=/home/ubuntu/apps/S15P31F104
CFG=/home/ubuntu/.config/ssabangpalbang-f104
files=(-f "$SRC/infra/docker-compose.prod.yml")
for f in firebase.override.yml stt-paused.override.yml oauth.override.yml cd/f104-image-pins.compose.yml; do
  if [ -f "$CFG/$f" ]; then files+=(-f "$CFG/$f"); fi
done
exec sudo -n docker compose --env-file "$SRC/infra/.env.prod" "${files[@]}" "$@"
EOF
chmod 755 "$COMPOSE"
"$COMPOSE" config --quiet
echo "compose config OK"

step "3 images (build in parallel, several minutes)"
has() { sudo docker image inspect "$1" >/dev/null 2>&1; }
LBL="org.opencontainers.image.revision=$SHA"
# infra/postgres/Dockerfile upgrades PostgreSQL together with PostGIS.
b_pg()  { has ssabangpalbang-postgres:17-vector-postgis || sudo docker build -t ssabangpalbang-postgres:17-vector-postgis "$SRC/infra/postgres"; }
# This commit already passed the full test suite in CI, so the image build only packages it.
b_app() { has "ssabangpalbang-backend:f104-$S12" || sed 's/clean test bootJar/clean bootJar/' "$SRC/backend/Dockerfile" \
            | sudo docker build --label "$LBL" -t "ssabangpalbang-backend:f104-$S12" -f - "$SRC/backend"; }
b_ai()  { has "ssabangpalbang-ai:f104-$S12" || sudo docker build --label "$LBL" -t "ssabangpalbang-ai:f104-$S12" "$SRC/ai"; }
b_mg()  { has ssabangpalbang-media-gateway:prod || sudo docker build --label "$LBL" -t ssabangpalbang-media-gateway:prod "$SRC/media-gateway"; }
b_pull() { sudo docker pull -q redis:7.4.9-alpine && sudo docker pull -q apache/kafka:4.3.1; }
declare -A PIDS
for n in pg app ai mg pull; do "b_$n" > "$INC/build-$n.log" 2>&1 & PIDS[$n]=$!; done
BAD=0
for n in pg pull mg app ai; do
  if wait "${PIDS[$n]}"; then echo "build $n OK"; else echo "build $n FAILED"; tail -25 "$INC/build-$n.log"; BAD=1; fi
done
[ "$BAD" = 0 ]

step "4 database"
"$COMPOSE" up -d --no-build postgres 2>&1 | tail -2
# TCP check: the temporary server used during first initialisation listens on the socket only.
for _ in $(seq 60); do
  if sudo docker exec "$PG" sh -c 'pg_isready -q -h 127.0.0.1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'; then break; fi; sleep 2
done
q() { sudo docker exec "$PG" sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -Atqc "$1"' _ "$1"; }
psql_in() { sudo docker exec -i "$PG" sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -1 -q -o /dev/null'; }
echo "server=$(q 'show server_version')"
TABLES=$(q "select count(*) from pg_tables where schemaname='public'")
echo "tables before restore: $TABLES (0 = the failed restore was fully rolled back)"
if [ "$TABLES" != 0 ] && [ "$(q "select to_regclass('public.flyway_schema_history') is null")" = t ]; then
  echo "DB_PARTIAL: unexpected tables without Flyway history, nothing changed"; exit 1
fi
if [ "$TABLES" = 0 ] && [ -s "$INC/prod.dump" ]; then
  sudo docker exec -i "$PG" sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --no-owner --no-acl --single-transaction --exit-on-error' < "$INC/prod.dump"
  echo "backup restored: apartment=$(q "select count(*) from apartment") member=$(q "select count(*) from member")"
  rm -f "$INC/prod.dump"
elif [ "$TABLES" = 0 ]; then
  (cd "$SRC/exec/database" && sha256sum -c --quiet ssabangpalbang_prod_20261117.sql.gz.sha256)
  # One transaction: a failed restore leaves the database empty.
  gunzip -c "$SRC/exec/database/ssabangpalbang_prod_20261117.sql.gz" | psql_in
  echo "restore finished"
  for e in apartment=3419 apartment_transaction=217449 member=92 field_record=767 report=104 post=133 apartment_image=2873; do
    t=${e%%=*}; got=$(q "select count(*) from $t"); echo "  $t expected=${e#*=} actual=$got"
    [ "$got" = "${e#*=}" ]
  done
else
  echo "database already has $TABLES tables: restore skipped, nothing overwritten"
fi
echo "flyway=$(q "select version||' success='||success from flyway_schema_history order by installed_rank desc limit 1") failed=$(q "select count(*) from flyway_schema_history where not success")"

DB=$(envv POSTGRES_DB)
SEQ=$(q "select pg_get_serial_sequence('public.apartment_rag_document','id')")
role() { # name password connlimit timeout readonly
  echo "DO \$\$ BEGIN IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='$1') THEN CREATE ROLE $1; END IF; END \$\$;"
  echo "ALTER ROLE $1 LOGIN PASSWORD '$2' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS NOINHERIT CONNECTION LIMIT $3;"
  echo "ALTER ROLE $1 SET statement_timeout='$4'; ALTER ROLE $1 SET idle_in_transaction_session_timeout='30s';"
  if [ "$5" = yes ]; then echo "ALTER ROLE $1 SET default_transaction_read_only=on;"; fi
  echo "GRANT CONNECT ON DATABASE \"$DB\" TO $1; GRANT USAGE ON SCHEMA public TO $1;"
}
{
  role f104_rag_reader "$(envv RAG_DB_PASSWORD)" 10 10s yes
  echo "GRANT SELECT ON public.apartment, public.apartment_rag_document, public.apartment_transaction, public.report, public.study TO f104_rag_reader;"
  role f104_rag_indexer "$(envv RAG_INDEX_DB_PASSWORD)" 5 60s no
  echo "GRANT SELECT ON public.report, public.study, public.apartment TO f104_rag_indexer;"
  echo "GRANT SELECT, INSERT, UPDATE, DELETE ON public.apartment_rag_document TO f104_rag_indexer;"
  echo "GRANT USAGE, SELECT ON SEQUENCE $SEQ TO f104_rag_indexer;"
  role f104_report_reader "$(envv AI_REPORT_DB_PASSWORD)" 10 30s yes
  echo "GRANT SELECT ON public.checklist, public.checklist_answer, public.checklist_item, public.field_participant, public.field_record, public.field_session, public.file_meta, public.report, public.stt_job, public.study TO f104_report_reader;"
} | psql_in
echo "AI database roles OK"

step "5 services"
wait_healthy() { # container seconds
  local s=""
  for _ in $(seq $(( $2 / 5 ))); do
    s=$(sudo docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$1" 2>/dev/null || true)
    if [ "$s" = healthy ]; then echo "$1 healthy"; return 0; fi; sleep 5
  done
  echo "$1 NOT healthy (state=$s)"
  sudo docker logs --tail 400 "$1" 2>&1 | grep -E 'APPLICATION FAILED|Description:|Action:|Caused by|ERROR|ValueError|Traceback|Error:' | cut -c1-260 | tail -15 || true
  return 1
}
"$COMPOSE" up -d --no-build redis kafka 2>&1 | tail -2
"$COMPOSE" up -d --no-build app 2>&1 | tail -2 || true
wait_healthy ssabangpalbang-prod-app-1 300
"$COMPOSE" up -d --no-build kafka-report-topic-init 2>&1 | tail -1 || true
if [ -n "$(envv MEDIA_S3_BUCKET)" ]; then
  "$COMPOSE" --profile media up -d --no-build media-gateway 2>&1 | tail -1
else
  NOTES+=("media-gateway: not started (S3 settings empty)")
fi
"$COMPOSE" up -d --no-build ai 2>&1 | tail -1 || true

step "6 nginx and https"
sudo install -d -m 755 /var/www/certbot /var/www/ssabangpalbang /etc/nginx/snippets
sudo install -m 644 "$SRC"/infra/nginx/snippets/*.conf /etc/nginx/snippets/
CONF=/etc/nginx/conf.d/ssabangpalbang.conf
if ! sudo test -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem"; then
  sed "s/server_name $DOMAIN2;/server_name $DOMAIN $DOMAIN2;/" "$SRC/infra/nginx/ssabangpalbang-bootstrap.conf" | sudo tee "$CONF" >/dev/null
  sudo nginx -t 2>&1 | tail -1; sudo systemctl reload nginx
  DOMS=(-d "$DOMAIN")
  if [ -n "$(ip4 $DOMAIN2)" ] && [ "$(ip4 $DOMAIN2)" = "$(ip4 $DOMAIN)" ]; then DOMS+=(-d "$DOMAIN2"); fi
  sudo certbot certonly --webroot -w /var/www/certbot --cert-name "$DOMAIN" "${DOMS[@]}" --non-interactive \
    --agree-tos --register-unsafely-without-email --deploy-hook 'systemctl reload nginx' > "$INC/certbot.log" 2>&1 \
    || { echo "CERT_FAILED"; grep -vE '^$|^Saving' "$INC/certbot.log" | tail -8; }
fi
if [ "$(ip4 $DOMAIN2)" != "$(ip4 $DOMAIN)" ]; then
  NOTES+=("$DOMAIN2 DNS points to $(ip4 $DOMAIN2), this server is $(ip4 $DOMAIN): change the A record")
fi
if sudo test -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem"; then
  LANDING=no
  if sudo sh "$SRC/infra/nginx/install-landing.sh" install --revision "$SHA" > "$INC/landing.log" 2>&1; then LANDING=yes; else NOTES+=("landing page install failed (see landing.log)"); fi
  LANDING=$LANDING python3 - "$SRC/infra/nginx/ssabangpalbang.conf" > "$INC/site.conf" <<'PY'
import os, sys
s = open(sys.argv[1]).read()
s = s.replace("server_name ssabangpalbang.kr;", "server_name k15f104.p.ssafy.io ssabangpalbang.kr;")
s = s.replace("/etc/letsencrypt/live/ssabangpalbang.kr/", "/etc/letsencrypt/live/k15f104.p.ssafy.io/")
s = s.replace("return 308 https://ssabangpalbang.kr$request_uri;", "return 308 https://$host$request_uri;")
if os.environ["LANDING"] == "yes":
    head, mark, tail = s.rpartition("    location / {\n")
    s = head + "    include /etc/nginx/snippets/ssabangpalbang-landing.conf;\n\n" + mark + tail
sys.stdout.write(s)
PY
  sudo install -m 644 "$INC/site.conf" "$CONF"
  sudo nginx -t 2>&1 | tail -2
  sudo systemctl reload nginx
else
  NOTES+=("HTTPS not ready: certificate was not issued")
fi

step "7 AI server (first start downloads models)"
wait_healthy ssabangpalbang-prod-ai-1 900 || NOTES+=("ai: not healthy yet")

step "8 result"
"$COMPOSE" --profile media ps --all --format '{{.Name}} | {{.Status}}'
code() { curl -s -m 15 -o /dev/null -w '%{http_code}' "$1" || true; }
echo "local health:  $(code http://127.0.0.1:8080/actuator/health)"
echo "public health: $(code https://$DOMAIN/actuator/health)"
echo "landing:       $(code https://$DOMAIN/)"
echo "account page:  $(code https://$DOMAIN/account/delete)"
echo "bundled image: $(code https://$DOMAIN/api/v1/public/apartment-illustrations/20261114/A10019837.webp)"
echo "internal path blocked (404): $(code https://$DOMAIN/internal/v1/batch/)"
GMS=$(printf 'header = "x-goog-api-key: %s"\n' "$(envv GMS_KEY)" | curl -s -K - -m 40 -o /dev/null -w '%{http_code}' \
  -H 'Content-Type: application/json' -d '{"contents":[{"role":"user","parts":[{"text":"ping"}]}]}' \
  https://gms.ssafy.io/gmsapi/generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent || true)
echo "GMS key check (200 = valid): $GMS"
if [ "$GMS" != 200 ]; then NOTES+=("GMS key was rejected or GMS is unreachable (HTTP $GMS): AI answers will not work"); fi
free -h | sed -n '2p'; df -h / | tail -1
for k in GMS_KEY MEDIA_S3_BUCKET PUBLIC_DATA_SERVICE_KEY; do
  if [ -z "$(envv $k)" ]; then NOTES+=("$k is empty"); fi
done
for n in "${NOTES[@]:-}"; do if [ -n "$n" ]; then echo "NOTE: $n"; fi; done
echo "DEPLOY_DONE"
