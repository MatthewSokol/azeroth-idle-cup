// Builds docs/curseforge-description.md from README.md, for pasting into CurseForge's description box.
//   node tools/build-cf-description.js [--check]
// Run it after each release or promotion (the README must describe what's released). It drops the centered logo and
// badges, the "More" section and repository layout, keeps the feature status, adds a "Source and feedback" section,
// and points images and links at the public repo (tools/addon.json publicRepo).
// --check exits 1 if the description file is out of date.
const fs = require("fs"), path = require("path");
const root = path.join(__dirname, "..");
const { publicRepo } = require("./addon.json");
const raw = `https://raw.githubusercontent.com/${publicRepo}/main/`, blob = `https://github.com/${publicRepo}/blob/main/`;
const readme = fs.readFileSync(path.join(root, "README.md"), "utf8").replace(/\r\n/g, "\n");
const fail = (m) => { console.error("build-cf-description: " + m); process.exit(1); };

const head = readme.match(/^<div align="center">[\s\S]*?\n(# .+)\n\n(\*.+\*)\n[\s\S]*?<\/div>\n\n/);
if (!head) fail("README.md doesn't start with the centered logo block");
let body = readme.slice(head[0].length);
const more = body.indexOf("\n## More\n"), fs0 = body.indexOf("<!-- feature-status:start -->");
const fs1 = body.indexOf("<!-- feature-status:end -->"), lic = body.indexOf("\n## License\n");
if (more < 0 || fs0 < 0 || fs1 < fs0 || lic < 0) fail("README.md needs ## More, the feature-status markers and ## License");
const status = body.slice(fs0 + "<!-- feature-status:start -->".length, fs1).trim();
body = body.slice(0, Math.min(more, fs0)).trimEnd();

const out = [
  head[1], "", head[2], "", body, "", status, "",
  "## Source and feedback", "",
  `Source code, the map gallery and the issue tracker are on GitHub: https://github.com/${publicRepo}. Report a bug there or in the comments here.`,
  "", "## License", "", "MIT License.", "",
].join("\n")
  .replace(/\]\(((?:docs\/)[^)\s]+\.(?:png|jpg|gif))\)/g, (m, p) => `](${raw}${p})`)
  .replace(/\]\(((?:docs\/|CHANGELOG|LICENSE|BACKLOG)[^)\s]*)\)/g, (m, p) => `](${blob}${p})`);

const file = path.join(root, "docs", "curseforge-description.md");
if (process.argv.includes("--check")) {
  const cur = fs.existsSync(file) ? fs.readFileSync(file, "utf8").replace(/\r\n/g, "\n") : "";
  if (cur !== out) fail("docs/curseforge-description.md is out of date: run node tools/build-cf-description.js");
  console.log("docs/curseforge-description.md is current");
} else {
  fs.writeFileSync(file, out);
  console.log("docs/curseforge-description.md written");
}
