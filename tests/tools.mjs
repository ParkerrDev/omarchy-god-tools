import {fileURLToPath} from "node:url";
import test from "node:test";
import assert from "node:assert/strict";
import {execFileSync,spawn} from "node:child_process";
import {existsSync,mkdtempSync,readFileSync,rmSync,renameSync,statSync,writeFileSync} from "node:fs";
import {tmpdir} from "node:os";
import {join} from "node:path";
import {setTimeout as sleep} from "node:timers/promises";
import {createInterface} from "node:readline";
import {runInNewContext} from "node:vm";
import {inflateSync} from "node:zlib";

// A private machine for this file: its own socket, save file and speaker.
const dir=mkdtempSync(join(tmpdir(),"god-tools-"));
const samples=join(dir,"notes.pcm");
writeFileSync(join(dir,"pw-play"),'#!/bin/sh\n/usr/bin/head -c 96000 > "$SAMPLES"\n',{mode:0o700});
Object.assign(process.env,{GODTOOLS_SOCKET:join(process.env.XDG_RUNTIME_DIR||dir,`godtools-test-${process.pid}.sock`),
  GODTOOLS_SAVE:join(dir,"TempleOS.hemu"),GODTOOLS_LOG:join(dir,"log"),SAMPLES:samples,PATH:dir+":"+process.env.PATH});
const ask=(args,input)=>execFileSync(process.execPath,["Engine/Ask.mjs",...args],{input,timeout:60000,encoding:"utf8"});
test.after(async()=>{
  try {ask(["--stop"])} catch {/* already down */}
  for(let i=0;i<1200 && existsSync(process.env.GODTOOLS_SOCKET);i++)await sleep(50);
  rmSync(process.env.GODTOOLS_SOCKET+".lock",{force:true});
  rmSync(dir,{recursive:true,force:true});
});

test("opening the panel or stopping a cold guest leaves it off",()=>{
  assert.equal(ask(["--status"]).trim(),"stopped");
  assert.equal(ask(["--stop"]).trim(),"stopped");
  assert.ok(!existsSync(process.env.GODTOOLS_SOCKET));
  assert.equal(ask(["--start"]).trim(),"idle");
  assert.equal(ask(["--status"]).trim(),"idle");
});

const read=runInNewContext(readFileSync("Reply.js","utf8")+"\nread");
const reply=(text,action="word")=>JSON.stringify({action,text});

test("the panel rejects stale, malformed, oversized and control data",()=>{
  for(const line of ["{","null",reply([]),reply("late","passage"),reply("a\nb"),
    reply("a".repeat(129)),reply("a\x1b")," ".repeat(12501)])
    assert.equal(read(line,"word"),"");
  assert.equal(read(reply("a".repeat(6001),"passage"),"passage"),"");
  assert.equal(read(reply("a","song"),"song"),"");
  const markup='<img src="file:///example">';
  assert.equal(read(reply(markup),"word"),markup);
  const widget=readFileSync("BarWidget.qml","utf8");
  assert.match(widget,/component Label: Text\s*{\s*textFormat: Text.PlainText/);
  assert.match(widget,/Label \{[^{}]*text: root.pending[^{}]*root.result\s*\}/);
  assert.equal(read(reply("Book 3:1\n\nfirst\nline\n3:2 second","passage"),"passage"),
    "Book 3:1\n\nfirst line\n3:2 second");
});

test("a single guest can return a word, a cited passage and another word",()=>{
  const out=ask([],"word\npassage\nword\n").trim().split("\n");
  assert.equal(out.length,3);
  assert.ok(read(out[0],"word"));
  assert.match(read(out[1],"passage"),/^.+\d+:\d+\n\n[\s\S]+/);
  assert.ok(read(out[2],"word"));
});

test("unknown commands cannot be executed as HolyC",()=>{
  assert.throws(()=>execFileSync(process.execPath,["Engine/Ask.mjs"],{
    input:"Beep;\n",stdio:"pipe",timeout:6000
  }),/Unknown tool/);
});

// US keys for a line typed at the TempleOS prompt.
const shifted={"(":"Digit9",")":"Digit0",'"':"Quote",":":"Semicolon"};
const plain={";":"Semicolon",",":"Comma",".":"Period","/":"Slash"," ":"Space","\n":"Enter"};
function Keys(text) {
  let out="";
  for(const ch of text) {
    const upper=/[A-Z]/.test(ch),name=/[a-z]/i.test(ch)?"Key"+ch.toUpperCase():/[0-9]/.test(ch)?"Digit"+ch:shifted[ch]||plain[ch];
    assert.ok(name,"no key for "+ch);
    const shift=upper || ch in shifted;
    if(shift)out+="ShiftLeft 1\n";
    out+=`${name} 1\n${name} 0\n`;
    if(shift)out+="ShiftLeft 0\n";
  }
  return out;
}

test("a file written in TempleOS is kept when the machine stops and starts again",async ()=>{
  const guest=spawn(process.execPath,["Engine/Screen.mjs","desktop"],{timeout:30000,stdio:["pipe","ignore","inherit"]});
  guest.stdin.write("Escape 1\nEscape 0\nEscape 1\nEscape 0\n");
  await sleep(600);
  guest.stdin.write(Keys('FileWrite("C:/Home/Kept.TXT","kept",4);\n'));
  await sleep(1500);
  guest.stdin.end();
  await new Promise(resolve=>guest.on("exit",resolve));
  ask(["--stop"]);
  for(let i=0;i<1200 && existsSync(process.env.GODTOOLS_SOCKET);i++)await sleep(50);
  process.env.HEMU_ROOT=fileURLToPath(new URL("../Runtime/",import.meta.url));
  const {SnapshotOpen}=await import("../Runtime/Apps/HEMU/Kernel/Snapshot.js");
  const {fat32Read}=await import("../Runtime/Apps/HEMU/Kernel/QCow2.js");
  const saved=await SnapshotOpen(readFileSync(process.env.GODTOOLS_SAVE));
  const memory=new WebAssembly.Memory({initial:1});
  const disk=await saved.Restore(memory);
  assert.equal(new TextDecoder().decode(fat32Read(disk,"Home","Kept.TXT")),"kept");
  // Simulate an interrupted older save that left only the previous file.
  renameSync(process.env.GODTOOLS_SAVE,process.env.GODTOOLS_SAVE+".prev");
  assert.ok(JSON.parse(execFileSync(process.execPath,["-e",
    'import("./Engine/Client.mjs").then(c=>c.Request({do:"status"})).then(r=>console.log(JSON.stringify(r)))'],
    {encoding:"utf8",timeout:60000})).restored);
  assert.ok(existsSync(process.env.GODTOOLS_SAVE));
  // A panel can make more sequential requests than the connection cap.
  const words=ask([],"word\n".repeat(30)).trim().split("\n");
  assert.equal(words.length,30);
  assert.ok(words.every(line=>read(line,"word")));
});

// Inspect the guest's indexed VGA bitmap without a window or a real audio stream.
function frame(line) {
  const png=Buffer.from(line,"base64");
  assert.equal(png.readUInt32BE(16),640);
  assert.equal(png.readUInt32BE(20),480);
  const p=png.indexOf("IDAT");
  const data=inflateSync(png.subarray(p+4,p+4+png.readUInt32BE(p-4)));
  assert.equal(data.length,641*480);
  return data;
}

test("Shift+F6 reaches the white canvas and Space draws in red",async t=>{
  const guest=spawn(process.execPath,["Engine/Screen.mjs","doodle"],{
    timeout:30000,stdio:["pipe","pipe","inherit"]
  });
  t.after(()=>guest.kill());
  let ready=false;
  for await(const line of createInterface({input:guest.stdout})) {
    const pixels=frame(line);
    if(!ready && pixels.filter(x=>x===15).length>296000)ready=true;
    if(!ready)continue;
    if(pixels.filter(x=>x===4).length>50) {
      guest.stdin.write("Escape 1\nEscape 0\n");
      await sleep(300);
      return;
    }
    guest.stdin.write("Space 1\nSpace 0\n");
  }
  assert.fail("No strokes appeared");
});

test("F6 and the timing prompts produce speaker samples without using the desktop audio device",async t=>{
  const guest=spawn(process.execPath,["Engine/Screen.mjs","song"],{
    timeout:30000,stdio:["pipe","ignore","inherit"]
  });
  t.after(()=>guest.kill());
  guest.stdin.on("error",()=>{});
  for(let i=0;i<150 && guest.exitCode===null;i++) {
    if(existsSync(samples) && statSync(samples).size===96000) {
      const pcm=readFileSync(samples);
      const levels=new Set(new Int16Array(pcm.buffer,pcm.byteOffset,pcm.length/2));
      assert.ok(levels.has(1300) && levels.has(-1300));
      return;
    }
    guest.stdin.write("Escape 1\nEscape 0\n");
    await sleep(130);
  }
  assert.fail("Song never played");
});
