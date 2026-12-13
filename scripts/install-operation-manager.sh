#!/bin/sh
set -e
cd "$(dirname "$0")/.."
[ ! -d /tmp/s9revive/operations/lock ] && [ ! -d /tmp/s9revive-storage.lock ] || { echo 'Storage operation active or stale lock; inspect before installing'; exit 1; }
f=src/operation-manager/root/usr/sbin/s9revive-operation
sh -n "$f"
cp "$f" /usr/sbin/s9revive-operation
chmod 755 /usr/sbin/s9revive-operation
