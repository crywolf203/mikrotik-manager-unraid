#!/bin/bash
set -euo pipefail
tag="v$VERSION-$CHANNEL-${LOCK_ID:0:12}"
echo "$GH_TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
trap 'docker logout ghcr.io >/dev/null' EXIT
if gh release view "$tag" >/dev/null 2>&1; then
  docker pull "$IMAGE:$tag"
  test "$(docker inspect -f '{{index .Config.Labels "io.crywolf203.mtm.lock"}}' "$IMAGE:$tag")" = "$LOCK_ID"
else
  docker tag candidate:local "$IMAGE:$tag"
  docker push "$IMAGE:$tag"
  mkdir -p old
  docker run --rm --entrypoint /bin/sh previous:local -c 'if test -f /etc/mtm-upstream.lock; then cat /etc/mtm-upstream.lock; fi' > old/upstream.lock
  {
    echo "## MikroTik Manager $VERSION on Unraid ($CHANNEL)"
    echo
    echo "Pull \`$IMAGE:$tag\` for this exact build."
    echo
    echo "[Upstream source](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/tree/$REV) · [Checks and scan](https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID)"
    echo
    if [[ -s scan/critical.tsv ]]; then
      echo '### Critical scanner matches'
      echo 'Trivy reported these package matches. They do not establish reachability. Review the workflow artifact before deploying.'
      echo '~~~'
      cat scan/critical.tsv
      echo '~~~'
    fi
    echo "### Changes from the previous channel image"
    echo '~~~diff'
    diff -u old/upstream.lock upstream.lock || test "$?" = 1
    echo '~~~'
    echo 'Fresh installs use PostgreSQL 15. Existing PostgreSQL 17 clusters retain their frozen compatibility runtime. Back up /config before updating.'
  } > notes.md
  flags=()
  if [[ $CHANNEL == beta ]]; then flags+=(--prerelease --latest=false); fi
  gh release create "$tag" upstream.lock --target "$GITHUB_SHA" --title "MikroTik Manager $VERSION · $CHANNEL · ${LOCK_ID:0:12}" --notes-file notes.md "${flags[@]}"
fi
docker tag "$IMAGE:$tag" "$IMAGE:$CHANNEL"
docker push "$IMAGE:$CHANNEL"
DOCKER_CONFIG=$(mktemp -d) docker pull "$IMAGE:$CHANNEL"
