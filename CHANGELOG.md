# Changelog

## 0.1.0 — 2026-12-13 (development preview)

- Unified installation of theme, dashboard, storage and operation components.
- Recovery-based uninstall with optional audited APK removal.
- Browser resource invalidation using APK database mtime and versioned theme resources.
- Safe RAM tmpfs unmount, configuration cleanup and empty-directory cleanup during removal.
- Preserve persistent storage, fstab, MAC, hostname, block-mount and e2fsprogs.
- Physical SD-boot installation/removal/reinstallation validation; NAND boot remains unvalidated.
