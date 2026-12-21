#!/usr/bin/env bash
# Deploys a CI-built image tag to staging or production ON THE DOCKER HOST (CI runs it over SSH).
#   scripts/deploy.sh <staging|production> <image-tag>     deploy (tag = git SHA built by CI)
#   scripts/deploy.sh <staging|production> --rollback      redeploy the previously deployed tag
# Host prerequisites: docker + compose plugin, pg_dump, /etc/ringrush/<env>.env (secrets, mode 600),
# registry login. Release history: /var/lib/ringrush/<env>/releases (one tag per line).
set -euo pipefail
ENVIRONMENT="${1:?usage: deploy.sh <staging|production> <tag|--rollback>}"
ARG="${2:?usage: deploy.sh <staging|production> <tag|--rollback>}"
case "$ENVIRONMENT" in staging|production) ;; *) echo "unknown environment $ENVIRONMENT" >&2; exit 1 ;; esac
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${RINGRUSH_ENV_FILE:-/etc/ringrush/$ENVIRONMENT.env}"
STATE_DIR="${RINGRUSH_STATE_DIR:-/var/lib/ringrush/$ENVIRONMENT}"
HISTORY="$STATE_DIR/releases"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:8080/readyz}"
mkdir -p "$STATE_DIR"
touch "$HISTORY"
[ -r "$ENV_FILE" ] || { echo "missing $ENV_FILE" >&2; exit 1; }
[ "$(stat -c %a "$ENV_FILE" 2>/dev/null || stat -f %Lp "$ENV_FILE")" = "600" ] || { echo "$ENV_FILE must be chmod 600" >&2; exit 1; }

current="$(tail -n1 "$HISTORY" || true)"
if [ "$ARG" = "--rollback" ]; then
  TAG="$(tail -n2 "$HISTORY" | head -n1)"
  [ -n "$TAG" ] && [ "$TAG" != "$current" ] || { echo "no previous release to roll back to" >&2; exit 1; }
  echo "↩ rolling back $ENVIRONMENT: $current → $TAG"
else
  TAG="$ARG"
fi

compose() {
  IMAGE_TAG="$1" RINGRUSH_ENV="$ENVIRONMENT" RINGRUSH_ENV_FILE="$ENV_FILE" \
    docker compose -f "$ROOT/deploy/compose.yml" --env-file "$ENV_FILE" "${@:2}"
}

wait_ready() {
  for _ in $(seq 1 60); do
    if curl -fsS "$HEALTH_URL" >/dev/null 2>&1; then return 0; fi
    sleep 2
  done
  return 1
}

# 1) Backup before anything touches the schema (migrations run on backend start).
set -a; . "$ENV_FILE"; set +a
"$ROOT/scripts/backup_db.sh" "$STATE_DIR/backups"

# 2) Pull and roll out. NOTE: restarting a game server ends any race running on it (no drain yet;
#    see docs/DEPLOYMENT.md "Known limitations") — deploy outside peak hours.
compose "$TAG" pull
compose "$TAG" up -d --remove-orphans

# 3) Gate on readiness; automatic rollback if the new version never becomes ready.
if wait_ready; then
  [ "$ARG" = "--rollback" ] && sed -i.bak '$d' "$HISTORY" || echo "$TAG" >> "$HISTORY"
  echo "✔ $ENVIRONMENT is running $TAG"
else
  echo "✘ $TAG failed readiness" >&2
  if [ -n "$current" ] && [ "$current" != "$TAG" ]; then
    echo "↩ restoring $current" >&2
    compose "$current" up -d --remove-orphans
    wait_ready && echo "restored $current" >&2
  fi
  exit 1
fi
