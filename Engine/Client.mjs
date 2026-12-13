// Reach the background TempleOS, starting it when it is not up.
import {fileURLToPath} from "node:url";
import net from "node:net";
import fs from "node:fs";
import path from "node:path";
import {spawn,spawnSync} from "node:child_process";
import {setTimeout as sleep} from "node:timers/promises";
import {SOCKET,UNIT} from "./Paths.mjs";

function Open() {
  return new Promise((resolve,reject)=>{
    const client=net.createConnection(SOCKET);
    client.once("connect",()=>resolve(client));
    client.once("error",reject);
  });
}

// systemd keeps the installed machine. A checkout or a test runs its own.
function Start() {
  if(!process.env.GODTOOLS_SOCKET &&
      spawnSync("systemctl",["--user","start",UNIT],{stdio:"ignore"}).status===0)return;
  const log=process.env.GODTOOLS_LOG||path.join(path.dirname(SOCKET),"godtools.log");
  const out=fs.openSync(log,"a");
  spawn(process.execPath,[fileURLToPath(new URL("Daemon.mjs",import.meta.url))],
    {detached:true,stdio:["ignore",out,out]}).unref();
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
  throw Error("TempleOS did not start. See journalctl --user -u "+UNIT);
}

export async function Request(sent) {
  const client=await Connect();
  return new Promise((resolve,reject)=>{
    let got="";
    client.setEncoding("utf8");
    client.on("data",chunk=>{got+=chunk});
    client.on("error",reject);
    client.on("end",()=>{
      let reply=null;
      try {reply=JSON.parse(got)} catch {/* said below */}
      if(!reply)reject(Error("TempleOS sent no answer"));
      else if(!reply.ok)reject(Error(reply.text||"TempleOS refused"));
      else resolve(reply);
    });
    client.write(JSON.stringify(sent)+"\n");
  });
}
