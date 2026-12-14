# Changelog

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
