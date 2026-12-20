#!/bin/sh
# Read-only check; stable status lines for host setup scripts.
cd "$(dirname "$0")/.." || exit 1
missing=''
command -v apk >/dev/null 2>&1 || { echo 'ERROR APK unavailable'; exit 2; }
for p in luci cgi-io block-mount parted e2fsprogs dosfstools; do
 if apk --no-network info -e "$p" >/dev/null 2>&1; then printf 'OK %s\n' "$p"; else printf 'MISSING %s\n' "$p"; missing="$missing $p"; fi
done
# rsync is needed only for a fresh SD using its internal F2FS overlay.
if [ "$(sh src/core/usr/sbin/s9revive-boot-mode)" = SD ] && awk '$1=="/dev/loop0" && $2=="/overlay" && $3=="f2fs" {ok=1} END{exit !ok}' /proc/mounts; then
 caps=$(rsync --version 2>/dev/null) || caps=''
 if printf '%s\n' "$caps" | grep -qw ACLs && printf '%s\n' "$caps" | grep -qw xattrs && ! printf '%s\n' "$caps" | grep -Eq 'no (ACLs|xattrs)'; then
  echo 'OK rsync (SD preparation)'
 else echo 'MISSING rsync'; missing="$missing rsync"; fi
fi
bad=0
for c in ucode uci jsonfilter block parted mkfs.ext4 mkfs.fat; do
 command -v "$c" >/dev/null 2>&1 || { printf 'WARNING missing executable: %s\n' "$c"; bad=1; }
done
for f in /etc/init.d/uhttpd /etc/init.d/rpcd; do
 [ -x "$f" ] || { printf 'WARNING missing service: %s\n' "$f"; bad=1; }
done
if [ -n "$missing" ]; then printf 'Install manually: apk add%s\n' "$missing"; exit 1; fi
[ "$bad" = 0 ] || { echo 'ERROR Required runtime components unavailable; repair OpenWrt packages.'; exit 2; }
echo 'OK All dependencies available.'
