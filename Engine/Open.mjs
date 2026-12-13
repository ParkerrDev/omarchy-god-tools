// Show a God tool in the one TempleOS window, opening the window if it is not up.
import {fileURLToPath} from "node:url";
import {execFileSync,spawn} from "node:child_process";
import {Request} from "./Client.mjs";

export const TITLE="TempleOS | HEMU";
const tool=process.argv[2]||"desktop";
if(!["song","doodle","desktop"].includes(tool))throw Error("Unknown tool");
const win=JSON.parse(execFileSync("hyprctl",["clients","-j"],{encoding:"utf8"}))
  .find(client=>client.title===TITLE);
if(!win) {
  spawn("qs",["-p",fileURLToPath(new URL("Window.qml",import.meta.url))],
    {detached:true,stdio:"ignore",env:{...process.env,GOD_TOOL:tool}}).unref();
  process.exit(0);
}
if(tool!=="desktop")await Request({do:"tool",tool});
// Lua dispatch on current Hyprland, the old dispatcher before it.
try {
  execFileSync("hyprctl",["dispatch",`hl.dsp.focus({ window = "address:${win.address}" })`],
    {stdio:"ignore"});
} catch {
  execFileSync("hyprctl",["dispatch","focuswindow","address:"+win.address],{stdio:"ignore"});
}
