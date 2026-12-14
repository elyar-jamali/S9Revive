# S9Revive

**Repurpose. Extend. Build.**

S9Revive repurposes Bitmain Antminer S9/S9j control boards as modular embedded network devices running OpenWrt. It extends an existing OpenWrt installation rather than replacing the operating system or its network configuration.

**Version:** 0.1.1 · **Developer:** Elyar Jamali

## Features

- Dedicated LuCI theme, login page and system dashboard.
- Storage Manager for SD, NAND-related storage controls and temporary RAM storage (NAND workflows are not validated).
- Background Operation Manager for storage tasks.
- Installer and recovery-based uninstaller with browser cache invalidation.
- Persistent storage and network configuration retained during removal.

OpenWrt remains responsible for boot, network configuration, MAC addresses, hostnames and persistent filesystem mounting. S9Revive does not install OpenWrt onto NAND.

## Tested platform

| Item | Tested value |
| --- | --- |
| Board identifier | `bitmain,antminer-s9` |
| OpenWrt | SNAPSHOT `r38722-60c7bca644` |
| Target | `zynq/generic` |
| Package architecture | `arm_cortex-a9_neon` |
| Kernel | `6.18.66` |
| LuCI | `26.339.71891~79920cc` |
| Package manager | APK |
| Boot medium | SD card |

Only the above configuration has been validated on physical hardware. The platform check rejects other builds. NAND boot and other board variants are not independently validated. Use a matching OpenWrt package repository; current snapshot feeds may be incompatible with older firmware. The project does not bundle OpenWrt firmware or dependency APKs.

## Quick start: install OpenWrt first

1. Open the [OpenWrt Firmware Selector](https://firmware-selector.openwrt.org/) or [Zynq snapshot download directory](https://downloads.openwrt.org/snapshots/targets/zynq/generic/). Search for **Bitmain Antminer S9 control board**. The SD image is named `openwrt-zynq-generic-bitmain_zynq-antminer-s9-squashfs-sdcard.img.gz`.
2. **Check the build before flashing.** S9Revive 0.1.1 currently requires the exact build in the table above. A newer snapshot from these links is not necessarily compatible. Obtain the matching archived image and package feeds if the live snapshot has changed; this project does not provide an archive of that firmware. Do not mix kernel modules or feeds from other snapshots. Verify the image against its official checksum.
3. Download [balenaEtcher](https://etcher.balena.io/). Insert an SD card (8 GB tested), select the downloaded image, select the correct card, and flash/validate it. **This erases the entire card.** Do not format the card when Windows offers to do so afterward.
4. Power off the controller, insert the SD card, and set its boot-selection jumper to SD mode according to the documentation for your exact PCB revision. Photograph the original jumper position first. Jumper identifiers/positions vary; do not guess or move the jumper while powered. No NAND flashing is needed.
5. Connect Ethernet to an isolated local network or directly to the computer, power on, and identify the board's IP. OpenWrt commonly uses `192.168.1.1` for LAN; avoid address conflicts with existing routers. Configure the PC in the same subnet if necessary. Set a root password using the initial trusted SSH connection (`passwd`). Verify the SSH host key before accepting it. Configure access to compatible APK feeds using standard OpenWrt tools.
6. Download the matching S9Revive package from [Releases](https://github.com/elyar-jamali/S9Revive/releases), verify its SHA-256 checksum, and extract it on your computer. Use the interactive setup or manual steps below. Interactive setup is available starting with v0.1.1.

## Interactive setup

Windows: OpenSSH Client and `tar.exe` must be available. Use a normal interactive PowerShell or Command Prompt window for native SSH authentication. Extract the package with a tool that preserves its directory structure. From PowerShell in that directory, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\setup.ps1`, or double-click `setup.cmd`. If Windows marks the downloaded script as blocked, inspect and verify it before using `Unblock-File -LiteralPath .\setup.ps1`. No permanent execution-policy change is needed.

Linux: ensure ssh, tar, sha256sum, mktemp, mkfifo, od, awk and tr are available on the host. From the extracted directory, run `sh setup.sh`.

Setup automatically scans active local IPv4 interfaces, at most the local /24 (or smaller subnet) per address, and lists only TCP port 22 candidates. Results may miss devices and do not prove board identity. Choose a device, [R] rescan or [M] enter IPv4/DNS hostname and SSH port manually (default 22). Linux discovery requires ip, bash and timeout on the host; manual entry does not. Each action has a separate screen and pauses before returning to the menu. Verify the selected device and its SSH host key. Choose [1] check requirements, [2] install prerequisites, [3] install/update, [4] uninstall, [5] installed version, [6] web interface/address or [0] exit. Green means success, orange means a missing package (dark yellow fallback in older Windows consoles), yellow means warning, red means error and cyan means information. Passwords are handled by native SSH. Both Windows and Linux use a single SSH session with an ASCII octal staging/action protocol (shell printf, no base64 utility needed on the board). One successful authentication is intended per setup session. A failed connection or new setup session may require authentication again. No key is added to the device and no password is stored. The setup does not disable host-key verification. The payload is transferred to a unique temporary directory and checked with SHA-256 before extraction; cleanup is attempted on exit. Package installation requires explicit confirmation and uses existing APK feeds. No package is removed by setup. The Windows setup was tested on Windows 10 and the Linux setup on Ubuntu Server in VirtualBox with a bridged network adapter. WSL2 NAT may hide the physical LAN subnet from discovery; use manual entry or the Windows setup instead. Wi-Fi discovery has not yet been tested.

## Manual installation / update

Download the release archive or build it on Linux/WSL with `sh scripts/build-package.sh`. No compilation is required. Back up important data and configuration, close storage operations and retain SSH access. The commands below use the example IP `192.168.1.1`; replace it with your board IP.

```sh
scp -O s9revive-v0.1.1.tar.gz root@192.168.1.1:/tmp/
```

```sh
ssh root@192.168.1.1
```

On the board, extract into a new directory:

```sh
mkdir /tmp/s9revive-install-011
```

```sh
tar -xzf /tmp/s9revive-v0.1.1.tar.gz -C /tmp/s9revive-install-011
```

```sh
cd /tmp/s9revive-install-011
```

```sh
sh scripts/check-dependencies.sh
```

If prerequisites are missing, use the displayed command or install the standard packages yourself from matching feeds:

```sh
apk update
```

```sh
apk add luci cgi-io block-mount parted e2fsprogs
```

```sh
sh scripts/install.sh
```

The same installer updates an existing v0.1.0 installation while retaining recovery copies and storage configuration. It checks dependencies but never installs packages. It does not partition or format storage, change MAC/hostname, or flash firmware. Open LuCI at the board's normal address and refresh the browser. See [installation details](docs/unified-installer.md). Incremental development scripts and the SDK Makefile are not supported release installation paths.

## Uninstallation

Close ongoing storage operations and copy important files from `/storage/ram`; a successful unmount destroys its temporary contents.

```sh
sh /etc/s9revive-recovery/uninstall.sh
```

All OpenWrt packages remain installed. The previous `--remove-dependencies` option is no longer accepted by the v0.1.1 uninstaller. Persistent storage, fstab, MAC, hostname and network settings are retained. The prior LuCI theme is restored where recorded and available; upgrades from v0.1.0 fall back to Bootstrap if no earlier theme was recorded. Do not force unmounts or clear operation locks blindly. See [uninstallation details](docs/uninstallation.md).

## Storage operations and validation

Formatting displays elapsed step time from the board and a pulsing red warning (static when disconnected or reduced motion is enabled); the overall stage indicator remains. Duration depends on the SD card; do not remove it or disconnect power. A disconnected browser does not cancel the background operation. No automatic formatting retry or arbitrary format timeout is introduced. If a connection is lost, the displayed time is the last confirmed value until polling resumes.

See the [validation record](docs/validation.md) for separate v0.1.0 and v0.1.1 hardware results and remaining limitations. Installation is not transactional; NAND boot, other board variants and other snapshots are not validated. Do not expose LuCI directly to the public internet.

## Roadmap

1. Core improvements and interactive Windows/Linux setup (v0.1.1).
2. Investigate NAND boot using existing firmware references; defer if complex or unsafe.
3. Module Manager with hardware capability and dependency checks.
4. File Server / Mini NAS using standard OpenWrt SMB packages.
5. Additional networking and hardware-specific modules.

## Licensing and commercial use

S9Revive is a **source-available, mixed-license project**, not an OSI-approved open-source project as a whole. Eligible original S9Revive components are offered under [PolyForm Noncommercial 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0). Uses outside its permissions require a separate written license from the relevant rights holder. Upstream and adapted LuCI files retain their applicable upstream rights; see [LICENSE](LICENSE), [NOTICE](NOTICE), and [license scope](docs/license-scope.md). No restriction here overrides third-party licenses.

For commercial licensing, see [COMMERCIAL-LICENSE.md](COMMERCIAL-LICENSE.md). S9Revive is an independent project and is not endorsed by OpenWrt, LuCI or Bitmain.
