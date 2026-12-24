# Changelog

## Unreleased

- Copyright holder set to AsWorks in NOTICE, CREDITS.md, SELF-HOST.md, README.md, the About screen and the Windows resources. Added a trademark and brand-use note.
- Added a copyright and license header to every Dart, tools, Kotlin and Swift source file. Files adapted from GymMane now carry an adaptation notice.
- Added `assets/art/NOTICE.txt` with the CC BY-SA 4.0 attribution, links and changes for the exercise art.
- Release builds use a private release key when `android/key.properties` is present; the published APKs were rebuilt with it.
- Pinned the Gradle distribution checksum and added a Dependabot config for pub.
- Made the history share card test use dates relative to today so it does not fail as the calendar moves on.
- Turned off routine Dependabot version-update pull requests (limit 0); Dependabot alerts and security updates stay on.

## 1.2.2 — build 5

First public release of GymFi.

### Features
- Fuel diary with calories, protein, carbs, fats and sodium, food search,
  barcode scanning, Vault foods, recipes and an offline food fallback.
- Consistency page with day marks, activity grid, streak, weekly goal and
  weekly routine.
- Train page with the GymMane exercise library, animated exercise guides,
  weekly split builder, live sessions, custom exercises and favourites.
- Ranks page with strength standards, tier medals, manual PRs and a body map.
- Stats page with weight trend, progress photos, history, reports and share
  cards.
- Optional AI assistant with Gemini and Groq keys, tool calls and voice input.
- ZIP backup with `backup.json`, a `media/` folder for every image and video,
  checksums, and an option to export with or without images.
- Merge or replace restore with undo, plus old JSON backup import.
- Light, dark and system themes.
- About screen with credits for the original GymFi app and GymMane by InlitX,
  a note that the Consistency page and progress views are adapted from
  GymMane 2.7.0, license notices and a compact open-source licenses button.
- Self-host web build: `GymFi-v1.2.2-selfhost.zip` in the release assets.

### Credits and docs
- README opens with a hero banner and refreshed screenshots for Fuel, Train,
  Ranks, Consistency, Progress and Private.
- README expands the Consistency, Ranks and Stats sections.
- CREDITS.md lists the GymMane parts used: exercises, artwork, workout flow,
  Consistency page, Progress page, Settings layout and profile identity.
- SELF-HOST.md is included in the repository and in the self-host ZIP.

### License
- Released under GNU GPL-3.0-only. GymFi combines the original GymFi app with
  GymMane by InlitX. Based on GymMane by InlitX.
