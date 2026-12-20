#!/usr/bin/env python3
"""Read-only plan/gate tests with synthetic sysfs, mountinfo and parted output.
No device nodes are used and no real formatting/mounting/reboot commands run.
"""
import os
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT / 'scripts/prepare-extroot.sh').read_text()
with tempfile.TemporaryDirectory(prefix='s9extroot-test-') as name:
    t = Path(name)
    def put(path, text=''):
        f = t / path.lstrip('/')
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(text)
        return f
    # The test changes path lookups and block-device predicates only in a copy.
    # All device-mutation commands are mocked to fail.
    fixture = source.replace('/sys/', str(t / 'sys')+'/').replace('/proc/', str(t / 'proc')+'/')
    fixture = fixture.replace('/dev/mmcblk0', str(t / 'dev/mmcblk0'))
    fixture = fixture.replace('/overlay/upper', str(t / 'overlay/upper'))
    fixture = fixture.replace('[ -b ', '[ -e ')
    script = put('scripts/prepare-extroot.sh', fixture)
    put('scripts/check-platform.sh', 'echo "Mock platform"\n')
    put('src/core/usr/sbin/s9revive-boot-mode', 'echo "$TEST_MODE"\n')
    for key, val in {
        'sys/class/block/mmcblk0p1/start':'2048', 'sys/class/block/mmcblk0p1/size':'32768',
        'sys/class/block/mmcblk0p2/start':'36864', 'sys/class/block/mmcblk0p2/size':'212992',
        'sys/class/block/mmcblk0p2/dev':'179:2', 'sys/block/loop0/loop/backing_file':'/mmcblk0p2',
        'sys/block/loop0/loop/offset':'3145728', 'sys/block/mmcblk0/queue/logical_block_size':'512',
        'sys/block/mmcblk0/device/cid':'00112233', 'sys/block/mmcblk0/size':'15728640',
        'sys/class/mtd/mtd2/name':'rootfs', 'sys/class/mtd/mtd3/name':'rootfs_data',
        'sys/class/block/mtdblock2/dev':'31:2', 'sys/class/block/mtdblock3/dev':'31:3',
    }.items(): put(key,val+'\n')
    put('dev/mmcblk0p1'); put('dev/mmcblk0p2')
    (t/'overlay/upper').mkdir(parents=True)
    put('proc/swaps', 'Filename Type Size Used Priority\n')
    rootmount = 'overlayfs:/overlay / overlay rw,noatime,lowerdir=/,upperdir=/overlay/upper,workdir=/overlay/work 0 0\n'
    rom = '13 24 179:2 / /rom ro,relatime - squashfs /dev/root ro\n'
    loop = '21 24 7:0 / /overlay rw,noatime - f2fs /dev/loop0 rw\n'
    put('proc/mounts', '/dev/loop0 /overlay f2fs rw 0 0\n'+rootmount)
    put('proc/self/mountinfo', rom+loop)
    base = 'BYT;\n/dev/mmcblk0:15728640s:sd/mmc:512:512:msdos:SD:;\n1:2048s:34815s:32768s:fat16::boot,lba;\n2:36864s:249855s:212992s:::;\n'
    put('layout',base)
    put('human','Number Start End Size Type File system Flags\n1 2048s 34815s 32768s primary fat16\n2 36864s 249855s 212992s primary\n')
    for tool, body in {
        'parted': 'case "$*" in *" print") case "$1" in -m) cat "$FIXTURE/layout";; *) cat "$FIXTURE/human";; esac;; *) echo MUTATION >&2; exit 99;; esac',
        'rsync':'[ "$1" = --version ] || exit 99; echo "Capabilities: ACLs, xattrs"',
        'uci': '''case "$*" in
 "changes fstab") exit 0;;
 "show fstab") [ ! -f "$FIXTURE/stale" ] || echo fstab.extroot=mount;;
 "-q get fstab.extroot.target") echo /overlay;;
 "-q get fstab.extroot.enabled") echo 1;;
 "-q get fstab.extroot.uuid") echo old-uuid;;
 "-q get fstab.extroot") [ -f "$FIXTURE/stale" ] || exit 1; echo mount;;
 *) exit 1;;
 esac''',
        'block':'exit 99','partprobe':'exit 99','mkfs.ext4':'exit 99','mount':'exit 99','umount':'exit 99','reboot':'exit 99',
    }.items():
        f=put('bin/'+tool,'#!/bin/sh\n'+body+'\n'); f.chmod(0o755)
    env=os.environ.copy(); env.update(PATH=str(t/'bin')+':'+env['PATH'], FIXTURE=str(t), TEST_MODE='SD')
    def run(*args, ok=True, mode='SD'):
        env['TEST_MODE']=mode
        p=subprocess.run(['sh',str(script),*args],env=env,text=True,capture_output=True,timeout=10)
        assert (p.returncode==0)==ok,(args,p.stdout,p.stderr)
        return p.stdout+p.stderr
    assert 'EXTROOT_REQUIRED' in run('status')
    plan=run('plan'); token=re.search(r'EXTROOT_PLAN ([0-9a-f]{64})',plan).group(1)
    assert 'Plan changed' in run('apply','0'*64,ok=False)
    assert 'PERMANENTLY ERASED' not in plan
    # Inactive, configured Extroot must never be silently replaced.
    put('stale')
    error=run('plan',ok=False)
    assert 'old-uuid' in error and 'No partitions changed' in error
    (t/'stale').unlink()
    # Trailing extra partition is listed explicitly and changes the token.
    put('layout',base+'3:249856s:500000s:250145s:ext4::;\n')
    with (t/'human').open('a') as f: f.write('3 249856s 500000s 250145s primary ext4\n')
    put('dev/mmcblk0p3'); put('sys/class/block/mmcblk0p3/start','249856\n'); put('sys/class/block/mmcblk0p3/size','250145\n'); put('sys/class/block/mmcblk0p3/dev','179:3\n')
    (t/'sys/class/block/mmcblk0p3/holders').mkdir()
    plan2=run('plan'); assert 'PERMANENTLY ERASED' in plan2 and token not in plan2
    assert 'Plan changed' in run('apply',token,ok=False)
    put('proc/self/mountinfo',rom+loop+'28 24 179:3 / /mnt/test rw - ext4 /dev/mmcblk0p3 rw\n')
    assert 'mounted; unmount first' in run('plan',ok=False)
    # Active Extroot must never reach partitioning even with no rsync or layout.
    put('proc/self/mountinfo',rom+'21 24 179:3 / /overlay rw,relatime - ext4 /dev/mmcblk0p3 rw\n')
    put('proc/mounts','/dev/mmcblk0p3 /overlay ext4 rw 0 0\n'+rootmount)
    assert 'EXTROOT_ACTIVE' in run('status')
    assert 'already active' in run('apply',token,ok=False)
    put('proc/self/mountinfo','13 24 31:2 / /rom ro,relatime - squashfs /dev/root ro\n21 24 31:3 / /overlay rw,noatime - jffs2 /dev/mtdblock3 rw\n')
    put('proc/mounts','/dev/mtdblock3 /overlay jffs2 rw 0 0\n'+rootmount)
    assert 'EXTROOT_NOT_REQUIRED' in run('status',mode='NAND')
    assert 'requires SD boot' in run('apply',token,mode='NAND',ok=False)
print('Extroot read-only status, card-bound plan, extra partition warning, mount guard and NAND bypass passed (mock fixtures).')
