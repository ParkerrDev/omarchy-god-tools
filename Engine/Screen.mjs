// A window's link to TempleOS: frames out, keys and the mouse in. Every
// scancode goes to TempleOS, never to the focused Linux app.
import {Connect} from "./Client.mjs";

const tool=process.argv[2];
if(!["song","doodle","desktop"].includes(tool))throw Error("Unknown tool");
const guest=await Connect();
guest.on("close",()=>process.exit(0));
guest.on("error",()=>process.exit(1));
guest.write(JSON.stringify({do:"view",tool})+"\n");
guest.pipe(process.stdout);
process.stdin.pipe(guest);
process.stdin.on("end",()=>guest.end());
