#!/bin/bash
# Detect new upstream releases and nginx ABI changes of each OS and update
# versions.env and docs/versions.md.
#
# Tracked lines: ModSecurity v2 2.9.x, v3 3.0.x, the nginx connector 1.x and
# CRS 4.25.x (LTS). A new release is accepted only after its signature and
# SHA-256 have been verified; the verified hash is written to versions.env.
#
# Usage: scripts/check-upstream.sh
# Prints a "TEST_SETTINGS:" line for each rule of the official CI of a new CRS
# release that the regression test settings do not have.
# Prints "changed=true" or "changed=false" on the last line. Exits with an
# error, without that line, when Docker is not available, an OS image cannot be
# refreshed or the nginx ABI of an OS cannot be read. versions.env may then be
# partly updated; discard it.
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
ENV=$ROOT/versions.env
TMP=$(mktemp -d)
GNUPGHOME=$TMP/gnupg
export GNUPGHOME
mkdir -m 700 "$GNUPGHOME"
trap 'rm -rf "$TMP"' EXIT
gpg --batch --quiet --import "$ROOT/keys/upstream/modsecurity.asc" "$ROOT/keys/upstream/coreruleset.asc" 2>/dev/null
changed=false

set_var() {
    sed -i "s|^$1=.*|$1=$2|" "$ENV"
}

# Get the current image of an OS from the official mirror. A cached image is not
# enough: the build and the tests on GitHub Actions use the current one.
refresh_image() {
    local image=$1 mirror=$2 i
    for i in 1 2 3; do
        if docker pull -q "$mirror" >/dev/null; then
            docker tag "$mirror" "$image"
            return 0
        fi
        sleep $((i * 5))
    done
    echo "cannot pull the OS image: $mirror" >&2
    return 1
}

docker info >/dev/null 2>&1 || { echo "Docker is not available" >&2; exit 1; }
refresh_image "$IMAGE_UBUNTU" public.ecr.aws/docker/library/ubuntu:24.04
refresh_image "$IMAGE_ALMA" public.ecr.aws/docker/library/almalinux:9
refresh_image "$IMAGE_AL2023" public.ecr.aws/amazonlinux/amazonlinux:2023

latest_tag() {
    git ls-remote --tags --refs "https://github.com/$1.git" | awk -F/ '{print $3}' \
        | grep -E "$2" | sed 's/^v//' | sort -V | tail -1
}

# Download a release archive, verify signature and hash, print the SHA-256.
verified_sha256() {
    local url=$1 fpr=$2 f
    f=$TMP/$(basename "$url")
    curl -fsSL --retry 3 --retry-all-errors -o "$f" "$url" || return 1
    curl -fsSL --retry 3 --retry-all-errors -o "$f.asc" "$url.asc" || return 1
    local status
    status=$(gpg --batch --status-fd 1 --verify "$f.asc" "$f" 2>/dev/null || true)
    grep -q "^\[GNUPG:\] VALIDSIG $fpr " <<<"$status" || {
        echo "signature verification failed: $url" >&2
        return 1
    }
    local sha
    sha=$(sha256sum "$f" | awk '{print $1}')
    # Compare with the published .sha256 file by value when it exists.
    if curl -fsSL --retry 3 --retry-all-errors -o "$f.sha256" "$url.sha256" 2>/dev/null; then
        [ "$(awk '{print $1}' "$f.sha256")" = "$sha" ] || { echo "sha256 mismatch: $url" >&2; return 1; }
    fi
    echo "$sha"
}

update() {
    local prefix=$1 repo=$2 pattern=$3 url_template=$4 fpr=$5
    local current new url sha
    current=$(grep "^${prefix}_VERSION=" "$ENV" | cut -d= -f2)
    new=$(latest_tag "$repo" "$pattern")
    if [ -z "$new" ] || [ "$new" = "$current" ]; then
        echo "$prefix: $current (no change)"
        return 0
    fi
    if [ "$(printf '%s\n%s\n' "$current" "$new" | sort -V | tail -1)" != "$new" ]; then
        echo "$prefix: $current (latest tag $new is older)"
        return 0
    fi
    url=${url_template//@V@/$new}
    if ! sha=$(verified_sha256 "$url" "$fpr"); then
        echo "$prefix: $new found but its release files are not available or not valid yet"
        return 0
    fi
    set_var "${prefix}_VERSION" "$new"
    set_var "${prefix}_SHA256" "$sha"
    set_var "${prefix}_BUILD" 1
    echo "$prefix: $current -> $new"
    changed=true
    eval "${prefix}_CHANGED=true"
}

GH=https://github.com
MODSEC2_CHANGED=false MODSEC3_CHANGED=false CONNECTOR_CHANGED=false CRS_CHANGED=false
update MODSEC2 owasp-modsecurity/ModSecurity '^v2\.9\.[0-9]+$' \
    "$GH/owasp-modsecurity/ModSecurity/releases/download/v@V@/modsecurity-v@V@.tar.gz" "$MODSEC_KEY_FPR"
update MODSEC3 owasp-modsecurity/ModSecurity '^v3\.0\.[0-9]+$' \
    "$GH/owasp-modsecurity/ModSecurity/releases/download/v@V@/modsecurity-v@V@.tar.gz" "$MODSEC_KEY_FPR"
update CONNECTOR owasp-modsecurity/ModSecurity-nginx '^v1\.[0-9]+\.[0-9]+$' \
    "$GH/owasp-modsecurity/ModSecurity-nginx/releases/download/v@V@/ModSecurity-nginx-v@V@.tar.gz" "$MODSEC_KEY_FPR"
update CRS coreruleset/coreruleset '^v4\.25\.[0-9]+$' \
    "$GH/coreruleset/coreruleset/releases/download/v@V@/coreruleset-@V@-minimal.tar.gz" "$CRS_KEY_FPR"

if [ "$CRS_CHANGED" = true ]; then
    v=$(grep '^CRS_VERSION=' "$ENV" | cut -d= -f2)
    commit=$(git ls-remote "https://github.com/coreruleset/coreruleset.git" "refs/tags/v$v^{}" | awk '{print $1}')
    [ -n "$commit" ] || commit=$(git ls-remote "https://github.com/coreruleset/coreruleset.git" "refs/tags/v$v" | awk '{print $1}')
    set_var CRS_TESTS_COMMIT "$commit"

    # Follow the regression test tools pinned by the official CI of this CRS
    # release.
    git clone -q --depth 1 --branch "v$v" https://github.com/coreruleset/coreruleset.git "$TMP/crs" 2>/dev/null
    ftw=$(grep -E "^\s*GO_FTW_VERSION:" "$TMP/crs/.github/workflows/test.yml" | grep -oE "[0-9]+\.[0-9]+\.[0-9]+" | head -1)
    albedo=$(grep -oE "ghcr.io/coreruleset/albedo:[^ \"']+" "$TMP/crs/tests/docker-compose.yml" | head -1)
    if [ -n "$ftw" ] && [ "$ftw" != "$GO_FTW_VERSION" ]; then
        base="https://github.com/coreruleset/go-ftw/releases/download/v$ftw"
        curl -fsSL --retry 3 --retry-all-errors -o "$TMP/ftw.tgz" "$base/ftw_${ftw}_linux_amd64.tar.gz"
        curl -fsSL --retry 3 --retry-all-errors -o "$TMP/ftw-checksums.txt" "$base/ftw-checksums.txt"
        sha=$(sha256sum "$TMP/ftw.tgz" | awk '{print $1}')
        grep -q "^$sha  ftw_${ftw}_linux_amd64.tar.gz$" "$TMP/ftw-checksums.txt" || { echo "go-ftw checksum mismatch" >&2; exit 1; }
        set_var GO_FTW_VERSION "$ftw"
        set_var GO_FTW_SHA256 "$sha"
        echo "GO_FTW_VERSION: $GO_FTW_VERSION -> $ftw"
    fi
    if [ -n "$albedo" ] && [ "$albedo" != "$ALBEDO_IMAGE" ]; then
        set_var ALBEDO_IMAGE "$albedo"
        echo "ALBEDO_IMAGE: $ALBEDO_IMAGE -> $albedo"
    fi

    # Rules that the official CI adds to crs-setup.conf and the tests rely on.
    # They are reported here; tests/regression is not changed.
    for id in $(grep -oE '\bid:[0-9]+' "$TMP/crs/tests/docker-compose.yml" | sort -u); do
        grep -qE "\b$id\b" "$ROOT/tests/regression/crs-setup-append.conf" \
            || echo "TEST_SETTINGS: the official CI rule $id is missing in tests/regression/crs-setup-append.conf"
    done
fi

# The connector is built against libmodsecurity and the nginx of each OS, so
# it gets a new build number when either changes and its own version does not.
abi_changed=false
abi=$(docker run --rm "$IMAGE_UBUNTU" bash -c \
    'apt-get -o Acquire::Retries=5 update -qq >/dev/null 2>&1 && apt-cache show "nginx=$(apt-cache policy nginx | awk "/Candidate:/{print \$2}")"' \
    | grep -oE 'nginx-abi-[0-9.]+-[0-9]+' | head -1 || true)
[ -n "$abi" ] || { echo "cannot read the nginx ABI: $IMAGE_UBUNTU" >&2; exit 1; }
if [ "$abi" != "$UBUNTU_NGINX_ABI" ]; then
    set_var UBUNTU_NGINX_ABI "$abi"
    echo "UBUNTU_NGINX_ABI: $UBUNTU_NGINX_ABI -> $abi"
    abi_changed=true
fi
for target in ALMA9:"$IMAGE_ALMA" AL2023:"$IMAGE_AL2023"; do
    var=${target%%:*}_NGINX_ABI image=${target#*:}
    # shellcheck disable=SC2046
    abi=$(docker run --rm $(ca_mount_args) -v "$ROOT:/repo:ro" "$image" bash -c \
        '. /repo/scripts/container/trust-ca.sh
         . /repo/scripts/container/al2023-latest.sh
         dnf -q repoquery --provides nginx-core nginx 2>/dev/null' \
        | sed -n 's/^nginx(abi) = //p' | sort -V | tail -1 || true)
    current=$(grep "^$var=" "$ENV" | cut -d= -f2)
    [ -n "$abi" ] || { echo "cannot read the nginx ABI: $image" >&2; exit 1; }
    if [ "$abi" != "$current" ]; then
        set_var "$var" "$abi"
        echo "$var: $current -> $abi"
        abi_changed=true
    fi
done
if [ "$abi_changed" = true ]; then
    changed=true
    if [ "$CONNECTOR_CHANGED" = false ]; then MODSEC3_CHANGED=true; fi
fi
if [ "$MODSEC3_CHANGED" = true ] && [ "$CONNECTOR_CHANGED" = false ]; then
    b=$(grep '^CONNECTOR_BUILD=' "$ENV" | cut -d= -f2)
    set_var CONNECTOR_BUILD $((b + 1))
    echo "CONNECTOR_BUILD: $b -> $((b + 1))"
fi

"$ROOT/scripts/gen-versions-doc.sh"
echo "changed=$changed"
