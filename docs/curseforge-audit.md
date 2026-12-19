# CurseForge audit

Every change made to this project's CurseForge pages through the browser: the plan, the backup, the approvals, what was done and the review. Append only; entries are kept at least 2 weeks (wow-mod-seo `references/curseforge-ui.md` §5).

## 2026-12-19: gallery, description and listing settings (plan section 4)

- **Plan:** CurseForge update plan page, section 4 (project 1805522):
  - 4.1.1 delete gallery image `1-running-org500-png.png`
  - 4.1.2 delete gallery image `2-stats-window-png.png`
  - 4.1.3 delete gallery image `3-map-window-png.png`
  - 4.1.4 delete gallery image `4-course-arrow-png.png`
  - 4.1.5 delete gallery image `5-spot-list-png.png`
  - 4.2.1 upload `01 - 1-running-org500.png`: title "Running Org500", caption "Laps count automatically on the Orgrimmar bank roof, and the HUD shows the lap you're on.", featured
  - 4.2.2 upload `02 - 2-stats-window.png`: title "Stats window", caption "Laps per character or account-wide, by session, day, week, month and all time, with lap types and laps per hour."
  - 4.2.3 upload `03 - 3-map-window.png`: title "Map window", caption "Every course on the city map, with your position and the lap rings drawn to scale."
  - 4.2.4 upload `04 - 4-course-arrow.png`: title "Course arrow", caption "With TomTom installed, /aic course pins the course and an arrow points you to the next pin."
  - 4.2.5 upload `05 - 5-spot-list.png`: title "Spot list", caption "/aic spot lists the courses in your city (here, Orgrimmar), each with [Mark path] and [Calibrate] links."
  - 4.2.6 upload `06 - 6-demo-tour.png`: title "Demo tour", caption "/aic demo walks you through every feature on made-up laps (1.1.0)."
  - 4.3.1 replace the description with the approved text (20,061 characters; shown as a diff against the live text)
  - 4.4.1 Relations: add Optional dependency TomTom (the course arrow uses it; live Relations shows no dependencies)
  - 4.4.2 Summary: change to "A lap counter for city circuits: counts every lap on the Orgrimmar bank roof, Fountain Derby and 14 more courses." (live still has the old "Automatically counts laps around city circuits..." text)
  - 4.4.3 Categories: main Minigames, additional Map & Minimap, per docs/listing.md (live shows only Miscellaneous). If Minigames isn't offered for WoW, keep Miscellaneous and tell Claude
- **Approved:** 15 of 15 rows ticked on the plan page and "Proceed with UI driven update" clicked 2026-12-19 18:50 UTC (ticked content matched each row's hash). Then every row of sections 3-15 was approved in chat: "Ok all are approved, run them all then give me the validation page".
- **Backup:** `docs/curseforge-backup/2026-12-19/`: the live description, gallery (images, titles, captions, featured), relations and general settings as read at 19:17 UTC, before any change.
- **Done (2026-12-19, after the backup above; finished by 20:10 UTC):** signed in and on project 1805522 checked first; then:
  - 4.1.1-4.1.5 deleted 5 (server list empty after a stale read)
  - 4.2.1-4.2.6 uploaded 6; titles, captions, featured read back
  - 4.3.1 description saved; words and URLs match after reload (CurseForge turned table links into <a> tags and bare URLs into links)
  - 4.4.1 TomTom (18808, jnwhiteh) Optional Dependency; reload lists it
  - 4.4.2 summary saved; reload shows the new text
  - 4.4.3 main category Minigames, additional Map & Minimap; reload shows both
- **Not done:** nothing skipped.
- **Validation:** pending: the validation page, checked in incognito.
