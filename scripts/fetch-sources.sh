#!/bin/bash
# Download the upstream release files listed in versions.env and verify them.
# Each archive is checked by comparing its SHA-256 with the value in
# versions.env and by verifying its OpenPGP signature against the expected key
# fingerprint. The CRS archive is the signed minimal release.
#
# Usage: scripts/fetch-sources.sh <output-directory>
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:?output directory required}
# shellcheck source=../versions.env
. "$ROOT/versions.env"
mkdir -p "$OUT"

GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'rm -rf "$GNUPGHOME"' EXIT
gpg --batch --quiet --import "$ROOT/keys/upstream/modsecurity.asc" "$ROOT/keys/upstream/coreruleset.asc" 2>/dev/null

GH=https://github.com

fetch() {
    local url=$1 dest=$2
    if [ ! -s "$dest" ]; then
        curl -fsSL --retry 4 --retry-all-errors --retry-delay 5 -o "$dest.part" "$url"
        mv "$dest.part" "$dest"
    fi
}

verify() {
    local file=$1 sha=$2 fpr=$3
    local actual
    actual=$(sha256sum "$file" | awk '{print $1}')
    if [ "$actual" != "$sha" ]; then
        echo "SHA-256 mismatch: $file ($actual != $sha)" >&2
        exit 1
    fi
    local status
    status=$(gpg --batch --status-fd 1 --verify "$file.asc" "$file" 2>/dev/null || true)
    if ! grep -q "^\[GNUPG:\] VALIDSIG $fpr " <<<"$status"; then
        echo "Signature verification failed: $file (expected $fpr)" >&2
        exit 1
    fi
    echo "verified: $(basename "$file")"
}

get() {
    local url=$1 name=$2 sha=$3 fpr=$4
    fetch "$url" "$OUT/$name"
    fetch "$url.asc" "$OUT/$name.asc"
    verify "$OUT/$name" "$sha" "$fpr"
}

get "$GH/owasp-modsecurity/ModSecurity/releases/download/v$MODSEC2_VERSION/modsecurity-v$MODSEC2_VERSION.tar.gz" \
    "modsecurity-v$MODSEC2_VERSION.tar.gz" "$MODSEC2_SHA256" "$MODSEC_KEY_FPR"
get "$GH/owasp-modsecurity/ModSecurity/releases/download/v$MODSEC3_VERSION/modsecurity-v$MODSEC3_VERSION.tar.gz" \
    "modsecurity-v$MODSEC3_VERSION.tar.gz" "$MODSEC3_SHA256" "$MODSEC_KEY_FPR"
get "$GH/owasp-modsecurity/ModSecurity-nginx/releases/download/v$CONNECTOR_VERSION/ModSecurity-nginx-v$CONNECTOR_VERSION.tar.gz" \
    "ModSecurity-nginx-v$CONNECTOR_VERSION.tar.gz" "$CONNECTOR_SHA256" "$MODSEC_KEY_FPR"
get "$GH/coreruleset/coreruleset/releases/download/v$CRS_VERSION/coreruleset-$CRS_VERSION-minimal.tar.gz" \
    "coreruleset-$CRS_VERSION-minimal.tar.gz" "$CRS_SHA256" "$CRS_KEY_FPR"
