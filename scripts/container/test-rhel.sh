#!/bin/bash
# Install test on AlmaLinux 9 and Amazon Linux 2023
# (TST-2, TST-3, TST-4, TST-5, TST-8, TST-9). The signed test site is at /site.
# Usage: test-rhel.sh <almalinux9|amazonlinux2023> <fresh|upgrade>
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
. /repo/scripts/container/test-lib.sh
OSID=$1 MODE=$2
PKGS=(mod_security mod_security_crs)
MODE_FILE=/etc/httpd/modsecurity.d/local_rules/00-engine-mode.conf

step "install httpd, and nginx left stopped (TST-8)"
dnf -y -q install httpd nginx procps-ng diffutils findutils >/dev/null
rpm -qa 'nginx*' | sort > /tmp/nginx-packages
find /etc/nginx -type f -exec sha256sum {} + | sort > /tmp/nginx-config

if [ "$MODE" = upgrade ]; then
    step "install the OS packages first (TST-3)"
    dnf -y -q install "${PKGS[@]}" >/dev/null
    rpm -q "${PKGS[@]}"
fi

step "put the detection-only setting in place before installing (DOC-3)"
install -d "$(dirname "$MODE_FILE")"
echo 'SecRuleEngine DetectionOnly' > "$MODE_FILE"

step "register the repository with the temporary key"
cp "/site/config/modsecurity-packages-$OSID.repo" /etc/yum.repos.d/modsecurity-packages.repo
rpm --import /site/modsecurity-packages.asc

step "install from the repository with the OS repositories enabled (TST-9)"
if [ "$MODE" = upgrade ]; then
    dnf -y -q upgrade "${PKGS[@]}" >/dev/null
else
    dnf -y -q install "${PKGS[@]}" >/dev/null
fi
for p in "${PKGS[@]}"; do
    repo=$(dnf -q list installed "$p" 2>/dev/null | awk -v p="$p" '$1 ~ "^"p"\\." {print $3}')
    v=$(rpm -q "$p")
    echo "$v from $repo"
    [ "$repo" = "@modsecurity-packages" ] || fail "$p was not installed from the repository"
    case $v in *kkhs*) ;; *) fail "$p is not the repository version" ;; esac
done
step "package signatures (REL-1)"
case $OSID in
    almalinux9) PKGDIR=/site/almalinux/9/x86_64/Packages ;;
    amazonlinux2023) PKGDIR=/site/amazonlinux/2023/x86_64/Packages ;;
esac
for f in "$PKGDIR"/*.rpm; do
    out=$(rpm -K "$f")
    echo "$out"
    case $out in *"signatures OK"*) ;; *) fail "package signature is not valid: $f" ;; esac
done
[ -f "$MODE_FILE" ] || fail "the detection-only setting was removed"

step "configuration check (TST-4)"
echo ok > /var/www/html/index.html
rm -f /etc/httpd/conf.d/welcome.conf
write_site_files /etc/httpd/modsecurity.d/plugins
httpd -t
httpd -k start
sleep 2
check_site_files /var/log/httpd/error_log
restart() { httpd -k graceful; sleep 2; }
# Blocking mode is the OS default; removing the override restores it.
enable_blocking() { rm -f "$MODE_FILE"; }
check_detection_and_blocking /var/log/httpd/error_log
httpd -k stop

step "nginx is unchanged and not running (TST-8)"
rpm -qa 'nginx*' | sort | diff /tmp/nginx-packages - || fail "nginx packages changed"
find /etc/nginx -type f -exec sha256sum {} + | sort | diff /tmp/nginx-config - || fail "nginx configuration changed"
if pgrep -x nginx >/dev/null; then fail "nginx is running"; fi
echo "PASS $OSID $MODE"
