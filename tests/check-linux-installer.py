#!/usr/bin/env python3
"""Host Linux installer smoke test, with mocked SSH, reboot and network probes."""
import os
import subprocess
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='s9-host-test-') as name:
    t=Path(name)
    bindir=t/'bin'; bindir.mkdir()
    mocks={
        'ip':'exit 0',
        'timeout':'exit 0',
        'sleep':'exit 0',
        'ssh-keygen':'printf "%s\\n" "$*" > "$MOCK_ROOT/removed"',
        'ssh':r'''for last do :; done
if [ "$last" = true ]; then
 echo 'WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!' >&2
 exit 255
fi
printf '%s\n' "$*" >> "$MOCK_ROOT/connections"
id=${last##* }; marker=S9REVIVE_$id
IFS= read -r line || exit 1
printf '%s READY\n' "$marker"
IFS= read -r line || exit 1
while IFS= read -r line; do [ "$line" != END ] || break; done
printf '%s STAGED\n' "$marker"
while IFS= read -r line; do
 case "$line" in
 check) echo 'OK All dependencies available.';;
 extroot-status) if [ -f "$MOCK_ROOT/active" ]; then echo EXTROOT_ACTIVE; else echo EXTROOT_REQUIRED; fi;;
 extroot-plan) echo 'EXTROOT_PLAN aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';;
 'extroot-apply '*) [ "$line" = 'extroot-apply aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' ] || exit 3; echo 'EXTROOT_PREPARED';;
 extroot-reboot) : > "$MOCK_ROOT/active"; printf '%s RESULT 0\n' "$marker"; exit 0;;
 install) [ -f "$MOCK_ROOT/active" ] || exit 4; echo 'S9Revive v0.2.0 installed.';;
 exit) printf '%s RESULT 0\n' "$marker"; exit 0;;
 *) exit 5;;
 esac
 printf '%s RESULT 0\n' "$marker"
done'''
    }
    for tool,body in mocks.items():
        p=bindir/tool;p.write_text('#!/bin/sh\n'+body+'\n');p.chmod(0o755)
    env=os.environ.copy();env.update(PATH=str(bindir)+':'+env['PATH'],MOCK_ROOT=str(t),NO_COLOR='1')
    for rejected in ('no', '', 'invalid'):
        p=subprocess.run(['sh','setup.sh'],cwd=ROOT,input='m\n192.168.137.2\n\n'+rejected+'\n',text=True,capture_output=True,env=env,timeout=10)
        assert p.returncode==0 and 'Setup cancelled' in p.stdout,(p.returncode,p.stdout,p.stderr)
        assert not (t/'removed').exists() and not (t/'connections').exists()
    p=subprocess.run(['sh','setup.sh'],cwd=ROOT,input='m\n192.168.137.2\n\nyes\n\n3\ny\ny\ny\n\n0\n',text=True,capture_output=True,env=env,timeout=30)
    assert p.returncode==0,(p.returncode,p.stdout,p.stderr)
    assert 'Installation completed.' in p.stdout,p.stdout
    assert '[yes/no]' in p.stdout
    assert 'First-time SD preparation required' in p.stdout
    assert '[4] Installed version' in p.stdout and '[5] Web address' in p.stdout
    assert '[4] Prepare SD Extroot' not in p.stdout
    assert (t/'removed').read_text().strip()=='-R 192.168.137.2'
    sessions=(t/'connections').read_text().splitlines();assert len(sessions)==2,sessions
    assert 'StrictHostKeyChecking=ask' in sessions[0] and 'StrictHostKeyChecking=yes' in sessions[1],sessions
print('Linux host menu, explicit host-key replacement, reboot/reconnect and Extroot install gate passed (mock SSH).')
