#!/bin/sh
# Helpers for isolated Extroot configuration, sourced by prepare-extroot.sh.
extroot_fstab_append(){
 # Accept only canonical EXT4 UUIDs; do not interpolate arbitrary input in UCI.
 printf '%s\n' "$2" | grep -Eq '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' || return 1
 [ -f "$1" ] && [ ! -L "$1" ] || return 1
 printf "\nconfig mount 'extroot'\n\toption uuid '%s'\n\toption target '/overlay'\n\toption enabled '1'\n" "$2" >> "$1"
}
extroot_fstab_verify(){
 [ "$(uci -c "$1" -P "$2" -q get fstab.extroot)" = mount ] &&
 [ "$(uci -c "$1" -P "$2" -q get fstab.extroot.uuid)" = "$3" ] &&
 [ "$(uci -c "$1" -P "$2" -q get fstab.extroot.target)" = /overlay ] &&
 [ "$(uci -c "$1" -P "$2" -q get fstab.extroot.enabled)" = 1 ]
}
