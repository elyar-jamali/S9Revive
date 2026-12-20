# Operation Manager

The background worker is separated from Storage Manager and installed at `/usr/sbin/s9revive-operation`. Storage Manager still owns the RPC endpoint and storage commands. The unified installer deploys both together.

The current worker remains storage-specific; a generic provider API, module lifecycle manager and automatic stale-lock recovery are not implemented. Never automatically clear locks or retry interrupted destructive operations. Investigate the actual operation and filesystem state first. The OpenWrt SDK Makefile is not a supported standalone package build after this separation; the unified shell installer is the supported path.

Since v0.1.1 the worker reports `step_elapsed` based on monotonic system uptime. Formatting uses a pulsing red warning and elapsed time rather than fabricated percentages; the step counter still indicates completed stages. Browser polling does not impose a format timeout or release the operation lock. On communication loss, the last confirmed state is shown until polling succeeds. The existing worker checkpoint and destructive-retry restrictions remain.
