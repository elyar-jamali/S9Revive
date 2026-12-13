#!/bin/sh
set -e
cd "$(dirname "$0")/.."
[ -d /www/luci-static/s9revive ] || { echo 'S9Revive theme required'; exit 1; }
for f in src/theme/usr/share/ucode/luci/template/themes/s9revive/footer.ut src/theme/www/luci-static/resources/menu-s9revive.js src/theme/www/luci-static/s9revive/cascade.css src/core/etc/s9revive-release; do
    [ -s "$f" ] || exit 1
 done
# Validate the template before replacing the running footer.
ucode -T -c -o /tmp/s9revive-footer.uc src/theme/usr/share/ucode/luci/template/themes/s9revive/footer.ut
rm -f /tmp/s9revive-footer.uc
cp src/core/etc/s9revive-release /etc/s9revive-release
version=$(jsonfilter -i /etc/s9revive-release -e '@.version')
sed "s/@VERSION@/$version/g" src/core/etc/banner.in > /etc/banner
cp src/theme/usr/share/ucode/luci/template/themes/s9revive/footer.ut /usr/share/ucode/luci/template/themes/s9revive/footer.ut
cp src/theme/www/luci-static/resources/menu-s9revive.js /www/luci-static/resources/menu-s9revive.js
cp src/theme/www/luci-static/s9revive/cascade.css /www/luci-static/s9revive/cascade.css
/etc/init.d/uhttpd restart
echo 'S9Revive branding installed.'
