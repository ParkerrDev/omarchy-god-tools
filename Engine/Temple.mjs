// One HEMU machine: a stock TempleOS 5.03 boot, or a full machine saved
// before in HEMU's snapshot format (the same files TempleOS Web exports).
import {readFileSync} from "node:fs";
import {createHash} from "node:crypto";
import {gunzipSync} from "node:zlib";
import {fileURLToPath} from "node:url";
import {createHemuHost,CpuFaultText} from "../Runtime/Apps/HEMU/Kernel/Host.js";
import {jitImports} from "../Runtime/Apps/HEMU/Kernel/Jit.js";
import {createGuestExec} from "../Runtime/Apps/HEMU/Kernel/GuestExec.js";
import {RamExpand} from "../Runtime/Apps/HEMU/Kernel/Ram.js";
import {KeyQueue} from "../Runtime/Apps/HEMU/Kernel/KeyQueue.js";

const root=new URL("../Runtime/",import.meta.url);
process.env.HEMU_ROOT=fileURLToPath(root);
const [{StockManifestCheck,StockModuleCheck,StockDiskMake},{SnapshotOpen,SnapshotSave}]=await Promise.all([
  import("../Runtime/Apps/HEMU/Kernel/Stock.js"),import("../Runtime/Apps/HEMU/Kernel/Snapshot.js")]);

function Read(name,hash) {
  const bytes=readFileSync(new URL(name,root));
  if(hash && createHash("sha256").update(bytes).digest("hex")!==hash)
    throw Error("Wrong TempleOS capture: "+name);
  return bytes;
}

// saved: a .hemu file's bytes, or nothing for a fresh stock machine.
export async function Temple({present,palette,snd,saved}={}) {
  const old=saved?await SnapshotOpen(saved):null;
  if(saved && !old)throw Error("Not a HEMU machine snapshot");
  if(old && (old.meta.cores!==1 || old.meta.guestPatches.length)) {
    await old.Close();
    throw Error("This snapshot needs TempleOS Web: it is not a one-core HEMU machine");
  }
  const meta=StockManifestCheck(JSON.parse(Read("stock.json"))),cap=meta.captures[0];
  const wasm=old?old.wasm:Read("build/hemu.wasm"),mod=await WebAssembly.compile(wasm);
  if(!old)StockModuleCheck(mod,cap,meta);
  let disk=old?null:await StockDiskMake({raw:gunzipSync(Read(meta.base.file,meta.base.gzipSha256)),
    patch:Read(cap.overlay,cap.overlaySha256)},cap,meta);
  const keys=KeyQueue(),push=keys.Push;
  keys.Push=bytes=>{
    if(keys.Save().queue.length+bytes.length>1024)throw Error("Keyboard queue is full");
    push(bytes);
  };
  const mouse={x:320,y:240,buttons:0};
  let base,inst,gx,ns=16000000,budget=old?old.meta.budget:1000000;
  const host=createHemuHost({present,palette,snd,onText:()=>{},
    ...(old?{heapAbi:old.meta.heapAbi}:{}),
    snapLoad(a,mem){base=a;mem.set(RamExpand(gunzipSync(Read(cap.ram,cap.gzipSha256))),a)},
    diskRead:(...args)=>disk.readInto(...args),diskWrite:(...args)=>disk.writeInto(...args)});
  Object.assign(host.env,jitImports(()=>inst.exports),{
    __host_key:keys.Read,__host_ns:()=>BigInt(ns),__host_budget:()=>BigInt(budget),
    __host_msx:()=>BigInt(mouse.x),__host_msy:()=>BigInt(mouse.y),__host_msb:()=>BigInt(mouse.buttons)});
  inst=await WebAssembly.instantiate(mod,{env:host.env});
  host.attach(inst);
  const ex=inst.exports;
  function Frame(dt=16,cycles=5000000) {
    ns=Math.round(dt*1e6);
    budget=cycles;
    ex.__main();
    const fault=CpuFaultText(ex);
    if(fault)throw Error(fault);
    gx?.tick();
  }
  if(old) {
    const m=old.meta;
    disk=await old.Restore(ex.memory);
    base=m.base;
    host.state.heapPtr=m.heapPtr;
    ex.__sp.value=BigInt(m.sp);
    keys.Restore(m.keyboard);
    Object.assign(mouse,{x:m.pointer.x,y:m.pointer.y,buttons:0});
    if(Number(ex.RamBase?.()??ex.GuestInfo(18n))!==base)throw Error("Snapshot RAM base does not match its engine");
    ex.SnapshotResume();
  } else {
    ex.__rt_init();
    for(let i=0;i<4;i++)Frame(16,1000000);
    ex.KbdRptSet(1n);
  }
  gx=createGuestExec({inst,gBase:base,log:()=>{}});
  const probe=gx.probe();
  if(!probe.ok)throw Error(probe.errors.join("; "));
  if(old)gx.restoreLaunch(old.meta.launch);
  // The whole machine as a gzipped .hemu file. Call between frames only.
  function Save() {
    const meta={cores:1,base,heapPtr:host.state.heapPtr,heapAbi:host.state.heapAbi??0,
      sp:Number(ex.__sp.value),ipiAddr:0,paused:false,rate:30,actualRate:null,repeat:true,
      budget,keyboard:keys.Save(),launch:gx.snapshot(),guestPatches:[],
      pointer:{x:mouse.x,y:mouse.y,b:0,wheel:0,dx:0,dy:0,frameX:mouse.x,frameY:mouse.y,relative:false,reset:false}};
    return SnapshotSave({meta,wasm,memory:ex.memory,disk}).then(buf=>new Uint8Array(buf));
  }
  return {keys,mouse,Frame,Save,gx,restored:!!old};
}
