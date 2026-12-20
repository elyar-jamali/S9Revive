#!/usr/bin/env python3
"""Test staging and action protocol locally, with harmless mock device commands."""
import hashlib
import io
from pathlib import Path
import subprocess
import shutil
import tarfile
import uuid

ROOT = Path(__file__).resolve().parents[1]
SESSION = ROOT / 'scripts/setup-session.sh'

def payload():
    stream = io.BytesIO()
    data = b'#!/bin/sh\ncase "$1" in check) echo "OK mock dependency";; install) echo "S9Revive v0.1.1 installed.";; status) echo "ERROR mock failure"; exit 7;; packages) printf "Downloading 25%%\\rDownloading 100%%\\n"; echo "(1/1) Installing mock"; exit 9;; extroot-status) echo EXTROOT_REQUIRED;; extroot-plan) echo "EXTROOT_PLAN aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";; *) exit 2;; esac\n'
    with tarfile.open(fileobj=stream, mode='w:gz') as archive:
        info = tarfile.TarInfo('scripts/setup-device.sh')
        info.size = len(data)
        archive.addfile(info, io.BytesIO(data))
    return stream.getvalue()

def exercise(digest, commands, expected, bootstrap=False):
    token = uuid.uuid4().hex
    directory = Path('/tmp') / ('s9revive-setup-' + token)
    encoded = ''.join(f'\\0{b:03o}' for b in payload_bytes)
    request = '\n'.join([digest, *[encoded[i:i+2560] for i in range(0,len(encoded),2560)], 'END', *commands]) + '\n'
    if bootstrap:
        shell = [shutil.which('busybox'), 'ash'] if shutil.which('busybox') else ['sh']
        command = 'IFS= read -r boot || exit 1; exec sh -c "$(printf \'%b\' "$boot")" sh ' + token
        request = ''.join(f'\\0{b:03o}' for b in SESSION.read_bytes()) + '\n' + request
        args = shell + ['-c', command]
    else:
        args = ['sh', str(SESSION), token]
    result = subprocess.run(args, input=request, text=True, capture_output=True, timeout=10)
    assert (result.returncode == 0) == expected, result
    assert not directory.exists(), directory
    return result.stdout, token

payload_bytes = payload()
digest = hashlib.sha256(payload_bytes).hexdigest()
out, token = exercise(digest, ['check','install','status','packages luci','extroot-status','extroot-plan','extroot-reboot','bad;command','exit'], True)
for value in ('READY','STAGED','RESULT 0','RESULT 7','RESULT 9','RESULT 1','RESULT 2'):
    assert f'S9REVIVE_{token} {value}' in out, out
assert 'OK mock dependency' in out and 'S9Revive v0.1.1 installed.' in out
assert 'Downloading 25%\nDownloading 100%' in out, out
assert 'EXTROOT_REQUIRED' in out and 'EXTROOT_PLAN ' in out
assert 'No verified Extroot preparation' in out
out, token = exercise(digest, ['check','exit'], True, bootstrap=True)
assert f'S9REVIVE_{token} STAGED' in out and 'OK mock dependency' in out
out, token = exercise('0'*64, ['install'], False)
assert f'S9REVIVE_{token} STAGED' not in out
print('Setup session staging, checksum rejection, result codes and cleanup passed (mock device).')
