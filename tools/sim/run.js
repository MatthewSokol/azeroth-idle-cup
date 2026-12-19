// Runs the simulation tests: loads the real addon in a Lua 5.1-style VM (fengari) with stubbed WoW APIs.
// Setup, once:  cd tools && npm install
// Usage:        node tools/sim/run.js            (every test-*.lua)
//               node tools/sim/run.js course     (just test-course.lua)
// Each test logs what it saw and ends with "fails=N". The exit code is 1 if any test failed or errored.
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require("../node_modules/fengari");

const root = path.resolve(__dirname, "..", "..");
const files = {
  maps_forever: "AzerothIdleCup-Forever/SpotMaps.lua",
  main_forever: "AzerothIdleCup-Forever/AzerothIdleCup.lua",
  whatsnew_forever: "AzerothIdleCup-Forever/WhatsNew.lua",
  demo_forever: "AzerothIdleCup-Forever/Demo.lua",
  shots_forever: "AzerothIdleCup-Forever/DemoShots.lua",
};
let pre = "SRC = {}\n";
for (const [k, p] of Object.entries(files)) {
  const t = fs.readFileSync(path.join(root, p), "utf8");
  if (t.includes("]=====]")) throw new Error("delimiter in " + p);
  pre += `SRC.${k} = [=====[\n${t}]=====]\n`;
}
const stub = fs.readFileSync(path.join(__dirname, "stub.lua"), "utf8");

const wanted = process.argv.slice(2);
const tests = fs.readdirSync(__dirname).filter((f) => /^test-.*\.lua$/.test(f))
  .filter((f) => !wanted.length || wanted.some((w) => f === `test-${w}.lua` || f === w));
if (!tests.length) { console.log("No tests match " + wanted.join(", ")); process.exit(1); }

let failed = false;
for (const t of tests) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  const code = pre + stub + "\n" + fs.readFileSync(path.join(__dirname, t), "utf8");
  console.log(`=== ${t}`);
  if (lauxlib.luaL_loadstring(L, to_luastring(code)) !== lua.LUA_OK || lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) {
    console.log("ERROR " + to_jsstring(lua.lua_tostring(L, -1)));
    failed = true;
    continue;
  }
  const out = to_jsstring(lua.lua_tostring(L, -1));
  console.log(out);
  const m = out.match(/fails=(\d+)\s*$/);
  if (!m || m[1] !== "0") failed = true;
}
console.log(failed ? "SOME TESTS FAILED" : "All tests passed");
process.exit(failed ? 1 : 0);
