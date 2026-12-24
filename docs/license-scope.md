# License scope and provenance

This distribution uses distinct licenses rather than imposing a noncommercial restriction on upstream software. The following classification is based on the supplied project source and identified LuCI revision; it is subject to confirmation of authorship by the project owner. No permission is asserted for material the owner does not control.

## Apache-2.0: LuCI-derived files

The following files are treated as Apache-2.0 in their entirety, including original modifications in these files, to preserve upstream permissions:

- `src/dashboard/www/luci-static/resources/view/status/index.js` (modified status dashboard)
- `src/recovery/luci-status-index.js` (stock installed status view)
- `src/theme/usr/share/ucode/luci/template/themes/s9revive/{header,footer,sysauth}.ut` (Bootstrap adaptations)
- `src/theme/www/luci-static/resources/menu-s9revive.js` (menu adaptation)
- `src/theme/www/luci-static/resources/view/s9revive/sysauth.js` (authentication view adaptation)
- `src/theme/www/luci-static/s9revive/{cascade,mobile}.css` (Bootstrap adaptations)

Reference: [LuCI pinned revision](https://github.com/openwrt/luci/tree/79920cc1a4160e34d4a784dd217a5196733556eb), [license](https://github.com/openwrt/luci/blob/79920cc/LICENSE), [Bootstrap package](https://github.com/openwrt/luci/blob/79920cc/themes/luci-theme-bootstrap/Makefile), [status package](https://github.com/openwrt/luci/blob/79920cc/modules/luci-mod-status/Makefile).

The recovery artifact matches the stock installed status dashboard hash recorded on the test board. Original header and sysauth copyright notices are retained. Before public release, inspect all upstream file-specific notices (including CSS and JavaScript) and applicable NOTICE files and restore any lost during minification. This classification does not certify third-party provenance.

## S9Revive Noncommercial License 1.0: original S9Revive components

These components are governed by the custom license
defined in [LICENSE](../LICENSE), based on PolyForm
Noncommercial 1.0.0 with mandatory attribution and
original repository reference requirements.

Subject to owner confirmation that these files contain no incompatible third-party material, the following original components are covered:

- `scripts/*.sh` and `setup.sh`, `setup.ps1`, `setup.cmd` (project packaging and installers)
- `tests/**` (original project test scripts and documentation)
- `src/core/etc/*` (project metadata and banner)
- `src/dashboard/usr/**` (project RPC and ACL)
- `src/operation-manager/**` (project background worker)
- `src/storage-manager/**` (project implementation, except upstream build scaffolding or any separately licensed material)
- `src/theme/etc/uci-defaults/30_luci-theme-s9revive` (project registration script, except any upstream material)
- Original project documentation and repository configuration files.

The SDK Makefile uses standard LuCI build scaffolding; applicable upstream rights are not restricted. Linking to, invoking or running alongside OpenWrt does not automatically settle the legal status of all components; confirm independence and ownership before relying on this classification.

## Branding

`src/theme/www/luci-static/s9revive/logo.svg` and `logo_48.png` are treated as project branding, with rights reserved to their owner to the extent owned. Their inclusion permits display as part of permitted use of S9Revive; it does not grant endorsement or independent trademark rights. Confirm the artwork's provenance before release.

## External dependencies

OpenWrt, LuCI, APKs and firmware are not bundled in the source repository. Their individual licenses apply. GPL-2.0 text is included for reference only. If distributing firmware or third-party packages later, assess their source-distribution and notice obligations separately.

## Release gate

Confirm authorship and logo rights; compare adapted files with pinned upstream sources and collect applicable upstream notices; review the existing public-facing contact email before committing. Obtain professional legal review if commercial enforcement is important. Do not represent this mixed-license project as wholly open source.
