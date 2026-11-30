# Trust the extra proxy CA when it is mounted. Source this file.
if [ "${EXTRA_PROXY_CA:-}" = 1 ]; then
    if command -v update-ca-trust >/dev/null 2>&1; then
        update-ca-trust
    elif command -v update-ca-certificates >/dev/null 2>&1; then
        update-ca-certificates >/dev/null 2>&1 || true
    fi
fi
