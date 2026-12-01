#!/bin/bash
# Run the install tests against the published site: the packages are
# installed over https from the site with signature checks enabled, using the
# public key and the client configuration published on the site.
# Usage: scripts/test-published.sh [base-url] [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
BASE=${1:-https://kakehashi-inc.github.io/modsecurity-packages}
WORK=$(mkdir -p "${2:-$ROOT/work/published-check}" && cd "${2:-$ROOT/work/published-check}" && pwd)
rm -rf "$WORK/site"
mkdir -p "$WORK/site/config"
# Packages are kept locally only for the rpm signature check; dnf and apt
# download them from the site.
python3 "$ROOT/scripts/lib/fetch-published.py" "$BASE" "$WORK/site" >/dev/null
curl -fsSL -o "$WORK/site/modsecurity-packages.asc" "$BASE/modsecurity-packages.asc"
for f in modsecurity-packages.sources modsecurity-packages.pref \
         modsecurity-packages-almalinux9.repo modsecurity-packages-amazonlinux2023.repo; do
    curl -fsSL -o "$WORK/site/config/$f" "$BASE/config/$f"
done
grep -h 'baseurl\|URIs' "$WORK"/site/config/*
rc=0
"$ROOT/scripts/test-ubuntu.sh" "$WORK" || rc=1
"$ROOT/scripts/test-rhel.sh" "$WORK" || rc=1
exit $rc
