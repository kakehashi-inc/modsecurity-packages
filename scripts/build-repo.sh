#!/bin/bash
# Assemble the package pool from the build outputs (and an optional existing
# site), then generate the signed repositories into <work>/site.
# Usage: scripts/build-repo.sh <gnupg-home> <key-id> [work-directory] [existing-site]
# SITE_BASE_URL overrides the base URL written into the client configuration.
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
GNUPG=$(cd "$1" && pwd) KEYID=$2
WORK=$(mkdir -p "${3:-$ROOT/work}" && cd "${3:-$ROOT/work}" && pwd)
EXISTING=${4:-}
export WORK

POOL=$WORK/pool
rm -rf "$POOL"
mkdir -p "$POOL/ubuntu" "$POOL/almalinux9" "$POOL/amazonlinux2023"
# Packages already on the site are kept as they are: a file that is already
# published is never replaced by a rebuild with the same version. A changed
# package therefore needs a new build number in versions.env.
if [ -n "$EXISTING" ] && [ -d "$EXISTING" ]; then
    cp "$EXISTING"/ubuntu/pool/main/*.deb "$POOL/ubuntu/" 2>/dev/null || true
    cp "$EXISTING"/almalinux/9/x86_64/Packages/*.rpm "$POOL/almalinux9/" 2>/dev/null || true
    cp "$EXISTING"/amazonlinux/2023/x86_64/Packages/*.rpm "$POOL/amazonlinux2023/" 2>/dev/null || true
fi
cp -n "$WORK"/out/deb/*.deb "$POOL/ubuntu/" 2>/dev/null || true
cp -n "$WORK"/out/rpm-almalinux9/*.rpm "$WORK"/out/rpm-noarch/*.rpm "$POOL/almalinux9/" 2>/dev/null || true
cp -n "$WORK"/out/rpm-amazonlinux2023/*.rpm "$WORK"/out/rpm-noarch/*.rpm "$POOL/amazonlinux2023/" 2>/dev/null || true

# shellcheck disable=SC2046
docker run --rm $(ca_mount_args) \
    -v "$ROOT:/repo:ro" -v "$WORK:/work" -v "$GNUPG:/gnupg" \
    -e SIGNING_KEY_ID="$KEYID" -e SIGNING_KEY_PASSPHRASE="${SIGNING_KEY_PASSPHRASE:-}" \
    -e SITE_BASE_URL="${SITE_BASE_URL:-}" -e KEEP_VERSIONS="${KEEP_VERSIONS:-3}" \
    "$IMAGE_UBUNTU" bash /repo/scripts/container/build-repo.sh
