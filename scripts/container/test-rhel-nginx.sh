#!/bin/bash
# nginx install test on AlmaLinux 9 and Amazon Linux 2023
# (TST-2, TST-3, TST-4, TST-5, TST-9). The signed test site is at /site.
# Usage: test-rhel-nginx.sh <almalinux9|amazonlinux2023> <fresh|upgrade>
#   upgrade: AlmaLinux 9 only, from the EPEL libmodsecurity and connector.
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
. /repo/scripts/container/test-lib.sh
OSID=$1 MODE=$2
PKGS=(libmodsecurity nginx-mod-modsecurity mod_security_crs-nginx)

step "install nginx"
dnf -y -q install nginx procps-ng diffutils findutils >/dev/null

if [ "$MODE" = upgrade ]; then
    [ "$OSID" = almalinux9 ] || fail "upgrade is tested on AlmaLinux 9 only"
    step "install the EPEL packages first (TST-3)"
    dnf -y -q install epel-release >/dev/null
    dnf -y -q install libmodsecurity nginx-mod-modsecurity >/dev/null
    rpm -q libmodsecurity nginx-mod-modsecurity
fi

step "register the repository with the temporary key"
cp "/site/config/modsecurity-packages-$OSID.repo" /etc/yum.repos.d/modsecurity-packages.repo
rpm --import /site/modsecurity-packages.asc

step "install from the repository with the OS repositories enabled (TST-9)"
if [ "$MODE" = upgrade ]; then
    dnf -y -q distro-sync libmodsecurity nginx-mod-modsecurity >/dev/null
    dnf -y -q install mod_security_crs-nginx >/dev/null
else
    dnf -y -q install nginx-mod-modsecurity mod_security_crs-nginx >/dev/null
fi
for p in "${PKGS[@]}"; do
    repo=$(dnf -q list installed "$p" 2>/dev/null | awk -v p="$p" '$1 ~ "^"p"\\." {print $3}')
    v=$(rpm -q "$p")
    echo "$v from $repo"
    [ "$repo" = "@modsecurity-packages" ] || fail "$p was not installed from the repository"
    case $v in *kkhs*) ;; *) fail "$p is not the repository version" ;; esac
done
if rpm -q httpd >/dev/null 2>&1; then fail "httpd was installed with the nginx packages"; fi

step "configure ModSecurity in detection-only mode"
grep -q '^SecRuleEngine DetectionOnly' /etc/nginx/modsecurity.conf || fail "connector config is not detection-only"
sed -i 's|^\(\s*\)root\s\+/usr/share/nginx/html;|\1root /usr/share/nginx/html;\n\1modsecurity on;\n\1modsecurity_rules_file /etc/nginx/modsecurity_includes.conf;|' /etc/nginx/nginx.conf
grep -q 'modsecurity_rules_file' /etc/nginx/nginx.conf || fail "could not enable ModSecurity in nginx.conf"
# Test containers have no IPv6; this is not part of the package setup.
sed -i '/listen\s\+\[::\]:80/d' /etc/nginx/nginx.conf
echo ok > /usr/share/nginx/html/index.html
write_site_files /etc/nginx/modsecurity_crs/plugins

step "configuration check (TST-4)"
nginx -t
nginx
sleep 2
LOG=/var/log/nginx/modsec_audit.log
touch "$LOG"
restart() { nginx -s reload; sleep 2; }
enable_blocking() { sed -i 's/^SecRuleEngine DetectionOnly/SecRuleEngine On/' /etc/nginx/modsecurity.conf; }
check_site_files "$LOG"
check_detection_and_blocking "$LOG"
echo "PASS $OSID nginx $MODE"
