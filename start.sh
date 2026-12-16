#!/bin/bash
set -Eeuo pipefail
cd /app
export CORS_ORIGIN=${CORS_ORIGIN:-https://localhost:19443}
export DATABASE_URL=postgresql://mikrotik@127.0.0.1:5432/mikrotik_manager
export REDIS_URL=redis://127.0.0.1:6379 INFLUXDB_URL=http://127.0.0.1:8086
export INFLUXDB_ORG=mikrotik-manager INFLUXDB_BUCKET=metrics
# Refuse incompatible or incomplete clusters before touching any data.
if [[ -e /config/pg/PG_VERSION ]]; then
  if [[ $(cat /config/pg/PG_VERSION) != 15 ]]; then
    echo 'PostgreSQL 15 required. Keep the original data and mount a new empty folder at /config.' >&2
    exit 1
  fi
elif [[ -e /config/secrets/keys || ( -d /config/pg && -n $(ls -A /config/pg) ) ]]; then
  echo 'Missing PG_VERSION in existing appdata. Restore a backup or use a new empty /config.' >&2
  exit 1
fi
pglibs=/opt/pg/lib:/opt/pg-libs:/opt/pg-sys
export PATH="/opt/pg/bin:$PATH"
bash /snapshot.sh
mkdir -p /config/{data,backups,certs,pg,redis,metrics,secrets}
chmod 700 /config/{pg,redis,metrics,secrets}
chown postgres /config/pg
chown 100:101 /config/{data,backups,certs,redis,metrics}
if [[ ! -s /config/secrets/keys ]]; then
  [[ ! -f /config/pg/PG_VERSION ]] || { echo 'Restore missing keys from backup'; exit 1; }
  (umask 077; openssl rand -hex 96 > /config/secrets/tmp)
  mv /config/secrets/{tmp,keys}
fi
keys=$(cat /config/secrets/keys)
[[ $keys =~ ^[0-9a-f]{192}$ ]]
export DB_PASSWORD=${keys:0:64} REDIS_PASSWORD=${keys:64:64} INFLUXDB_TOKEN=${keys:128}
unset keys
pg() { su-exec postgres env LD_LIBRARY_PATH="$pglibs" "$@"; }
if [[ ! -f /config/pg/PG_VERSION ]]; then
  pwfile=$(mktemp /run/postgresql/pw.XXXXXX)
  trap 'rm -f "$pwfile"' EXIT
  printf '%s\n' "$DB_PASSWORD" > "$pwfile"
  chown postgres "$pwfile"
  pg initdb -D /config/pg -U mikrotik --pwfile="$pwfile" --auth-host=scram-sha-256 --auth-local=trust
  rm -f "$pwfile"
  trap - EXIT
fi
children=()
cleanup() {
  trap - EXIT INT TERM
  for pid in "${children[@]}"; do kill -TERM "$pid" 2>/dev/null || true; done
  wait || true
}
trap cleanup EXIT
trap 'exit 0' TERM INT
pgbin=$(command -v postgres)
su-exec postgres env LD_LIBRARY_PATH="$pglibs" "$pgbin" -D /config/pg -h 127.0.0.1 -k /run/postgresql &
children+=($!)
su-exec 100:101 env LD_LIBRARY_PATH=/opt/redis/lib /opt/redis/redis-server --bind 127.0.0.1 --dir /config/redis --requirepass "$REDIS_PASSWORD" &
children+=($!)
metric() {
  local bin=$1
  shift
  local cmd=("/opt/metrics/$bin")
  if head -c 4096 "/opt/metrics/$bin" | grep -aq 'ld-linux-x86-64.so.2' && [[ -f /opt/metrics/ld-linux-x86-64.so.2 ]]; then
    cmd=(/opt/metrics/ld-linux-x86-64.so.2 --library-path /opt/metrics "/opt/metrics/$bin")
  fi
  exec su-exec 100:101 env HOME=/config/metrics INFLUX_CONFIGS_PATH=/config/metrics/influx-configs "${cmd[@]}" "$@"
}
metric influxd --http-bind-address 127.0.0.1:8086 --bolt-path /config/metrics/influxd.bolt --engine-path /config/metrics/engine &
children+=($!)
ready() {
  for i in {1..90}; do if "$@" >/dev/null 2>&1; then return; fi; sleep 1; done
  echo "Timeout waiting for $1"; return 1
}
ready pg pg_isready -h /run/postgresql -U mikrotik -d postgres
if ! pg psql -h /run/postgresql -U mikrotik -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname='mikrotik_manager'" | grep -qx 1; then
  pg createdb -h /run/postgresql -U mikrotik mikrotik_manager
fi
ready busybox wget -q -O /dev/null "$INFLUXDB_URL/health"
if busybox wget -q -O - "$INFLUXDB_URL/api/v2/setup" | grep -Eq '"allowed":[[:space:]]*true'; then
  (metric influx setup -f --host "$INFLUXDB_URL" -u admin -p "$(openssl rand -hex 24)" -t "$INFLUXDB_TOKEN" -o "$INFLUXDB_ORG" -b "$INFLUXDB_BUCKET")
fi
su-exec 100:101 env LD_LIBRARY_PATH=/opt/backend /opt/backend/node dist/index.js &
children+=($!)
ready busybox wget -q -O /dev/null http://127.0.0.1:3001/api/health
/bin/sh /entrypoint.sh &
children+=($!)
ready busybox wget -q --no-check-certificate -O /dev/null https://127.0.0.1/api/health
cp /etc/mtm-build /config/.mtm-build.next
mv /config/.mtm-build.next /config/.mtm-build
wait -n "${children[@]}"
exit 1
