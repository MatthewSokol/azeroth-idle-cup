// Prints one version's CHANGELOG.md entry (its body, without the heading), for the CurseForge upload's changelog.
//   node tools/changelog-entry.js 1.0.1 > dist/changelog.md
// With "unreleased" (a dry run), the "## [Unreleased]" entry. Exits 1 if there is no such entry.
const fs = require("fs"), path = require("path");
const want = (process.argv[2] || "").replace(/^v/, "");
const md = fs.readFileSync(path.join(__dirname, "..", "CHANGELOG.md"), "utf8").replace(/\r\n/g, "\n");
const heads = [...md.matchAll(/^## (.+)$/gm)];
const i = heads.findIndex((h) => want === "unreleased" ? /^\[Unreleased\]/i.test(h[1]) : h[1].split(" ")[0].replace(/^\[|\]$/g, "") === want);
if (i < 0) { console.error(`changelog-entry: no "## ${want}" entry in CHANGELOG.md`); process.exit(1); }
const end = i + 1 < heads.length ? heads[i + 1].index : md.length;
process.stdout.write(md.slice(heads[i].index + heads[i][0].length, end).trim() + "\n");
