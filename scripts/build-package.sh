#!/bin/sh
set -e
cd "$(dirname "$0")/.."
mkdir -p dist
tar -czf dist/s9revive-package-v0.1.0.tar.gz src scripts docs README.md LICENSE NOTICE COMMERCIAL-LICENSE.md CHANGELOG.md LICENSES
