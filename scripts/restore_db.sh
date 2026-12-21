#!/usr/bin/env bash
# Restores a backup made by backup_db.sh into TARGET_DATABASE_URL (a new/empty database is safest;
# restore into a scratch DB first, verify, then switch DATABASE_URL — see docs/DEPLOYMENT.md).
#   TARGET_DATABASE_URL=postgres://... scripts/restore_db.sh backups/ringrush-<stamp>.dump [--yes]
set -euo pipefail
FILE="${1:?usage: restore_db.sh <dump-file> [--yes]}"
: "${TARGET_DATABASE_URL:?set TARGET_DATABASE_URL}"
if [ -f "$FILE.sha256" ]; then
  (cd "$(dirname "$FILE")" && (sha256sum -c "$(basename "$FILE").sha256" 2>/dev/null || shasum -a 256 -c "$(basename "$FILE").sha256")) \
    || { echo "checksum mismatch — refusing to restore" >&2; exit 1; }
fi
if [ "${2:-}" != "--yes" ]; then
  read -r -p "Restore $FILE into ${TARGET_DATABASE_URL%%@*}@… ? Existing objects will be replaced. Type 'restore': " ans
  [ "$ans" = "restore" ] || { echo "aborted"; exit 1; }
fi
pg_restore --dbname="$TARGET_DATABASE_URL" --clean --if-exists --no-owner --single-transaction --exit-on-error "$FILE"
psql "$TARGET_DATABASE_URL" -Atc "SELECT 'restored schema ' || max(version) || ', users: ' || (SELECT count(*) FROM users) FROM schema_migrations"
