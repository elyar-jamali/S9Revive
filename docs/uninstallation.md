# Uninstallation

Run `sh /etc/s9revive-recovery/uninstall.sh` as root. The v0.1.1 script rejects all arguments, including the former `--remove-dependencies` option. All OpenWrt packages are retained.

The uninstaller checks operation locks and pending LuCI changes, releases only the dedicated RAM tmpfs without forced unmount, removes its UCI settings and startup service, restores the recovery banner and dashboard and prior LuCI theme (Bootstrap fallback for legacy installations or unavailable theme), deletes project files and empty project directories, and clears LuCI cache. The APK database timestamp is bumped without changing contents to invalidate browser resource URLs. Busy RAM storage blocks removal; copy any important temporary data first.

Persistent SD/NAND data and fstab entries, MAC and hostname settings are intentionally preserved. Only SD preservation and auto-mount were validated on v0.1.0 hardware. No formatting is performed. A removed LuCI page may produce 404; navigate back to the standard overview. See validation.md.
