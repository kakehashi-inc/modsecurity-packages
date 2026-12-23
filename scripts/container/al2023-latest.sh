# Use the newest Amazon Linux 2023 release. Source this file.
# The package repositories are pinned to the release of the container image,
# which can be older than the newest release. The nginx check, the build and
# the tests all source this file so that they see the same nginx.
if [ "$(. /etc/os-release && echo "$ID")" = amzn ]; then
    echo latest > /etc/dnf/vars/releasever
fi
