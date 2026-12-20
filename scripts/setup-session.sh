#!/bin/sh
# Invoked by the Windows host over a single SSH connection. stdin is a line protocol.
# The host supplies a random session ID and a SHA-256 checksum, never shell code.
set -eu
id=${1:-}
case "$id" in ''|*[!a-f0-9]*) exit 2;; esac
[ "${#id}" = 32 ] || exit 2
remote=/tmp/s9revive-setup-$id
marker="S9REVIVE_${id}"
umask 077
mkdir "$remote" || exit 1
trap 'rm -rf -- "$remote"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
cd "$remote"
# Signal readiness after authentication; never send a password through this protocol.
printf '%s READY\n' "$marker"
IFS= read -r hash || exit 1
case "$hash" in ''|*[!a-f0-9]*) exit 2;; esac
[ "${#hash}" = 64 ] || exit 2
# Transfer ASCII octal escapes using only the shell's printf builtin.
# Maximum decoded payload: 2 MiB. No base64/xxd/dd required.
count=0
: > payload.tar.gz
while IFS= read -r line; do
 [ "$line" = END ] && break
 case "$line" in ''|*[!01234567\\]*) exit 2;; esac
 [ $((${#line}%5)) = 0 ] || exit 2
 count=$((count+${#line})); [ "$count" -le 10485760 ] || exit 2
 # Each byte is represented as \0ooo; the digest verifies decoded bytes.
 printf '%b' "$line" >> payload.tar.gz
done
[ "${line:-}" = END ] || exit 1
printf '%s  payload.tar.gz\n' "$hash" | sha256sum -c -
tar -xzf payload.tar.gz
rm -f payload.tar.gz
printf '%s STAGED\n' "$marker"
prepared=0
while IFS= read -r request; do
 case "$request" in
 extroot-reboot)
  if [ "$prepared" != 1 ]; then printf 'ERROR No verified Extroot preparation in this session\n%s RESULT 1\n' "$marker"; continue; fi
  sync
  # Schedule only after explicit host confirmation; detach all SSH descriptors.
  (trap '' HUP; sleep 2; exec reboot) </dev/null >/dev/null 2>&1 &
  printf '%s RESULT 0\n' "$marker"; exit 0;;
 exit) printf '%s RESULT 0\n' "$marker"; exit 0;;
 check|install|status|extroot-status|extroot-plan) set -- "$request";;
 'extroot-apply '*)
  set -f; set -- $request; set +f
  [ "$#" = 2 ] || exit 2
  case "$2" in ''|*[!a-f0-9]*) exit 2;; esac
  [ "${#2}" = 64 ] || exit 2;;
 'packages '*)
  # Split only this fixed allow-list; never evaluate or glob user input.
  set -f; set -- $request; set +f
  [ "$#" -gt 1 ] || exit 2
  for p in "$@"; do case "$p" in packages|luci|cgi-io|block-mount|parted|e2fsprogs|dosfstools|rsync|all) ;; *) exit 2;; esac; done;;
 *) printf 'ERROR Invalid setup action\n%s RESULT 2\n' "$marker"; continue;;
 esac
 rc=0
 # Normalize carriage-return progress into lines without losing the APK exit code.
 rm -f action.rc
 ( rc=0; sh scripts/setup-device.sh "$@" </dev/null 2>&1 || rc=$?; printf '%s\n' "$rc" > action.rc ) | tr '\r' '\n'
 [ -s action.rc ] || exit 1
 rc=$(cat action.rc); rm -f action.rc
 if [ "$1" = extroot-apply ]; then
  prepared=0; [ "$rc" != 0 ] || prepared=1
 fi
 printf '\n%s RESULT %s\n' "$marker" "$rc"
done
