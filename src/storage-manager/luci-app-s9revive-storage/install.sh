#!/bin/sh
set -e
cd "$(dirname "$0")"
[ ! -d /tmp/s9revive/operations/lock ] && [ ! -d /tmp/s9revive-storage.lock ] || { echo "Storage operation active or stale lock; inspect before installing"; exit 1; }
[ -x /usr/sbin/s9revive-operation ] || { echo "Install Operation Manager first"; exit 1; }
[ -f /etc/config/s9revive_storage ] || cp root/etc/config/s9revive_storage /etc/config/
cp -a root/usr/. /usr/
cp -a root/etc/init.d/. /etc/init.d/
cp -a htdocs/. /www/
chmod 755 /usr/sbin/s9revive-storage /usr/sbin/s9revive-sd /usr/libexec/rpcd/s9revive.storage /etc/init.d/s9revive-storage
/etc/init.d/s9revive-storage enable
# Preserve existing user settings unless explicitly requested for this development board.
if [ "${1:-}" = --reset-empty-ram ]; then
 if awk '$2=="/storage/ram" && $3=="tmpfs" {ok=1} END{exit !ok}' /proc/mounts; then
  [ -z "$(find /storage/ram -mindepth 1 ! -type d -print)" ] || { echo 'RAM contains files; reset skipped'; exit 1; }
  /usr/sbin/s9revive-storage ram-stop
 else
  uci set s9revive_storage.ram.enabled=0; uci set s9revive_storage.ram.autostart=0; uci commit s9revive_storage
 fi
fi
/etc/init.d/s9revive-storage start
rm -f /tmp/luci-indexcache*
/etc/init.d/rpcd restart
/etc/init.d/uhttpd restart
