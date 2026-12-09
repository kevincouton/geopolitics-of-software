#!/usr/bin/env bash
# geopolitics local CI dependency: throwaway Postgres (podman), migrated.
# Sourced by local-ci.sh — exports DATABASE_URL / SQLX_OFFLINE for all jobs.
set -u
NAME="local-ci-pg-geopolitics"
PORT="$(for p in $(seq 55432 55472); do ss -tln | grep -q ":$p " || { echo $p; break; }; done)"

podman rm -f "$NAME" >/dev/null 2>&1 || true
podman run -d --name "$NAME" -p 127.0.0.1:$PORT:5432 \
  -e POSTGRES_USER=geosoft -e POSTGRES_PASSWORD=geosoft -e POSTGRES_DB=geosoft \
  docker.io/library/postgres:16-alpine >/dev/null

for i in $(seq 1 30); do
  pg_isready -h 127.0.0.1 -p "$PORT" -U geosoft >/dev/null 2>&1 && break
  sleep 1
done
pg_isready -h 127.0.0.1 -p "$PORT" -U geosoft >/dev/null 2>&1 || { echo "postgres did not start"; exit 1; }

export DATABASE_URL="postgres://geosoft:geosoft@127.0.0.1:$PORT/geosoft"
# live DB is up — let sqlx verify queries online (GHA used offline only for the build step)
for f in "$ROOT/service/migrations"/*.sql; do
  psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f "$f" >/dev/null || { echo "migration failed: $f"; exit 1; }
done
echo "── services: postgres on 127.0.0.1:$PORT (migrated)"
