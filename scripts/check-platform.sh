#!/bin/sh
# Sourced by installers; fail closed on unsupported builds.
[ "$(id -u)" = 0 ] || { echo 'Run as root'; exit 1; }
. /etc/openwrt_release
[ "$DISTRIB_TARGET" = zynq/generic ] && [ "$DISTRIB_ARCH" = arm_cortex-a9_neon ] && [ "$DISTRIB_REVISION" = r38722-60c7bca644 ] && [ "$(uname -r)" = 6.18.66 ] || { echo 'Unsupported OpenWrt build'; exit 1; }
[ "$(cat /tmp/sysinfo/board_name)" = bitmain,antminer-s9 ] || { echo 'Unsupported board'; exit 1; }
echo "Platform compatibility check passed."
