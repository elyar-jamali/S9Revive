# S9Revive

**Repurpose. Extend. Build.**

S9Revive repurposes Bitmain Antminer S9/S9j control boards as modular embedded network devices running OpenWrt. It extends an existing OpenWrt installation rather than replacing the operating system or its network configuration.

**Version:** 0.1.0 (development preview) · **Developer:** Elyar Jamali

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

## Build and installation

Back up important data and configuration before installing. Use a trusted local network and maintain SSH access. Do not start storage operations during setup. Partitioning and formatting in Storage Manager can destroy data; never select the boot device or a partition containing needed files.

On a Linux host or WSL with Git and tar installed:

```sh
git clone https://github.com/elyar-jamali/S9Revive.git
```

```sh
cd S9Revive
```

```sh
sh scripts/build-package.sh
```

Transfer the resulting archive to the board (replace the example address with your board's address):

```sh
scp -O dist/s9revive-package-v0.1.0.tar.gz root@192.168.1.1:/tmp/
```

Connect over SSH and run the following commands as root on OpenWrt:

```sh
mkdir -p /tmp/s9revive-install
```

```sh
tar -xzf /tmp/s9revive-package-v0.1.0.tar.gz -C /tmp/s9revive-install
```

```sh
cd /tmp/s9revive-install
```

```sh
sh scripts/install-dependencies.sh
```

```sh
sh scripts/install.sh
```

The dependency installer uses configured APK repositories to install LuCI, block-mount, parted and e2fsprogs. A compatible local HTTP mirror may be used. The installer does not format storage, change the MAC or hostname, or flash firmware. Open LuCI at the board's normal address and refresh the browser normally. A new login may be required.

See [installation details](docs/unified-installer.md). The standalone SDK Makefile and incremental development scripts are not the supported release installation path.

## Uninstallation

Close ongoing storage operations and back up any data in `/storage/ram`; its contents are temporary and will be lost on successful unmount.

To remove S9Revive while retaining LuCI and installed dependencies, run on the board:

```sh
sh /etc/s9revive-recovery/uninstall.sh
```

To also remove the audited LuCI and partition-tool dependency set:

```sh
sh /etc/s9revive-recovery/uninstall.sh --remove-dependencies
```

**Warning:** The second option may remove packages installed before S9Revive, including LuCI and uhttpd, and therefore web access. Use SSH. The script previews and restricts APK removal; it is not an ownership-tracking dependency manager. `block-mount` and `e2fsprogs` are retained. Persistent SD/NAND data and fstab configuration are not intentionally removed. NAND preservation has not been tested on hardware. RAM storage and its configuration are removed. A busy RAM filesystem or active/stale operation lock may prevent removal; investigate rather than forcing it.

After removal with LuCI retained, navigate to the normal overview and refresh. A removed S9Revive-specific page may return HTTP 404. See [uninstallation details](docs/uninstallation.md).

## Validation and limitations

On the tested SD-boot board, installation, removal with LuCI retained, reinstallation, and removal with dependencies were exercised. Normal browser refresh restored the correct interface. The final cleanup test confirmed removal of RAM storage, preservation of SD storage and its auto-mount settings, and unchanged MAC and SSH access after reboot. These tests are not a general compatibility or production-readiness guarantee. See [validation record](docs/validation.md).

Installation and removal are not transactional. The Operation Manager is currently storage-specific, and automated stale-lock recovery is not implemented. Do not expose an administrative LuCI instance directly to the public internet.

## Roadmap

1. Offline Dependency Manager using compatible archived APK repositories.
2. Module Manager with dependency-aware installation, removal and activation.
3. One or two networking/VPN modules to validate the module architecture.
4. Desktop Setup GUI.
5. Separate investigation of OpenWrt NAND boot support, then validation of S9Revive on NAND.

## Licensing and commercial use

S9Revive is a **source-available, mixed-license project**, not an OSI-approved open-source project as a whole. Eligible original S9Revive components are offered under [PolyForm Noncommercial 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0). Uses outside its permissions require a separate written license from the relevant rights holder. Upstream and adapted LuCI files retain their applicable upstream rights; see [LICENSE](LICENSE), [NOTICE](NOTICE), and [license scope](docs/license-scope.md). No restriction here overrides third-party licenses.

For commercial licensing, see [COMMERCIAL-LICENSE.md](COMMERCIAL-LICENSE.md). S9Revive is an independent project and is not endorsed by OpenWrt, LuCI or Bitmain.
