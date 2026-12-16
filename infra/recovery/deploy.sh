#!/usr/bin/env bash
# Run on the Mac by the EC2 key holder: rebuilds a wiped EC2 host (Docker, DB, services, HTTPS) from this clone.
# Secrets come from privateDocs/recovery/secret (made by backup.sh) or hidden prompts; nothing is printed.
#   bash infra/recovery/deploy.sh          rebuild, or continue a failed rebuild
#   bash infra/recovery/deploy.sh --keys   also ask for external keys again (Enter keeps the current value)
set -euo pipefail
ROOT=$(git -C "$(cd "$(dirname "$0")" && pwd)" rev-parse --show-toplevel)
HERE=$ROOT/infra/recovery
W=$ROOT/privateDocs/recovery
S=$W/secret
SHA=${F104_SHA:-$(git -C "$ROOT" rev-parse origin/develop)}
SSH=(ssh -o IdentitiesOnly=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=20
  -i "${F104_KEY:-$HOME/.ssh/K15F104T.pem}" "${F104_HOST:-ubuntu@k15f104.p.ssafy.io}")
umask 077
mkdir -p "$S"
# While the server is alive its own file is the current one (image URL, keys changed later).
if "${SSH[@]}" 'test -s ~/apps/S15P31F104/infra/.env.prod'; then
  "${SSH[@]}" 'cat ~/apps/S15P31F104/infra/.env.prod' > "$S/env.prod.new" && mv "$S/env.prod.new" "$S/env.prod"
fi
if [ ! -f "$S/env.prod" ] && [ -z "${F104_ENV_SOURCE:-}" ]; then
  echo "NO_ENV: run backup.sh while the server is alive, or set F104_ENV_SOURCE=/path/to/.env.prod"; exit 1
fi
ask() { # key prompt hidden|shown
  local v=""
  if [ "$3" = hidden ]; then read -rsp "  $2: " v; echo; else read -rp "  $2: " v; fi
  export "IN_$1=$v"
}
if [ "${1:-}" = --keys ]; then
  ask GMS_KEY "SSAFY GMS key (hidden, Enter = keep)" hidden
  ask MEDIA_S3_BUCKET "S3 bucket name (Enter = keep)" shown
  ask MEDIA_AWS_ACCESS_KEY_ID "AWS access key id (hidden, Enter = keep)" hidden
  ask MEDIA_AWS_SECRET_ACCESS_KEY "AWS secret access key (hidden, Enter = keep)" hidden
  ask PUBLIC_DATA_SERVICE_KEY "data.go.kr service key (hidden, Enter = keep)" hidden
fi
FB=no; if [ -s "$S/firebase-adminsdk.json" ]; then FB=yes; fi
python3 "$HERE/prepare_env.py" "${F104_ENV_SOURCE:-$S/env.prod}" "$S/env.prod" "$FB"

echo "sending code ($SHA) and settings"
git -C "$ROOT" archive --format=tar.gz "$SHA" backend ai media-gateway infra exec/database > "$S/src.tar.gz"
"${SSH[@]}" 'umask 077; mkdir -p ~/f104-incoming; cat > ~/f104-incoming/src.tar.gz' < "$S/src.tar.gz"
rm -f "$S/src.tar.gz"
"${SSH[@]}" 'umask 077; cat > ~/f104-incoming/env.prod' < "$S/env.prod"
if [ "$FB" = yes ]; then "${SSH[@]}" 'umask 077; cat > ~/f104-incoming/firebase-adminsdk.json' < "$S/firebase-adminsdk.json"; fi
# The newest backup wins over the dump stored in exec/database. Used only when the server database is empty.
DUMP=$(ls -t "$S"/backups/*/prod.dump 2>/dev/null | head -1 || true)
if [ -n "$DUMP" ]; then echo "using backup $(basename "$(dirname "$DUMP")")"; "${SSH[@]}" 'umask 077; cat > ~/f104-incoming/prod.dump' < "$DUMP"; fi
"${SSH[@]}" 'cat > ~/f104-incoming/remote-setup.sh' < "$HERE/remote-setup.sh"
"${SSH[@]}" "cd ~/f104-incoming; nohup bash remote-setup.sh $SHA > deploy.log 2>&1 < /dev/null & p=\$!; tail -n +1 -f --pid=\$p ~/f104-incoming/deploy.log" \
  | tee "$W/deploy.log"
