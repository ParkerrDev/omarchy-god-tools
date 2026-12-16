// Reach the background TempleOS, starting it when it is not up.
import {fileURLToPath} from "node:url";
import net from "node:net";
import fs from "node:fs";
import path from "node:path";
import {spawn} from "node:child_process";
import {setTimeout as sleep} from "node:timers/promises";
import {SOCKET} from "./Paths.mjs";

function Open() {
  return new Promise((resolve,reject)=>{
    const client=net.createConnection(SOCKET);
    client.once("connect",()=>resolve(client));
    client.once("error",reject);
  });
}

// Start the guest only for a request that needs it.
function Start() {
  const log=process.env.GODTOOLS_LOG||path.join(path.dirname(SOCKET),"godtools.log");
  const out=fs.openSync(log,"a",0o600);
  spawn(process.execPath,[fileURLToPath(new URL("Daemon.mjs",import.meta.url))],
    {detached:true,stdio:["ignore",out,out]}).unref();
  fs.closeSync(out);
}

export async function Connect() {
  try {return await Open()} catch(error) {
    if(!["ENOENT","ECONNREFUSED"].includes(error.code))throw error;
  }
  Start();
  for(let i=0;i<600;i++) {
    await sleep(50);
    try {return await Open()} catch {/* still booting */}
  }
  throw Error("TempleOS did not start. Check godtools.log beside the socket.");
}

export async function Request(sent, {start=true}={}) {
  let client;
  try {client=start?await Connect():await Open()} catch(error) {
    if(!start && ["ENOENT","ECONNREFUSED"].includes(error.code))return {text:"stopped"};
    throw error;
  }
  return new Promise((resolve,reject)=>{
    const replyBuffer=Buffer.alloc(32768);
    let length=0;
    client.setTimeout(30000,()=>client.destroy(Error("TempleOS did not answer")));
    client.on("data",chunk=>{
      if(chunk.length>replyBuffer.length-length)return client.destroy(Error("Reply too long"));
      length+=chunk.copy(replyBuffer,length);
    });
    client.on("error",reject);
    client.on("end",()=>{
      let reply=null;
      try {reply=JSON.parse(replyBuffer.toString("utf8",0,length))} catch {/* said below */}
      if(!reply)reject(Error("TempleOS sent no answer"));
      else if(!reply.ok)reject(Error(reply.text||"TempleOS refused"));
      else resolve(reply);
    });
    client.write(JSON.stringify(sent)+"\n");
  });
}
