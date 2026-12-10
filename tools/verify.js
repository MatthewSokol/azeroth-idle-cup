// The automated stages of the release pipeline, in one command. Each line is ok or FAIL; it ends GREEN or RED.
//   node tools/verify.js             build + test: .toc file, Lua 5.1 syntax, generated maps, sim tests
//   node tools/verify.js --install   also installs into WoW Forever and checks the installed copy matches the repo
//   node tools/verify.js --release   also checks the version is ready to ship (dated changelog, clean main, free tag)
// Exit code 0 = GREEN. Setup once: (cd tools && npm install). The in-game half is tools/release-check.js.
const { execFileSync } = require("child_process");
const fs = require("fs"), path = require("path");

const root = path.join(__dirname, "..");
const flags = process.argv.slice(2);
const WOW = flags.includes("--wow") ? flags[flags.indexOf("--wow") + 1] : "C:\\Program Files (x86)\\World of Warcraft";
const FOLDERS = [["AzerothIdleCup-Forever", "_forever_"]]; // WoW Forever only: Classic Era support was dropped in 1.0.0
const results = [];
const check = (stage, name, ok, info) => results.push({ stage, name, ok, info });
const read = (p) => fs.readFileSync(path.join(root, p), "utf8").replace(/\r\n/g, "\n");
const run = (cmd, args) => {
  try { return { ok: true, out: execFileSync(cmd, args, { cwd: root, encoding: "utf8", stdio: "pipe" }) }; }
  catch (e) { return { ok: false, out: (e.stdout || "") + (e.stderr || "") }; }
};
const git = (...a) => { const r = run("git", a); return r.ok ? r.out.trim() : null; };
const ps = (script, ...a) => run(process.platform === "win32" ? "powershell" : "pwsh", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, ...a]);

// --- Build
const versions = {};
for (const [f] of FOLDERS) {
  const toc = read(`${f}/${f}.toc`);
  versions[f] = (toc.match(/^## Version:\s*(.+)$/m) || [])[1];
  const listed = toc.split("\n").map((l) => l.trim()).filter((l) => l && !l.startsWith("#"));
  const missing = listed.filter((l) => !fs.existsSync(path.join(root, f, l)));
  const unlisted = fs.readdirSync(path.join(root, f)).filter((x) => x.endsWith(".lua") && !listed.includes(x));
  check("build", `${f}.toc loads every file`, !missing.length && !unlisted.length,
    missing.length ? "missing: " + missing.join(", ") : unlisted.length ? "not in the .toc: " + unlisted.join(", ") : listed.join(", "));
}
const version = versions[FOLDERS[0][0]];
const where = { README: (read("README.md").match(/badge\/version-([\d.]+)-/) || [])[1],
  "docs/NOTES.md": (read("docs/NOTES.md").match(/current version is ([\d.]+)\./) || [])[1],
  "CHANGELOG.md": (read("CHANGELOG.md").match(/^## ([\d.]+)/m) || [])[1] };
const off = Object.entries(where).filter(([, v]) => v !== version);
check("build", "one version everywhere", !off.length,
  off.length ? off.map(([k, v]) => `${k} says ${v}`).join(", ") + `; the .toc says ${version}` : version);

// The game runs Lua 5.1; the sim runs 5.3, so 5.2+ syntax would pass the tests and break in game.
const code = read(`${FOLDERS[0][0]}/AzerothIdleCup.lua`).split("\n").map((l, i) => [i + 1,
  l.replace(/"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'/g, '""').replace(/--.*$/, "")]);
const lua52 = code.filter(([, l]) => /\bgoto\b|\/\/|<<|>>|[^~]~[^=]|&|math\.atan2(?!\s+or\b)/.test(l)).map(([n]) => n);
check("build", "Lua 5.1 syntax only", !lua52.length, lua52.length ? "check lines " + lua52.slice(0, 8).join(", ") : "no goto, //, bitwise operators or math.atan2");

// Generated files: rebuilding them must change nothing. If it does, the rebuilt files are left for you to commit.
const gen = ["AzerothIdleCup-Forever/SpotMaps.lua", "docs/MAPS.md", "docs/maps"];
const before = git("status", "--porcelain", "--", ...gen);
const built = ps("tools/build-maps.ps1");
const after = git("status", "--porcelain", "--", ...gen);
check("build", "generated maps up to date", built.ok && before === after,
  !built.ok ? built.out.trim().split("\n")[0] : before === after ? "rebuilding changed nothing" : "rebuilt: commit the changes to " + gen.join(", "));

// Lua allows 200 locals in one function, the main chunk included; past it the game refuses to load the file.
// Keep room for new code: put new functions on ns (docs/NOTES.md).
{
  let out = "", room = -1;
  try { out = execFileSync(process.execPath, [path.join(root, "tools", "locals-headroom.js")], { encoding: "utf8" }); } catch (e) { out = String(e.stdout || e.message); }
  const m = out.match(/^(\d+) more top-level locals fit \((\d+) of 200 used\)/m);
  if (m) room = +m[1];
  check("build", "top-level locals under 180", room >= 20, m ? `${m[2]} of 200 used` : out.trim().split("\n")[0]);
}

// --- Test
if (!fs.existsSync(path.join(__dirname, "node_modules", "fengari"))) check("test", "simulation tests", false, "run (cd tools && npm install) first");
else {
  const r = run(process.execPath, [path.join("tools", "sim", "run.js")]);
  const names = [...r.out.matchAll(/^=== (\S+)/gm)].map((m) => m[1]);
  const fails = [...r.out.matchAll(/^FAIL (.+)$/gm)].map((m) => m[1]);
  check("test", "simulation tests", r.ok && !fails.length, fails.length ? fails.slice(0, 4).join(" | ") : `${names.length} test files, every check passed`);
}

// --- Install (to this PC's game, the "dev" environment)
if (flags.includes("--install")) {
  const r = ps("install.ps1", "-WowRoot", WOW);
  check("install", "install.ps1", r.ok, r.ok ? "WoW Forever" : r.out.trim().split("\n").pop());
  for (const [f, game] of FOLDERS) {
    const dst = path.join(WOW, game, "Interface", "AddOns", f);
    const diff = [];
    const walk = (rel) => fs.readdirSync(path.join(root, f, rel), { withFileTypes: true }).forEach((e) => {
      const p = path.join(rel, e.name);
      if (e.isDirectory()) return walk(p);
      const a = fs.readFileSync(path.join(root, f, p)), b = fs.existsSync(path.join(dst, p)) && fs.readFileSync(path.join(dst, p));
      // install.ps1 adds one "## X-Dev-Build:" line to the installed .toc (it marks a dev build).
      const norm = (x) => x.toString("latin1").replace(/^\ufeff|^\xef\xbb\xbf/, "").replace(/\r\n/g, "\n").replace(/^## X-Dev-Build:.*\n/m, "");
      if (!b || norm(a) !== norm(b)) diff.push(p);
    });
    walk("");
    const extra = fs.existsSync(dst) ? fs.readdirSync(dst).filter((x) => !fs.existsSync(path.join(root, f, x))) : [];
    check("install", `installed ${f} matches the repo`, !diff.length && !extra.length,
      diff.length ? "differs: " + diff.join(", ") : extra.length ? "remove old files: " + extra.join(", ") : "every file");
  }
}

// --- Release gate
if (flags.includes("--release")) {
  const top = (read("CHANGELOG.md").match(/^## [\d.]+ \(([^)]*)\)/m) || [])[1];
  check("release", "CHANGELOG entry dated", /^\d{4}-\d\d-\d\d$/.test(top || ""), `top entry says (${top})`);
  const dirty = git("status", "--porcelain");
  check("release", "working tree clean", dirty === "", dirty ? dirty.split("\n").length + " changed files" : "clean");
  const branch = git("branch", "--show-current");
  check("release", "on main, level with origin", branch === "main" && git("rev-parse", "HEAD") === git("rev-parse", "origin/main"), branch);
  const tagged = git("rev-parse", "-q", "--verify", `refs/tags/v${version}^{commit}`);
  check("release", `tag v${version}`, !tagged || tagged === git("rev-parse", "HEAD"),
    !tagged ? "not made yet" : tagged === git("rev-parse", "HEAD") ? "on this commit" : "already used by another commit: bump the version");
}

let green = true, stage;
for (const r of results) {
  if (r.stage !== stage) console.log(`\n${(stage = r.stage).toUpperCase()}`);
  if (!r.ok) green = false;
  console.log(`  ${r.ok ? "ok  " : "FAIL"}  ${r.name}: ${r.info}`);
}
console.log(green ? `\nGREEN: ${version} passes every automated stage` : "\nRED: fix the FAIL lines above");
process.exit(green ? 0 : 1);
