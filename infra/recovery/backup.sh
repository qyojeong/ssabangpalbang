#!/usr/bin/env bash
# Run on the Mac by the EC2 key holder: copies what exists only on the server to privateDocs/recovery/secret
# (git-ignored, mode 600). Read-only on the server. Contains member data and secrets: never upload it anywhere.
set -euo pipefail
ROOT=$(git -C "$(cd "$(dirname "$0")" && pwd)" rev-parse --show-toplevel)
S=$ROOT/privateDocs/recovery/secret
SSH=(ssh -o IdentitiesOnly=yes -o ServerAliveInterval=30
  -i "${F104_KEY:-$HOME/.ssh/K15F104T.pem}" "${F104_HOST:-ubuntu@k15f104.p.ssafy.io}")
umask 077
D=$S/backups/$(date +%Y%m%d-%H%M%S)
mkdir -p "$D" "$S/ci"
"${SSH[@]}" 'sudo -n docker exec ssabangpalbang-prod-postgres-1 sh -c '\''pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc --no-owner --no-acl --exclude-table-data=public.identity_verification_request'\''' > "$D/prod.dump"
[ "$(head -c 5 "$D/prod.dump")" = PGDMP ] || { echo "BACKUP_FAILED: not a PostgreSQL dump"; exit 1; }
"${SSH[@]}" 'cd ~ && sudo -n tar -czf - apps/S15P31F104/infra/.env.prod $(cd ~ && ls .config/ssabangpalbang-f104/*.yml .config/ssabangpalbang-f104/*.json .config/ssabangpalbang-f104/cd/*.yml .config/ssabangpalbang-f104/cd/git-credentials 2>/dev/null) .config/ssabangpalbang-f104/jenkins/secrets -C / etc/f104-reviewed-migrations.sha256' > "$D/server-config.tar.gz"
gzip -t "$D/server-config.tar.gz"
# deploy.sh and ci-setup.sh read these, so a rebuild needs no typing.
tar -xzOf "$D/server-config.tar.gz" apps/S15P31F104/infra/.env.prod > "$S/env.prod.new" && mv "$S/env.prod.new" "$S/env.prod"
if tar -tzf "$D/server-config.tar.gz" | grep -q 'cd/git-credentials$'; then
  tar -xzOf "$D/server-config.tar.gz" .config/ssabangpalbang-f104/cd/git-credentials > "$S/ci/git-credentials"
fi
if tar -tzf "$D/server-config.tar.gz" | grep -q 'firebase-adminsdk.json$'; then
  tar -xzOf "$D/server-config.tar.gz" .config/ssabangpalbang-f104/firebase-adminsdk.json > "$S/firebase-adminsdk.json"
fi
(cd "$D" && shasum -a 256 prod.dump server-config.tar.gz > SHA256SUMS)
echo "BACKUP_SAVED $D ($(du -sh "$D" | cut -f1))"
