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
    { tail -n +"$((before + 1))" "$log" | grep -oE 'id "9[0-9]{5}"' || true; } | sort -u | tr '\n' ' '; echo
    if ! tail -n +"$((before + 1))" "$log" | grep -qE 'id "94[0-9]{4}"'; then
        tail -n 20 "$log" >&2
        fail "attack was not logged by CRS"
    fi
    step "blocking mode (TST-5)"
    enable_blocking
    restart
    code=$(status_of "$URL"); echo "normal: $code"; [ "$code" = 200 ] || fail "normal request returned $code"
    code=$(status_of "$URL$ATTACK"); echo "attack: $code"; [ "$code" = 403 ] || fail "attack returned $code in blocking mode"
}
