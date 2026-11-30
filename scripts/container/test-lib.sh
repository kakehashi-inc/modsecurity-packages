# Shared functions for the install tests. Source this file.

step() { echo "--- $*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

URL=http://127.0.0.1/
ATTACK='?id=1%27%20OR%201=1--&q=%3Cscript%3Ealert(1)%3C/script%3E'

status_of() { curl -s -o /dev/null -w '%{http_code}' -H 'Host: localhost' -H 'User-Agent: modsecurity-packages-test' "$1"; }

# TST-5: detection-only logs the attack and lets it through, blocking mode
# rejects it, and normal requests pass in both modes.
# Requires the caller to define restart and enable_blocking.
check_detection_and_blocking() {
    local log=$1 code before
    step "detection-only mode (TST-5)"
    code=$(status_of "$URL"); echo "normal: $code"; [ "$code" = 200 ] || fail "normal request returned $code"
    before=$(wc -l < "$log")
    code=$(status_of "$URL$ATTACK"); echo "attack: $code"; [ "$code" = 200 ] || fail "attack returned $code in detection-only mode"
    sleep 1
    # Read the new log lines once; "grep -q" on a pipe can make the writer
    # fail with SIGPIPE, which pipefail would report as a failure.
    local added
    added=$(tail -n +"$((before + 1))" "$log")
    { grep -oE 'id "9[0-9]{5}"' <<<"$added" || true; } | sort -u | tr '\n' ' '; echo
    if ! grep -qE 'id "94[0-9]{4}"' <<<"$added"; then
        tail -n 20 "$log" >&2
        fail "attack was not logged by CRS"
    fi
    step "blocking mode (TST-5)"
    enable_blocking
    restart
    code=$(status_of "$URL"); echo "normal: $code"; [ "$code" = 200 ] || fail "normal request returned $code"
    code=$(status_of "$URL$ATTACK"); echo "attack: $code"; [ "$code" = 403 ] || fail "attack returned $code in blocking mode"
}

# DOC-5: site-specific settings and exclusions live in files that no package
# owns, in the CRS plugins directory. Write one marker rule into each.
write_site_files() {
    local dir=$1
    echo 'SecRule ARGS:sitetest "@streq 1" "id:1000001,phase:1,pass,log,msg:site-config"' > "$dir/site-config.conf"
    echo 'SecRule ARGS:sitetest "@streq 1" "id:1000002,phase:1,pass,log,msg:site-before"' > "$dir/site-before.conf"
    echo 'SecRule ARGS:sitetest "@streq 1" "id:1000003,phase:1,pass,log,msg:site-after"' > "$dir/site-after.conf"
}

# The three marker rules must fire in load order: config, before, after.
check_site_files() {
    local log=$1 before ids
    step "site-specific files in the plugins directory are loaded in order (DOC-5)"
    before=$(wc -l < "$log")
    status_of "${URL}?sitetest=1" >/dev/null
    sleep 1
    ids=$({ tail -n +"$((before + 1))" "$log" | grep -oE 'id "100000[123]"' || true; } | awk '!seen[$0]++' | tr '\n' ' ')
    echo "$ids"
    [ "$ids" = 'id "1000001" id "1000002" id "1000003" ' ] || fail "site files were not loaded in order"
}
