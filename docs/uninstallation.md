# Uninstallation

Run `sh /etc/s9revive-recovery/uninstall.sh` as root to remove S9Revive while keeping LuCI. Add `--remove-dependencies` to remove the audited LuCI and parted dependency set. This option may remove pre-existing packages, including the web server; retain SSH access. The solver plan is checked against an allowlist, not a historical ownership manifest.

The uninstaller checks operation locks and pending LuCI changes, releases the dedicated RAM tmpfs without forced unmount, removes its UCI settings and startup service, restores the recovery banner and dashboard, selects Bootstrap, deletes project files and empty project directories, and clears LuCI cache. If LuCI is retained, the APK database mtime is bumped to invalidate browser resource URLs. Busy RAM storage blocks removal; copy any important temporary data first.

Persistent SD/NAND data and fstab entries are intentionally preserved, as are `block-mount`, `e2fsprogs`, MAC and hostname settings. Only SD preservation and auto-mount have been validated on hardware. No formatting is performed. A removed LuCI page may produce 404; navigate back to the standard overview. See [validation](validation.md).
