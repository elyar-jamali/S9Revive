#!/bin/sh
# Host-side interactive installer. Run on a Linux computer, not on OpenWrt.
set -u
cd "$(dirname "$0")" || exit 1
for c in ssh ssh-keygen tar sha256sum mktemp mkfifo od awk tr; do command -v "$c" >/dev/null || { echo "Missing host tool: $c"; exit 1; }; done
color(){ code=$1; shift; if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then printf '\033[%sm%s\033[0m\n' "$code" "$*"; else printf '%s\n' "$*"; fi; }
info(){ color 36 "$*"; }; ok(){ color 32 "$*"; }; warn(){ color 33 "$*"; }; err(){ color 31 "$*"; }; missing(){ color '38;5;208' "$*"; }; rule(){ color 90 '--------------------------------------------------------'; }
ask(){ printf '%s' "$1"; IFS= read -r answer || exit 0; }
show_line(){ case "$1" in 'OK '*|'OK:'*|'Platform compatibility check passed.'|'S9Revive v'*' installed.'|'S9Revive uninstalled.'*) ok "$1";; 'MISSING '*) missing "$1";; 'WARNING '*|'WARNING:'*) warn "$1";; 'ERROR '*|'ERROR:'*|'Error:'*) err "$1";; *) printf '%s\n' "$1";; esac; }
clear_screen(){ if [ -t 1 ]; then printf '\033[2J\033[H'; fi; }
pause_menu(){ rule; if [ -t 0 ] && command -v bash >/dev/null; then printf 'Press any key to continue...'; bash -c 'IFS= read -r -s -n 1 key' || exit 0; printf '\n'; else ask 'Press Enter to continue: '; fi; }
scan_dir=$(mktemp -d) || exit 1
trap 'rm -rf -- "$scan_dir"' EXIT
scan_devices(){
 : > "$scan_dir/results"
 command -v ip >/dev/null && command -v bash >/dev/null && command -v timeout >/dev/null || { warn 'Discovery needs ip, bash and timeout on the host; use manual entry.'; return; }
 info 'Scanning active local networks for TCP port 22...'
 ip -o -4 addr show up | awk '$2!="lo" {print $4}' > "$scan_dir/interfaces"
 awk '{split($1,c,"/");split(c[1],a,".");n=((a[1]*256+a[2])*256+a[3])*256+a[4];own[n]=1;p=c[2];if(p>=32)next;if(p<24)p=24;size=2^(32-p);start=int(n/size)*size;end=start+size-1;if(p<=30){start++;end--}for(i=start;i<=end;i++)targets[i]=1} END{for(i in targets)if(!(i in own))printf "%d.%d.%d.%d\n",int(i/16777216)%256,int(i/65536)%256,int(i/256)%256,i%256}' "$scan_dir/interfaces" | sort -u > "$scan_dir/targets"
 rm -f "$scan_dir"/hit-*
 count=0
 while IFS= read -r candidate; do
  (if timeout 1 bash -c 'exec 3<>/dev/tcp/$1/22' sh "$candidate" >/dev/null 2>&1; then printf '%s\n' "$candidate" > "$scan_dir/hit-$candidate"; fi) &
  count=$((count+1)); if [ "$count" -ge 64 ]; then wait; count=0; fi
 done < "$scan_dir/targets"
 wait
 for f in "$scan_dir"/hit-*; do [ ! -f "$f" ] || cat "$f"; done | sort -V > "$scan_dir/results"
}
host=''; port=22; scan=1
while [ -z "$host" ]; do
 clear_screen; info 'S9Revive Setup | Linux | Elyar Jamali'; rule
 if [ "$scan" = 1 ]; then scan_devices; scan=0; fi
 rule; info 'AVAILABLE SSH DEVICES (TCP 22)'
 awk '{printf "  [%d] %s\n",NR,$1}' "$scan_dir/results"
 if [ ! -s "$scan_dir/results" ]; then
  warn '[WARNING] No SSH devices found.'
  warn 'Make sure the board is powered on.'
  warn 'Connect the computer and board to the same local network.'
  warn 'Make sure SSH is enabled.'
  warn 'Check AP / Client Isolation settings.'
  warn 'If you know the IP address, enter it manually.'
 fi
 rule; printf '%s\n' '  [R] Scan again' '  [M] Enter manually' '  [0] Exit'; rule; ask 'Select device: '
 case "$answer" in
 r|R) scan=1;;
 m|M) ask 'Board IPv4 address or hostname: '; host=$answer; ask 'SSH port [22]: '; port=${answer:-22};;
 0) exit 0;;
 ''|*[!0-9]*) warn 'Invalid selection.'; pause_menu;;
 *) host=$(awk -v n="$answer" 'NR==n {print;exit}' "$scan_dir/results"); port=22; [ -n "$host" ] || { warn 'Invalid selection.'; pause_menu; };;
 esac
 case "$host" in '' ) :;; -*|*[!a-zA-Z0-9.-]*) err 'Invalid address (IPv4 or DNS hostname only).'; host=''; pause_menu;; esac
 if [ -n "$host" ]; then
  case "$port" in ''|*[!0-9]*) host='';; *) [ "$port" -ge 1 ] 2>/dev/null && [ "$port" -le 65535 ] 2>/dev/null || host='';; esac
  [ -n "$host" ] || { warn 'Invalid SSH port.'; pause_menu; }
 fi
done
rm -rf -- "$scan_dir"
trap - EXIT
target=root@$host
# Probe without password prompts; never bypass host-key checking.
probe=$(LC_ALL=C ssh -p "$port" -T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=8 "$target" true 2>&1) || :
case "$probe" in
 *'REMOTE HOST IDENTIFICATION HAS CHANGED'*)
  warn "$probe"
  warn 'Verify the new fingerprint on the board serial console: dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key (or the matching host-key type).'
  warn 'A changed key may indicate another device or an intercepted connection.'
  ask 'Have you verified the new fingerprint? Remove the old key for this host/port only? [yes/no]: '
  case "$answer" in [Yy][Ee][Ss]) ;; *) info 'Setup cancelled. No stored SSH key changed.'; exit 0;; esac
  keyhost=$host; [ "$port" = 22 ] || keyhost="[$host]:$port"
  ssh-keygen -R "$keyhost" || exit 1;;
esac
localdir=$(mktemp -d) || exit 1
# Use one authenticated channel per boot, without multiplexing or saved passwords.
pid=''; opened=0
close_session(){
 if [ "$opened" = 1 ]; then exec 3>&- 4<&-; opened=0; fi
 if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || :; wait "$pid" 2>/dev/null || :; pid=''; fi
 rm -f "$localdir/input" "$localdir/output"
}
cleanup(){ close_session; rm -rf -- "$localdir"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
encode(){ od -An -v -to1 "$1" | awk '{for(i=1;i<=NF;i++)printf "\\0%s",$i; printf "\n"}'; }
wait_marker(){
 while IFS= read -r line <&4; do
  [ "$line" != "$marker $1" ] || return 0
  show_line "$line"
 done
 err 'SSH session closed unexpectedly.'; return 1
}
tar -czf "$localdir/payload.tar.gz" src scripts || exit 1
hash=$(sha256sum "$localdir/payload.tar.gz"); hash=${hash%% *}
encode scripts/setup-session.sh | tr -d '\n' > "$localdir/bootstrap"
printf '\n' >> "$localdir/bootstrap"
encode "$localdir/payload.tar.gz" > "$localdir/encoded"
open_session(){
 strict=$1
 id=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
 marker=S9REVIVE_$id
 mkfifo "$localdir/input" "$localdir/output" || return 1
 info 'Connecting to device. Enter the SSH password if requested.'
 command='IFS= read -r boot || exit 1; exec sh -c "$(printf '\''%b'\'' "$boot")" sh '
 ssh -p "$port" -T -o "StrictHostKeyChecking=$strict" -o ControlMaster=no -o ControlPath=none -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o NumberOfPasswordPrompts=1 "$target" "$command$id" < "$localdir/input" > "$localdir/output" &
 pid=$!
 exec 3> "$localdir/input" 4< "$localdir/output"
 opened=1
 cat "$localdir/bootstrap" >&3 || return 1
 wait_marker READY || return 1
 printf '%s\n' "$hash" >&3 || return 1
 cat "$localdir/encoded" >&3 || return 1
 printf '%s\n' END >&3 || return 1
 wait_marker STAGED || return 1
 ok '[OK] Payload verified. SSH session ready.'
}
wait_for_reboot(){
 # A TCP probe does not authenticate or change known_hosts.
 command -v bash >/dev/null && command -v timeout >/dev/null || return 1
 info 'Waiting for the board to reboot and SSH to become available...'
 sleep 5
 n=0
 while [ "$n" -lt 60 ]; do
  if timeout 2 bash -c 'exec 3<>/dev/tcp/$1/$2' sh "$host" "$port" >/dev/null 2>&1; then return 0; fi
  n=$((n+1)); sleep 2
 done
 return 1
}
open_session ask || { err 'Connection/staging failed; inspect SSH messages.'; exit 1; }
run_colored(){
 extplan=; extstate=
 printf '%s\n' "$*" >&3 || { err "SSH connection closed; inspect any interrupted operation before retrying."; exit 1; }
 while IFS= read -r line <&4; do
  case "$line" in
   EXTROOT_ACTIVE|EXTROOT_REQUIRED|EXTROOT_NOT_REQUIRED) extstate=$line; show_line "$line";;
   EXTROOT_PLAN\ *) extplan=${line#EXTROOT_PLAN }; show_line "$line";;
   "$marker RESULT "*) rc=${line##* }; case "$rc" in ''|*[!0-9]*) return 1;; esac; return "$rc";;
   *) show_line "$line";;
  esac
 done
 err 'SSH session lost. Inspect device state before retrying.'; exit 1
}
check(){ rule; run_colored check; rc=$?; rule; return "$rc"; }
confirm(){ ask "$1 [y/N]: "; case "$answer" in y|Y) return 0;; *) return 1;; esac; }
prepare_sd(){
 if ! run_colored extroot-plan; then warn 'Resolve the reported SD preparation error before retrying installation.'; return 1; fi
 if [ -z "$extplan" ]; then info "$extstate"; return 0; fi
 token=$extplan
 confirm 'Proceed with the displayed SD partition changes (listed extra partitions will be erased)?' || return 1
 if ! run_colored extroot-apply "$token"; then err 'Preparation failed. Inspect device state before retrying.'; return 1; fi
 if ! confirm 'Reboot and reconnect now to verify the new overlay?'; then
  info 'Reboot manually, restart setup and select Install/update. No installation has taken place.'; return 1
 fi
 run_colored extroot-reboot || return 1
 close_session
 if ! wait_for_reboot; then err 'Reconnect timed out or host TCP probe unavailable. Restart setup manually after boot.'; exit 1; fi
 open_session yes || { err 'Reconnect failed; host key must remain unchanged after Extroot. Restart setup and verify device.'; exit 1; }
 if run_colored extroot-status && [ "$extstate" = EXTROOT_ACTIVE ]; then ok '[OK] Extroot active after reboot.'; return 0; fi
 err 'Extroot not active after reboot. Installation refused.'; return 1
}
pause_menu
while :; do
 clear_screen; rule; info 'S9Revive Setup - Main Menu'; printf 'Device: %s:%s (SSH)\n' "$host" "$port"; rule
 info 'INSTALLATION'
 printf '%s\n' '  [1] Check requirements       - verify board and required packages' '  [2] Install prerequisites   - install selected missing packages' '  [3] Install / update        - prepare SD if needed and deploy S9Revive'
 rule; info 'MANAGEMENT'
 printf '%s\n' '  [4] Installed version       - view device information' '  [5] Web address             - show LuCI URL'
 rule; printf '%s\n' '  [0] Exit'; rule
 ask 'Select an option: '
 [ "$answer" != 0 ] || { run_colored exit || :; exit 0; }
 clear_screen; info 'S9Revive Setup'; printf 'Device: %s:%s (SSH)\n' "$host" "$port"; rule
 case "$answer" in 1) info 'CHECK REQUIREMENTS';; 2) info 'INSTALL PREREQUISITES';; 3) info 'INSTALL / UPDATE';; 4) info 'INSTALLED VERSION';; 5) info 'WEB INTERFACE';; esac; rule
 case "$answer" in
 1) check || warn 'Requirements not satisfied.';;
 2) check || :; info 'Select prerequisite package:'; printf '%s\n' '  [1] luci' '  [2] cgi-io' '  [3] block-mount' '  [4] parted' '  [5] e2fsprogs' '  [6] dosfstools' '  [7] All prerequisites' '  [8] rsync (SD preparation only)' '  [0] Cancel'; ask 'Select: '; case "$answer" in 1) packages=luci;; 2) packages=cgi-io;; 3) packages=block-mount;; 4) packages=parted;; 5) packages=e2fsprogs;; 6) packages=dosfstools;; 7) packages=all;; 8) packages=rsync;; *) pause_menu; continue;; esac; if confirm "Install missing packages ($packages) using existing feeds?"; then rule; run_colored packages $packages && ok '[SUCCESS] Requirements satisfied.' || warn 'Check package output and remaining requirements.'; rule; fi;;
 3) if check && run_colored extroot-status; then
     ready=0
     case "$extstate" in
      EXTROOT_REQUIRED) info 'First-time SD preparation required before installation.'; if prepare_sd; then ready=1; fi;;
      EXTROOT_ACTIVE|EXTROOT_NOT_REQUIRED) ready=1;;
      *) err 'Unverified storage state; refusing install.';;
     esac
     if [ "$ready" = 1 ] && confirm 'Install/update S9Revive (preserves storage; resets hostname to S9Revive)?'; then
      rule; if run_colored install; then rule; ok '[SUCCESS] Installation completed.'; info "Web interface: http://$host"; else rule; err '[ERROR] Installation failed; inspect output before retrying.'; fi; rule
     fi
    else warn 'Resolve requirements and storage checks before installing.'; fi;;
 4) run_colored status || err 'Status unavailable.';;
 5) info "http://$host";;
 0) exit 0;;
 *) warn 'Invalid selection.';; esac
 pause_menu
done
