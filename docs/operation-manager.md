# Operation Manager

The background worker is separated from Storage Manager and installed at `/usr/sbin/s9revive-operation`. Storage Manager still owns the RPC endpoint and storage commands. The unified installer deploys both together.

The current worker remains storage-specific; a generic provider API, module lifecycle manager and automatic stale-lock recovery are not implemented. Never automatically clear locks or retry interrupted destructive operations. Investigate the actual operation and filesystem state first. The OpenWrt SDK Makefile is not a supported standalone package build after this separation; the unified shell installer is the supported path.
