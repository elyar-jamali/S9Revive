// Exercise the LuCI rendering logic without a live device or DOM.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync('src/storage-manager/luci-app-s9revive-storage/htdocs/luci-static/resources/view/s9revive/storage.js', 'utf8');
let modal, scheduled;
const ctx = { view:{extend:x=>x}, rpc:{declare:()=>()=>{}}, ui:{showModal:(title,children)=>{modal={title,children};},hideModal:()=>{}}, E:(tag,attrs,children)=>({tag,attrs,children}), clearTimeout:()=>{}, setTimeout:()=>{scheduled=true;return 1;} };
vm.createContext(ctx);
vm.runInContext('(function(){'+source.replace('return view.extend(', 'globalThis.progress = progress; globalThis.sdCard = sdCard; globalThis.nandCard = nandCard; globalThis.parseInventory = parseInventory; return view.extend(')+'})()',ctx);
const state={operation:'wipe',step:1,phase:'running',active:1,step_elapsed:95,details:''};
ctx.progress(state,false);
assert.match(JSON.stringify(modal),/1:35/);
assert.doesNotMatch(JSON.stringify(modal),/"tag":"progress"/);
assert.match(JSON.stringify(modal),/s9revive-format-active/);
assert.match(JSON.stringify(modal),/Do not remove the SD card/);
assert.ok(scheduled);
ctx.progress(state,true);
assert.match(JSON.stringify(modal),/last confirmed/);
assert.doesNotMatch(JSON.stringify(modal),/s9revive-format-active/);
assert.match(JSON.stringify(modal),/Reconnecting/);
ctx.progress({...state,step:4,phase:'done'},false);
assert.doesNotMatch(JSON.stringify(modal),/"tag":"progress"/);
assert.match(JSON.stringify(modal),/completed successfully/);
console.log('Formatting progress rendering checks passed.');

// Extroot usage belongs only to p3, not the physical p2 containing the old overlay.
const raw = {boot:'SD', cards:[], mounts:'/dev/root /rom squashfs ro 0 0\n/dev/mmcblk0p3 /overlay ext4 rw 0 0',
    usage:'Filesystem 1024-blocks Used Available Use% Mounted on\n/dev/root 3072 3072 0 100% /rom\n/dev/mmcblk0p3 7500000 4096 7000000 1% /overlay',
    filesystems:'/dev/mmcblk0p3: UUID="test" TYPE="ext4"'};
const inv=ctx.parseInventory(raw);
const card=ctx.sdCard(raw,{name:'mmcblk0',bytes:'8053063680',layout:'BYT;\n/dev/mmcblk0:8053063680B:sd/mmc:512:512:msdos:SD:;\n1:1048576B:17825791B:16777216B:fat16::boot,lba;\n2:18874368B:127926271B:109051904B:::;\n3:127926272B:8053063679B:7925137408B:ext4::;'},inv.usage,inv.types,inv.mounts);
const rows=card.children[2].children.children;
const systemRow=rows.find(x=>JSON.stringify(x).includes('mmcblk0p2'));
const overlayRow=rows.find(x=>JSON.stringify(x).includes('mmcblk0p3'));
assert.ok(systemRow && overlayRow);
assert.doesNotMatch(JSON.stringify(systemRow),/4\.00 MiB of/);
assert.match(JSON.stringify(overlayRow),/4\.00 MiB of/);
assert.match(JSON.stringify(overlayRow),/Active Overlay/);
ctx.progress({operation:'unmount',step:1,phase:'done',active:0,details:''},false);
assert.match(JSON.stringify(modal),/Safe to remove SD card/);
console.log('SD Extroot attribution and safe-removal rendering passed (mock DOM).');

// UI write protection is distinct from the MTD driver write flag.
const nand = ctx.nandCard({boot:'SD',nand:[{name:'mtd0',label:'pl35x-nand-controller',bytes:'268435456',flags:'0x400'}]}, {}, {});
assert.match(JSON.stringify(nand), /System protected/);
assert.doesNotMatch(JSON.stringify(nand), /Read\/Write/);
const row = nand.children[2].children.children[1];
row.children[0].children[1].attrs.click();
assert.match(JSON.stringify(modal), /MTD access/);
assert.match(JSON.stringify(modal), /Read\/Write/);
assert.match(JSON.stringify(card), /display:block;margin-top:6px/);
console.log('NAND protection label, driver details and SD footer separation passed.');
