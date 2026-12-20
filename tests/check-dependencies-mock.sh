#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mock=$(mktemp -d)
trap 'rm -rf "$mock"' EXIT
cat > "$mock/apk" <<'MOCK'
#!/bin/sh
[ "$1" = --no-network ] || exit 99
shift
[ "$1" = info ] && [ "$2" = -e ] || exit 99
[ "$3" != parted ] && [ "$3" != e2fsprogs ] && [ "$3" != dosfstools ]
MOCK
chmod +x "$mock/apk"
rc=0
PATH="$mock:$PATH" sh scripts/check-dependencies.sh > "$mock/result" || rc=$?
[ "$rc" = 1 ]
grep -qx 'MISSING parted' "$mock/result"
grep -qx 'MISSING e2fsprogs' "$mock/result"
grep -qx 'MISSING dosfstools' "$mock/result"
grep -qx 'Install manually: apk add parted e2fsprogs dosfstools' "$mock/result"
echo 'Missing-dependency check passed (mock APK).'
