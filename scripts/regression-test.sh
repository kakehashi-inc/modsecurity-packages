#!/bin/bash
# CRS regression tests with the same tools and settings as the CRS 4.25.2
# official CI.
#
# Usage: ./scripts/regression-test.sh <target> [work-directory]
#   target: ubuntu-apache | ubuntu-nginx | almalinux9-apache | almalinux9-nginx
#           | amazonlinux2023-apache | amazonlinux2023-nginx
#
# The packages are installed from the signed test site in <work>/site.
# go-ftw is downloaded from its release and verified against versions.env.
# The CRS tests and the "known differences" overrides are taken from the CRS
# repository at the commit pinned in versions.env.
#
# The failures that remain after the overrides are compared with
# tests/regression/baseline/<target>.txt (one test id per line, followed by
# an optional "# reason"). The run fails when a test fails
# that is not in the baseline. When no baseline exists yet, the current
# result is written as a proposal (<work>/regression/<target>.txt) and the
# run fails so that the baseline is reviewed before it is committed.
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
TARGET=${1:?target required}
WORK=$(cd "${2:-$ROOT/work}" && pwd)
OS=${TARGET%-*} SERVER=${TARGET##*-}
case $OS in
    ubuntu) IMAGE=$IMAGE_UBUNTU ;;
    almalinux9) IMAGE=$IMAGE_ALMA ;;
    amazonlinux2023) IMAGE=$IMAGE_AL2023 ;;
    *) echo "unknown target: $TARGET" >&2; exit 2 ;;
esac
OVERRIDES=httpd
[ "$SERVER" = nginx ] && OVERRIDES=nginx

TOOLS=$WORK/tools
OUT=$WORK/regression
LOGS=$OUT/logs-$TARGET
mkdir -p "$TOOLS" "$OUT"
rm -rf "$LOGS"
mkdir -p "$LOGS"
chmod 777 "$LOGS"

# go-ftw
FTW=$TOOLS/ftw-$GO_FTW_VERSION
if [ ! -x "$FTW" ]; then
    tgz=$TOOLS/ftw_${GO_FTW_VERSION}_linux_amd64.tar.gz
    curl -fsSL --retry 4 --retry-all-errors -o "$tgz" \
        "https://github.com/coreruleset/go-ftw/releases/download/v$GO_FTW_VERSION/ftw_${GO_FTW_VERSION}_linux_amd64.tar.gz"
    echo "$GO_FTW_SHA256  $tgz" | sha256sum -c --quiet
    tar -xzf "$tgz" -C "$TOOLS" ftw
    mv "$TOOLS/ftw" "$FTW"
fi

# CRS tests at the pinned commit
CRS=$TOOLS/crs-$CRS_VERSION
if [ ! -d "$CRS/tests/regression/tests" ]; then
    rm -rf "$CRS"
    git clone -q --depth 1 --branch "v$CRS_VERSION" https://github.com/coreruleset/coreruleset.git "$CRS" 2>/dev/null
fi
actual=$(git -C "$CRS" rev-parse HEAD)
[ "$actual" = "$CRS_TESTS_COMMIT" ] || { echo "CRS tests commit mismatch: $actual" >&2; exit 1; }

NET=modsec-regression
WAF=modsec-regression-waf
cleanup() {
    # Logs written by the container are owned by root and may be private;
    # make them readable so that they can be kept as CI artifacts.
    docker exec "$WAF" chmod -R a+rX /logs >/dev/null 2>&1 || true
    docker rm -f "$WAF" backend >/dev/null 2>&1 || true
    docker network rm "$NET" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup
docker network create "$NET" >/dev/null
docker run -d --name backend --network "$NET" "$ALBEDO_IMAGE" --port 80 >/dev/null
# shellcheck disable=SC2046
docker run -d --name "$WAF" --network "$NET" -p 80:8080 $(ca_mount_args) \
    -v "$ROOT:/repo:ro" -v "$WORK/site:/site:ro" -v "$LOGS:/logs" \
    "$IMAGE" bash /repo/scripts/container/regression-waf.sh "$OS" "$SERVER" >/dev/null

echo "waiting for the web server"
for _ in $(seq 1 180); do
    if curl -s -o /dev/null http://localhost/; then break; fi
    if [ "$(docker inspect -f '{{.State.Running}}' "$WAF")" != true ]; then
        docker logs "$WAF" | tail -40
        echo "web server failed to start" >&2
        exit 1
    fi
    sleep 2
done
sleep 5

"$FTW" check -d "$CRS/tests/regression/tests"

# Tests that stop the whole go-ftw run on this target (for example because
# the web server answers in a form go-ftw cannot read) are listed in
# tests/regression/exclude/<target>.txt. They are not run and are reported
# as known mismatches.
EXCLUDE_FILE=$ROOT/tests/regression/exclude/$TARGET.txt
EXCLUDED=$OUT/$TARGET.excluded
{ [ -f "$EXCLUDE_FILE" ] && grep -vE '^[[:space:]]*(#|$)' "$EXCLUDE_FILE" || true; } | awk '{print $1}' | sort -u > "$EXCLUDED"
FTW_ARGS=()
if [ -s "$EXCLUDED" ]; then
    FTW_ARGS+=(--exclude "^($(paste -sd'|' "$EXCLUDED"))\$")
    echo "excluded from the run: $(paste -sd' ' "$EXCLUDED")"
fi

RESULT=$OUT/$TARGET.log
set +e
"$FTW" run -d "$CRS/tests/regression/tests" \
    --log-file "$LOGS/error.log" \
    --overrides "$CRS/tests/regression/$OVERRIDES-overrides.yaml" \
    "${FTW_ARGS[@]}" \
    --show-failures-only -o json > "$OUT/$TARGET.json" 2> "$RESULT"
rc=$?
set -e
if ! python3 "$ROOT/scripts/lib/ftw-failures.py" "$OUT/$TARGET.json" > "$OUT/$TARGET.failed"; then
    tail -20 "$RESULT"
    exit 1
fi
sort -u "$OUT/$TARGET.failed" "$EXCLUDED" > "$OUT/$TARGET.txt"
echo "ftw exit code: $rc, failures: $(wc -l < "$OUT/$TARGET.failed"), excluded: $(wc -l < "$EXCLUDED")"

BASE=$ROOT/tests/regression/baseline/$TARGET.txt
if [ ! -f "$BASE" ]; then
    echo "No baseline for $TARGET. Review $OUT/$TARGET.txt and commit it as $BASE."
    exit 1
fi
# Baseline lines: "<test-id>  # reason". Lines starting with # are comments.
EXPECTED=$OUT/$TARGET.baseline
{ grep -vE '^[[:space:]]*(#|$)' "$BASE" || true; } | awk '{print $1}' | sort -u > "$EXPECTED"
new=$(comm -23 "$OUT/$TARGET.txt" "$EXPECTED" || true)
fixed=$(comm -13 "$OUT/$TARGET.txt" "$EXPECTED" || true)
if [ -n "$fixed" ]; then
    echo "Tests that now pass (can be removed from the baseline):"
    echo "$fixed"
fi
if [ -n "$new" ]; then
    echo "New failures (not in the baseline):"
    echo "$new"
    exit 1
fi
echo "PASS regression $TARGET"
