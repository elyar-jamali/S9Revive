#!/bin/sh
set -e
cd "$(dirname "$0")/.."
version=$(sed -n 's/^[[:space:]]*"version": "\([0-9.]*\)".*/\1/p' src/core/etc/s9revive-release)
printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'
mkdir -p dist
file=s9revive-v$version.tar.gz
tar -czf "dist/$file" src scripts docs assets README.md LICENSE NOTICE COMMERCIAL-LICENSE.md CHANGELOG.md LICENSES setup.sh setup.ps1 setup.cmd tests
(cd dist && sha256sum "$file" > SHA256SUMS.txt)
