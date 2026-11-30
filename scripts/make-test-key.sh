#!/bin/bash
# Create a throwaway signing key for tests (TST-2). Never used for releases.
# Usage: scripts/make-test-key.sh <gnupg-home>
# Prints the key fingerprint.
set -euo pipefail
HOME_DIR=$1
mkdir -p "$HOME_DIR"
chmod 700 "$HOME_DIR"
export GNUPGHOME=$HOME_DIR
gpg --batch --quiet --passphrase '' --quick-gen-key "modsecurity-packages test key" rsa3072 sign 1d 2>/dev/null
gpg --batch --list-keys --with-colons | awk -F: '$1=="fpr"{print $10; exit}'
