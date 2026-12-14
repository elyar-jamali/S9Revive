#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
for f in setup.sh scripts/*.sh src/operation-manager/root/usr/sbin/* src/dashboard/usr/libexec/rpcd/* src/storage-manager/luci-app-s9revive-storage/install.sh src/storage-manager/luci-app-s9revive-storage/root/usr/sbin/* src/storage-manager/luci-app-s9revive-storage/root/usr/libexec/rpcd/* src/storage-manager/luci-app-s9revive-storage/root/etc/init.d/*; do sh -n "$f"; done
! grep -Eq 'apk[[:space:]]+(add|del|update)' scripts/install.sh scripts/uninstall.sh scripts/install-dependencies.sh
if command -v node >/dev/null; then node --check src/storage-manager/luci-app-s9revive-storage/htdocs/luci-static/resources/view/s9revive/storage.js; node tests/check-progress.js; fi
printf 'Local syntax and package-policy checks passed.\n'
