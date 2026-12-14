#!/bin/sh
# Host-side interactive installer. Run on a Linux computer, not on OpenWrt.
set -u
cd "$(dirname "$0")" || exit 1
for c in ssh tar sha256sum mktemp mkfifo od awk tr; do command -v "$c" >/dev/null || { echo "Missing host tool: $c"; exit 1; }; done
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
localdir=$(mktemp -d) || exit 1
# Use the same single-channel protocol as Windows; no SSH multiplexing.
id=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
marker=S9REVIVE_$id
pid=''; opened=0
cleanup(){
 if [ "$opened" = 1 ]; then exec 3>&- 4<&-; fi
 if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || :; wait "$pid" 2>/dev/null || :; fi
 rm -rf -- "$localdir"
}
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
mkfifo "$localdir/input" "$localdir/output" || exit 1
info 'Connecting to device. Enter the SSH password once if requested.'
command='IFS= read -r boot || exit 1; exec sh -c "$(printf '\''%b'\'' "$boot")" sh '
ssh -p "$port" -T -o ControlMaster=no -o ControlPath=none -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o NumberOfPasswordPrompts=1 "$target" "$command$id" < "$localdir/input" > "$localdir/output" &
pid=$!
exec 3> "$localdir/input" 4< "$localdir/output"
opened=1
cat "$localdir/bootstrap" >&3 || exit 1
wait_marker READY || exit 1
printf '%s\n' "$hash" >&3 || exit 1
cat "$localdir/encoded" >&3 || exit 1
printf '%s\n' END >&3 || exit 1
wait_marker STAGED || exit 1
ok '[OK] Payload verified. SSH session ready.'
run_colored(){
 printf '%s\n' "$*" >&3 || return 1
 while IFS= read -r line <&4; do
  case "$line" in
   "$marker RESULT "*) rc=${line##* }; case "$rc" in ''|*[!0-9]*) return 1;; esac; return "$rc";;
   *) show_line "$line";;
  esac
 done
 err 'SSH session lost. Inspect device state before retrying.'; exit 1
}
check(){ rule; run_colored check; rc=$?; rule; return "$rc"; }
confirm(){ ask "$1 [y/N]: "; case "$answer" in y|Y) return 0;; *) return 1;; esac; }
pause_menu
while :; do
 clear_screen; rule; info 'S9Revive Setup - Main Menu'; printf 'Device: %s:%s (SSH)\n' "$host" "$port"; rule
 info 'INSTALLATION'
 printf '%s\n' '  [1] Check requirements       - verify board and required packages' '  [2] Install prerequisites   - install selected missing packages' '  [3] Install / update        - deploy S9Revive'
 rule; info 'MANAGEMENT'
 printf '%s\n' '  [4] Uninstall S9Revive      - preserve OpenWrt and SD data' '  [5] Installed version       - view device information' '  [6] Web address             - show LuCI URL'
 rule; printf '%s\n' '  [0] Exit'; rule
 ask 'Select an option: '
 [ "$answer" != 0 ] || { run_colored exit || :; exit 0; }
 clear_screen; info 'S9Revive Setup'; printf 'Device: %s:%s (SSH)\n' "$host" "$port"; rule
 case "$answer" in 1) info 'CHECK REQUIREMENTS';; 2) info 'INSTALL PREREQUISITES';; 3) info 'INSTALL / UPDATE';; 4) info 'UNINSTALL';; 5) info 'INSTALLED VERSION';; 6) info 'WEB INTERFACE';; esac; rule
 case "$answer" in
 1) check || warn 'Requirements not satisfied.';;
 2) check || :; info 'Select prerequisite package:'; printf '%s\n' '  [1] luci' '  [2] cgi-io' '  [3] block-mount' '  [4] parted' '  [5] e2fsprogs' '  [6] All prerequisites' '  [0] Cancel'; ask 'Select: '; case "$answer" in 1) packages=luci;; 2) packages=cgi-io;; 3) packages=block-mount;; 4) packages=parted;; 5) packages=e2fsprogs;; 6) packages='luci cgi-io block-mount parted e2fsprogs';; *) pause_menu; continue;; esac; if confirm "Run apk update and apk add $packages using existing feeds?"; then rule; run_colored packages $packages && ok '[SUCCESS] Requirements satisfied.' || warn 'Check package output and remaining requirements.'; rule; fi;;
 3) if check; then if confirm 'Install/update S9Revive (preserves persistent storage)?'; then rule; if run_colored install; then rule; ok '[SUCCESS] Installation completed.'; info "Web interface: http://$host"; else rule; err '[ERROR] Installation failed; inspect output before retrying.'; fi; rule; fi; else warn 'Resolve requirements before installing.'; fi;;
 4) warn 'RAM storage contents will be lost; persistent storage is retained. An older recovery script may offer extra options; none are passed.'; if confirm 'Remove S9Revive only?'; then rule; run_colored uninstall && ok '[SUCCESS] Removal completed.' || err '[ERROR] Removal failed.'; rule; fi;;
 5) run_colored status || err 'Status unavailable.';;
 6) info "http://$host";;
 0) exit 0;;
 *) warn 'Invalid selection.';; esac
 pause_menu
done
