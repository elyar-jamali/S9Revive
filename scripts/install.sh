#!/bin/sh
set -e
cd "$(dirname "$0")/.."
. scripts/check-platform.sh
sh scripts/check-dependencies.sh
[ -f /lib/apk/db/installed ] || { echo "APK database missing"; exit 1; }
[ -z "$(uci changes luci)" ] || { echo 'Commit or revert pending LuCI settings first'; exit 1; }
# Hold the same operation lock as the background engine throughout installation.
mkdir -p /tmp/s9revive/operations
lock=/tmp/s9revive/operations/lock
mkdir "$lock" || { echo 'Operation active or stale lock'; exit 1; }
trap 'rmdir "$lock"' EXIT
storage_lock=/tmp/s9revive-storage.lock
mkdir "$storage_lock" || { echo 'Storage busy'; exit 1; }
trap 'rmdir "$storage_lock"; rmdir "$lock"' EXIT
# Validate all templates before touching installed files.
for f in src/theme/usr/share/ucode/luci/template/themes/s9revive/*.ut; do ucode -T -c -o /dev/null "$f"; done
s=src/storage-manager/luci-app-s9revive-storage
for f in src/operation-manager/root/usr/sbin/* "$s"/root/usr/sbin/* "$s"/root/usr/libexec/rpcd/* "$s"/root/etc/init.d/* src/dashboard/usr/libexec/rpcd/*; do sh -n "$f"; done
version=$(jsonfilter -i src/core/etc/s9revive-release -e '@.version')
printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'
# Preserve original files on fresh installations; legacy installations use recovery payload.
recovery=/etc/s9revive-recovery
mkdir -p "$recovery"
chmod 700 "$recovery"
if [ ! -f "$recovery/banner" ]; then
 if [ -f /etc/s9revive-release ]; then cp /rom/etc/banner "$recovery/banner"; else cp /etc/banner "$recovery/banner"; fi
fi
if [ ! -f "$recovery/index.js" ]; then
 if [ -f /etc/s9revive-release ]; then cp src/recovery/luci-status-index.js "$recovery/index.js"; else cp /www/luci-static/resources/view/status/index.js "$recovery/index.js"; fi
fi
# Existing v0.1.0 installations did not record the previous theme.
if [ ! -f "$recovery/mediaurlbase" ]; then
 previous=$(uci -q get luci.main.mediaurlbase || true)
 case "$previous" in ''|/luci-static/s9revive) previous=/luci-static/bootstrap;; esac
 printf '%s\n' "$previous" > "$recovery/mediaurlbase"
fi
cp scripts/uninstall.sh "$recovery/uninstall.sh"
cp scripts/check-platform.sh "$recovery/check-platform.sh"
chmod 700 "$recovery/uninstall.sh"
# Install only explicit payload trees; never execute storage operations here.
cp -a src/theme/usr/. /usr/
cp -a src/theme/www/. /www/
cp -a src/dashboard/usr/. /usr/
cp -a src/dashboard/www/. /www/
cp -a src/operation-manager/root/usr/. /usr/
cp -a "$s/root/usr/." /usr/
cp -a "$s/root/etc/init.d/." /etc/init.d/
cp -a "$s/htdocs/." /www/
[ -f /etc/config/s9revive_storage ] || cp "$s/root/etc/config/s9revive_storage" /etc/config/
chmod 755 /usr/sbin/s9revive-operation /usr/sbin/s9revive-sd /usr/sbin/s9revive-storage /usr/libexec/rpcd/s9revive /usr/libexec/rpcd/s9revive.storage /etc/init.d/s9revive-storage
cp src/core/etc/s9revive-release /etc/s9revive-release
sed "s/@VERSION@/$version/g" src/core/etc/banner.in > /etc/banner
uci set luci.themes.S9Revive='/luci-static/s9revive'
uci set luci.main.mediaurlbase='/luci-static/s9revive'
uci commit luci
/etc/init.d/s9revive-storage enable
rm -f /tmp/luci-indexcache*
# LuCI derives its browser resource version from the APK database mtime.
# Allow one second for timestamp resolution; do not modify database contents.
[ -f /lib/apk/db/installed ] || { echo 'APK database missing; cannot refresh LuCI resource version'; exit 1; }
sleep 1
touch /lib/apk/db/installed
/etc/init.d/rpcd restart
/etc/init.d/uhttpd enable
/etc/init.d/uhttpd restart
printf 'S9Revive v%s installed.\n' "$version"
