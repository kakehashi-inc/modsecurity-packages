#!/bin/bash
# Install test on Ubuntu 24.04.
# The signed test site is mounted at /site.
# Usage: test-ubuntu.sh <apache|nginx> <fresh|upgrade>
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
. /repo/scripts/container/test-lib.sh
SERVER=$1 MODE=$2
export DEBIAN_FRONTEND=noninteractive
APT_OPTS=(-y -qq -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

case $SERVER in
    apache) PKGS=(libapache2-mod-security2 modsecurity-crs); BASE=(apache2) ;;
    nginx) PKGS=(libnginx-mod-http-modsecurity libmodsecurity3t64 modsecurity-crs); BASE=(nginx) ;;
esac

step "install the OS web server"
apt-get -o Acquire::Retries=5 update -qq
apt-get install "${APT_OPTS[@]}" --no-install-recommends "${BASE[@]}" curl ca-certificates >/dev/null
# ca-certificates is now present; trust the extra proxy CA for https sources.
. /repo/scripts/container/trust-ca.sh

if [ "$MODE" = upgrade ]; then
    step "install the OS packages first"
    apt-get install "${APT_OPTS[@]}" --no-install-recommends "${PKGS[@]}" >/dev/null
    dpkg-query -W "${PKGS[@]}"
fi

step "register the repository with the temporary key"
install -d /etc/apt/keyrings
cp /site/modsecurity-packages.asc /etc/apt/keyrings/modsecurity-packages.asc
cp /site/config/modsecurity-packages.sources /etc/apt/sources.list.d/
cp /site/config/modsecurity-packages.pref /etc/apt/preferences.d/
apt-get -o Acquire::Retries=5 update -qq

step "the repository versions are the candidates"
for p in "${PKGS[@]}"; do
    cand=$(apt-cache policy "$p" | awk '/Candidate:/{print $2}')
    echo "$p candidate $cand"
    case $cand in *kkhs*) ;; *) fail "$p candidate is not from the repository" ;; esac
done

step "install from the repository"
apt-get install "${APT_OPTS[@]}" --no-install-recommends "${PKGS[@]}" >/dev/null
for p in "${PKGS[@]}"; do
    v=$(dpkg-query -W -f '${Version}' "$p")
    echo "$p $v"
    case $v in *kkhs*) ;; *) fail "$p is not the repository version" ;; esac
done

echo ok > /var/www/html/index.html
write_site_files /etc/modsecurity/crs/plugins

if [ "$SERVER" = apache ]; then
    step "configure ModSecurity in detection-only mode"
    cp /etc/modsecurity/modsecurity.conf-recommended /etc/modsecurity/modsecurity.conf
    grep -q '^SecRuleEngine DetectionOnly' /etc/modsecurity/modsecurity.conf || fail "recommended config is not detection-only"
    a2enmod -q security2 >/dev/null
    step "configuration check"
    apache2ctl configtest
    apache2ctl start
    LOG=/var/log/apache2/error.log
    restart() { apache2ctl graceful; sleep 2; }
    enable_blocking() { sed -i 's/^SecRuleEngine DetectionOnly/SecRuleEngine On/' /etc/modsecurity/modsecurity.conf; }
else
    step "configure ModSecurity in detection-only mode"
    grep -q '^SecRuleEngine DetectionOnly' /etc/nginx/modsecurity.conf || fail "connector config is not detection-only"
    sed -i 's|^#include /usr/share/modsecurity-crs/owasp-crs.load|include /usr/share/modsecurity-crs/owasp-crs.load|' /etc/nginx/modsecurity_includes.conf
    sed -i 's|^\s*root /var/www/html;|\tmodsecurity on;\n\tmodsecurity_rules_file /etc/nginx/modsecurity_includes.conf;\n\troot /var/www/html;|' /etc/nginx/sites-available/default
    # Test containers have no IPv6; this is not part of the package setup.
    sed -i '/listen \[::\]:80/d' /etc/nginx/sites-available/default
    step "configuration check"
    nginx -t
    nginx
    # The nginx error log records only "error" and above by default, so the
    # detections are checked in the ModSecurity audit log.
    LOG=/var/log/nginx/modsec_audit.log
    touch "$LOG"
    restart() { nginx -s reload; sleep 2; }
    enable_blocking() { sed -i 's/^SecRuleEngine DetectionOnly/SecRuleEngine On/' /etc/nginx/modsecurity.conf; }
fi
sleep 2
check_site_files "$LOG"
check_detection_and_blocking "$LOG"
echo "PASS ubuntu $SERVER $MODE"
