# Unified installer

Supported tested platform: S9 SD snapshot `r38722-60c7bca644`, `zynq/generic`, `arm_cortex-a9_neon`, kernel `6.18.66`, APK and matching repositories. Run `sh scripts/install-dependencies.sh` then `sh scripts/install.sh` as root from the extracted archive.

The installer checks platform, dependencies, pending LuCI changes and operation locks; validates templates and shell syntax; preserves recovery copies of the banner and dashboard; installs explicit component trees; enables the storage service; selects the S9Revive theme; clears the internal LuCI index cache; updates the APK database timestamp; and restarts required services. It does not explicitly upgrade all packages, partition, format, change hostname/MAC, or remount RAM. The APK solver may select dependency changes; review the plan for unfamiliar repositories.

Close competing sessions and avoid storage operations. Installation is not transactional. Investigate stale locks and partial installation before retrying. Use the recovery uninstaller for removal. The tested matching offline mirror is external to this repository.
