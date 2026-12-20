# Hardware validation — 2026-12-13

Manual testing on one physical Antminer S9-family control board, booted from SD using OpenWrt snapshot r38722-60c7bca644, kernel 6.18.66. Matching LuCI and APK repository used.

| Test | Result |
| --- | --- |
| Install and display S9Revive login/dashboard | Pass |
| Remove with LuCI retained and refresh normally | Pass |
| Reinstall without manual browser cache clearing | Pass |
| Change APK DB mtime without changing contents | Pass |
| Remove 31 audited dependencies | Pass |
| Preserve block-mount and e2fsprogs | Pass |
| Unmount dedicated RAM storage immediately | Pass (final cleanup revision) |
| Remove RAM UCI file and named project paths | Pass (final cleanup revision) |
| Preserve SD partition, fstab and audit file | Pass |
| SD auto-mount and no RAM remount after reboot | Pass |
| Preserve configured MAC and SSH access after reboot | Pass |

Tested scripts (SHA-256):

- install.sh: `9d22439e5fd0ffe7708617d5960b096dd6277b8305f94bd99b433c1738f80c73`
- uninstall.sh: `d9adefea3e7179122d0068eb47eb4b4b7286940c7f95a474b1560ed1349c373c`

Recovery dashboard hash matched the stock dashboard installed on the test board: `daaa810606420b738d74ed1c1c4d6a9db4be52b799bf4c3722580cb33a12b2ee` (3524 bytes). This is an artifact identity check, not an independent verification of every package signature.

Not validated: NAND boot, other snapshots, other boards, failure injection, busy RAM handling, simultaneous storage operations, or package ownership tracking. No automated full integration suite exists yet.

## v0.1.1 — 2026-12-14

Manual results reported by the project owner on the existing physical SD-boot test board, using the same OpenWrt build listed above. These are acceptance observations, not an exhaustive independent integration audit.

| Test | Result |
| --- | --- |
| Windows interactive setup, discovery and manual selection | Pass |
| SSH with one password prompt and with no root password | Pass; root password restored afterward |
| Payload SHA-256 verification and install/update | Pass |
| Ordered menus, colored output and screen separation | Accepted |
| Formatting elapsed timer and warning display | Accepted |
| Uninstaller and retention of OpenWrt packages and SD data | Pass (owner confirmation) |
| WSL2 manual SSH connection with single-session installer | Pass |
| WSL2 automatic discovery across NAT | Board not found; physical LAN subnet absent from WSL interfaces |
| Ubuntu Server / VirtualBox bridged IPv4 discovery | Pass; board detected at 192.168.137.2 |
| Ubuntu requirements, installed version, update and exit | Pass (owner confirmation) |
| Wi-Fi discovery and custom SSH port end-to-end | Not independently verified |
| NAND boot, other hardware/builds and failure injection | Not validated |

Local checks rerun on the final-review source: `sh tests/check-local.sh`, `sh tests/check-dependencies-mock.sh`, `python3 tests/check-setup-session.py` all passed. These do not replace hardware tests. PowerShell runtime results are from the owner, not the local review environment.

Reviewed executable SHA-256 values:

- `scripts/install.sh`: `c12a34f42ba0c31d51e16abf9dbf78896d68080064f9177e7c139719049cf8b3`
- `scripts/uninstall.sh`: `458d4bc36a3ca2f34884257b9f367a96c6f6824b50f904cf42d922da2ced7e79`
- `setup.ps1`: `0042298dd79b3242457e2e062a15e55511ff5e408762a02df6e4dfdea5bacaa5`
- `setup.sh`: `c42a90479a19264b1b484bcfeb4f1af3fb0606d62111d3cc2f0d7463f304cdfd`

Hashes identify the reviewed source bytes. See the release checksum for the packaged archive.

## v0.2.0 — 2026-12-19

Owner-reported hardware acceptance on the Bitmain Antminer S9 Series control board `Antminer_ControlBoard_XC7Z010_V1.3`, running OpenWrt SNAPSHOT r38722-60c7bca644 (kernel 6.18.66). These tests apply to the stated PCB, image and procedures; they are not a general compatibility or production-reliability guarantee.

| Test | Result |
| --- | --- |
| NAND boot without SD and 227 MiB JFFS2 overlay | Pass; persistence after reboot |
| S9Revive install on prepared NAND and LuCI access | Pass |
| FAT32 SD data-card formatting and Windows/board file transfer | Pass |
| Manual SD Extroot copy with ACLs/xattrs and whiteouts | Pass; 17 character whiteouts preserved in manual test |
| Automatic SD Extroot preparation on Windows, including confirmed recreation of p3 | Pass after fstab fix |
| Destination/source fstab verification, reboot and SSH reconnect | Pass |
| Active EXT4 overlay and S9Revive install after migration | Pass; `/dev/mmcblk0p3`, approximately 7.2 GiB filesystem, 6.8 GiB available |
| Persistence after subsequent reboot | Pass |
| Ubuntu Server (VirtualBox) setup and update | Pass |
| Update without reformatting active Overlay | Pass; test file and partition UUID unchanged |
| Native APK output and missing-package reporting in Windows | Pass; online feed errors observed and matching offline packages used for local testing |
| Changed SSH host-key workflow | Prior VERIFIED path exercised on Ubuntu; final yes/no path covered by mock test; new prompt not separately exercised on real Windows |
| Storage Manager Extroot usage attribution, protected partitions and alignment | Owner visual confirmation of layout; latest minor label/spacing changes also covered by mock DOM |
| SD inventory Auto Refresh during card removal/reinsertion in NAND boot | Pass (owner confirmation) |

The manual NAND investigation preserved the boot/BBT reserved regions. The NAND provisioning procedure remains independent of this package, and the 1-bit/512-byte ECC warning on the tested NAND has not been resolved. A successful boot is not evidence of long-term NAND reliability.

Remaining limitations: no exhaustive failure-injection or power-loss-during-write testing; no general guarantee for other S9 Series PCB revisions, newer OpenWrt snapshots, Wi-Fi discovery, custom-port end-to-end sessions, or all SD hotplug/auto-mount and EXT4 removable-card scenarios. The validated boot media do not make unsupported layouts safe. Use backups and matching feeds. No firmware or package mirror is distributed with S9Revive.
