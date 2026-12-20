# Changelog

## 0.2.0 — 2026-12-20

- One S9Revive package for compatible OpenWrt running on SD Extroot or internal NAND; independent NAND provisioning.
- Native APK progress, conditional rsync prerequisites and explicit yes/no SSH host-key replacement after fingerprint verification.
- SD Extroot planning, destructive-change confirmation, copy and fstab verification, reboot and reconnect gate integrated into Install / Update.
- Storage Manager auto refresh, correct Extroot usage attribution and safe SD removal guidance.
- Reset hostname on install/update; retire legacy in-place uninstaller.
- Automatic SD Extroot creation, Windows installation/reconnect, Ubuntu Server update with unchanged persistent data and partition UUID, NAND installation, FAT32 transfer and automatic card inventory refresh validated on the tested PCB. See docs/validation.md for remaining limitations.

## 0.1.1 — 2026-12-14

- Read-only dependency checker; explicit optional prerequisite installation through host setup.
- Uninstaller retains all OpenWrt packages and restores the recorded previous theme.
- Board-side elapsed timer and pulsing red formatting warning; retain overall stage indicator.
- OpenWrt quick-start guide and Windows/Linux interactive setup with automatic TCP 22 discovery, manual address and port entry, ordered menus, colored results, separate operation screens and a single SSH session.
- Dynamic package version and local test checklist.
- Physical SD-boot upgrade and formatting UI checks; Windows setup and bridged Ubuntu Server setup tested. WSL2 manual connection works; automatic discovery across NAT and Wi-Fi remain outside the validated scope.

## 0.1.0 — 2026-12-13 (development preview)

- Unified installation of theme, dashboard, storage and operation components.
- Recovery-based uninstall with optional audited APK removal.
- Browser resource invalidation using APK database mtime and versioned theme resources.
- Safe RAM tmpfs unmount, configuration cleanup and empty-directory cleanup during removal.
- Preserve persistent storage, fstab, MAC, hostname, block-mount and e2fsprogs.
- Physical SD-boot installation/removal/reinstallation validation; NAND boot remains unvalidated.
