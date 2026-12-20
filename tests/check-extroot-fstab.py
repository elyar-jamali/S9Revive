#!/usr/bin/env python3
"""Exercise fstab generation and read-back guards with a mock UCI reader."""
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UUID = 'bb18ac7f-6341-4682-8bd6-30c3ccc6ac44'
BASE = "config mount\n\toption target '/overlay'\n\toption enabled '0'\n"
with tempfile.TemporaryDirectory() as name:
    t = Path(name)
    (t / 'config').mkdir()
    (t / 'delta').mkdir()
    fstab = t / 'config/fstab'
    fstab.write_text(BASE)
    uci = t / 'uci'
    uci.write_text("""#!/usr/bin/env python3
import sys, shlex
from pathlib import Path
args = sys.argv[1:]
assert args[-2] == 'get'
key = args[-1]
values = {}
active = False
for line in (Path(args[args.index('-c') + 1]) / 'fstab').read_text().splitlines():
    fields = shlex.split(line)
    if not fields:
        continue
    if fields[0] == 'config':
        active = fields[1:] == ['mount', 'extroot']
        if active:
            values['fstab.extroot'] = 'mount'
    elif active and fields[0] == 'option':
        values['fstab.extroot.' + fields[1]] = fields[2]
if key not in values:
    sys.exit(1)
print(values[key])
""")
    uci.chmod(0o755)
    env = dict(os.environ, PATH=str(t) + ':' + os.environ['PATH'])
    def run(command, uuid=UUID):
        return subprocess.run(['sh', '-c', '. scripts/extroot-fstab.sh; ' + command,
                               'sh', str(fstab), str(t / 'config'), str(t / 'delta'), uuid],
                              cwd=ROOT, env=env, capture_output=True)
    verify = 'extroot_fstab_verify "$2" "$3" "$4"'
    append = 'extroot_fstab_append "$1" "$4"'
    assert run(verify).returncode != 0
    assert run(append, "not-a-uuid").returncode != 0
    assert fstab.read_text() == BASE
    assert run(append).returncode == 0
    assert fstab.read_text().startswith(BASE)
    assert run(verify).returncode == 0
    assert run(verify, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa').returncode != 0
    fstab.write_text(fstab.read_text().replace("option enabled '1'", "option enabled '0'"))
    assert run(verify).returncode != 0
print('Extroot fstab generation, UUID validation and read-back failure guards passed (mock UCI).')
