#!/bin/bash
# Prepare and start a web server with the packages from the test site, set up
# like the CRS 4.25.2 CI, for the go-ftw regression run.
# Usage: regression-waf.sh <ubuntu|almalinux9|amazonlinux2023> <apache|nginx>
# Mounts: /repo (ro), /site (ro), /logs (rw)
set -euo pipefail
. /repo/scripts/container/trust-ca.sh
. /repo/scripts/container/al2023-latest.sh
OS=$1 SERVER=$2
T=/repo/tests/regression

crs_setup_for_tests() {
    local f=$1
    sed -i -E "s/^SecDefaultAction \"phase:([12]),log,auditlog,pass\"/SecDefaultAction \"phase:\1,pass,log,tag:'modsecurity'\"/" "$f"
    cat "$T/crs-setup-append.conf" >> "$f"
}

case $OS in
ubuntu)
    export DEBIAN_FRONTEND=noninteractive
    apt-get -o Acquire::Retries=5 update -qq
    install -d /etc/apt/keyrings
    cp /site/modsecurity-packages.asc /etc/apt/keyrings/
    cp /site/config/modsecurity-packages.sources /etc/apt/sources.list.d/
    cp /site/config/modsecurity-packages.pref /etc/apt/preferences.d/
    apt-get -o Acquire::Retries=5 update -qq
    if [ "$SERVER" = apache ]; then
        apt-get install -y -qq --no-install-recommends apache2 libapache2-mod-security2 modsecurity-crs >/dev/null
        cp "$T/engine.conf" /etc/modsecurity/modsecurity.conf
        crs_setup_for_tests /etc/modsecurity/crs/crs-setup.conf
        a2enmod -q proxy proxy_http headers unique_id security2 >/dev/null
        a2dissite -q 000-default >/dev/null
        sed -i 's/^Listen 80$//' /etc/apache2/ports.conf
        cp "$T/apache-site.conf" /etc/apache2/sites-available/regression.conf
        a2ensite -q regression >/dev/null
        apache2ctl configtest
        exec apache2ctl -D FOREGROUND
    else
        apt-get install -y -qq --no-install-recommends nginx libnginx-mod-http-modsecurity modsecurity-crs >/dev/null
        cp "$T/engine.conf" /etc/nginx/modsecurity-engine.conf
        crs_setup_for_tests /etc/modsecurity/crs/crs-setup.conf
        printf 'Include /etc/nginx/modsecurity-engine.conf\nInclude /usr/share/modsecurity-crs/owasp-crs.load\n' > /etc/nginx/modsecurity-regression.conf
        rm -f /etc/nginx/sites-enabled/default
        cp "$T/nginx-site.conf" /etc/nginx/sites-enabled/regression.conf
        nginx -t
        exec nginx -g 'daemon off;'
    fi
    ;;
almalinux9|amazonlinux2023)
    cp "/site/config/modsecurity-packages-$OS.repo" /etc/yum.repos.d/modsecurity-packages.repo
    if [ "$SERVER" = nginx ]; then
        dnf -y -q install nginx nginx-mod-modsecurity mod_security_crs-nginx >/dev/null
        cp "$T/engine.conf" /etc/nginx/modsecurity-engine.conf
        crs_setup_for_tests /etc/nginx/modsecurity_crs/crs-setup.conf
        printf 'Include /etc/nginx/modsecurity-engine.conf\nInclude /usr/share/mod_security_crs-nginx/owasp-crs.load\n' > /etc/nginx/modsecurity-regression.conf
        # Test containers have no IPv6; the default server is not used.
        sed -i '/listen\s\+\[::\]:80/d' /etc/nginx/nginx.conf
        cp "$T/nginx-site.conf" /etc/nginx/conf.d/regression.conf
        nginx -t
        exec nginx -g 'daemon off;'
    fi
    dnf -y -q install httpd mod_security mod_security_crs >/dev/null
    {
        cat "$T/engine.conf"
        echo 'Include modsecurity.d/*.conf'
        echo 'Include modsecurity.d/activated_rules/*.conf'
        echo 'Include modsecurity.d/local_rules/*.conf'
    } > /etc/httpd/conf.d/mod_security.conf
    crs_setup_for_tests /etc/httpd/modsecurity.d/crs-setup.conf
    sed -i 's/^Listen 80$//' /etc/httpd/conf/httpd.conf
    rm -f /etc/httpd/conf.d/welcome.conf
    cp "$T/apache-site.conf" /etc/httpd/conf.d/zz-regression.conf
    httpd -t
    exec httpd -D FOREGROUND
    ;;
esac
