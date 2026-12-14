#!/bin/sh
# Compatibility entry point; package installation is now a user action.
cd "$(dirname "$0")/.." || exit 1
. scripts/check-platform.sh
exec sh scripts/check-dependencies.sh
