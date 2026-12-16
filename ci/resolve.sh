#!/bin/bash
set -euo pipefail
# Resolve the actual two published images, never branch HEAD or a registry's newest DB.
: "${CHANNEL:?}" "${IMAGE:?}"
for service in backend nginx; do
  ref="ghcr.io/2gt-media-group-llc/mikrotik-manager-$service:$CHANNEL"
  docker pull -q "$ref"
  digest=$(docker inspect -f '{{index .RepoDigests 0}}' "$ref")
  revision=$(docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$ref")
  version=$(docker inspect -f '{{index .Config.Labels "org.opencontainers.image.version"}}' "$ref")
  [[ $revision =~ ^[0-9a-f]{40}$ && $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?$ ]]
  if [[ $service == backend ]]; then
    BACKEND=$digest; REV=$revision; VERSION=$version
  else
    WEB=$digest
    [[ $REV == "$revision" && $VERSION == "$version" ]] || { echo 'Upstream images disagree. Wait for a matched pair.'; exit 1; }
  fi
done
[[ "$CHANNEL" != latest || "$VERSION" != *-* ]]
src=https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/$REV
curl --retry 3 -fsSL "$src/docker-compose.ghcr.yml" -o upstream.yml
MTM_TAG=$CHANNEL docker compose --env-file /dev/null -p mtm -f upstream.yml config --format json > upstream.json
db() {
  local ref
  ref=$(jq -er --arg k "$1" '.services[$k].image' upstream.json)
  if [[ ! $ref =~ ^$2@sha256:[a-f0-9]{64}$ ]]; then
    echo "::error::Upstream $1 requires review: $ref" >&2; exit 1
  fi
  echo "$ref"
}
POSTGRES=$(db postgres 'postgres:15-alpine')
REDIS=$(db redis 'redis:7-alpine')
INFLUXDB=$(db influxdb 'influxdb:2\.7')
for service in nginx backend; do
  test "$(jq -r --arg k "$service" '.services[$k].image' upstream.json)" = "ghcr.io/2gt-media-group-llc/mikrotik-manager-$service:$CHANNEL"
done
test "$(jq -r '.services|keys|join(",")' upstream.json)" = backend,influxdb,nginx,postgres,redis
runtime=$(sha256sum Dockerfile start.sh snapshot.sh | sha256sum | cut -d' ' -f1)
printf '%s\n' "VERSION=$VERSION" "REV=$REV" "WEB=$WEB" "BACKEND=$BACKEND" "POSTGRES=$POSTGRES" "REDIS=$REDIS" "INFLUXDB=$INFLUXDB" "RUNTIME=$runtime" | tee upstream.lock
lock=$(sha256sum upstream.lock | cut -d' ' -f1)
docker pull -q "$IMAGE:$CHANNEL"
# A previously published image with no lock is the original v1 packaging.
old=$(docker inspect -f '{{index .Config.Labels "io.crywolf203.mtm.lock"}}' "$IMAGE:$CHANNEL")
docker tag "$IMAGE:$CHANNEL" previous:local
printf '### Upstream %s (%s)\n\n' "$VERSION" "$CHANNEL" >> "$GITHUB_STEP_SUMMARY"
sed 's/^/    /' upstream.lock >> "$GITHUB_STEP_SUMMARY"
echo "VERSION=$VERSION" >> "$GITHUB_ENV"
echo "LOCK_ID=$lock" >> "$GITHUB_ENV"
echo "REV=$REV" >> "$GITHUB_ENV"
if [[ $old == "$lock" ]]; then
  echo 'Inputs match the published image. Skipping rebuild.'
  echo 'changed=false' >> "$GITHUB_OUTPUT"
else
  echo 'changed=true' >> "$GITHUB_OUTPUT"
fi
