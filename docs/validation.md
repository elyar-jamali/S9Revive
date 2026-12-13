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
