#!/bin/sh
set -e
cd "$(dirname "$0")"
. ./check-platform.sh
case "${1:-}" in '') deps=0;; --remove-dependencies) deps=1;; *) echo 'Usage: uninstall.sh [--remove-dependencies]'; exit 1;; esac
[ "$#" -le 1 ] || exit 1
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
if [ "$deps" = 1 ]; then
 plan=$(apk del --simulate --network=no luci cgi-io parted) || exit 1
 printf '%s\n' "$plan"
 # Fail closed if solver proposes changes outside the audited removal set.
 printf '%s\n' "$plan" | awk '/^\([ 0-9]+\/[0-9]+\)/ { if ($0 !~ /Purging /) exit 1; sub(/^.*Purging /, ""); split($0,a," "); if (a[1] !~ /^(luci|luci-app-package-manager|luci-light|luci-app-firewall|luci-mod-admin-full|luci-mod-network|luci-lib-uqr|luci-mod-status|rpcd-mod-iwinfo|libiwinfo20230701|libiwinfo-data|luci-mod-system|luci-proto-ipv6|luci-proto-ppp|luci-theme-bootstrap|luci-base|cgi-io|liblucihttp-ucode|liblucihttp0|rpcd-mod-luci|rpcd-mod-ucode|ucode-mod-html|ucode-mod-log|rpcd-mod-rrdns|uhttpd-mod-ubus|uhttpd|parted|libparted|libreadline8|libncurses6|terminfo)$/) exit 1 }' || { echo 'Unexpected package changes; refusing removal'; exit 1; }
fi
# Release only the dedicated RAM filesystem; never unmount persistent storage.
[ ! -L /storage ] && [ ! -L /storage/ram ] || { echo 'Unsafe RAM storage path; refusing removal'; exit 1; }
if awk '$2=="/storage/ram" { found=1 } END { exit !found }' /proc/mounts; then
 awk '$2=="/storage/ram" { n++; if ($3!="tmpfs") bad=1 } END { exit !(n==1 && !bad) }' /proc/mounts || { echo 'Unexpected filesystem at /storage/ram; refusing removal'; exit 1; }
 umount /storage/ram || { echo 'RAM storage busy; close users of /storage/ram and retry'; exit 1; }
fi
/etc/init.d/s9revive-storage disable
rm -f /etc/config/s9revive_storage
rmdir /storage/ram 2>/dev/null || true
uci set luci.main.mediaurlbase='/luci-static/bootstrap'
uci -q delete luci.themes.S9Revive || true
uci commit luci
cp "$r/banner" /etc/banner
cp "$r/index.js" /www/luci-static/resources/view/status/index.js
rm -f /etc/init.d/s9revive-storage /usr/sbin/s9revive-operation /usr/sbin/s9revive-sd /usr/sbin/s9revive-storage /usr/libexec/rpcd/s9revive /usr/libexec/rpcd/s9revive.storage /usr/share/rpcd/acl.d/luci-app-s9revive.json /usr/share/rpcd/acl.d/luci-app-s9revive-storage.json /usr/share/luci/menu.d/luci-app-s9revive-storage.json /www/luci-static/resources/menu-s9revive.js /www/luci-static/resources/view/s9revive/storage.js /www/luci-static/resources/view/s9revive/sysauth.js /etc/s9revive-release
rm -f /usr/share/ucode/luci/template/themes/s9revive/header.ut /usr/share/ucode/luci/template/themes/s9revive/footer.ut /usr/share/ucode/luci/template/themes/s9revive/sysauth.ut /www/luci-static/s9revive/logo.svg /www/luci-static/s9revive/logo_48.png /www/luci-static/s9revive/mobile.css /www/luci-static/s9revive/cascade.css
# Remove only empty project-owned directories; preserve any unexpected files.
rmdir /www/luci-static/resources/view/s9revive /www/luci-static/s9revive /usr/share/ucode/luci/template/themes/s9revive 2>/dev/null || true
rm -f /tmp/luci-indexcache*
if [ "$deps" = 1 ]; then
 apk del --network=no luci cgi-io parted
else
 # LuCI derives its browser resource version from the APK database mtime.
 # Allow one second for timestamp resolution; do not modify database contents.
 [ -f /lib/apk/db/installed ] || { echo 'APK database missing; cannot refresh LuCI resource version'; exit 1; }
 sleep 1
 touch /lib/apk/db/installed
 /etc/init.d/uhttpd restart
fi
/etc/init.d/rpcd restart
rm -f "$r/banner" "$r/index.js" "$r/uninstall.sh" "$r/check-platform.sh"
rmdir "$r"
echo 'S9Revive uninstalled. Storage data preserved.'
