# Publishing to CurseForge

The addon ships for WoW Forever only, starting with 1.0.0 (Classic Era support was dropped; BACKLOG.md says how to bring it back). One CurseForge project, Azeroth Idle Cup, with one file per release: `AzerothIdleCup-Forever`.

## 1. Before every release

1. Test the build in game on WoW Forever. The release checklist page covers it; at a minimum, check that:
   - The addon is not listed as out of date.
   - `/aic` opens the stats window and `/aic map` opens the map.
   - Org500 counts a lap.

   Then the green run: type `/aic selftest`, open Mechanic with `/mech tests` and press **Run all** (if you have Mechanic), then `/reload` so the results are saved. `node tools/release-check.js` must end with **GREEN RUN**.
2. Bump the version everywhere it appears. `node tools/verify.js` checks they agree.
   - `## Version:` in `AzerothIdleCup-Forever.toc`
   - The version badge in `README.md`
   - "The current version is" in `docs/NOTES.md`
3. Give the new version a dated section in `CHANGELOG.md`. You'll paste it into CurseForge later.
4. If `tools/spot-maps.json` changed, run `tools/build-maps.ps1` and commit the rebuilt `SpotMaps.lua`.
5. Check the interface number. CurseForge reads it to decide which game version the file is for. To find the current number, look at what other up-to-date WoW Forever addons list in their `.toc`: it looks like `160xx`, for example 16001.
6. Merge to `main` (fast-forward), run `node tools/verify.js --release` (it must end GREEN), then tag the release, replacing `1.0.0` with the new version:

   ```bash
   git tag v1.0.0
   ```

   ```bash
   git push origin v1.0.0
   ```

## 2. Build the zip

Build from a clean checkout of the release tag, so the zip contains only what's been committed:

```bash
powershell -ExecutionPolicy Bypass -File ./release.ps1
```

It writes the zip to `dist/`. It holds the addon folder itself, not just the files inside it, so unzipping it into `Interface/AddOns` installs the addon:

```
dist/AzerothIdleCup-Forever-1.0.0.zip
└── AzerothIdleCup-Forever/
    ├── AzerothIdleCup-Forever.toc
    ├── AzerothIdleCup.lua
    ├── SpotMaps.lua
    ├── Icon.tga
    └── LICENSE
```

The script takes the version from the `.toc`. It dates every file in the zip 00:00, like the commits.

## 3. Create the project (first release only)

1. Sign in at [authors.curseforge.com](https://authors.curseforge.com) and create a new project. Pick **World of Warcraft**, then **Addons**.
2. Fill in the project:
   - **Name:** Azeroth Idle Cup
   - **Summary:** Automatically counts laps around city circuits, from the Orgrimmar bank roof to Fountain Derby. This is the `## Notes:` line from the `.toc`.
   - **Description:** Adapt the README. Keep the features, the lap spots, the slash commands, the known issues and the FAQ. Leave out the repository layout. The repo is public: https://github.com/MatthewSokol/azeroth-idle-cup.
   - **Category:** Pick whatever fits best in CurseForge's list. Achievements or Miscellaneous are likely candidates.
   - **Logo:** Upload a square image: the addon icon, or a screenshot of the stats window.
   - **License:** MIT, matching `LICENSE` and the `## X-License` line in the `.toc`.
   - **Source:** https://github.com/MatthewSokol/azeroth-idle-cup, and **Issues** the same with `/issues`.
   - **Screenshots:** the five in `docs/screenshots/` (no character names in them). Retake them when the windows change, with names hidden.
3. Submit the project. CurseForge reviews new projects before they go public, which can take a few days. You can upload files while the review is pending.
4. Copy the project ID from the project page and add it to the `.toc` as `## X-Curse-Project-ID: <id>`, under `## X-License`. Tools that update addons use it to match the installed folder to the project. Azeroth Idle Cup's is 1805522.

## 4. Upload the file

From the project's **Files** tab:

| Zip | Display name | Game version | Release type |
| --- | --- | --- | --- |
| `AzerothIdleCup-Forever-<version>.zip` | `Azeroth Idle Cup <version> (WoW Forever)` | WoW Forever, the current 1.60.x patch | Release |

- **Game version:** Tick only WoW Forever. Don't tick Classic Era: this folder isn't built for it.
- **Release type:** Use **Beta** for builds you want only testers to get. Players get only Release files unless they opt in to betas.
- **Changelog:** Paste that version's section from `CHANGELOG.md`. If the release renames folders or saved data, as 1.6.0 and 1.7.1 did, point players to the upgrade steps in the README.

## 5. After uploading

1. Wait for the file to finish processing and get approved. Until then it shows as pending and isn't offered to players.
2. Check the release in the CurseForge app on WoW Forever:
   - It finds Azeroth Idle Cup.
   - It installs the `AzerothIdleCup-Forever` folder.
   - The game loads it without the out-of-date warning.
3. Mention the release wherever you're announcing it.

## Notes

- **Saved data follows the folder name.** Lap history is stored per folder, in `WTF/Account/<account>/SavedVariables/<folder>.lua`. Don't rename the folder after the first public release. Players who install from CurseForge would lose their history, unless they move the file by hand as described in the README.
- **Why the upload is manual.** The usual automation is the BigWigs packager on GitHub Actions, which uploads on every tag. With one folder now it would fit; set it up (with a `.pkgmeta`) when uploading by hand gets tedious.
- **Other sites.** Wago and WoWInterface take the same zip. Upload it there the same way, if you want to list it there too.
