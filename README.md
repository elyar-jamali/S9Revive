# S9Revive

**Repurpose. Extend. Build.**

ARM-based development boards can be relatively expensive, while retired Antminer S9 Series control boards can often be obtained for just a few dollars.

S9Revive transforms these low-cost controller boards into general-purpose embedded Linux development platforms powered by OpenWrt.

The project aims to provide an affordable, modular and extensible platform for embedded development, networking, automation and experimentation, while giving obsolete mining hardware a second life.

S9Revive is an add-on package for an existing, compatible OpenWrt installation. It supports both SD card and internal NAND boot modes using the same installation workflow.

**Version:** 0.2.0 · **Developer:** Elyar Jamali

## Download and Installation

[Download the latest S9Revive release](https://github.com/elyar-jamali/S9Revive/releases/latest)

Ready-to-install packages are available for Windows and Linux.
No source compilation is required.

For standalone OpenWrt installation on internal NAND, see
the companion project:

[OpenWrt-S9-NAND](https://github.com/elyar-jamali/OpenWrt-S9-NAND)

## Features

- Dedicated LuCI theme, login page and system dashboard.
- Unified Storage Manager for SD, NAND and temporary RAM storage.
- Background Operation Manager for storage tasks.
- Installer with verified SD Extroot preparation, NAND compatibility and browser cache invalidation.
- Persistent data and network configuration retained during normal updates (hostname resets to S9Revive).

OpenWrt provides the operating system, boot process, network stack and persistent filesystems. S9Revive is installed on top of OpenWrt; it is not a standalone firmware image. For NAND-based use, first provision compatible OpenWrt using the separate NAND installation project described below, then run the same S9Revive installer.

## Tested platform

| Item | Tested value |
| --- | --- |
| Product family | Bitmain Antminer S9 Series |
| Tested control-board PCB | `Antminer_ControlBoard_XC7Z010_V1.3` |
| Boot-selection jumper | JP4 (on the tested PCB revision) |
| Board identifier | `bitmain,antminer-s9` |
| OpenWrt | SNAPSHOT `r38722-60c7bca644` |
| Target | `zynq/generic` |
| Package architecture | `arm_cortex-a9_neon` |
| Kernel | `6.18.66` |
| LuCI | Compatible packages for the tested snapshot (original reference: `26.339.71891~79920cc`) |
| Package manager | APK |
| Boot medium | SD card; separately prepared NAND layout |

The platform check currently accepts only the build listed above. Automated SD Extroot preparation, SD installation and update, and NAND boot and installation have been exercised on the listed physical control board. S9 Series describes the intended product family, not a guarantee of compatibility with every controller revision. Other boards and builds are not validated. Use a matching OpenWrt package repository; current snapshot feeds may be incompatible with older firmware. The project does not bundle OpenWrt firmware or dependency APKs.

### Control Board

![Antminer S9 Series Control Board](assets/images/antminer-s9-control-board.jpg)

## Quick start: install OpenWrt first

Choose your OpenWrt boot medium first. If you already have the supported OpenWrt build running on SD or on a compatible NAND layout, skip the firmware preparation and proceed to **Connect to the board**.

### Boot selection (JP4)

![JP4 Boot Mode Selection](assets/images/jp4-boot-selection.jpg)

On the tested Antminer_ControlBoard_XC7Z010_V1.3 control board, JP4 selects the boot source.

- SD boot: Jumper on the left and center pins.
- NAND boot: Jumper on the center and right pins.

The directions correspond to the board orientation shown in the image above.

Always shut down the system and disconnect power before changing JP4. Leave JP1, JP2 and JP3 unchanged.

A complete power cycle is required after changing the boot mode.

### Option A — OpenWrt on SD

1. Open the [OpenWrt Firmware Selector](https://firmware-selector.openwrt.org/) or [Zynq snapshot download directory](https://downloads.openwrt.org/snapshots/targets/zynq/generic/). Search for **Bitmain Antminer S9 control board**. The SD image is named `openwrt-zynq-generic-bitmain_zynq-antminer-s9-squashfs-sdcard.img.gz`.
2. **Check the build before flashing.** S9Revive 0.2.0 requires the exact build in the tested-platform table. A newer snapshot from these links is not necessarily compatible. Obtain the matching archived image and package feeds if the live snapshot has changed; this project does not provide an archive of that firmware. Do not mix kernel modules or feeds from other snapshots. Verify the image against its official checksum.
3. Download [balenaEtcher](https://etcher.balena.io/). Insert an SD card (8 GB usable capacity tested), select the downloaded image and the correct card, then flash and validate it. **This erases the entire card.** Do not format the card when Windows offers to do so afterward.
4. With power disconnected, insert the SD card, set JP4 to SD boot, then power up. The S9Revive installer will prepare the additional EXT4 overlay partition if needed after confirmation.

### Option B — OpenWrt on NAND

For standalone operation without an SD card, install OpenWrt on the controller's internal NAND using the [OpenWrt-S9-NAND](https://github.com/elyar-jamali/OpenWrt-S9-NAND) project.

The NAND installation project is now available and provides an automated installer, a compatible U-Boot bootloader, and installation documentation.

**[Download the latest OpenWrt-S9-NAND release](https://github.com/elyar-jamali/OpenWrt-S9-NAND/releases/latest)**

Follow the installation instructions provided in the OpenWrt-S9-NAND repository. Once the installation is complete, power off the controller, remove the SD card, select NAND boot using JP4, and power on the board.

Verify that OpenWrt is running from internal NAND, then install S9Revive using the same installer provided for SD-based systems.

An SD card can optionally be used for additional storage without being required for system boot.

### Connect to the board

1. Connect Ethernet to an isolated local network or directly to the computer, power on, and identify the board's IP. OpenWrt commonly uses `192.168.1.1` for LAN; avoid address conflicts with existing routers. Configure the PC in the same subnet if necessary. Set a root password using the initial trusted SSH connection (`passwd`). Verify the SSH host key before accepting it. Configure access to compatible APK feeds using standard OpenWrt tools.
2. Download the matching S9Revive package from [Releases](https://github.com/elyar-jamali/S9Revive/releases), verify its SHA-256 checksum, and extract it on your computer. Use the interactive setup or manual steps below.

## Interactive setup

Windows: OpenSSH Client (including `ssh-keygen.exe`) and `tar.exe` must be available. Use a normal interactive PowerShell or Command Prompt window for native SSH authentication. Extract the package with a tool that preserves its directory structure. From PowerShell in that directory, run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1`, or double-click `setup.cmd`. Verify the archive and inspect the script before running it. The launcher uses a process-scoped execution-policy setting; no permanent policy change is needed.

Linux: ensure ssh, ssh-keygen, tar, sha256sum, mktemp, mkfifo, od, awk and tr are available on the host. From the extracted directory, run `sh setup.sh`.

Setup automatically scans active local IPv4 interfaces, at most the local /24 (or smaller subnet) per address, and lists only TCP port 22 candidates. Results may miss devices and do not prove board identity. Choose a device, [R] rescan or [M] enter IPv4/DNS hostname and SSH port manually (default 22). Linux discovery requires ip, bash and timeout on the host; manual entry does not. Each action has a separate screen and pauses before returning to the menu. Verify the selected device and its SSH host key. Choose [1] check requirements, [2] install prerequisites, [3] install/update (includes SD preparation if needed), [4] installed version, [5] web interface/address or [0] exit. Green means success, orange means a missing package, yellow means warning, red means error and cyan means information.

**SSH authentication.** Passwords are handled by native SSH. Both Windows and Linux use one authenticated SSH session per boot with an ASCII octal staging/action protocol (shell printf, no base64 utility needed on the board). One successful authentication is intended per setup session. A failed connection or a deliberate Extroot reboot requires a new SSH session and may require authentication again. A changed host key is never accepted automatically: compare the new fingerprint against the board serial console, answer yes only after verification to authorize removal of the old key for that exact host and port (no cancels setup), then accept the verified key in native SSH. No key is added to the device and no password is stored. The setup does not disable host-key verification. The payload is transferred to a unique temporary directory and checked with SHA-256 before extraction; cleanup is attempted on exit.

**Prerequisites.** Package installation requires explicit confirmation and uses existing APK feeds. Native APK progress and error output are streamed to the host console; installed packages are skipped and APK refreshes indexes as needed rather than always running an explicit update. The All prerequisites selection adds rsync only for SD preparation. No package is removed by setup.

**Host compatibility.** The Windows setup was tested on Windows 10 and the Linux setup on Ubuntu Server in VirtualBox with a bridged network adapter. WSL2 NAT may hide the physical LAN subnet from discovery; use manual entry or the Windows setup instead. Wi-Fi discovery has not yet been tested.

## Manual installation / update

Download the release archive or build it on Linux/WSL with `sh scripts/build-package.sh`. No compilation is required. Back up important data and configuration, close storage operations and retain SSH access. The commands below use the example IP `192.168.1.1`; replace it with your board IP.

```sh
scp -O s9revive-v0.2.0.tar.gz root@192.168.1.1:/tmp/
```

```sh
ssh root@192.168.1.1
```

On the board, extract into a new directory:

```sh
mkdir /tmp/s9revive-install-020
```

```sh
tar -xzf /tmp/s9revive-v0.2.0.tar.gz -C /tmp/s9revive-install-020
```

```sh
cd /tmp/s9revive-install-020
```

```sh
sh scripts/check-dependencies.sh
```

If prerequisites are missing, use the displayed command or install the standard packages yourself from matching feeds:

```sh
apk update
```

```sh
apk add luci cgi-io block-mount parted e2fsprogs dosfstools
```

For a fresh SD boot, select Install / Update; the interactive installer prepares Extroot automatically when needed, after explicit confirmation. It preserves p1 and p2 and copies the original overlay to a new EXT4 p3 with rsync ACL/xattr support. Back up the SD card, stop unrelated writes, and read the plan carefully: existing trailing primary p3/p4 partitions are **permanently erased only after explicit confirmation**. Unsupported layouts, mounted extra partitions and failed previous Extroot configurations are refused. The automatic reboot/reconnect is optional; the new overlay must be verified before installation. If Extroot is already active, or if booted from the verified NAND layout, no SD partitioning is performed.

For manual preparation on a fresh SD, install `rsync` from matching feeds, run `sh scripts/prepare-extroot.sh plan`, review the printed plan, and run `sh scripts/prepare-extroot.sh apply TOKEN` with the exact displayed token only if you accept the listed partition changes. Reboot, reconnect, transfer and extract the same archive again because `/tmp` is volatile, then run `sh scripts/prepare-extroot.sh status`. Require `EXTROOT_ACTIVE` for SD or `EXTROOT_NOT_REQUIRED` for the supported NAND layout before deployment. The ordinary install script never formats storage or flashes NAND.

After the verified storage check, install/update:

```sh
sh scripts/install.sh
```

Each install/update resets the hostname to S9Revive; it can be changed afterward via LuCI System → System. See [installation details](docs/unified-installer.md).

## Storage operations and validation

Formatting displays elapsed step time from the board and a pulsing red warning (static when disconnected or reduced motion is enabled); the overall stage indicator remains. Duration depends on the SD card; do not remove it or disconnect power. A disconnected browser does not cancel the background operation. No automatic formatting retry or arbitrary format timeout is introduced. If a connection is lost, the displayed time is the last confirmed value until polling resumes.

In NAND boot, use Unmount before removing an SD card for Windows or Linux file transfers; reinsert and use Mount or the native UUID-based Auto Mount. The Storage Manager refreshes its inventory every five seconds when not editing or running an operation. Automatic card inventory refresh on removal and reinsertion has been observed on the tested board in NAND mode; other hotplug and auto-mount edge cases remain unvalidated. See the [validation record](docs/validation.md) for completed tests and limitations. Installation and migration are not transactional; other board variants and snapshots are not validated. Do not expose LuCI directly to the public internet.

## Roadmap

1. Core improvements and interactive Windows/Linux setup (v0.1.1).
2. Unified storage, SD Extroot and compatibility with separately installed NAND OpenWrt (v0.2.0).
3. Module Manager with hardware capability and dependency checks.
4. Practical network modules (for example file sharing, VPN connectivity and other network services), selected according to user needs and board capabilities.
5. Additional hardware-specific modules as needed.

## Licensing and commercial use

S9Revive is a **source-available, mixed-license project**,
not an OSI-approved open-source project as a whole.

Original S9Revive components are available under the
[S9Revive Noncommercial License 1.0](LICENSE), based on
PolyForm Noncommercial 1.0.0 with additional mandatory
attribution requirements.

Noncommercial use, modification, forks and redistribution
require attribution to Elyar Jamali and a reference to
the original repository:

https://github.com/elyar-jamali/S9Revive

Commercial use of these components requires a separate
written agreement.

Contact: er.jamali@gmail.com

Upstream and adapted LuCI files retain their applicable
licenses. See [NOTICE](NOTICE) and
[license scope](docs/license-scope.md).

For commercial licensing, see
[COMMERCIAL-LICENSE.md](COMMERCIAL-LICENSE.md).

S9Revive is an independent project and is not endorsed
by OpenWrt, LuCI or Bitmain.