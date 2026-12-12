// The panel's link to TempleOS: one action a line in, one JSON reply a line out.
// Never evaluate text from the host.
import {createInterface} from "node:readline";
import {existsSync} from "node:fs";
import {Request} from "./Client.mjs";
import {SOCKET} from "./Paths.mjs";

const [flag,tool]=process.argv.slice(2);
if(flag==="--tool") {
  if(!["song","doodle","desktop"].includes(tool))throw Error("Unknown tool");
  await Request({do:"tool",tool});
  process.exit(0);
}
if(["--status","--save","--stop"].includes(flag)) {
  // Asking a stopped machine must not start it.
  if(flag!=="--save" && !existsSync(SOCKET)) {
    console.log("stopped");
    process.exit(0);
  }
  const reply=await Request({do:flag.slice(2)});
  if(reply.text)console.log(reply.text);
  process.exit(0);
}
for await(const action of createInterface({input:process.stdin})) {
  if(action!=="word" && action!=="passage")throw Error("Unknown tool");
  const {text}=await Request({do:action});
  console.log(JSON.stringify({action,text}));
}
