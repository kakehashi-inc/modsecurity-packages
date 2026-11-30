#!/bin/bash
# Generate the release signing key on a trusted local machine and export the
# files needed to register it with GitHub. Run by the repository owner only;
# never in the Claude Code cloud environment or in CI.
#
# Usage: scripts/generate-signing-key.sh <output-directory>
#
# Output:
#   modsecurity-packages-private.asc  secret key (register as SIGNING_KEY)
#   modsecurity-packages.asc          public key (commit as keys/modsecurity-packages.asc)
#   revocation.asc                    revocation certificate (keep offline)
# GnuPG asks for a passphrase. If one is set, register it as
# SIGNING_KEY_PASSPHRASE.
set -euo pipefail
OUT=${1:?output directory required}
UID_NAME='modsecurity-packages (kakehashi-inc)'

mkdir -p "$OUT"
chmod 700 "$OUT"
GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'gpgconf --kill gpg-agent >/dev/null 2>&1 || true; rm -rf "$GNUPGHOME"' EXIT

gpg --quick-gen-key "$UID_NAME" rsa4096 sign 2y
FPR=$(gpg --batch --list-keys --with-colons "$UID_NAME" | awk -F: '$1=="fpr"{print $10; exit}')

umask 077
gpg --armor --export-secret-keys "$FPR" > "$OUT/modsecurity-packages-private.asc"
gpg --armor --export "$FPR" > "$OUT/modsecurity-packages.asc"
cp "$GNUPGHOME/openpgp-revocs.d/$FPR.rev" "$OUT/revocation.asc"

echo
gpg --batch --list-keys --with-fingerprint "$FPR"
echo "Files written to $OUT:"
ls -1 "$OUT"
