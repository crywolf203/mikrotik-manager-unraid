#!/bin/bash
set -Eeuo pipefail
trap 'docker logs --tail 45 mtm 2>&1 | sed -E "s/[a-fA-F0-9]{32,}/[redacted]/g"' ERR
ready() {
  for n in {1..100}; do
    if [[ "$n" = 25 ]]; then docker logs --tail 15 mtm 2>&1 | sed -E 's/[a-f0-9]{32,}/[redacted]/g'; fi
    test "$(docker inspect -f '{{.State.Running}}' mtm)" = true
    if curl -kfs https://127.0.0.1:19443/api/health >/dev/null; then break; fi
    sleep 2
  done
  curl -kfSs https://127.0.0.1:19443/api/health >/dev/null
  curl -kfSs https://127.0.0.1:19443/ -o ui.html
  grep -qi '<html' ui.html
}
run() {
  echo "Testing $2 with $1 data"
  docker run -d --name mtm -p 127.0.0.1:19443:443 -v "$1:/config" "$2"
  ready
}
sql() {
  docker exec mtm sh -ec '
    export LD_LIBRARY_PATH=/opt/pg/lib:/opt/pg-libs:/opt/pg-sys
    /opt/pg/bin/psql -h /run/postgresql -U mikrotik -d mikrotik_manager -v ON_ERROR_STOP=1 -Atc "$1"
  ' sh "$1"
}
stop() { docker stop -t 45 mtm; docker rm mtm; }
docker run --rm --entrypoint /bin/bash candidate:local -c '
  LD_LIBRARY_PATH=/opt/pg/lib:/opt/pg-libs:/opt/pg-sys /opt/pg/bin/postgres --version
  test ! -e /opt/legacy && test ! -e /usr/libexec/postgresql17 || exit 1
  LD_LIBRARY_PATH=/opt/redis/lib /opt/redis/redis-server --version
  LD_LIBRARY_PATH=/opt/backend /opt/backend/node --version
  id postgres; which su-exec; test ! -e /opt/pg/bin/gosu'
# An old cluster must fail closed without creating any files.
mkdir -p "$RUNNER_TEMP/unsupported/pg"
echo 17 > "$RUNNER_TEMP/unsupported/pg/PG_VERSION"
if timeout 20 docker run --rm -v "$RUNNER_TEMP/unsupported:/config" candidate:local > refusal.log 2>&1; then exit 1; fi
grep -F 'PostgreSQL 15 required' refusal.log
test "$(cat "$RUNNER_TEMP/unsupported/pg/PG_VERSION")" = 17
test "$(ls -A "$RUNNER_TEMP/unsupported")" = pg
run clean candidate:local
test "$(docker exec mtm cat /config/pg/PG_VERSION)" = 15
docker exec mtm sha256sum /config/secrets/keys > keys
echo "Testing restart"
docker restart -t 45 mtm
ready
docker exec mtm sha256sum /config/secrets/keys | cmp keys -
stop
run upgrade previous:local
sql "CREATE TABLE packaging_probe (value int); INSERT INTO packaging_probe VALUES (8021)"
docker exec mtm sha256sum /config/secrets/keys /config/pg/PG_VERSION > before
stop
run upgrade candidate:local
test "$(sql 'SELECT value FROM packaging_probe')" = 8021
docker exec mtm sha256sum /config/secrets/keys /config/pg/PG_VERSION | cmp before -
docker exec mtm sh -ec 'set -- /config/recovery/*.tar.gz; test "$#" = 1; tar -tzf "$1" > /tmp/files; grep -q pg/PG_VERSION /tmp/files; grep -q secrets/keys /tmp/files'
stop

# Restore the actual archive under the original image to exercise rollback.
docker run --rm -v upgrade:/source:ro -v restored:/restore --entrypoint sh candidate:local \
  -ec 'set -- /source/recovery/*.tar.gz; tar -xzf "$1" -C /restore'
run restored previous:local
test "$(sql 'SELECT value FROM packaging_probe')" = 8021
docker exec mtm sha256sum /config/secrets/keys /config/pg/PG_VERSION | cmp before -
stop
