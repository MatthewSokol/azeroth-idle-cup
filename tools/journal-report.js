// Reads the test journal (RoofLapsDB.journal) each client saved, and says which release-checklist steps it proves.
//   node tools/journal-report.js                     both clients
//   node tools/journal-report.js --client forever    one client
//   node tools/journal-report.js --save <file.json>  also merges the proven checklist keys into that file
// Only entries from the repo's version, written since the installed build changed, count. Read it before
// wow-env.js restores a test profile: a restore moves the clean session's saved file aside.
// Exit code 0 always: a step nothing proved is just one the user ticks by hand.
const fs = require("fs");
const { CLIENTS, readSaved, list, newest, tocVersion, installedAt } = require("./saved");

const args = process.argv.slice(2);
const opt = (name) => (args.indexOf(name) >= 0 ? args[args.indexOf(name) + 1] : null);
const only = opt("--client");
const saveTo = opt("--save");

// Which lap proves which checklist step. A course with bands maps each band; "mixed" is a mixed lap.
const LAPS = {
  "Org500": { Inner: "o-inner", Middle: "o-middle", Outer: "o-outer", mixed: "o-mixed" },
  "Grommash Dash": "o-hold", "Drag Dash": "o-drag", "Strength Circuit": "o-strength",
  "Undercity Derby": "u-derby", "Sewer Dash": "u-sewer", "Sludge Circuit": "u-canal",
  "Bluff 500": "t-mesa", "Spirit Rise Dash": "t-spirit", "Elder Rise Derby": "t-elder", "Hunter Rise Circuit": "t-hunter",
  "Fountain Derby": { Inner: "s-inner", Middle: "s-middle", Outer: "s-outer", mixed: "s-mixed" }, "Bank Fountain": { Close: "s-bank-close", Wide: "s-bank-wide" }, "Cathedral Circuit": "s-cathedral", "Canal Dash": "s-canal",
  "Mage Quarter Derby": "s-mage", "Trade District Dash": "s-trade", "Old Town Circuit": "s-oldtown",
  "Forge 1000": "i-forge", "Tinker Dash": "i-tinker", "Commons 500": "i-commons",
  "Military Ward Dash": "i-military", "Mystic Ward Circuit": "i-mystic",
  "Moon Temple Circuit": "d-temple", "Terrace Dash": "d-terrace", "Enclave Derby": "d-enclave", "Temple Gardens Dash": "d-gardens",
};

// Returns { step: why } for one client's journal entries.
function prove(entries) {
  const proven = {};
  const add = (step, why) => { if (step && !proven[step]) proven[step] = why; };
  for (const e of entries) {
    if (e.ev === "lap") {
      const m = LAPS[e.course];
      if (typeof m === "string") add(m, `lap on ${e.course}`);
      else if (m) {
        add(m[e.band], `${e.course} - ${e.band} lap`);
        if (e.mixed) add(m.mixed, `mixed lap on ${e.course}`);
      }
    } else if (e.ev === "selftest" && e.passed === e.total) {
      if (e.via === "mechanic") add("su-mechanic", `Mechanic's Run all: ${e.passed} of ${e.total}`);
      // The clean-install self-test is its own checklist row; su-selftest is the one on your own saved data.
      else if (e.fresh) add("su-login", `self-test ${e.passed} of ${e.total} (clean install)`);
      else add("su-selftest", `self-test ${e.passed} of ${e.total}`);
    } else if (e.ev === "marklink") add("o-marklink", `[Mark path] clicked for ${e.spot}`);
    else if (e.ev === "estimates" && e.on) add("e-est-on", "estimates turned back on");
  }
  // Mechanic's single-test runs: every one passed counts as a green Tests tab.
  const mt = entries.filter((e) => e.ev === "mechanic-test");
  if (mt.length >= 8 && mt.every((e) => e.passed)) add("su-mechanic", `Mechanic ran ${mt.length} tests, all passed`);
  return proven;
}

const keys = [];
for (const c of CLIENTS) {
  if (only && !c.game.includes(only)) continue;
  const pass = c.game === "_forever_" ? "F" : "C";
  const inst = installedAt(c) || 0;
  const file = newest(c.game, c.folder + ".lua");
  const sv = file && readSaved(file, ["RoofLapsDB"]);
  const all = list(sv && sv.RoofLapsDB && sv.RoofLapsDB.journal);
  const version = tocVersion(c.folder);
  const mine = all.filter((e) => e.v === version && (e.t || 0) * 1000 >= inst - 60000);
  console.log(`== ${c.name}: ${mine.length} journal entries for ${version} since this build (${all.length} saved)`);
  const proven = prove(mine);
  for (const [step, why] of Object.entries(proven)) {
    console.log(`  ok  ${step}: ${why}`);
    keys.push(`${step}-${pass}-${pass}`);
  }
  const clean = mine.filter((e) => e.ev === "selftest" && e.fresh);
  if (clean.length) console.log(`  clean install: self-test ${clean[0].passed} of ${clean[0].total}, Mechanic ${clean[0].mechanic ? "loaded" : "not loaded"}`);
}
console.log(`KEYS ${keys.join(" ")}`);

if (saveTo) {
  let had = [];
  try { had = JSON.parse(fs.readFileSync(saveTo, "utf8")); } catch (e) {}
  fs.writeFileSync(saveTo, JSON.stringify([...new Set([...had, ...keys])], null, 1));
  console.log(`Saved to ${saveTo}`);
}
module.exports = { prove, LAPS };
