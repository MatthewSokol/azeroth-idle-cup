// How many more top-level locals AzerothIdleCup.lua can take before Lua's limit of 200 per function.
// It compiles the file with K extra locals appended (where every top-level local is still in scope) and finds the
// largest K that compiles. Usage: node tools/locals-headroom.js [file]
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, to_luastring } = require(path.join(__dirname, "node_modules", "fengari"));
const file = process.argv[2] || path.join(__dirname, "..", "AzerothIdleCup-Forever", "AzerothIdleCup.lua");
const src = fs.readFileSync(file, "utf8");
function compiles(k) {
  const extra = k ? "\nlocal " + Array.from({ length: k }, (_, i) => "_headroom" + i).join(", ") + "\n" : "";
  const L = lauxlib.luaL_newstate();
  const ok = lauxlib.luaL_loadbuffer(L, to_luastring(src + extra), null, to_luastring("chunk")) === lua.LUA_OK;
  if (!ok && k === 0) console.error(lua.lua_tojsstring(L, -1));
  return ok;
}
if (!compiles(0)) { console.log("does not compile as is"); process.exit(1); }
let lo = 0, hi = 250;
while (lo < hi) { const mid = Math.ceil((lo + hi) / 2); if (compiles(mid)) lo = mid; else hi = mid - 1; }
console.log(`${lo} more top-level locals fit (${200 - lo} of 200 used)`);
process.exit(0);
