#!/usr/bin/env bash
# Logical PostgreSQL backup (pg_dump custom format, compressed) with retention and integrity check.
#   DATABASE_URL=postgres://... scripts/backup_db.sh [backup-dir]       # direct connection
#   BACKUP_VIA_COMPOSE=1 scripts/backup_db.sh [backup-dir]              # the local docker-compose DB
# Env: BACKUP_RETENTION_DAYS (default 14), BACKUP_UPLOAD_CMD (optional, e.g. "aws s3 cp {} s3://bucket/ringrush/")
# Schedule it (cron/systemd timer) at least daily, and run it before every deploy (deploy.sh does).
set -euo pipefail
DIR="${1:-./backups}"
RETENTION="${BACKUP_RETENTION_DAYS:-14}"
mkdir -p "$DIR"
chmod 700 "$DIR"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OUT="$DIR/ringrush-$STAMP.dump"
umask 077

if [ "${BACKUP_VIA_COMPOSE:-}" = "1" ]; then
  docker compose exec -T postgres pg_dump -U ringrush -d ringrush --format=custom --compress=9 --no-owner > "$OUT.partial"
else
  : "${DATABASE_URL:?set DATABASE_URL (or BACKUP_VIA_COMPOSE=1)}"
  pg_dump "$DATABASE_URL" --format=custom --compress=9 --no-owner --file="$OUT.partial"
fi

# Integrity: the archive must list its table of contents and contain the core tables.
TOC="$(pg_restore --list "$OUT.partial")"
for t in users player_stats matches schema_migrations; do
  grep -q "TABLE DATA public $t " <<<"$TOC" || { echo "backup check failed: no data for $t" >&2; rm -f "$OUT.partial"; exit 1; }
done
mv "$OUT.partial" "$OUT"
sha256sum "$OUT" 2>/dev/null > "$OUT.sha256" || shasum -a 256 "$OUT" > "$OUT.sha256"
echo "backup written: $OUT ($(du -h "$OUT" | cut -f1))"

if [ -n "${BACKUP_UPLOAD_CMD:-}" ]; then
  for f in "$OUT" "$OUT.sha256"; do eval "${BACKUP_UPLOAD_CMD//\{\}/\"$f\"}"; done
  echo "uploaded off-site"
fi
find "$DIR" -name 'ringrush-*.dump*' -type f -mtime +"$RETENTION" -print -delete | sed 's/^/pruned: /'
