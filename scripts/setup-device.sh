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
  if [ "$#" = 1 ] && [ "$1" = all ]; then
   set -- luci cgi-io block-mount parted e2fsprogs dosfstools
   if [ "$(sh src/core/usr/sbin/s9revive-boot-mode)" = SD ] && awk '$1=="/dev/loop0" && $2=="/overlay" && $3=="f2fs" {ok=1} END{exit !ok}' /proc/mounts; then set -- "$@" rsync; fi
  fi
  for p do case "$p" in luci|cgi-io|block-mount|parted|e2fsprogs|dosfstools|rsync) ;; *) echo 'ERROR Unsupported package'; exit 1;; esac; done
  # apk add refreshes missing indexes as needed; show actual APK progress.
  missing=''
  for p do
   if ! apk --no-network info -e "$p" >/dev/null 2>&1; then missing="$missing $p";
   elif [ "$p" = rsync ] && ! rsync --version >/dev/null 2>&1; then missing="$missing $p"; fi
  done
  if [ -n "$missing" ]; then
   echo 'Installing requested packages (native APK progress)...'
   apk --timeout 30 --progress --interactive=no add $missing
  else echo 'All selected packages already installed.'; fi
  exec sh scripts/check-dependencies.sh;;
 install) exec sh scripts/install.sh;;
 extroot-status) exec sh scripts/prepare-extroot.sh status;;
 extroot-plan) exec sh scripts/prepare-extroot.sh plan;;
 extroot-apply) exec sh scripts/prepare-extroot.sh apply "${2:-}";;
 status) if [ -f /etc/s9revive-release ]; then cat /etc/s9revive-release; else echo 'S9Revive not installed.'; fi;;
 *) echo 'ERROR Invalid setup action'; exit 1;;
esac
