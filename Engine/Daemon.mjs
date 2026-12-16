// The one TempleOS of God Tools. It stays up out of sight, idle until asked,
// and keeps the whole machine (RAM, devices and C: disk) in a .hemu file:
// saved when it stops, when its window closes and every ten minutes of use.
import fs from "node:fs";
import net from "node:net";
import {Lock,Store,Recover} from "./Storage.mjs";
import {Serial,Session} from "./Protocol.mjs";
import {spawn} from "node:child_process";
import {crc32,deflateSync} from "node:zlib";
import {Temple} from "./Temple.mjs";
import {KEY,KeyBytes} from "../Runtime/src/runtime/keyboard.js";
import {SOCKET,SAVE} from "./Paths.mjs";

const say=words=>process.stderr.write(`god-tools: ${words}\n`);
const ORACLE=fs.readFileSync(new URL("Oracle.HC",import.meta.url),"ascii");
const ORACLE_REV=Number(/oracle_rev=(\d+)/.exec(ORACLE)[1]);
const AUTOSAVE_MS=10*60*1000;
Lock(SAVE);
Lock(SOCKET);

// Indexed VGA frames keep the pipe small, even at the native resolution.
const colors=Buffer.alloc(48),rows=Buffer.alloc(641*480);
let latest=null,last=null;
function Chunk(tag,bytes) {
  const block=Buffer.alloc(12+bytes.length);
  block.writeUInt32BE(bytes.length);
  block.write(tag,4);
  bytes.copy(block,8);
  block.writeUInt32BE(crc32(block.subarray(4,-4)),block.length-4);
  return block;
}
const header=Buffer.from("89504e470d0a1a0a","hex");
const dimensions=Chunk("IHDR",Buffer.from("00000280000001e00803000000","hex"));
const end=Chunk("IEND",Buffer.alloc(0));
const viewers=new Set();
function Draw(force) {
  if(!latest)return;
  const hash=crc32(latest,crc32(colors));
  if(hash===last && !force)return;
  for(let y=0;y<480;y++)rows.set(latest.subarray(640*y,640*y+640),641*y+1);
  const line=Buffer.concat([header,dimensions,Chunk("PLTE",colors),
    Chunk("IDAT",deflateSync(rows,{level:2})),end]).toString("base64")+"\n";
  for(const v of viewers)
    if(!v.writableNeedDrain)v.write(line);
  last=hash;
}

// Open PipeWire on the first speaker note. The oscillator follows the PIT.
let audio=null,phase=0,hz=0,silence=0;
function Sound(ms) {
  if(audio===false || (!hz && !audio))return;
  silence=hz?0:silence+ms;
  if(silence>300 || !viewers.size) {
    audio.stdin.end();
    audio=null;
    return;
  }
  if(!audio) {
    audio=spawn("pw-play",["--raw","--format=s16","--channels=1","--rate=48000","--latency=45ms","-"]);
    const player=audio;
    function stop(){if(audio===player)audio=false}
    player.on("error",stop);
    player.on("exit",stop);
    audio.stdin.on("error",()=>{});
    audio.stderr.resume();
  }
  if(!audio.stdin.writable || audio.stdin.writableNeedDrain)return;
  const pcm=new Int16Array(Math.round(ms*48));
  for(let i=0;hz && i<pcm.length;i++) {
    pcm[i]=phase<0.5?1300:-1300;
    phase=(phase+hz/48000)%1;
  }
  audio.stdin.write(pcm);
}

async function Boot() {
  const hooks={present(a,w,h,b){latest=b.subarray(a,a+w*h)},
    palette(i,rgb){colors.writeUIntBE(rgb,i*3,3)},snd:{tone(f){hz=Number(f)}}};
  const restored=await Recover(SAVE,saved=>Temple({...hooks,saved}),say);
  if(restored)return restored;
  const os=await Temple(hooks);
  // Decline the tour once, on the very first boot.
  os.keys.Push([KEY.KeyN,KEY.KeyN|128]);
  // Let its startup file finish, so the first keys reach a command line.
  const terms=()=>os.gx.taskRing().map(t=>os.gx.taskInfo(t)).filter(t=>t.name==="Unnamed Task");
  for(let i=0;i<1200 && (i<30 || !terms().every(t=>t.atPrompt && t.idle));i++)
    os.Frame(16,1500000);
  say("booted a new TempleOS");
  return os;
}

const os=await Boot();
let wake=null,busy=0,dirty=!os.restored,ticks=[],saving=null,stopping=false;
const Wake=()=>{const w=wake;wake=null;w?.()};
const NextFrame=()=>new Promise(resolve=>{ticks.push(resolve);Wake()});
async function Frames(n) {for(let i=0;i<n;i++)await NextFrame()}

// Frames run only while a window shows the machine or a request waits on it.
async function Loop() {
  let then=performance.now();
  for(;;) {
    if(!viewers.size && !ticks.length) {
      await new Promise(resolve=>{wake=resolve});
      then=performance.now();
    }
    const now=performance.now(),dt=Math.max(1,Math.min(100,now-then));
    then=now;
    os.Frame(busy || !viewers.size?16:dt,1500000);
    for(const resolve of ticks.splice(0))resolve();
    dirty=true;
    if(viewers.size) {Draw(false);Sound(dt)}
    if(busy || !viewers.size)await new Promise(setImmediate);
    else await new Promise(resolve=>setTimeout(resolve,Math.max(1,16-(performance.now()-now))));
  }
}

async function Exec(src) {
  const id=os.gx.exec({src,target:"adam",name:"God Tools"});
  busy++;
  try {
    for(let i=0;i<3200;i++) {
      await NextFrame();
      const state=os.gx.status(id);
      if(state?.state==="done")return;
      if(["error","failed"].includes(state?.state))throw Error(state.msg||JSON.stringify(state));
    }
    throw Error("TempleOS did not answer");
  } finally {busy--}
}

// One request at a time: they share the reply buffer in TempleOS.
const Queue=Serial();

async function OracleReady() {
  const at=os.gx.varFind("oracle_rev");
  if(at && Number(os.gx.rd64(at))>=ORACLE_REV)return;
  await Exec(ORACLE);
}
function Clean(raw) {
  return raw.replace(/[^\n\x20-\x7e]/g,"").replace(/ +\n/g,"\n").replace(/\n{3,}/g,"\n\n").trim();
}
async function Ask(lines,at) {
  await OracleReady();
  const now=()=>process.hrtime.bigint();
  const times=[at??now(),now(),now()].map(t=>BigInt.asUintN(63,t));
  const out=os.gx.scratch.base+0x300000;
  os.gx.wr64(out,0);
  await Exec(`Oracle(${out},${lines},${times.join(",")});`);
  const bytes=os.gx.rdBytes(out,6001),stop=bytes.indexOf(0);
  const text=Clean(Buffer.from(bytes.subarray(0,stop<0?6000:stop)).toString("latin1"));
  if(!text)throw Error("TempleOS gave no answer");
  return text;
}

// The keys TempleOS's own God tools are on. They go to this machine only.
async function Tool(tool) {
  const tap=k=>[k,k|128];
  if(tool==="song")os.keys.Push(tap(KEY.F6));
  else if(tool==="doodle") {
    const before=new Set(os.gx.taskRing());
    os.keys.Push([KEY.ShiftLeft,...tap(KEY.F6),KEY.ShiftLeft|128]);
    // The intro is a popup task of its own. A busy TempleOS takes a while to
    // open it, and keys sent before then would land somewhere else.
    for(let i=0;;i++) {
      if(i===900)return;
      await NextFrame();
      if(os.gx.taskRing().some(t=>!before.has(t) && os.gx.taskInfo(t).awaitingMsg))break;
    }
    // The first selection is a help link. Tab selects OKAY on the intro.
    await Frames(2);
    os.keys.Push(tap(KEY.Tab));
    await Frames(4);
    os.keys.Push(tap(KEY.Escape));
  }
}

async function Save() {
  if(saving)return saving;
  saving=(async()=>{
    for(let tries=0;tries<50;tries++) {
      try {
        const bytes=await Queue(()=>os.Save(),true);
        Store(SAVE,bytes);
        dirty=false;
        say(`saved ${(bytes.length/1048576).toFixed(0)} MB`);
        return;
      } catch(error) {
        // A guest command still running cannot be cut in two. Try again soon.
        if(!/Wait for the current guest command/.test(error.message))throw error;
        await Frames(4);
      }
    }
    throw Error("TempleOS stayed busy, so it was not saved");
  })().finally(()=>{saving=null});
  return saving;
}

async function Stop(why) {
  if(stopping)return;
  stopping=true;
  say(why);
  clearTimeout(closed);
  for(const v of viewers)v.destroy();
  try {
    await Queue.idle();
    if(saving)await saving;
    if(dirty)await Save();
  } catch(error) {
    say("save failed: "+error.message);
    process.exit(1);
  }
  fs.rmSync(SOCKET,{force:true});
  process.exit(0);
}

function Input(line) {
  if(line==="release") {os.keys.Release();os.mouse.buttons=0;return}
  const [name,value,b,c]=line.split(" ");
  if(name==="mouse") {
    const [x,y,buttons]=[value,b,c].map(Number);
    if(x>=0 && x<640 && y>=0 && y<480 && buttons>=0 && buttons<=3)
      Object.assign(os.mouse,{x:Math.floor(x),y:Math.floor(y),buttons:Math.floor(buttons)});
  } else {
    const k=Object.hasOwn(KEY,name)?KEY[name]:(Number(name)>0 && Number(name)<=88?Number(name):0);
    if(k)os.keys.Push(KeyBytes(k,value==="1"));
  }
}

let closed=null;
function View(client,tool) {
  if(stopping || viewers.size>=4)throw Error("Too many viewers");
  viewers.add(client);
  clearTimeout(closed);
  Draw(true);
  Wake();
  Queue(()=>Tool(tool)).catch(error=>{say(tool+": "+error.message);client.destroy()});
  client.on("close",()=>{
    lastUse=Date.now();
    viewers.delete(client);
    if(viewers.size)return;
    os.keys.Release();
    os.mouse.buttons=0;
    if(audio) {audio.stdin.end();audio=null}
    if(stopping)return;
    closed=setTimeout(()=>Save().catch(error=>say("save failed: "+error.message)),1000);
  });
}

// A guest launched from the bar has no login service to clean it up.
let lastUse=Date.now();
setInterval(()=>{
  if(viewers.size || busy || ticks.length)lastUse=Date.now();
  else if(Date.now()-lastUse>15*60*1000)void Stop("idle");
},60000).unref();

async function Answer(sent) {
  if(stopping)throw Error("TempleOS is stopping");
  const what=sent.do??sent.ask;
  if(what!=="status")lastUse=Date.now();
  if(what==="word" || what==="passage") {
    const lines=what==="word"?0:sent.lines??8;
    if(!Number.isInteger(lines) || lines<0 || lines>40)throw Error("A passage is 1 to 40 lines");
    const at=typeof sent.at==="string" && /^[0-9]{1,20}$/.test(sent.at)?BigInt(sent.at):undefined;
    return {text:await Queue(()=>Ask(lines,at))};
  }
  if(what==="tool" && ["song","doodle","desktop"].includes(sent.tool)) {await Queue(()=>Tool(sent.tool));return {}}
  if(what==="status")return {text:viewers.size?"shown":"idle",restored:os.restored,saved:fs.existsSync(SAVE)};
  if(what==="save") {await Save();return {}}
  if(what==="stop") {setImmediate(()=>Stop("asked to stop"));return {}}
  throw Error("There is no such request");
}

function Serve() {
  fs.rmSync(SOCKET,{force:true});
  const server=net.createServer(client=>{
    if(stopping)return client.destroy();
    Session(client,{view:View,input:Input,answer:Answer});
  });
  server.maxConnections=24;
  server.listen(SOCKET,()=>{fs.chmodSync(SOCKET,0o600);say("listening at "+SOCKET)});
  server.on("error",error=>{say(error.message);process.exit(1)});
}

for(const signal of ["SIGTERM","SIGINT","SIGHUP"])
  process.on(signal,()=>Stop("stopping on "+signal));
setInterval(()=>{if(dirty)Save().catch(error=>say("save failed: "+error.message))},AUTOSAVE_MS).unref();
Loop().catch(error=>{say("TempleOS stopped: "+error.message);process.exit(1)});
// Parse the Bible before taking requests: Adam is busy while it does, and
// popups such as the doodle's wait on Adam.
try {
  await OracleReady();
  await Exec("if (!oracle_bible) OracleBible;");
} catch(error) {say("the oracle is not ready: "+error.message)}
Serve();
