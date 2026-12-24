<div align="center">
  <img src="docs/screenshots/gymfi-hero.png" alt="GymFi hero banner with the Consistency, Train, Fuel, Ranks and Progress screens" width="100%" />
  <h1>GymFi</h1>
  <p><strong>Offline-first nutrition and training tracker for Android.</strong></p>
  <p>
    <img alt="License: GPL-3.0-only" src="https://img.shields.io/badge/license-GPL--3.0--only-blue.svg" />
    <img alt="Flutter" src="https://img.shields.io/badge/Flutter-app-02569B.svg?logo=flutter&logoColor=white" />
    <img alt="Android 7.0+" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84.svg?logo=android&logoColor=white" />
  </p>
  <p><strong>Built by the GymFi project</strong><br />
  <sub>Free and open source. Your data stays yours.</sub></p>
</div>

GymFi combines the original GymFi app with GymMane's training tools. Track
meals and macros, build a weekly training plan, log sets, see strength ranks,
keep progress photos and back everything up in one ZIP file. Your data stays
on your device. There are no accounts, ads or analytics.

## Screenshots

| Fuel | Train | Ranks |
| --- | --- | --- |
| <img src="docs/screenshots/fuel.png" alt="Fuel page: calories, protein, carbs, fats, sodium, bodyweight and quick food search" width="240" /> | <img src="docs/screenshots/train.png" alt="Train page: weekly split, today's workout and exercise list" width="240" /> | <img src="docs/screenshots/ranks.png" alt="Ranks page: front and back body map with overall strength rank" width="240" /> |

| Consistency | Progress | Private |
| --- | --- | --- |
| <img src="docs/screenshots/consistency.png" alt="Consistency page: today's focus, week strip, weekly numbers and activity grid" width="240" /> | <img src="docs/screenshots/progress.png" alt="Progress page: volume, body weight, activity heatmap, session totals and muscle map" width="240" /> | <img src="docs/screenshots/private.png" alt="Export backup sheet with image and API key choices" width="240" /> |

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
- **Today's focus**: one card picks your training day from your split or weekly
  routine and starts the workout in one tap. When a session is logged, the
  card flips to logged for today.
- **This week**: a week strip shows each day; weekly volume, sets, new PRs and
  days trained sit beside your weekly goal ring.
- **Activity grid**: 12 months of day squares coloured by sets logged or a
  trained mark. Tap any day to mark it trained, skipped, sick, travel, injury
  or rest, and pick a green, blue or gray heat tone.
- **Streak and Progress page**: the streak pill and **See all** open the
  Progress page. It holds 30-day volume, body weight, the 12-month activity
  grid, sessions, sets, estimated time, total weight lifted, and a front and
  back muscle map for the last week or 30 days with sets per muscle against
  your target.
- **Weekly routine**: put split days on each weekday, with automatic rest days.
  Consistency and Train read the same routine, so today's focus matches the
  day Train opens.

### Train
- 500+ exercises with two-frame animated guides, instructions and muscle
  groups.
- Build your weekly split, reorder exercises and pick a day for each weekday.
- Live session with set logging, checkpoints and a session in progress that
  survives a restart.
- Add your own exercises with your own image or video demo.
- Favourite exercises for quick access.

### Ranks
- **11 muscle groups**: chest, back, shoulders, biceps, triceps, forearms,
  abdomen, quads, hamstrings, glutes and calves each carry their own rank.
- **One index**: every rank comes from your best set in training or a manual
  PR. Estimated 1RM (reps capped at 10) is compared with a strong lifter of
  your sex, age, height and weight. 100 is the Proficient reference point.
- **Eight tiers**: Untrained, Novice, Intermediate, Proficient, Advanced,
  Elite, World Class and Olympian, each with three sub-levels (III, II, I).
  The tier ladder opens a guide that explains every band.
- **Body map**: front and back drawings coloured by tier. Tap a muscle to see
  its rank, the best set behind it, PRs, the next target weight for your usual
  reps, and exercises that train it. The overall plaque shows your next tier,
  progress, muscles ranked and average index.
- **Manual PRs**: log a PR outside a workout. Ranked lifts move the muscle
  rank; any other exercise is kept in that muscle's history.
- **Rank-up banner and share card**: a new rank triggers a medal banner, and
  the rank card can be saved as a PNG image.

### Stats
The Stats tab is titled **Progress** inside the app and keeps the long view of
your body and training:
- **Goal card**: choose Lose fat, Maintain, Build muscle or Recomposition. Each
  goal change starts a new goal phase, so the big number shows the change
  since the current phase started. With more than one phase, the card also
  shows the phase position and your all-time change.
- **Weight trend**: 1M, 3M, 1Y and All ranges, goal phase marks, and a tap on a
  point opens that day's detail. Log one weigh-in per day; adding again
  replaces today's.
- **Progress photos**: search by date, add photos from the device, browse a
  photo strip with dates, open a gallery grouped by month (three across), and
  view a full-screen album with swipe or arrows, a note per photo and remove.
- **History month by month**: calendar, workouts, volume, estimated time,
  every session with its exercises and sets, and closed-day nutrition
  summaries.
- **Progress share card**: save your weight trend as a PNG, alone or with the
  first and latest progress photos.
- **Reports**: Summary, Training, Nutrition or Everything, for 7, 30, 90 days
  or a custom range. Export as PDF, copy as Markdown or save as CSV.
- **More share cards**: streak, muscles worked, strength rank and nutrition
  history.
- **Progress page**: open it from **See all** or the streak pill on
  Consistency for the combined consistency, volume and muscles view.

### Backup and restore
- One ZIP file: `backup.json` with the vault, a `media/` folder with your
  profile photo, banner, progress photos and exercise demos, and
  `checksums.json` to detect damage.
- Choose **With images** for a full backup or **Without images** for a smaller
  file that keeps dates and notes.
- Restore can merge two vaults or replace the current one, with an undo copy.
- Old JSON backups still import.
- API keys are left out unless you choose **With API keys**. They are then
  added as a plain-text `.env` file inside the ZIP, after a warning, and a
  restore asks before putting them back.

### Privacy
- The vault, photos and chats live on your device.
- No accounts, no ads, no analytics or crash reporting.
- Network calls happen only for the features that need them: the AI assistant
  (your Gemini or Groq key), food search and barcode lookup, and optional web
  search.
- API keys are stored in the platform secure store and never shipped in the
  app. See [SECURITY.md](SECURITY.md) for the full data map.

## Download

Get an APK from the [Releases page](https://github.com/asworks-dev/Gymfi/releases/latest).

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

Published release APKs are signed with the project's private release key. The
key is not in the repository: add `android/key.properties` and your own
keystore to sign a release build. Without `key.properties`, a local release
build falls back to the debug signing key and is for testing only.

Other checks that do not need Flutter:

```shell
node tools/no-bundled-keys.mjs
node tools/catalog-check.mjs
```

## Self-host the web build

Release `v1.2.2` includes `GymFi-v1.2.2-selfhost.zip`: the built web app with
`LICENSE`, `NOTICE`, `ADDITIONAL_TERMS.md`, `CREDITS.md` and `SELF-HOST.md`.
The same guide is in [SELF-HOST.md](SELF-HOST.md).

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

GymFi is the original GymFi app, extended with parts of GymMane by InlitX:

- **Original GymFi app and Flutter code** — food diary, training log,
  strength ranks, progress stats, AI assistant, backup and more.
  Copyright (C) 2026 AsWorks. Licensed under **GPL-3.0-only**.
- **GymMane by InlitX** (https://github.com/InlitX/GymMane) — exercise library,
  exercise illustrations, body drawings, parts of the workout flow, the
  Settings layout, and the home and progress pages adapted for GymFi's
  Consistency page and progress views. Copyright (C) 2026 InlitX. Licensed
  under **GPL-3.0-only** with an additional attribution term.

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
