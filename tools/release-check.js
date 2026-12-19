// Release check: reads what the game saved after you ran /aic selftest (and, on WoW Forever, Mechanic's Tests
// tab) and /reload, on both clients, and says whether this build is a green run.
//
//   node tools/release-check.js            report on both clients (exit code 0 = green)
//   node tools/release-check.js --wow "D:\Games\World of Warcraft"
//
// Green means, on every client: the installed copy is the repo's code, the self-test ran on that build, every check
// passed, and BugGrabber has no Lua error from this addon since that build was installed. Checks marked "to check"
// are warnings: listed for a human to judge, but they don't stop a green run.
// On WoW Forever with Mechanic installed, its Tests tab must have been run (Run all) on this build too.
const fs = require("fs");
const path = require("path");
const { WOW, REPO, CLIENTS, readSaved, list, newest, tocVersion, installedAt, ago } = require("./saved");

let green = true;
const problems = [];
const lines = [];
const say = (s) => lines.push(s);

say(`Azeroth Idle Cup release check, ${new Date().toLocaleString()}`);
say(`Repo version ${tocVersion(CLIENTS[0].folder)}.`);

for (const c of CLIENTS) {
  say("");
  say(`== ${c.name} (${c.folder})`);
  const inst = installedAt(c);
  if (!inst) { say("  Not installed."); green = false; problems.push(`${c.name}: not installed`); continue; }
  say(`  Installed build last changed ${ago(inst / 1000)}.`);
  // The results below only count for the code in the repo if the installed copy is that code.
  const dst = path.join(WOW, c.game, "Interface", "AddOns", c.folder);
  const stale = fs.readdirSync(path.join(REPO, c.folder)).filter((f) => {
    const g = path.join(dst, f);
    // install.ps1 stamps one "## X-Dev-Build:" line into the installed .toc (it marks a dev build): not a difference.
    const norm = (p) => fs.readFileSync(p, "latin1").replace(/\r\n/g, "\n").replace(/^## X-Dev-Build:.*\n/m, "");
    return !fs.existsSync(g) || (fs.statSync(g).isFile() && norm(g) !== norm(path.join(REPO, c.folder, f)));
  });
  if (stale.length) { green = false; problems.push(`${c.name}: installed copy differs from the repo (${stale.join(", ")}): run node tools/verify.js --install`); say("  ! Installed copy differs from the repo: " + stale.join(", ")); }

  const svFile = newest(c.game, c.folder + ".lua");
  const sv = svFile && readSaved(svFile, ["RoofLapsDB"]);
  const st = sv && sv.RoofLapsDB && sv.RoofLapsDB.selfTest;
  if (!st) {
    say("  No self-test saved. Run /aic selftest, then /reload.");
    green = false; problems.push(`${c.name}: no self-test results`);
  } else {
    say(`  Self-test ${ago(st.at)} on ${st.character}: ${st.passed} of ${st.total} passed, ${st.warnings || 0} to check.`);
    say(`  Game ${st.game}, addon ${st.version}.`);
    if (st.at * 1000 < inst - 60000) { green = false; problems.push(`${c.name}: self-test is older than the installed build; run it again`); say("  ! Older than the installed build: run /aic selftest again, then /reload."); }
    if (st.version !== tocVersion(c.folder)) { green = false; problems.push(`${c.name}: self-test ran on ${st.version}, repo is ${tocVersion(c.folder)}`); }
    for (const [id, r] of Object.entries(st.results || {})) {
      const bad = list(r.details).filter((d) => d.status === "fail" || d.status === "warn");
      say(`  ${r.passed ? "ok  " : "FAIL"} ${r.name}: ${r.message}`);
      for (const d of bad) say(`         ${d.status === "fail" ? "x" : "!"} ${d.label}: ${d.value}`);
      if (!r.passed) { green = false; problems.push(`${c.name}: ${r.name} failed`); }
    }
  }

  // Lua errors from this addon that BugGrabber saved since the build was installed.
  const bgFile = newest(c.game, "!BugGrabber.lua");
  const bg = bgFile && readSaved(bgFile, ["BugGrabberDB"]);
  const errors = bg && bg.BugGrabberDB ? list(bg.BugGrabberDB.errors) : [];
  const ours = errors.filter((e) => /AzerothIdleCup/.test(e.message || "") || /AzerothIdleCup/.test(e.stack || ""));
  const recent = ours.filter((e) => (e.time || 0) * 1000 >= inst - 60000);
  if (!bgFile) say("  BugGrabber: no saved errors file (is BugGrabber or BugSack installed?).");
  else say(`  Lua errors from this addon since this build: ${recent.length} (${ours.length} in BugGrabber's history).`);
  for (const e of recent.slice(0, 5)) say(`    x ${e.message} (x${e.counter || 1})`);
  if (recent.length) { green = false; problems.push(`${c.name}: ${recent.length} Lua error(s) from this addon`); }

  // Mechanic (WoW Forever only): what it synced for this addon at the last /reload.
  if (c.game === "_forever_") {
    const mFile = newest(c.game, "!Mechanic.lua");
    const m = mFile && readSaved(mFile, ["MechanicDB"]);
    let data = null, syncedAt = 0;
    for (const p of Object.values((m && m.MechanicDB && m.MechanicDB.profiles) || {})) {
      const d = p && p.addonData && p.addonData[c.folder];
      if (d && (p.lastSync || 0) >= syncedAt) { data = d; syncedAt = p.lastSync || 0; }
    }
    if (!mFile) say("  Mechanic: not installed or not saved yet (optional).");
    else if (!data) say("  Mechanic: installed, but nothing synced for this addon yet. Open /mech tests, Run all, then /reload.");
    else {
      const tests = Object.values(data.tests || {});
      const passed = tests.filter((t) => t.passed).length;
      if (!tests.length) { green = false; problems.push(`${c.name}: Mechanic has no test results; open /mech tests, Run all, then /reload`); }
      else if (syncedAt * 1000 < inst - 60000) { green = false; problems.push(`${c.name}: Mechanic's results are older than the installed build; Run all again, then /reload`); }
      say(`  Mechanic: ${passed} of ${tests.length} tests passed (synced ${syncedAt ? ago(syncedAt) : "?"}), version ${data.version}.`);
      for (const t of tests.filter((t) => !t.passed)) { say(`    x ${t.name}: ${t.message}`); green = false; problems.push(`${c.name}: Mechanic test "${t.name}" failed`); }
      const log = list(data.logs);
      if (log.length) { say(`  Last ${Math.min(5, log.length)} of ${log.length} log lines:`); for (const l of log.slice(-5)) say("    " + l); }
    }
  }
}

say("");
say(green ? "GREEN RUN: every client passed its self-test on the installed build, with no Lua errors from this addon."
  : "NOT GREEN:\n  - " + problems.join("\n  - "));
console.log(lines.join("\n"));
process.exit(green ? 0 : 1);
