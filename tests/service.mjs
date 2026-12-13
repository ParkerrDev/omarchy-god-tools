import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {EventEmitter} from "node:events";
import {Lines,Serial,Session} from "../Engine/Protocol.mjs";
import {Lock,Recover,Store} from "../Engine/Storage.mjs";
import {RuntimeDir} from "../Engine/Paths.mjs";

function folder(t) {
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),"god-storage-"));
  t.after(()=>fs.rmSync(dir,{recursive:true,force:true}));
  return dir;
}

test("framing counts bytes across chunks and resets per line",()=>{
  const seen=[];
  const write=Lines(text=>seen.push(text),4);
  write(Buffer.from("ab"));
  write(Buffer.from("cd\néé\n"));
  assert.deepEqual(seen,["abcd","éé"]);
  assert.throws(()=>write(Buffer.from("ééa\n")),/too long/);
  assert.throws(()=>Lines(()=>true,4)(Buffer.from("abcde")),/too long/);
});

test("an idle request expires and the same byte limit applies after a viewer attaches",()=>{
  function socket() {
    return Object.assign(new EventEmitter(),{
      setTimeout(ms,fn){this.timeout=ms;if(fn)this.expire=fn},
      destroy(){this.closed=true}
    });
  }
  const client=socket(),idle=socket(),events=[];
  Session(idle,{});
  assert.equal(idle.timeout,5000);
  idle.expire();
  assert.ok(idle.closed);
  Session(client,{view:()=>{},input:line=>events.push(line)});
  client.emit("data",Buffer.from('{"do":"view","tool":"desktop"}\nrelease\n'));
  assert.equal(client.timeout,0);
  client.emit("data",Buffer.alloc(512,65));
  client.emit("data",Buffer.from("x\n"));
  assert.ok(client.closed);
  assert.deepEqual(events,["release"]);
});

test("the queue reserves space for a save and releases completed slots",async()=>{
  const run=Serial(1),log=[];
  const first=run(()=>log.push("word"));
  const full=assert.rejects(run(()=>log.push("extra")),/busy/);
  const save=run(()=>log.push("save"),true);
  await Promise.all([first,full,save]);
  await run(()=>log.push("passage"));
  assert.deepEqual(log,["word","save","passage"]);
});

test("an absent or shared runtime directory falls back to a private directory",t=>{
  const dir=folder(t);
  assert.equal(RuntimeDir(dir,dir),dir);
  const fallback=RuntimeDir(undefined,dir);
  assert.equal(fs.statSync(fallback).mode&0o777,0o700);
  const shared=path.join(dir,"shared");
  fs.mkdirSync(shared);
  fs.chmodSync(shared,0o755);
  assert.equal(RuntimeDir(shared,dir),fallback);
});

test("the writer retains its lock across snapshot replacements",t=>{
  const file=path.join(folder(t),"guest"),fd=Lock(file);
  Store(file,"a");Store(file,"b");
  assert.throws(()=>Lock(file),/owns/);
  fs.closeSync(fd);
  fs.closeSync(Lock(file));
  assert.equal(fs.readFileSync(file,"utf8"),"b");
  assert.equal(fs.readFileSync(file+".prev","utf8"),"a");
});

test("startup repairs a missing or unreadable primary from the previous snapshot",async t=>{
  const file=path.join(folder(t),"guest");
  const open=async bytes=>{assert.equal(bytes.toString(),"saved");return "ok"};
  fs.writeFileSync(file+".prev","saved");
  for(const damaged of [false,true]){
    if(damaged)fs.writeFileSync(file,"broken");
    assert.equal(await Recover(file,open,()=>{}),"ok");
    assert.equal(fs.readFileSync(file,"utf8"),"saved");
    assert.equal(fs.readFileSync(file+".prev","utf8"),"saved");
  }
  assert.equal(fs.readFileSync(file+".broken","utf8"),"broken");
});
