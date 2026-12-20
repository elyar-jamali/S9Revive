#!/bin/sh
# S9 SD Extroot preparation. Only the tested official MBR image is supported.
# Plan is read-only. Apply requires a token bound to the card and partition table.
set -eu
cd "$(dirname "$0")/.."
fail(){ echo "ERROR $*" >&2; exit 1; }
. scripts/check-platform.sh >&2
action=${1:-plan}
case "$action" in status|plan|apply) ;; *) fail 'Invalid action';; esac
mode=$(sh src/core/usr/sbin/s9revive-boot-mode)
if [ "$mode" = NAND ]; then
 [ "$action" != apply ] || fail 'Extroot preparation requires SD boot'
 [ "$(cat /sys/class/mtd/mtd2/name)" = rootfs ] && [ "$(cat /sys/class/mtd/mtd3/name)" = rootfs_data ] || fail 'Unverified NAND labels'
 rom=$(cat /sys/class/block/mtdblock2/dev); over=$(cat /sys/class/block/mtdblock3/dev)
 awk -v r="$rom" -v o="$over" '
  $5=="/rom" && $3==r {for(i=7;i<=NF;i++) if($i=="-" && $(i+1)=="squashfs") a=1}
  $5=="/overlay" && $3==o && $6 ~ /(^|,)rw(,|$)/ {for(i=7;i<=NF;i++) if($i=="-" && $(i+1)=="jffs2") b=1}
  END{exit !(a&&b)}' /proc/self/mountinfo || fail 'Unverified NAND root or overlay'
 awk '$2=="/" && $3=="overlay" && $4 ~ /(^|,)upperdir=\/overlay\/upper(,|$)/ && $4 ~ /(^|,)workdir=\/overlay\/work(,|$)/ {ok=1} END{exit !ok}' /proc/mounts || fail 'Unverified NAND root overlay'
 echo 'EXTROOT_NOT_REQUIRED'; exit 0
fi
[ "$mode" = SD ] || fail 'Unsupported boot mode'
[ -b /dev/mmcblk0p2 ] || fail 'SD system device missing'
rom=$(cat /sys/class/block/mmcblk0p2/dev)
awk -v d="$rom" '$5=="/rom" && $3==d {for(i=7;i<=NF;i++) if($i=="-" && $(i+1)=="squashfs") ok=1} END{exit !ok}' /proc/self/mountinfo || fail 'Unverified SD ROM'
awk '$2=="/" && $3=="overlay" && $4 ~ /(^|,)upperdir=\/overlay\/upper(,|$)/ && $4 ~ /(^|,)workdir=\/overlay\/work(,|$)/ {r=1} END{exit !r}' /proc/mounts || fail 'Unverified root overlay'
if [ -b /dev/mmcblk0p3 ]; then
 p3dev=$(cat /sys/class/block/mmcblk0p3/dev)
 if awk -v d="$p3dev" '$5=="/overlay" && $3==d && $6 ~ /(^|,)rw(,|$)/ {for(i=7;i<=NF;i++) if($i=="-" && $(i+1)=="ext4") ok=1} END{exit !ok}' /proc/self/mountinfo; then
  [ "$action" != apply ] || fail 'Extroot already active; no changes made'
  echo 'EXTROOT_ACTIVE'; exit 0
 fi
fi
awk '$1=="/dev/loop0" && $2=="/overlay" && $3=="f2fs" {ok=1} END{exit !ok}' /proc/mounts || fail 'Unverified original overlay'
[ "$(cat /sys/block/loop0/loop/backing_file)" = /mmcblk0p2 ] && [ "$(cat /sys/block/loop0/loop/offset)" = 3145728 ] || fail 'Unsupported loop geometry'
if [ "$action" = status ]; then echo 'EXTROOT_REQUIRED'; exit 0; fi
for c in parted partprobe block mkfs.ext4 rsync sha256sum; do command -v "$c" >/dev/null || fail "Missing $c; install prerequisites and rsync first"; done
caps=$(rsync --version) || fail 'rsync cannot run; repair dependencies'
printf '%s\n' "$caps" | grep -qw ACLs || fail 'rsync ACL support unavailable'
printf '%s\n' "$caps" | grep -qw xattrs || fail 'rsync xattrs unavailable'
if printf '%s\n' "$caps" | grep -Eq 'no (ACLs|xattrs)'; then fail 'rsync lacks ACL or xattr support'; fi
[ "$(cat /sys/block/mmcblk0/queue/logical_block_size)" = 512 ] || fail 'Unsupported sector size'
cid=$(cat /sys/block/mmcblk0/device/cid); [ -n "$cid" ] || fail 'Missing CID'
sectors=$(cat /sys/block/mmcblk0/size)
[ "$sectors" -gt 524288 ] && [ "$sectors" -le 4294967295 ] || fail 'Unsupported card size for this MBR workflow'
layout=$(parted -m -s /dev/mmcblk0 unit s print) || fail 'Cannot read SD layout'
# No extended/logical partitions: only p1/p2 and optional trailing primary p3/p4.
LC_ALL=C parted -s /dev/mmcblk0 unit s print | awk '$1~/^[0-9]+$/ {n++; if($5!="primary") bad=1} END{exit (bad||n<2)}' || fail 'Extended or logical partition layout unsupported'
printf '%s\n' "$layout" | awk -F: 'NR==2 {if($6!="msdos") bad=1} $1~/^[0-9]+$/ {if($1==1 && $2=="2048s" && $3=="34815s") a++; else if($1==2 && $2=="36864s" && $3=="249855s") b++; else if(($1==3||$1==4) && $2+0>=249856 && $3+0 >= $2+0) {if(seen[$1]++) bad=1} else bad=1} END{exit !(a==1&&b==1&&!bad)}' || fail 'Unsupported SD layout'
[ "$(cat /sys/class/block/mmcblk0p1/start):$(cat /sys/class/block/mmcblk0p1/size)" = 2048:32768 ] || fail 'Kernel boot geometry mismatch'
[ "$(cat /sys/class/block/mmcblk0p2/start):$(cat /sys/class/block/mmcblk0p2/size)" = 36864:212992 ] || fail 'Kernel system geometry mismatch'
extras=$(printf '%s\n' "$layout" | awk -F: '$1==3||$1==4{print $1}' | sort -rn)
identity(){ [ "$(cat /sys/block/mmcblk0/device/cid)" = "$cid" ] && [ "$(cat /sys/block/mmcblk0/size)" = "$sectors" ] || fail 'SD identity changed'; }
idle_extra(){
 n=$1; node=/dev/mmcblk0p$n; sys=/sys/class/block/mmcblk0p$n
 [ -b "$node" ] || fail "Missing $node; kernel partition table stale"
 [ "$(cat "$sys/start"):$(cat "$sys/size")" = "$(printf '%s\n' "$layout" | awk -F: -v n="$n" '$1==n {sub(/s$/,"",$2);sub(/s$/,"",$4);print $2":"$4}')" ] || fail "Kernel geometry mismatch for $node"
 dev=$(cat "$sys/dev")
 awk -v d="$dev" '$3==d {bad=1} END{exit bad}' /proc/self/mountinfo || fail "$node mounted; unmount first"
 ! grep -q "^$node " /proc/swaps || fail "$node used as swap"
 [ -z "$(ls -A "$sys/holders")" ] || fail "$node has active holders"
 for f in /sys/block/loop*/loop/backing_file; do [ ! -r "$f" ] || ! grep -q "mmcblk0p$n" "$f" || fail "$node backs a loop device"; done
}
for n in $extras; do idle_extra "$n"; done
for n in 3 4; do
 if [ -e "/sys/class/block/mmcblk0p$n" ]; then
  printf '%s\n' "$extras" | grep -qx "$n" || fail 'Stale kernel partition table'
 fi
done
[ -z "$(uci changes fstab)" ] || fail 'Pending fstab changes'
# Refuse already configured extroot, including a failed earlier activation.
for sec in $(uci show fstab 2>/dev/null | sed -n 's/^\(fstab\.[^=]*\)=mount$/\1/p'); do
 if [ "$(uci -q get "$sec.target" || :)" = /overlay ] && [ "$(uci -q get "$sec.enabled" || :)" != 0 ]; then
  echo "WARNING Active overlay is still F2FS; configured external overlay is not active."
  echo "WARNING Existing configuration: $sec (UUID: $(uci -q get "$sec.uuid" || :))"
  fail 'Existing enabled Extroot configuration; inspect fstab and block info. No partitions changed.'
 fi
done
[ "$(uci -q get fstab.extroot || :)" = '' ] || fail 'Existing named Extroot configuration'
[ -d /overlay/upper ] && [ ! -L /overlay/upper ] || fail 'Invalid upper directory'
[ -z "$(find /overlay/upper -type s)" ] || fail 'Sockets in upper directory; stop dependent services'
plan=$(printf '%s\n' "$cid" "$sectors" "$layout" | sha256sum); plan=${plan%% *}
if [ "$action" = plan ]; then
 printf '%s\n' "$layout"
 if [ -n "$extras" ]; then printf 'WARNING The following existing partitions will be PERMANENTLY ERASED:\n'; for n in $extras; do printf '  /dev/mmcblk0p%s\n' "$n"; done; fi
 echo 'Create EXT4 partition 3 in trailing space; retain p1/p2 and original overlay.'
 echo "EXTROOT_PLAN $plan"; exit 0
fi
[ "${2:-}" = "$plan" ] || fail 'Plan changed or confirmation missing'
mkdir -p /tmp/s9revive/operations
oplock=/tmp/s9revive/operations/lock
mkdir "$oplock" || fail 'Storage operation active'
lock=/tmp/s9revive-storage.lock
mkdir "$lock" || { rmdir "$oplock"; fail 'Storage busy'; }
work=$(mktemp -d /tmp/s9-extroot.XXXXXX) || { rmdir "$lock" "$oplock"; exit 1; }
mounted=0
cleanup(){
 if [ "$mounted" = 1 ]; then umount "$work/mnt" || { echo "ERROR Inspect mounted $work/mnt; operation locks retained"; return; }; fi
 rm -rf "$work"; rmdir "$lock" "$oplock"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
identity
[ "$(parted -m -s /dev/mmcblk0 unit s print)" = "$layout" ] || fail 'SD layout changed'
[ -f /etc/config/fstab ] && [ ! -L /etc/config/fstab ] || fail 'Missing or unsafe fstab'
mkdir "$work/config" "$work/uci"
cp -a /etc/config/fstab "$work/config/fstab"
cp -a /etc/config/fstab "$work/original-fstab"
for n in $extras; do idle_extra "$n"; done
for n in $extras; do identity; idle_extra "$n"; echo "Removing confirmed extra partition $n..."; parted -s /dev/mmcblk0 rm "$n"; done
identity
echo 'Creating EXT4 overlay partition...'
parted -s /dev/mmcblk0 unit s mkpart primary ext4 249856s 100%
partprobe /dev/mmcblk0
identity
[ "$(cat /sys/class/block/mmcblk0p3/start)" = 249856 ] && [ "$(cat /sys/class/block/mmcblk0p3/size)" = "$((sectors-249856))" ] || fail 'New partition geometry not confirmed; inspect before retry'
[ "$(cat /sys/class/block/mmcblk0p1/start):$(cat /sys/class/block/mmcblk0p1/size)" = 2048:32768 ] || fail 'Boot geometry changed'
[ "$(cat /sys/class/block/mmcblk0p2/start):$(cat /sys/class/block/mmcblk0p2/size)" = 36864:212992 ] || fail 'System geometry changed'
[ ! -e /sys/class/block/mmcblk0p4 ] || fail 'Kernel partition table stale'
newdev=$(cat /sys/class/block/mmcblk0p3/dev)
awk -v d="$newdev" '$3==d {bad=1} END{exit bad}' /proc/self/mountinfo || fail 'New partition unexpectedly mounted'
[ -z "$(ls -A /sys/class/block/mmcblk0p3/holders)" ] || fail 'New partition busy'
! grep -q '^/dev/mmcblk0p3 ' /proc/swaps || fail 'New partition used as swap'
identity
mkfs.ext4 -L S9ReviveOverlay /dev/mmcblk0p3
mkdir "$work/mnt"; mount -t ext4 /dev/mmcblk0p3 "$work/mnt"; mounted=1
uuid=$(block info /dev/mmcblk0p3 | sed -n 's/.* UUID="\([0-9a-fA-F-]*\)".*/\1/p'); [ -n "$uuid" ] || fail 'Missing UUID'
# Prepare a literal UCI section in an isolated file. Do not rely on alternate
# UCI delta directories to persist writes; validate the file by reading it back.
. scripts/extroot-fstab.sh
extroot_fstab_append "$work/config/fstab" "$uuid" || fail 'Cannot prepare Extroot fstab'
extroot_fstab_verify "$work/config" "$work/uci" "$uuid" || fail 'Prepared fstab does not contain the new Extroot configuration'
mkdir -p "$work/mnt/work"
echo 'Copying overlay with ACLs and xattrs...'
rsync -aHAX --numeric-ids --exclude=/work/ --exclude=/lost+found/ /overlay/ "$work/mnt/"
# Compare checksums and metadata, not just file counts.
rsync -aHAXnc --delete --numeric-ids --itemize-changes --exclude=/work/ --exclude=/lost+found/ /overlay/ "$work/mnt/" > "$work/diff"
[ ! -s "$work/diff" ] || { cat "$work/diff"; fail 'Overlay changed during copy; inspect before retry'; }
[ "$(sha256sum /etc/config/fstab | cut -d' ' -f1)" = "$(sha256sum "$work/original-fstab" | cut -d' ' -f1)" ] || fail 'Original fstab changed during copy'
[ -z "$(uci changes fstab)" ] || fail 'Pending fstab changes appeared'
destconfig="$work/mnt/upper/etc/config"
cp -a "$work/config/fstab" "$destconfig/fstab"
extroot_fstab_verify "$destconfig" "$work/uci" "$uuid" && cmp -s "$work/config/fstab" "$destconfig/fstab" || fail 'Destination Extroot configuration verification failed'
[ -e "$destconfig/fstab.pre-extroot" ] || cp -a "$work/original-fstab" "$destconfig/fstab.pre-extroot"
sync; umount "$work/mnt"; mounted=0
identity
# Commit the source configuration last, after the verified destination is durable.
[ -e /etc/config/fstab.pre-extroot ] || cp -a "$work/original-fstab" /etc/config/fstab.pre-extroot
staged=$(mktemp /etc/config/.s9revive-fstab.XXXXXX)
cp -a "$work/config/fstab" "$staged"
cmp -s "$work/config/fstab" "$staged" || fail 'Source fstab staging verification failed'
sync; mv -f "$staged" /etc/config/fstab; sync
extroot_fstab_verify /etc/config "$work/uci" "$uuid" && cmp -s "$work/config/fstab" /etc/config/fstab || fail 'Source Extroot configuration verification failed; inspect before reboot'
[ "$(uci -q get fstab.extroot.uuid)" = "$uuid" ] &&
 [ "$(uci -q get fstab.extroot.target)" = /overlay ] &&
 [ "$(uci -q get fstab.extroot.enabled)" = 1 ] || fail 'Live UCI Extroot verification failed; inspect before reboot'
echo "OK Extroot configuration verified on both overlays: $uuid"
echo 'EXTROOT_PREPARED: reboot, reconnect and verify active overlay before installing.'
