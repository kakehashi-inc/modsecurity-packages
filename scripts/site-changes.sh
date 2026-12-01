#!/bin/bash
# Decide whether publishing would change the published site.
# Compared with the site:
#   - packages to publish (debug symbol packages excluded) that the site does
#     not have yet (published files are never replaced)
#   - the client configuration examples and the top page
#   - the public key (fingerprint and expiry)
# Prints the reasons and, as the last line, "changed=true" or "changed=false".
# Usage: scripts/site-changes.sh <base-url> [work-directory]
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
BASE=${1:?base url required}
BASE=${BASE%/}
WORK=$(cd "${2:-$ROOT/work}" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
changed=false

note() { echo "$*"; changed=true; }

if ! curl -fsS --retry 4 --retry-all-errors -o "$TMP/index.html" "$BASE/" 2>/dev/null; then
    echo "the site is not published yet"
    echo "changed=true"
    exit 0
fi

# Packages
python3 "$ROOT/scripts/lib/fetch-published.py" --list "$BASE" | sort > "$TMP/published"
{
    for f in "$WORK"/out/deb/*.deb; do echo "ubuntu/pool/main/$(basename "$f")"; done
    for f in "$WORK"/out/rpm-almalinux9/*.rpm "$WORK"/out/rpm-noarch/*.rpm; do echo "almalinux/9/x86_64/Packages/$(basename "$f")"; done
    for f in "$WORK"/out/rpm-amazonlinux2023/*.rpm "$WORK"/out/rpm-noarch/*.rpm; do echo "amazonlinux/2023/x86_64/Packages/$(basename "$f")"; done
} | grep -vE -- '-(dbgsym|debuginfo|debugsource)[-_]|\.ddeb$' | sort -u > "$TMP/built"
while read -r f; do
    note "new package: $f"
done < <(comm -23 "$TMP/built" "$TMP/published")

# Client configuration examples and the top page
for f in "$ROOT"/site/config/*; do
    name=$(basename "$f")
    sed "s|@BASE_URL@|$BASE|g" "$f" > "$TMP/expected"
    if ! curl -fsS --retry 4 --retry-all-errors -o "$TMP/live" "$BASE/config/$name" 2>/dev/null \
        || ! cmp -s "$TMP/expected" "$TMP/live"; then
        note "changed: config/$name"
    fi
done
cmp -s "$ROOT/site/index.html" "$TMP/index.html" || note "changed: index.html"

# Public key: compare fingerprint and expiry
keyinfo() {
    GNUPGHOME=$TMP/gnupg gpg --batch --show-keys --with-colons "$1" 2>/dev/null \
        | awk -F: '$1=="pub"||$1=="sub"{print $1, $7} $1=="fpr"{print $10}'
}
mkdir -m 700 "$TMP/gnupg"
if [ -f "$ROOT/keys/modsecurity-packages.asc" ]; then
    curl -fsS --retry 4 --retry-all-errors -o "$TMP/key.asc" "$BASE/modsecurity-packages.asc" 2>/dev/null || : > "$TMP/key.asc"
    if [ "$(keyinfo "$ROOT/keys/modsecurity-packages.asc")" != "$(keyinfo "$TMP/key.asc")" ]; then
        note "changed: public key"
    fi
fi

[ "$changed" = true ] || echo "no change to publish"
echo "changed=$changed"
