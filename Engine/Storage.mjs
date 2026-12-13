import fs from "node:fs";
import path from "node:path";
import {spawnSync} from "node:child_process";

// flock operates on the inherited open file description. Keep our descriptor
// open for the daemon's lifetime, even while booting or replacing a snapshot.
export function Lock(file) {
  fs.mkdirSync(path.dirname(file),{recursive:true,mode:0o700});
  const fd=fs.openSync(file+".lock","a",0o600);
  const result=spawnSync("flock",["-n","3"],{stdio:["ignore","ignore","inherit",fd]});
  if(result.status===0)return fd;
  fs.closeSync(fd);
  throw result.error||Error("Another God Tools process owns "+file);
}

function FlushDir(file) {
  const dir=fs.openSync(path.dirname(file),"r");
  try {fs.fsyncSync(dir)} finally {fs.closeSync(dir)}
}

export function Store(file,bytes) {
  const tmp=file+".new",backup=file+".prev",link=backup+".new";
  fs.rmSync(tmp,{force:true});
  fs.writeFileSync(tmp,bytes,{flag:"wx",mode:0o600,flush:true});
  if(fs.existsSync(file)) {
    // Keep the primary name in place until rename commits the complete file.
    fs.rmSync(link,{force:true});
    fs.linkSync(file,link);
    fs.renameSync(link,backup);
    FlushDir(file);
  }
  fs.renameSync(tmp,file);
  FlushDir(file);
}

export async function Recover(file,open,say) {
  for(const candidate of [file,file+".prev"]) {
    if(!fs.existsSync(candidate))continue;
    const bytes=fs.readFileSync(candidate);
    let machine;
    try {machine=await open(bytes)} catch(error) {
      const aside=candidate+".broken";
      fs.renameSync(candidate,aside);
      say(`could not restore ${candidate} (${error.message}), kept it as ${aside}`);
      continue;
    }
    if(candidate!==file)Store(file,bytes);
    say("restored "+candidate);
    return machine;
  }
  return null;
}
