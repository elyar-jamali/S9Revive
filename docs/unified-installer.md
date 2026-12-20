# Unified installer — v0.2.0

The supported baseline remains `bitmain,antminer-s9`, OpenWrt SNAPSHOT `r38722-60c7bca644`, `zynq/generic`, `arm_cortex-a9_neon`, kernel `6.18.66`, APK and compatible feeds. The tested S9 Series control-board PCB is `Antminer_ControlBoard_XC7Z010_V1.3`. Install S9Revive on existing compatible OpenWrt, regardless of SD or NAND boot. No firmware or offline mirror is bundled. Provision OpenWrt on NAND first using the separate NAND installation project (see README). Power down completely before changing JP4.

## Host setup

Windows and Linux use native OpenSSH with host-key checking. A changed host key is handled by displaying the SSH warning and asking yes/no for independently verified consent before removing the exact host/port entry. Answering no, pressing Enter or providing an unrecognized answer cancels setup without modifying known_hosts. The subsequent native SSH trust prompt still requires verification. Reconnect after Extroot uses strict checking with the existing key, not automatic trust. No passwords or keys are stored. A broken pipe or lost session stops the action; inspect the device before retrying an interrupted write.

The prerequisite menu streams native APK progress and preserves the actual command exit status. It does not force an unconditional `apk update`, skips installed selections, and uses the configured feeds with a per-connection inactivity timeout. rsync (ACL/xattrs enabled) is required only when preparing the original SD F2FS overlay. `All prerequisites` accounts for the active boot mode. A broken installed package may still require manual APK repair.

## SD Extroot

Option 3 automatically checks storage state before install. If needed, the installer displays the preparation plan and asks for confirmation before partitioning. No separate preparation menu is required. `scripts/prepare-extroot.sh status` is read-only and distinguishes verified active SD Extroot, original F2FS overlay, and verified NAND. `plan` checks the tested MBR geometry, ROM and overlay identity, card CID, existing mounts, swap, holders, loop devices and fstab. It prints a digest bound to the card and layout. `apply TOKEN` requires that plan to still match, deletes only explicitly listed trailing primary p3/p4, and creates a new EXT4 p3. Other layouts are refused. Back up any extra partitions before approval.

Migration retains p1/p2 and the original F2FS, copies the original overlay with `rsync -aHAX --numeric-ids`, excludes active `work` contents, and compares checksums and metadata via dry run. The new fstab is prepared separately and installed on the destination first; its section, UUID, mount target and enabled state are checked. Source fstab activation occurs only after successful copy, verification, sync and unmount. The source file and live UCI values are verified before reboot. Do not edit network settings, install packages or run other writes during migration. The copy is not a filesystem snapshot or a transaction. The original overlay is a stale fallback, not an up-to-date backup. If preparation fails, stop and inspect before attempting any new plan. An enabled Extroot entry with an inactive external overlay is not removed automatically: inspect `uci show fstab`, `block info` and the partition table, and back up the configuration before manually removing any confirmed stale entry. Never erase an active Extroot.

After explicit reboot confirmation, the installer requests a reboot, reconnects to the same IP/port using the previously trusted key, and verifies that p3 is mounted as the active EXT4 overlay. Installation is refused if activation fails. Native SSH may request the password again. If reconnect fails or the user declines automatic reboot, restart setup manually after verifying the boot. Linux automatic reconnect needs bash and timeout for TCP probes.

## Deployment

`sh scripts/install.sh` checks dependencies, platform, verified storage, pending system/LuCI changes and operation locks; validates templates and shell syntax; deploys only explicit component trees; creates `/storage/data`; enables the storage service; selects the theme; resets hostname to S9Revive; refreshes LuCI resource versions and restarts required services. It does not install packages, partition, format, change MAC or flash NAND. Old recovery backups are preserved but in-place uninstall is disabled. Normal updates on active Extroot and NAND bypass preparation.

## Validation status

Manual NAND boot and SD Extroot, automatic SD Extroot preparation and reconnect with the Windows setup, Ubuntu Server update with persistent data preserved, and NAND-mode card inventory polling were exercised on the tested physical board. Local mock tests cover additional guards; other builds, boards and failure scenarios remain unvalidated. See `docs/validation.md` and `tests/README.md`.
