# Branding source

LuCI Bootstrap and status resources are based on revision `79920cc1a4160e34d4a784dd217a5196733556eb`. Editable Ucode templates are included under `src/theme/usr/share/ucode/luci/template/themes/s9revive/`. The unified installer validates templates on the target using `ucode -T -c` and deploys text sources. No local upstream working directory is required to build the tar archive.

The theme changes header, footer, authentication styling, menu and CSS; the cache fix adds a package-database timestamp to theme resource URLs. The status dashboard adds hardware and storage presentation. See [license scope](license-scope.md) for Apache-licensed derivatives and notices. Do not use the incremental branding script as the normal release installer.
