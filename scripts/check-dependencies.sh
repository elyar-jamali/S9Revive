#!/bin/sh
# Read-only check; stable status lines for host setup scripts.
missing=''
command -v apk >/dev/null 2>&1 || { echo 'ERROR APK unavailable'; exit 2; }
for p in luci cgi-io block-mount parted e2fsprogs; do
 if apk info -e "$p" >/dev/null 2>&1; then printf 'OK %s\n' "$p"; else printf 'MISSING %s\n' "$p"; missing="$missing $p"; fi
done
bad=0
for c in ucode uci jsonfilter block parted mkfs.ext4; do
 command -v "$c" >/dev/null 2>&1 || { printf 'WARNING missing executable: %s\n' "$c"; bad=1; }
done
for f in /etc/init.d/uhttpd /etc/init.d/rpcd; do
 [ -x "$f" ] || { printf 'WARNING missing service: %s\n' "$f"; bad=1; }
done
if [ -n "$missing" ]; then printf 'Install manually: apk add%s\n' "$missing"; exit 1; fi
[ "$bad" = 0 ] || { echo 'ERROR Required runtime components unavailable; repair OpenWrt packages.'; exit 2; }
echo 'OK All dependencies available.'
