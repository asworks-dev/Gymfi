<div align="center">
  <img src="assets/icon.png" alt="GymFi icon" width="96" />
  <h1>GymFi</h1>
  <p><strong>Offline-first nutrition and training tracker for Android.</strong></p>
  <p>
    <img alt="License: GPL-3.0-only" src="https://img.shields.io/badge/license-GPL--3.0--only-blue.svg" />
    <img alt="Flutter" src="https://img.shields.io/badge/Flutter-app-02569B.svg?logo=flutter&logoColor=white" />
    <img alt="Android 7.0+" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84.svg?logo=android&logoColor=white" />
  </p>
  <p><strong>Original GymFi app + GymMane by InlitX</strong><br />
  <sub>Based on GymMane by InlitX</sub></p>
</div>

GymFi combines the original GymFi app with GymMane's training tools. Track
meals and macros, build a weekly training plan, log sets, see strength ranks,
keep progress photos and back everything up in one ZIP file. Your data stays
on your device. There are no accounts, ads or analytics.

## Screenshots

| Fuel | Train | Ranks |
| --- | --- | --- |
| <img src="docs/screenshots/fuel.png" alt="Fuel page" width="240" /> | <img src="docs/screenshots/train.png" alt="Train page" width="240" /> | <img src="docs/screenshots/ranks.png" alt="Ranks page" width="240" /> |

| Progress | AI assistant | Backup |
| --- | --- | --- |
| <img src="docs/screenshots/progress.png" alt="Progress page" width="240" /> | <img src="docs/screenshots/ai.png" alt="AI chat" width="240" /> | <img src="docs/screenshots/backup.png" alt="Export backup sheet" width="240" /> |

## Features

### Fuel
- Daily calories, protein, carbs, fats and sodium against your targets.
- Search foods by name or scan a barcode.
- Food data from Open Food Facts (no key needed), USDA FoodData Central and
  Spoonacular when you add your own keys, with ten common foods available
  offline.
- Vault for your own foods, and recipes with per-serving nutrition.
- Optional AI assistant that can log food, look up items and build recipes.

### Consistency
- Day marks for trained, rest, sick, travel, injury and skipped days.
- Activity grid, streak, weekly goal and closed-day summaries.
- Weekly routine with split days and automatic rest days.

### Train
- 500+ exercises with two-frame animated guides, instructions and muscle
  groups.
- Build your weekly split, reorder exercises and pick a day for each weekday.
- Live session with set logging, checkpoints and a session in progress that
  survives a restart.
- Add your own exercises with your own image or video demo.
- Favourite exercises for quick access.

### Ranks
- Strength standards by bodyweight and lift, with tier medals from Untrained
  to Olympian.
- Add manual PRs outside a workout.
- Body map that highlights what you train.

### Stats
- Weight trend, weigh-ins and a progress photo gallery with notes.
- Volume, sets, personal records and consistency numbers.
- History by month, reports (PDF, CSV, Markdown) and share cards.

### Backup and restore
- One ZIP file: `backup.json` with the vault, a `media/` folder with your
  profile photo, banner, progress photos and exercise demos, and
  `checksums.json` to detect damage.
- Choose **With images** for a full backup or **Without images** for a smaller
  file that keeps dates and notes.
- Restore can merge two vaults or replace the current one, with an undo copy.
- Old JSON backups still import.
- API keys are left out unless you explicitly add a plain-text `.env` file to
  the ZIP.

### Privacy
- The vault, photos and chats live on your device.
- No accounts, no ads, no analytics or crash reporting.
- Network calls happen only for the features that need them: the AI assistant
  (your Gemini or Groq key), food search and barcode lookup, and optional web
  search.
- API keys are stored in the platform secure store and never shipped in the
  app. See [SECURITY.md](SECURITY.md) for the full data map.

## Download

Get an APK from the **Releases** page of this repository.

- `app-arm64-v8a-release.apk` — most modern Android phones (recommended).
- `app-armeabi-v7a-release.apk` — older 32-bit phones.
- `app-x86_64-release.apk` — Android emulators and x86_64 devices.
- `GymFi-v1.2.2-selfhost.zip` — built web app with self-hosting notes for
  local testing and self-hosting.
- If only `app-release.apk` is attached, it works on all of them.

Android 7.0 (API 24) or newer is required.

## Build from source

You need the Flutter SDK (Dart 3.14 or newer) and the Android SDK.

```shell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

To build one APK per CPU type instead:

```shell
flutter build apk --release --split-per-abi
```

Other checks that do not need Flutter:

```shell
node tools/no-bundled-keys.mjs
node tools/catalog-check.mjs
```

## Self-host the web build

Release `v1.2.2` includes `GymFi-v1.2.2-selfhost.zip`: the built web app with
`LICENSE`, `NOTICE`, `ADDITIONAL_TERMS.md`, `CREDITS.md` and `SELF-HOST.md`.

```shell
unzip GymFi-v1.2.2-selfhost.zip
cd GymFi-v1.2.2-selfhost/web
python -m http.server 8080
```

Then open http://localhost:8080. To host it online, upload the files in `web/`
to any static web host. The web build keeps your data in the browser's local
storage for that site. It has no bundled API keys.

## API keys

GymFi has no built-in API keys. Add your own in **Settings → API keys**:

| Service | Needed for | Key |
| --- | --- | --- |
| Gemini | AI assistant (primary) | Google AI Studio key |
| Groq | AI assistant (fallback and speech) | GroqCloud key |
| USDA FoodData Central | Food search and barcode lookup | USDA key |
| Spoonacular | Product search | Spoonacular key |
| Open Food Facts | Food search and barcode lookup | No key needed |

Keys stay in the device secure store. A ZIP export can include them as a
plain-text `.env` only when you choose **With API keys**; that file is not
encrypted.

## Credits and license

GymFi combines two projects:

- **GymFi** — the original GymFi app and Flutter code: food diary, training
  log, strength ranks, progress stats, AI assistant, backup and more.
  Copyright (C) 2026 GymFi contributors. Licensed under **GPL-3.0-only**.
- **GymMane by InlitX** (https://github.com/InlitX/GymMane) — exercise library,
  exercise illustrations, body drawings, parts of the workout flow, and the
  home and progress pages adapted for GymFi's Consistency page and progress
  views. Copyright (C) 2026 InlitX. Licensed under **GPL-3.0-only** with an
  additional attribution term.

GymFi is free software: you can redistribute it and/or modify it under the
terms of the **GNU General Public License version 3 only (GPL-3.0-only)**.
It comes with no warranty. The full license text is in [LICENSE](LICENSE).

GymMane adds one attribution term under section 7(b) of the GPL: any work
based on it must keep the notice **“Based on GymMane by InlitX”** in its legal
notices. GymFi shows this notice in the app under **Settings → About** and in
[NOTICE](NOTICE), together with the copyright and license of the original
GymFi app. The original additional terms are in
[ADDITIONAL_TERMS.md](ADDITIONAL_TERMS.md).

Other credits:

- Exercise illustrations: [Workout Guide](https://github.com/bryllim/workout-guide)
  by Bryl Lim, based on [Everkinetic](https://github.com/everkinetic/data), and
  [Open Exercise Art](https://github.com/AlexMollard/Open-Exercise-Art) by Alex
  Mollard. Licensed under
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
- Font: Plus Jakarta Sans, by The Plus Jakarta Sans Project Authors, under the
  SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- Flutter and Dart packages: their notices are listed in the app under
  **Settings → About → Open-source licenses**.

See [CREDITS.md](CREDITS.md) for the complete list and the changes made.

If you share the app or a modified version, you must also share its source
code under GPL-3.0-only and keep these notices. You may not add restrictions
on top of the license.

## Disclaimer

GymFi is not a medical device. Nutrition and training information is for
general fitness use. Talk to a qualified professional before changing your
diet or exercise plan.
