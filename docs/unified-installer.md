# Unified installer

Supported baseline: S9 SD snapshot `r38722-60c7bca644`, `zynq/generic`, `arm_cortex-a9_neon`, kernel `6.18.66`, APK and matching repositories. Run `sh scripts/check-dependencies.sh`, install any missing packages yourself, then run `sh scripts/install.sh`. The legacy `install-dependencies.sh` now only checks requirements. Interactive host setup can optionally run standard APK commands with user confirmation.

The installer checks platform, packages, executables, services, pending LuCI changes and both operation locks; validates templates and shell syntax; preserves recovery copies of the banner, dashboard and previous theme; deploys explicit component trees; enables the storage service; selects the S9Revive theme; clears LuCI index cache; updates the APK database timestamp; and restarts required services. It does not install or remove packages, partition, format, change hostname/MAC, or remount RAM. Upgrades from v0.1.0 retain existing recovery files and storage configuration.

Installation is not transactional. Investigate stale locks and partial installation before retrying. Use matching package repositories; no firmware or offline mirror is bundled. See README for the host interactive setup and manual installation.
