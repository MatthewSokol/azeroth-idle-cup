// Shared by the release tools: reads the game's SavedVariables (plain Lua) with fengari, and finds the newest copy
// of a saved file and the installed build for each client. --wow <path> moves the game folder.
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require("./node_modules/fengari");

const args = process.argv.slice(2);
const wowArg = args.indexOf("--wow");
const WOW = wowArg >= 0 ? args[wowArg + 1] : "C:\\Program Files (x86)\\World of Warcraft";
const REPO = path.resolve(__dirname, "..");
const CLIENTS = [
  { name: "WoW Forever", folder: "AzerothIdleCup-Forever", game: "_forever_" },
];

// Runs a SavedVariables file (plain Lua assignments) and returns the named globals as JS values.
function readSaved(file, names) {
  if (!fs.existsSync(file)) return null;
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  const src = fs.readFileSync(file, "utf8");
  if (lauxlib.luaL_loadstring(L, to_luastring(src)) !== lua.LUA_OK || lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
    throw new Error("can't read " + file + ": " + to_jsstring(lua.lua_tostring(L, -1)));
  }
  const toJS = (idx, depth) => {
    const t = lua.lua_type(L, idx);
    if (t === lua.LUA_TNUMBER) return lua.lua_tonumber(L, idx);
    if (t === lua.LUA_TSTRING) return to_jsstring(lua.lua_tostring(L, idx));
    if (t === lua.LUA_TBOOLEAN) return lua.lua_toboolean(L, idx);
    if (t !== lua.LUA_TTABLE || depth > 12) return null;
    const out = {};
    const abs = lua.lua_absindex(L, idx);
    lua.lua_pushnil(L);
    while (lua.lua_next(L, abs) !== 0) {
      const kt = lua.lua_type(L, -2);
      const key = kt === lua.LUA_TNUMBER ? lua.lua_tonumber(L, -2) : to_jsstring(lua.lua_tostring(L, -2));
      out[key] = toJS(-1, depth + 1);
      lua.lua_pop(L, 1);
    }
    return out;
  };
  const result = {};
  for (const n of names) {
    lua.lua_getglobal(L, to_luastring(n));
    result[n] = toJS(-1, 0);
    lua.lua_pop(L, 1);
  }
  return result;
}

// Lua arrays come back as {1: .., 2: ..}.
const list = (t) => (t ? Object.keys(t).filter((k) => /^\d+$/.test(k)).sort((a, b) => a - b).map((k) => t[k]) : []);

function savedDir(game) {
  const accounts = path.join(WOW, game, "WTF", "Account");
  if (!fs.existsSync(accounts)) return [];
  return fs.readdirSync(accounts).filter((a) => a !== "SavedVariables")
    .map((a) => path.join(accounts, a, "SavedVariables")).filter((d) => fs.existsSync(d));
}

// The newest copy of a saved-variables file across accounts.
function newest(game, file) {
  let best = null;
  for (const d of savedDir(game)) {
    const f = path.join(d, file);
    if (fs.existsSync(f) && (!best || fs.statSync(f).mtimeMs > fs.statSync(best).mtimeMs)) best = f;
  }
  return best;
}

function tocVersion(folder) {
  const toc = fs.readFileSync(path.join(REPO, folder, folder + ".toc"), "utf8");
  return (toc.match(/^## Version:\s*(.+)$/m) || [])[1].trim();
}

// When the installed copy last changed: results from before that are for an older build.
function installedAt(c) {
  const dir = path.join(WOW, c.game, "Interface", "AddOns", c.folder);
  if (!fs.existsSync(dir)) return null;
  // When the files went in. A zip install's modified times come from the zip, which keeps local time with no zone,
  // so its 00:00 UTC dates can unpack hours in the future: ignore any time in the future and use the file's creation
  // time (the unpack). An install over an existing copy keeps the old creation time but sets the modified time, so
  // each file counts the later of the two.
  const now = Date.now();
  return Math.max(...fs.readdirSync(dir).map((f) => {
    const s = fs.statSync(path.join(dir, f));
    const times = [s.birthtimeMs, s.mtimeMs].filter((t) => t && t <= now);
    return times.length ? Math.max(...times) : now;
  }));
}

const ago = (s) => {
  const m = Math.round((Date.now() / 1000 - s) / 60);
  return m < 60 ? m + " min ago" : m < 48 * 60 ? Math.round(m / 60) + " h ago" : Math.round(m / 1440) + " days ago";
};

module.exports = { WOW, REPO, CLIENTS, readSaved, list, savedDir, newest, tocVersion, installedAt, ago };
