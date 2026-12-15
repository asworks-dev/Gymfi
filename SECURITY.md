# GymFi security and data map

This page is the setup and privacy reference for the app. It records where data
lives, which services receive it, and how API keys are stored.

## API keys

Keys are entered in **Settings → API keys**. They are never written to an
`.env` file, `SharedPreferences`, the folder mirror, a backup, or a log line.

`SecureKeyVault` stores each key in the platform secure store:

- Android: Keystore-backed secure storage, private to this app install and user.
- iOS/macOS: Keychain, private to this app and user.
- Windows: DPAPI, private to the Windows user.
- Web: the browser origin's secure storage. A different origin cannot read it.

The names are `gymfi.ai.gemini`, `gymfi.ai.groq`, `gymfi.food.usda` and
`gymfi.food.spoonacular`. The retired `gymfi.ai.grok` key is deleted on load and
is never used as a Groq key.

A second install or a second device has a different secure store. Add the keys
again after moving a backup. This is why keys are absent from every backup.

## What is stored on this device

| Data | Where |
|---|---|
| Settings, diary, workouts, weight, recipes, chats, day summaries | `SharedPreferences` |
| Second copy of the same vault | `<app support>/vault/*.json`, one file per key, atomic writes |
| Profile photo, banner, progress photos, exercise demos | app documents `photos/` |
| API keys | platform secure store (table above) |
| Pre-restore snapshot | `SharedPreferences`, deleted after the undo window |

The folder mirror is a recovery copy, not an export. Both copies stay inside the
app sandbox and are removed when the app is uninstalled.

## Backups

**Settings → Data → Export** writes one ZIP file:

- `backup.json` with settings, meals, workouts, weight history, recipes, vault
  foods, custom exercises, day summaries and AI chats.
- `media/` with the profile photo, banner, progress photos and exercise demos.
- `checksums.json` with a SHA-256 for each entry.

API keys are deliberately excluded. A restore validates the archive and
checksums before it changes the vault, asks before replacing, and keeps a
snapshot so the action can be undone. Merge adds the file to the current vault
without overwriting it.

## Network destinations

The app only contacts a service when the feature that needs it is used.

| Feature | Destination | Data sent |
|---|---|---|
| Gemini chat | `generativelanguage.googleapis.com` | prompt, chat context, tool schema; key in the request header |
| Groq chat / speech | `api.groq.com` | prompt, chat context, tool schema or recorded audio; key in the request header |

A greeting or training question sends today's calorie and protein totals, but not
meal names. Today's meal names are included only when the message asks about
food, the diary, a recipe or nutrition.
| Web search (optional) | `freeserp.ai` | the search query |
| Food search | USDA, Open Food Facts, Spoonacular | the food query |
| Barcode | Open Food Facts, USDA, Spoonacular | the barcode |

No analytics, advertising or crash-reporting SDK is included.

## Permissions

- Camera: barcode scan and progress photos. Requested only when used.
- Microphone: AI voice input. Requested only when the mic button is used.
- Photos: choosing a profile photo, progress photo or exercise demo.

The app does not ask for contacts, location, calendar or background tracking.

## Local checks

`test/security_test.dart` checks that keys never appear in preferences or a
backup, and that an old plaintext key is removed after it moves to the secure
store. The app has no key logging path. `test/audit_r31_test.dart` checks the
ZIP and JSON export/import paths, including checksums and media.
