#!/bin/sh
# Shared remote entry point for the Windows/Linux interactive setup previews.
set -e
cd "$(dirname "$0")/.."
. scripts/check-platform.sh
case "${1:-}" in
 check) exec sh scripts/check-dependencies.sh;;
 packages)
  shift
  [ "$#" -gt 0 ] || exit 1
  for p do case "$p" in luci|cgi-io|block-mount|parted|e2fsprogs) ;; *) echo 'ERROR Unsupported package'; exit 1;; esac; done
  apk update
  apk add "$@"
  exec sh scripts/check-dependencies.sh;;
 install) exec sh scripts/install.sh;;
 uninstall)
  [ -f /etc/s9revive-recovery/uninstall.sh ] || { echo 'ERROR No installed S9Revive recovery uninstaller'; exit 1; }
  exec sh /etc/s9revive-recovery/uninstall.sh;;
 status) if [ -f /etc/s9revive-release ]; then cat /etc/s9revive-release; else echo 'S9Revive not installed.'; fi;;
 *) echo 'ERROR Invalid setup action'; exit 1;;
esac
