'use strict';
'require view';
'require rpc';
'require ui';
'require poll';
var status = rpc.declare({ object: 's9revive.storage', method: 'status' }), config = rpc.declare({ object: 's9revive.storage', method: 'ram_config', params: ['size', 'autostart'] }), stop = rpc.declare({ object: 's9revive.storage', method: 'ram_stop' });
var ramAuto = rpc.declare({ object: 's9revive.storage', method: 'ram_auto', params: ['autostart'] }), sdAction = rpc.declare({ object: 's9revive.storage', method: 'sd_action', params: ['action', 'cid'] });
var operation = rpc.declare({ object: 's9revive.storage', method: 'operation', params: ['action', 'operation', 'size', 'autostart', 'filesystem', 'cid'] });
var pollTimer, lastState;
function formatElapsed(seconds) { seconds = Math.max(0, Number(seconds) || 0); return Math.floor(seconds / 60) + ':' + String(Math.floor(seconds % 60)).padStart(2, '0'); }
function progress(s, disconnected) {
    clearTimeout(pollTimer);
    if (s && s.operation && !s.error)
        lastState = s;
    if (!s || s.error || !s.operation) {
        ui.showModal('Operation error', [E('p', {}, s && s.error || 'No valid backend response'), E('button', { class: 'btn', click: ui.hideModal }, 'Close')]);
        return;
    }
    var titles = { 'create': 'Preparing SD Card', 'wipe': 'Wiping Storage Partition', 'delete': 'Deleting Storage Partition', 'mount': 'Mounting SD Storage', 'unmount': 'Unmounting SD Storage', 'ram-config': 'Creating / Resizing RAM Storage', 'ram-stop': 'Removing RAM Storage' };
    var single = { 'delete': 'Deleting partition', 'mount': 'Mounting storage', 'unmount': 'Unmounting storage', 'ram-config': 'Checking capacity, configuring tmpfs and saving settings', 'ram-stop': 'Unmounting RAM storage and saving settings' };
    var labels = single[s.operation] ? [single[s.operation]] : [s.operation === 'wipe' ? 'Unmounting storage' : 'Creating partition', 'Formatting ' + (s.filesystem === 'fat32' ? 'FAT32' : 'EXT4'), 'Mounting storage and creating directories', 'Saving Auto Mount settings'];
    var unsafe = (s.operation === 'create' && s.step < 2) || (s.operation === 'wipe' && s.step === 1) || s.operation === 'delete' || s.operation === 'ram-stop';
    var children = [E('p', {}, s.operation.indexOf('ram-') === 0 ? 'Device: /storage/ram' : 'Device: /dev/mmcblk0p1')];
    labels.forEach(function (l, i) { children.push(E('p', {}, (i < s.step ? '✓ Done — ' : i === s.step ? (s.phase === 'failed' ? '✗ Failed — ' : s.phase === 'running' ? 'Running — ' : 'Pending — ') : 'Pending — ') + l)); });
    if ((s.operation === 'create' || s.operation === 'wipe') && s.step === 1 && s.phase === 'running') {
        var elapsed = Number(s.step_elapsed) || 0;
        children.push(E('div', { style: 'padding:12px;border:1px solid #dce4e8;border-radius:6px' }, [
            E('p', { 'role': 'status' }, 'Formatting — elapsed ' + formatElapsed(elapsed) + (disconnected ? ' (last confirmed)' : '')),
            E('p', { 'class': disconnected ? 's9revive-format-warning' : 's9revive-format-warning s9revive-format-active', style: 'color:#c62828;font-weight:600' }, 'Depending on the card capacity and speed, formatting may take several minutes. Do not remove the SD card or disconnect power.')
        ]));
    }
    if (s.phase === 'failed' || s.phase === 'interrupted') {
        children.push(E('h4', {}, s.phase === 'failed' ? 'Operation failed' : 'Operation interrupted or running'), E('p', {}, 'Reason: ' + (s.details || 'Backend result unavailable')), E('p', {}, unsafe ? 'Inspect the partition layout and filesystem before continuing. Do not repeat formatting blindly.' : 'Resolve the reported error (check mount availability, active services and free space), then retry.'), E('details', {}, [E('summary', {}, 'Technical details'), E('pre', {}, s.details || 'No output'), E('button', { class: 'btn', click: function () { var t = E('textarea', {}, s.details || 'No output'); document.body.appendChild(t); t.select(); document.execCommand('copy'); t.remove(); } }, 'Copy error details')]));
    }
    children.push(E('div', { style: 'height:9px;background:#dce4e8;border-radius:5px;overflow:hidden' }, E('div', { style: 'height:100%;background:#168a89;width:' + Math.min(100, 100 * s.step / labels.length) + '%' })));
    if (s.phase === 'done')
        children.push(E('p', {}, s.operation === 'unmount' ? 'Safe to remove SD card.' : 'Operation completed successfully.'));
    var buttons = [];
    if (disconnected) {
        children.push(E('p', {}, 'Connection interrupted. The operation may still be running. Reconnecting...'));
        buttons.push(E('button', { class: 'btn', click: refreshOperation }, 'Reconnect'));
    }
    if (!disconnected && s.operation.indexOf('ram-') === 0 && s.phase === 'failed' && !unsafe)
        buttons.push(E('button', { class: 'btn cbi-button-apply', click: function () { return operation('retry', '').then(function (s) { if (s.error)
                return refreshOperation(); progress(s); }).catch(function () { progress(lastState, true); }); } }, 'Retry Failed Step'));
    if (!disconnected && s.operation.indexOf('ram-') === 0 && s.phase === 'ready' && !s.active)
        buttons.push(E('button', { class: 'btn', click: function () { return operation('resume', '').then(function (s) { if (s.error)
                return refreshOperation(); progress(s); }).catch(function () { progress(lastState, true); }); } }, 'Resume Operation'));
    if (!disconnected && (['done', 'failed', 'interrupted'].indexOf(s.phase) >= 0 || (s.phase === 'ready' && !s.active)))
        buttons.push(E('button', { class: 'btn', click: function () { ui.hideModal(); location.reload(); } }, 'Close'));
    children.push(E('div', { style: 'display:flex;gap:8px;justify-content:flex-end' }, buttons));
    ui.showModal(titles[s.operation] || 'Storage operation', children);
    if (disconnected || (s.phase === 'ready' && s.active) || s.phase === 'running')
        pollTimer = setTimeout(refreshOperation, 1000);
}
function refreshOperation() { clearTimeout(pollTimer); return operation('status', '').then(function (s) { if (!s || s.error || !s.operation)
    throw new Error(s && s.error || 'Operation state unavailable'); progress(s); }).catch(function () { if (lastState)
    progress(lastState, true); }); }
function startOperation(op, sz, auto, filesystem, cid) { lastState = { operation: op, step: 0, phase: 'ready', active: 1, details: '' }; return operation('start', op, sz || 0, auto || 0, filesystem || 'ext4', cid || '').then(function (s) { if (s.error)
    return refreshOperation(); progress(s); }).catch(function () { progress(lastState, true); }); }
function toggle(el, call) { el.disabled = true; var value = el.checked; return call.then(function (r) { if (r.code !== 0)
    throw new Error(r.message); }).catch(function (e) { el.checked = !value; ui.addNotification(null, E('p', {}, String(e))); }).finally(function () { el.disabled = false; }); }
function action(label, op, warning) { return E('button', { class: 'btn cbi-button', click: function () { if (warning) {
        ui.showModal(label, [E('p', {}, warning), E('button', { class: 'btn', click: ui.hideModal }, 'Cancel'), E('button', { class: 'btn cbi-button-remove', click: function () { ui.hideModal(); return startOperation(op); } }, 'Confirm')]);
    }
    else
        return startOperation(op); } }, label); }
function size(n) { n = Number(n); return !isFinite(n) ? 'Unknown' : n >= 1073741824 ? (n / 1073741824).toFixed(2) + ' GiB' : (n / 1048576).toFixed(2) + ' MiB'; }
function card(title, children) { return E('div', { style: 'background:var(--background-color-high,#fff);border:1px solid #dce4e8;border-radius:8px;padding:16px;margin:12px 0' }, [E('h3', {}, title)].concat(children)); }
function detailsModal(title, fields) {
    ui.showModal(title, [
        E('table', { class: 'table' }, fields.map(function (f) {
            return E('tr', { class: 'tr' }, [
                E('td', { class: 'td' }, f[0]),
                E('td', { class: 'td' }, String(f[1]))
            ]);
        })),
        E('div', { style: 'display:flex;justify-content:flex-end;margin-top:12px' }, [
            E('button', { type: 'button', class: 'btn', click: ui.hideModal }, 'Close')
        ])
    ]);
}
function partitionBar(parts, sdTotal) {
    // SD partitions get a capacity-relative visual floor. Actual bytes stay unchanged.
    var visibleCount = parts.filter(function (p) { return p.sdPartition; }).length;
    var minimumShare = Math.min(0.035, 0.35 / Math.max(1, visibleCount));
    var floorBytes = Number(sdTotal) > 0 ? Number(sdTotal) * minimumShare : 0;
    return E('div', { style: 'display:flex;gap:2px;width:100%;height:44px;overflow:hidden;border-radius:6px' }, parts.map(function (p, i) {
        return E('button', {
            type: 'button', title: p.name + ' - ' + size(p.bytes),
            'aria-label': p.name + ' - ' + size(p.bytes),
            style: 'flex:' + (p.sdPartition ? Math.max(p.bytes, floorBytes) : p.bytes) + ' 1 0px;min-width:0;min-height:0;height:44px;' +
                'margin:0;padding:0;border:0;border-radius:0;box-sizing:border-box;' +
                'background:' + (p.u && Number.isFinite(p.u.p) ? 'linear-gradient(to right,' + p.dark + ' 0%,' + p.dark + ' ' + Math.max(0, Math.min(100,p.u.p)) + '%,' + p.color + ' ' + Math.max(0, Math.min(100,p.u.p)) + '%,' + p.color + ' 100%)' : p.color) + ';cursor:pointer;' +
                (i < parts.length - 1 ? 'box-shadow:inset -1px 0 rgba(255,255,255,.85);' : ''),
            click: p.show
        });
    }));
}
function usageText(u) {
    if (!u || !Number.isFinite(u.p) || !Number.isFinite(u.used) || !Number.isFinite(u.total))
        return '—';
    return size(u.used) + ' of ' + size(u.total) + ' | Usage: ' + u.p + '%';
}
function partitionTable(parts) {
    var rows = parts.map(function (p) {
        return E('tr', { class: 'tr' }, [
            E('td', { class: 'td' }, [
                E('span', { style: 'display:inline-block;width:12px;height:12px;margin-right:8px;border-radius:3px;background:' + p.color }),
                E('button', { type: 'button', class: 'btn', click: p.show }, p.name)
            ]),
            E('td', { class: 'td' }, p.bytes == null ? '—' : size(p.bytes)),
            E('td', { class: 'td' }, usageText(p.u)),
            E('td', { class: 'td' }, p.fs),
            E('td', { class: 'td' }, p.access)
        ]);
    });
    return E('div', { style: 'overflow-x:auto;margin-top:12px' }, E('table', { class: 'table' }, [
        E('tr', { class: 'tr table-titles' }, ['Partition', 'Capacity', 'Usage', 'Filesystem', 'Access'].map(function (h) {
            return E('th', { class: 'th' }, h);
        }))
    ].concat(rows)));
}
function mountFields(u) {
    return u ? [['Used', size(u.used)], ['Free', size(u.free)], ['Usage', u.p + '%']] : [];
}
function nandCard(s, usage, mounts) {
    var colors = { boot_reserved: '#64748b', boot: '#64748b', uboot: '#64748b', uboot_env: '#64748b',
        kernel: '#477e94', rootfs: '#8b7ab0', rootfs_data: '#53b5af', bbt_reserved: '#94a3b8' };
    var parts = (s.nand || []).filter(function (d) { return Number(d.bytes) > 0; }).map(function (d) {
        var name = d.label === 'pl35x-nand-controller' ? 'Raw NAND' : d.label;
        var dev = '/dev/' + d.name.replace(/^mtd/, 'mtdblock');
        var flags = parseInt(d.flags, 16);
        var mtdAccess = isNaN(flags) ? 'Unknown' : ((flags & 0x400) ? 'Read/Write' : 'Read-only');
        var access = 'System protected';
        var u = s.boot === 'NAND' && usage['/overlay'] && usage['/overlay'].dev === dev &&
            mounts['/overlay'] && mounts['/overlay'].dev === dev ? usage['/overlay'] : null;
        var fs = u ? mounts['/overlay'].fs : (d.label === 'rootfs' && s.boot === 'NAND' ? 'SquashFS' : 'MTD');
        return { name: name, bytes: Number(d.bytes), color: colors[d.label] || '#477e94', fs: fs, access: access, u: u, dark: '#126c6c',
            show: function () {
                detailsModal('Partition Details - ' + name, [
                    ['Device', '/dev/' + d.name], ['Partition', name], ['Capacity', size(d.bytes)], ['Filesystem', fs],
                    ['Access', access], ['MTD access', mtdAccess], ['Page size', d.writesize || 'Unknown'], ['Erase block', d.erasesize || 'Unknown'],
                    ['OOB size', d.oobsize || 'Unknown'], ['ECC strength', d.ecc_strength || 'Unknown'],
                    ['ECC step size', d.ecc_step_size || 'Unknown'], ['Bad blocks', d.bad_blocks || 'Unknown'],
                    ['Corrected bits', d.corrected_bits || 'Unknown'], ['ECC failures', d.ecc_failures || 'Unknown']
                ].concat(mountFields(u)));
            }
        };
    });
    var total = parts.reduce(function (sum, p) { return sum + p.bytes; }, 0);
    if (!parts.length)
        return card('Internal NAND Flash', [E('p', {}, 'NAND inventory unavailable.')]);
    var children = [partitionBar(parts), partitionTable(parts)];
    children.push(E('small', {}, 'Partition sizes are proportional to reported capacity. System NAND partitions cannot be modified here.'));
    return card('Internal NAND Flash - ' + size(total), children);
}
function sdCard(s, d, usage, types, mounts) {
    var total = Number(d.bytes);
    var parts = [];
    var cursor = 0;
    var bad = !Number.isFinite(total) || total <= 0;
    function reserved(bytes) {
        return { name: 'Reserved / alignment', bytes: bytes, color: '#94a3b8', fs: '—', access: 'Protected',
            show: function () { detailsModal('SD Alignment Space', [['Capacity', size(bytes)], ['Status', 'Not listed as a partition']]); } };
    }
    var entries = (d.layout || '').split('\n').slice(2).map(function (line) {
        return line.replace(/;$/, '').split(':');
    }).filter(function (f) { return f.length >= 5; }).map(function (f) {
        return { f: f, start: parseInt(f[1], 10), bytes: parseInt(f[3], 10) };
    }).sort(function (a, b) { return a.start - b.start; });
    entries.forEach(function (entry) {
        var f = entry.f, start = entry.start, bytes = entry.bytes;
        if (!Number.isFinite(start) || !Number.isFinite(bytes) || bytes <= 0 || start < cursor || start + bytes > total) {
            bad = true;
            return;
        }
        if (start > cursor)
            parts.push(reserved(start - cursor));
        cursor = start + bytes;
        var free = f[4] === 'free';
        var dev = '/dev/' + d.name + 'p' + f[0];
        var boot = !free && s.boot === 'SD' && d.name === 'mmcblk0' && f[0] === '1';
        var system = !free && s.boot === 'SD' && d.name === 'mmcblk0' && f[0] === '2';
        var mountpoint = free ? null : Object.keys(mounts).find(function (m) { return mounts[m].dev === dev; });
        var overlay = mounts['/overlay'];
        var activeOverlay = !free && s.boot === 'SD' && overlay && overlay.dev === dev;
        var internalOverlay = system && overlay && overlay.dev === '/dev/loop0';
        var u = free ? null : system ? (internalOverlay ? usage['/overlay'] : null) : activeOverlay ? usage['/overlay'] : (mountpoint ? usage[mountpoint] : null);
        var fs = free ? '—' : system ? 'SquashFS / F2FS' : types[dev] || (mountpoint && mounts[mountpoint].fs) || f[4] || 'Unknown';
        if (fs === 'vfat')
            fs = 'FAT / VFAT';
        var access = free ? 'Unallocated' : (boot || system || activeOverlay) ? 'System protected' : mountpoint ? (mounts[mountpoint].rw ? 'Read/Write' : 'Read-only') : 'Not mounted';
        var name = free ? 'Unallocated' : dev + (boot ? ' (Boot)' : system ? (internalOverlay ? ' (System + Overlay)' : ' (System)') : activeOverlay ? ' (Active Overlay)' : '');
        var color = free ? '#64748b' : boot ? '#477e94' : system ? '#8b7ab0' : '#53b5af';
        parts.push({ name: name, bytes: bytes, sdPartition: !free, color: color, fs: fs, access: access, u: u, dark: system ? '#65448f' : '#126c6c', show: function () {
                detailsModal('SD Partition Details', [['Partition', name], ['Capacity', size(bytes)], ['Start', start + ' B'], ['Filesystem', fs], ['Access', access], ['Mount point', system ? (internalOverlay ? '/rom + /overlay' : '/rom (original overlay inactive)') : activeOverlay ? '/overlay' : (mountpoint || 'Not mounted')]].concat(mountFields(u)));
            } });
    });
    if (!bad && entries.length && cursor < total)
        parts.push(reserved(total - cursor));
    // Hide only small alignment gaps and unallocated space, never real partitions.
    var visibleParts = parts.filter(function (p) { return p.sdPartition || p.bytes > 1048576; });
    var children = bad || !entries.length ? [E('p', {}, 'Partition layout unavailable or unsupported.')] : !visibleParts.length ? [E('p', {}, 'No visible partitions or unallocated regions.')] : [partitionBar(visibleParts, total), partitionTable(visibleParts), E('small', {}, 'Small SD partitions are enlarged for visibility; alignment gaps up to 1 MiB are hidden. The table reports actual capacities.')];
    if (s.boot === 'NAND' && d.name === 'mmcblk0' && d.cid) {
        var dev = '/dev/mmcblk0p1';
        var real = entries.filter(function(e) { return e.f[4] !== 'free'; });
        var mounted = mounts['/storage/sd'] && mounts['/storage/sd'].dev === dev;
        var busy = Object.keys(mounts).some(function(m) { return mounts[m].dev.indexOf('/dev/mmcblk0') === 0 || m === '/storage/sd'; });
        var compatible = !bad && real.length === 1 && real[0].f[0] === '1' && ['ext4','vfat','msdos'].indexOf(types[dev]) >= 0;
        var controls = [];
        if (mounted || (compatible && !busy)) {
            controls.push(E('button', {class:'btn', click:function(){return startOperation(mounted ? 'unmount' : 'mount',0,0,'ext4',d.cid);}}, mounted ? 'Unmount' : 'Mount'));
            var auto = E('input',{type:'checkbox',checked:s.sd_auto === '1' && s.sd_uuid && s.sd_uuid === d.uuid ? 'checked':null});
            auto.addEventListener('change',function(){toggle(auto,sdAction(auto.checked?'auto-on':'auto-off',d.cid));});
            controls.push(E('label',{},[auto,' Auto Mount']));
        }
        if (!busy) {
            controls.push(E('button',{class:'btn cbi-button-remove',click:function(){
                var fs = E('select',{},[E('option',{value:'ext4'},'EXT4'),E('option',{value:'fat32'},'FAT32')]);
                ui.showModal('Format entire SD card',[E('p',{},'All partitions and files on this card will be permanently erased, including any OpenWrt boot system. FAT32 files must be smaller than 4 GiB.'),fs,E('button',{class:'btn',click:ui.hideModal},'Cancel'),E('button',{class:'btn cbi-button-remove',click:function(){ui.hideModal();return startOperation('create',0,1,fs.value,d.cid);}},'Erase and format')]);
            }},'Format SD Card'));
        }
        children.push(E('div',{style:'display:flex;gap:8px;align-items:center;flex-wrap:wrap'},controls));
        children.push(E('small',{},'To transfer files on Windows or Linux, unmount the card before removal. Reinsert it and use Mount (or Auto Mount) to resume access.'));
    } else children.push(E('small',{style:'display:block;margin-top:6px'},'SD management unavailable in this boot mode.'));

    return card('SD Card - ' + size(total), children);
}
function ramCard(s, usage) {
    var r = usage['/storage/ram'];
    var sel = E('select', {'data-s9-ram-size': '1'}, [16, 32, 64, 128].map(function (n) {
        return E('option', { value: n, selected: String(n) === String(s.ram_size || 64) ? 'selected' : null }, n + ' MiB');
    }));
    var auto = E('input', { 'data-s9-ram-auto': '1', type: 'checkbox', checked: s.ram_auto === '1' ? 'checked' : null });
    auto.addEventListener('change', function () { toggle(auto, ramAuto(auto.checked ? 1 : 0)); });
    var children = [
        E('button', { type: 'button', 'aria-label': 'RAM Storage Details', title: 'RAM Storage Details',
            style: 'display:block;width:100%;height:44px;min-height:0;padding:0;margin:0;border:0;border-radius:6px;background:' + (r ? 'linear-gradient(to right,#65448f '+Math.max(0,Math.min(100,r.p))+'%,#9578be '+Math.max(0,Math.min(100,r.p))+'%)' : '#64748b'),
            click: function () { detailsModal('RAM Storage Details', [['Mount point', '/storage/ram'], ['Filesystem', 'tmpfs'], ['Status', r ? 'Mounted' : 'Not mounted'], ['Capacity', r ? size(r.total) : 'Not initialized']].concat(mountFields(r))); }
        }),
        partitionTable([{
            name: 'RAM Storage', bytes: r ? r.total : null,
            color: r ? '#9578be' : '#64748b', fs: 'tmpfs',
            access: r ? 'Mounted' : 'Not initialized', u: r,
            show: function () { detailsModal('RAM Storage Details', [['Mount point', '/storage/ram'], ['Filesystem', 'tmpfs'], ['Status', r ? 'Mounted' : 'Not mounted'], ['Capacity', r ? size(r.total) : 'Not initialized']].concat(mountFields(r))); }
        }]),
        E('p', {}, ['Maximum capacity: ', sel]),
        E('label', {}, [auto, ' Automatically create at boot']),
        E('p', {}, [E('button', { class: 'btn cbi-button cbi-button-apply', click: function () { return startOperation('ram-config', +sel.value, auto.checked ? 1 : 0); } }, r ? 'Apply / Resize' : 'Create RAM Storage'), ' ',
            r ? E('button', { class: 'btn cbi-button cbi-button-remove', click: function () { ui.showModal('Remove RAM Storage', [E('p', {}, 'All RAM storage files will be lost. Stop dependent modules first.'), E('button', { class: 'btn', click: ui.hideModal }, 'Cancel'), E('button', { class: 'btn cbi-button-remove', click: function () { ui.hideModal(); return startOperation('ram-stop'); } }, 'Remove')]); } }, 'Remove') : null]),
        E('small', {}, 'Files are lost after reboot or power loss. Settings are preserved.')
    ];
    return card('RAM Storage' + (r ? ' - ' + size(r.total) : ''), children);
}
function parseInventory(s) {
    var usage = {}, types = {}, mounts = {};
    (s.usage || '').trim().split('\n').slice(1).forEach(function (l) {
        var f = l.trim().split(/\s+/);
        if (f.length >= 6 && Number.isFinite(+f[1]) && Number.isFinite(+f[2]) && Number.isFinite(+f[3]))
            usage[f[5]] = { total: +f[1] * 1024, used: +f[2] * 1024, free: +f[3] * 1024, p: parseInt(f[4], 10), dev: f[0] };
    });
    (s.filesystems || '').split('\n').forEach(function (l) {
        var m = l.match(/^([^:]+):.*?TYPE="([^"]+)"/);
        if (m)
            types[m[1]] = m[2];
    });
    (s.mounts || '').split('\n').forEach(function (l) {
        var f = l.trim().split(/\s+/);
        if (f.length >= 4)
            mounts[f[1]] = { dev: f[0], fs: f[2], rw: f[3].split(',').indexOf('rw') >= 0 };
    });
    return { usage: usage, types: types, mounts: mounts };
}
return view.extend({
    load: function () {
        return operation('status', '').then(function (j) {
            if (j.active || j.phase === 'running')
                return [null, j];
            return status().then(function (s) { return [s, j]; });
        }).catch(function (e) { return [null, { error: String(e) }]; });
    },
    renderInventory: function (data) {
        var s = data[0], job = data[1] || {};
        if (!s || s.error) {
            if (job.operation)
                setTimeout(function () { progress(job); }, 0);
            return E('div', {}, [E('h2', {}, 'Storage Manager'), E('p', {}, (s && s.error) || job.error || 'Storage inventory deferred until operation completes.'), E('button', { class: 'btn', click: function () { location.reload(); } }, 'Reload')]);
        }
        if (job.error)
            ui.addNotification(null, E('p', {}, job.error));
        var inv = parseInventory(s);
        var out = [E('h2', {}, 'Storage Manager'), E('p', {}, 'Boot mode: ' + s.boot), nandCard(s, inv.usage, inv.mounts)];
        (s.cards || []).forEach(function (d) { out.push(sdCard(s, d, inv.usage, inv.types, inv.mounts)); });
        if (!(s.cards || []).length)
            out.push(card('SD Card Storage', [E('p', {}, 'No SD card detected.'), inv.mounts['/storage/sd'] ? E('p', {}, 'An old SD mount is still present. Do not write to this path; inspect the mount before reconnecting.') : null]));
        out.push(ramCard(s, inv.usage));
        if (job.operation && job.phase !== 'done')
            out.splice(2, 0, card('Incomplete storage operation', [
                E('p', {}, job.operation + ' · ' + job.phase),
                E('button', { class: 'btn', click: function () { return progress(job); } }, 'View Details'),
                E('button', { class: 'btn', click: function () { if (window.confirm('Discard operation record only? Storage is not changed.'))
                        return operation('discard', '').then(function (r) { if (r.error)
                            throw new Error(r.error); location.reload(); }).catch(function (e) { ui.addNotification(null, E('p', {}, String(e))); }); } }, 'Discard')
            ]));
        return E('div', {}, out);
    },
    render: function(data) {
        var self = this, current = data;
        var inventory = E('div', {}, [self.renderInventory(data)]);
        var message = E('small', {'role': 'status'}, 'Auto refresh: every 5 seconds');
        var root = E('div', {}, [inventory, message]);
        var busy = false, wasConnected = false;
        function editing() {
            var focused = document.activeElement;
            var select = root.querySelector('[data-s9-ram-size]');
            return document.body.classList.contains('modal-overlay-active') ||
                (focused && root.contains(focused) && /^(INPUT|SELECT|TEXTAREA)$/.test(focused.tagName)) ||
                !!root.querySelector('input:disabled, select:disabled') ||
                (select && current[0] && String(select.value) !== String(current[0].ram_size || 64));
        }
        function refreshInventory() {
            if (!root.isConnected) { if (wasConnected) poll.remove(refreshInventory); return; }
            wasConnected = true;
            if (busy || editing()) return;
            busy = true;
            return self.load().then(function(next) {
                if (!root.isConnected || editing()) return;
                if (!next[0] || next[0].error || (next[1] && next[1].active)) {
                    message.textContent = 'Inventory refresh deferred or unavailable; displayed values may be stale.';
                    return;
                }
                if (JSON.stringify(next) !== JSON.stringify(current)) {
                    inventory.replaceChildren(self.renderInventory(next)); current = next;
                }
                message.textContent = 'Auto refresh: every 5 seconds';
            }).catch(function() {
                message.textContent = 'Refresh failed; displayed values may be stale.';
            }).finally(function(){ busy = false; });
        }
        poll.add(refreshInventory, 5);
        window.addEventListener('pagehide', function(){ poll.remove(refreshInventory); }, {once:true});
        return root;
    },
    handleSaveApply: null, handleSave: null, handleReset: null
});
