#!/bin/bash
# Generate the signed package repositories inside an ubuntu:24.04 container.
#
# Input  /work/pool/{ubuntu,almalinux9,amazonlinux2023}/  packages to publish
#        (new builds plus the packages already on the site)
# Output /work/site/                                      site tree
# Signing key: GNUPGHOME mounted at /gnupg, key selected by SIGNING_KEY_ID.
# Optional passphrase in SIGNING_KEY_PASSPHRASE.
#
# Debug symbol packages are never published. Only the newest
# KEEP_VERSIONS versions of each package are kept.
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
export DEBIAN_FRONTEND=noninteractive
: "${SIGNING_KEY_ID:?}"
KEEP_VERSIONS=${KEEP_VERSIONS:-3}
export GNUPGHOME=/gnupg

apt-get -o Acquire::Retries=5 update -qq
apt-get install -y -qq --no-install-recommends apt-utils createrepo-c rpm gnupg python3 python3-apt python3-rpm >/dev/null

GPG=(gpg --batch --yes --pinentry-mode loopback)
if [ -n "${SIGNING_KEY_PASSPHRASE:-}" ]; then
    GPG+=(--passphrase "$SIGNING_KEY_PASSPHRASE")
else
    GPG+=(--passphrase "")
fi

SITE=/work/site
rm -rf "$SITE"
mkdir -p "$SITE"

python3 /repo/scripts/container/select-packages.py /work/pool "$KEEP_VERSIONS" /tmp/selected

# apt repository for Ubuntu 24.04
A=$SITE/ubuntu
mkdir -p "$A/pool/main" "$A/dists/noble/main/binary-amd64" "$A/dists/noble/main/binary-all"
cp /tmp/selected/ubuntu/*.deb "$A/pool/main/"
(
    cd "$A"
    apt-ftparchive packages pool/main > dists/noble/main/binary-amd64/Packages
    gzip -9kn dists/noble/main/binary-amd64/Packages
    cp dists/noble/main/binary-amd64/Packages* dists/noble/main/binary-all/
    apt-ftparchive \
        -o APT::FTPArchive::Release::Origin="modsecurity-packages" \
        -o APT::FTPArchive::Release::Label="modsecurity-packages" \
        -o APT::FTPArchive::Release::Suite="noble" \
        -o APT::FTPArchive::Release::Codename="noble" \
        -o APT::FTPArchive::Release::Architectures="amd64 all" \
        -o APT::FTPArchive::Release::Components="main" \
        -o APT::FTPArchive::Release::Description="ModSecurity and OWASP CRS packages for Ubuntu 24.04 (unofficial)" \
        release dists/noble > dists/noble/Release
    "${GPG[@]}" --local-user "$SIGNING_KEY_ID" --clearsign -o dists/noble/InRelease dists/noble/Release
    "${GPG[@]}" --local-user "$SIGNING_KEY_ID" --armor --detach-sign -o dists/noble/Release.gpg dists/noble/Release
)

# dnf repositories for AlmaLinux 9 and Amazon Linux 2023
cat > /root/.rpmmacros <<MACROS
%_signature gpg
%_gpg_name $SIGNING_KEY_ID
%__gpg /usr/bin/gpg
%__gpg_sign_cmd %{__gpg} gpg --batch --no-verbose --no-armor --pinentry-mode loopback --passphrase-fd 3 --no-secmem-warning -u "%{_gpg_name}" -sbo %{__signature_filename} --digest-algo sha256 %{__plaintext_filename}
MACROS
for os in almalinux9 amazonlinux2023; do
    case $os in
        almalinux9) R=$SITE/almalinux/9/x86_64 ;;
        amazonlinux2023) R=$SITE/amazonlinux/2023/x86_64 ;;
    esac
    mkdir -p "$R/Packages"
    cp /tmp/selected/$os/*.rpm "$R/Packages/"
    for f in "$R"/Packages/*.rpm; do
        rpmsign --addsign "$f" 3<<<"${SIGNING_KEY_PASSPHRASE:-}" >/dev/null
    done
    createrepo_c -q --simple-md-filenames "$R"
    "${GPG[@]}" --local-user "$SIGNING_KEY_ID" --armor --detach-sign -o "$R/repodata/repomd.xml.asc" "$R/repodata/repomd.xml"
done

# Public key and client configuration examples
"${GPG[@]}" --armor --export "$SIGNING_KEY_ID" > "$SITE/modsecurity-packages.asc"
mkdir -p "$SITE/config"
BASE_URL=${SITE_BASE_URL:-https://kakehashi-inc.github.io/modsecurity-packages}
for f in /repo/site/config/*; do
    sed "s|@BASE_URL@|$BASE_URL|g" "$f" > "$SITE/config/$(basename "$f")"
done
cp /repo/site/index.html "$SITE/index.html"
touch "$SITE/.nojekyll"
find "$SITE" -name '*.rpm' -o -name '*.deb' | sed "s|$SITE/||" | sort
