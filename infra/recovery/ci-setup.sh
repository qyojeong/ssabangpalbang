#!/usr/bin/env bash
# Run on the Mac by the EC2 key holder: restores Jenkins and connects CD to Jenkins SUCCESS commits.
# Keeps the running app, database, images and .env.prod as they are. Safe to run again (--tokens asks for tokens again).
set -euo pipefail
ROOT=$(git -C "$(cd "$(dirname "$0")" && pwd)" rev-parse --show-toplevel)
W=$ROOT/privateDocs/recovery          # git-ignored working folder
C=$W/secret/ci                        # tokens, mode 600
MR=$W/mr
SSH=(ssh -o IdentitiesOnly=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=20
  -i "${F104_KEY:-$HOME/.ssh/K15F104T.pem}" "${F104_HOST:-ubuntu@k15f104.p.ssafy.io}")
umask 077
mkdir -p "$C"
ask() { # file prompt
  if [ -s "$C/$1" ] && [ "${AGAIN:-no}" = no ]; then echo "  $2: saved value reused"; return 0; fi
  local v=""
  read -rsp "  $2 (hidden): " v; echo
  v=$(printf '%s' "$v" | tr -d '[:space:]')
  [ -n "$v" ] || { echo "EMPTY_INPUT"; exit 1; }
  printf '%s' "$v" > "$C/$1"
}
if [ "${1:-}" = --tokens ]; then AGAIN=yes; fi
echo "[1/3] GitLab project access tokens"
ask F104_STATUS_TOKEN "1) f104-mr-verify-status token"
ask F104_GUARD_TOKEN "2) f104-flyway-guard token"
if ! "${SSH[@]}" 'test -s ~/.config/ssabangpalbang-f104/cd/git-credentials'; then
  if [ ! -s "$C/git-credentials" ]; then
    read -rp "  3) deploy token username: " GU; read -rsp "  4) deploy token (hidden): " GT; echo
    GU=$GU GT=$GT python3 -c 'import os; from urllib.parse import quote as q; print("https://%s:%s@lab.ssafy.com" % (q(os.environ["GU"].strip(), safe=""), q(os.environ["GT"].strip(), safe="")))' > "$C/git-credentials"
  fi
  "${SSH[@]}" 'umask 077; mkdir -p ~/.config/ssabangpalbang-f104/cd; cat > ~/.config/ssabangpalbang-f104/cd/git-credentials' < "$C/git-credentials"
fi

echo "[2/3] sending files"
T=$(mktemp -d)
mkdir -p "$T/infra"
cp -R "$ROOT/infra/cd" "$ROOT/infra/ci" "$T/infra/"
# Before the recovery MR is merged, the new files exist only in the working folder.
if [ ! -f "$ROOT/infra/ci/jenkins/install.sh" ]; then cp -R "$MR/infra/." "$T/infra/"; fi
chmod -R u+rwX,go+rX "$T"
COPYFILE_DISABLE=1 tar -C "$T" --exclude __pycache__ --exclude out -czf "$T.tgz" infra
"${SSH[@]}" 'umask 022; rm -rf ~/f104-incoming/ci-src; mkdir -p ~/f104-incoming/ci-src && tar -xzf - -C ~/f104-incoming/ci-src' < "$T.tgz"
rm -rf "${T:?}" "${T:?}.tgz"
for f in F104_STATUS_TOKEN F104_GUARD_TOKEN; do
  "${SSH[@]}" "umask 077; mkdir -p ~/.config/ssabangpalbang-f104/jenkins/secrets; cat > ~/.config/ssabangpalbang-f104/jenkins/secrets/$f" < "$C/$f"
done

echo "[3/3] installing on EC2 (keeps running there even if this connection drops)"
"${SSH[@]}" "cd ~/f104-incoming; nohup bash ci-src/infra/ci/jenkins/install.sh $(git -C "$ROOT" rev-parse HEAD) > ci.log 2>&1 < /dev/null & p=\$!; tail -n +1 -f --pid=\$p ~/f104-incoming/ci.log" \
  | tee "$W/ci-setup.log"
