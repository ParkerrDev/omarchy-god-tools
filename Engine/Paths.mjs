// Keep the oracle's conventional socket name only inside a private directory.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

function Private(dir) {
  if(!dir || !path.isAbsolute(dir))return false;
  const stat=fs.lstatSync(dir,{throwIfNoEntry:false});
  return stat?.isDirectory() && stat.uid===process.getuid() && !(stat.mode&0o077);
}

export function RuntimeDir(preferred,home) {
  if(Private(preferred))return preferred;
  const fallback=path.join(home,".local/state/omarchy-god-tools/run");
  fs.mkdirSync(fallback,{recursive:true,mode:0o700});
  if(!Private(fallback))throw Error("God Tools needs a private runtime directory");
  return fallback;
}

const data=process.env.XDG_DATA_HOME||path.join(os.homedir(),".local/share");
export const SOCKET=process.env.GODTOOLS_SOCKET||path.join(RuntimeDir(process.env.XDG_RUNTIME_DIR,os.homedir()),"godtools.sock");
export const SAVE=process.env.GODTOOLS_SAVE||path.join(data,"omarchy-god-tools/TempleOS.hemu");
export const UNIT="io.github.parkerrdev.godtools.service";
