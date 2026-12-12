// Where the machine listens and where it is kept. Tests move both.
import os from "node:os";
import path from "node:path";

const run=process.env.XDG_RUNTIME_DIR||os.tmpdir();
const data=process.env.XDG_DATA_HOME||path.join(os.homedir(),".local/share");
export const SOCKET=process.env.GODTOOLS_SOCKET||path.join(run,"godtools.sock");
export const SAVE=process.env.GODTOOLS_SAVE||path.join(data,"omarchy-god-tools/TempleOS.hemu");
export const UNIT="io.github.parkerrdev.godtools.service";
