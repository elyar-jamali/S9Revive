#!/bin/sh
set -e
cd "$(dirname "$0")"
. ./check-platform.sh
[ "$#" = 0 ] || { echo 'Usage: uninstall.sh (OpenWrt packages are always retained)'; exit 1; }
[ -f /lib/apk/db/installed ] || { echo 'APK database missing'; exit 1; }
r=/etc/s9revive-recovery
[ -s "$r/banner" ] && [ -s "$r/index.js" ] || { echo 'Recovery files missing; run updated installer first'; exit 1; }
mkdir -p /tmp/s9revive/operations
lock=/tmp/s9revive/operations/lock
mkdir "$lock" || { echo 'Storage operation active or stale lock'; exit 1; }
trap 'rmdir "$lock"' EXIT
storage_lock=/tmp/s9revive-storage.lock
mkdir "$storage_lock" || { echo 'Storage operation active or stale lock'; exit 1; }
trap 'rmdir "$storage_lock"; rmdir "$lock"' EXIT
[ -z "$(uci changes luci)" ] || { echo 'Pending LuCI changes'; exit 1; }
# Release only the dedicated RAM filesystem; never unmount persistent storage.
[ ! -L /storage ] && [ ! -L /storage/ram ] || { echo 'Unsafe RAM storage path; refusing removal'; exit 1; }
if awk '$2=="/storage/ram" { found=1 } END { exit !found }' /proc/mounts; then
 awk '$2=="/storage/ram" { n++; if ($3!="tmpfs") bad=1 } END { exit !(n==1 && !bad) }' /proc/mounts || { echo 'Unexpected filesystem at /storage/ram; refusing removal'; exit 1; }
 umount /storage/ram || { echo 'RAM storage busy; close users of /storage/ram and retry'; exit 1; }
fi
/etc/init.d/s9revive-storage disable
rm -f /etc/config/s9revive_storage
rmdir /storage/ram 2>/dev/null || true
previous=$(cat "$r/mediaurlbase" 2>/dev/null || true)
case "$previous" in /luci-static/*) ;; *) previous=/luci-static/bootstrap;; esac
[ "$previous" != /luci-static/s9revive ] && [ -d "/www$previous" ] || previous=/luci-static/bootstrap
uci set luci.main.mediaurlbase="$previous"
uci -q delete luci.themes.S9Revive || true
uci commit luci
cp "$r/banner" /etc/banner
cp "$r/index.js" /www/luci-static/resources/view/status/index.js
rm -f /etc/init.d/s9revive-storage /usr/sbin/s9revive-operation /usr/sbin/s9revive-sd /usr/sbin/s9revive-storage /usr/libexec/rpcd/s9revive /usr/libexec/rpcd/s9revive.storage /usr/share/rpcd/acl.d/luci-app-s9revive.json /usr/share/rpcd/acl.d/luci-app-s9revive-storage.json /usr/share/luci/menu.d/luci-app-s9revive-storage.json /www/luci-static/resources/menu-s9revive.js /www/luci-static/resources/view/s9revive/storage.js /www/luci-static/resources/view/s9revive/sysauth.js /etc/s9revive-release
rm -f /usr/share/ucode/luci/template/themes/s9revive/header.ut /usr/share/ucode/luci/template/themes/s9revive/footer.ut /usr/share/ucode/luci/template/themes/s9revive/sysauth.ut /www/luci-static/s9revive/logo.svg /www/luci-static/s9revive/logo_48.png /www/luci-static/s9revive/mobile.css /www/luci-static/s9revive/cascade.css
# Remove only empty project-owned directories; preserve any unexpected files.
rmdir /www/luci-static/resources/view/s9revive /www/luci-static/s9revive /usr/share/ucode/luci/template/themes/s9revive 2>/dev/null || true
rm -f /tmp/luci-indexcache*
# Invalidate browser resources without changing APK database contents.
sleep 1
touch /lib/apk/db/installed
/etc/init.d/uhttpd restart
/etc/init.d/rpcd restart
rm -f "$r/banner" "$r/index.js" "$r/uninstall.sh" "$r/check-platform.sh" "$r/mediaurlbase"
rmdir "$r"
echo 'S9Revive uninstalled. Storage data preserved.'
