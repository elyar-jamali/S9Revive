#!/bin/sh
set -e
cd "$(dirname "$0")/.."
. scripts/check-platform.sh
command -v apk >/dev/null
# Use configured repositories, including an offline HTTP mirror if configured.
apk update
apk add luci block-mount parted e2fsprogs
apk info -e luci-base block-mount parted e2fsprogs
 echo 'Dependencies installed.'
