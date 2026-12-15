# GymFi v1.2.2 — self-host bundle

This folder holds the compiled web app of GymFi v1.2.2 (build 5), ready to
serve for self-hosting and testing.

Source code: https://github.com/asworks-dev/Gymfi

## Run locally

Needs Python 3, or any static file server.

    cd web
    python -m http.server 8080

Open http://localhost:8080 in a modern browser (Chrome, Edge, Firefox, Safari).

## Host it online

Upload the contents of `web/` to any static web host: Apache, Nginx, GitHub
Pages, Cloudflare Pages, Netlify, and so on. Set the site root to `web/`. No
server code or database is needed. Use HTTPS if you want browser storage and
clipboard features to work fully.

## Notes

- Data (meals, workouts, weigh-ins, progress photos, chats) is saved in this
  browser's local storage for the URL you use. Use the same browser profile
  and URL to keep the data. Clearing site data removes it. Export a backup
  from Settings -> Data -> Export Full Vault.
- No API keys are included. Add your own under Settings -> API keys. Gemini or
  Groq keys are for the AI assistant; USDA and Spoonacular keys are for food
  search. Open Food Facts needs no key.
- Backups leave API keys out by default. A backup includes them only when you
  choose With API keys; they are then added as a plain-text `.env` file inside
  the ZIP.
- The Android APKs are attached to the same GitHub release.
- To rebuild the web app from source:

      flutter pub get
      flutter build web --release

## License and credits

GymFi is free software under GNU GPL-3.0-only, with no warranty.
Original GymFi app and Flutter code: Copyright (C) 2026 GymFi contributors.

GymFi combines the original GymFi app with GymMane by InlitX.
**Based on GymMane by InlitX**
GymMane: Copyright (C) 2026 InlitX, GNU GPL-3.0-only with the additional
attribution term in ADDITIONAL_TERMS.md.

GymFi's Consistency page and progress views are adapted from GymMane 2.7.0's
home and progress pages. Parts of the Settings layout follow GymMane 2.7.0's
profile and settings screens. The exercise library and artwork also come from
GymMane.

Other credits (exercise illustrations CC BY-SA 4.0, Plus Jakarta Sans font
OFL 1.1) are in CREDITS.md and NOTICE, and inside the app under
Settings -> About.

## Files in this bundle

- `SELF-HOST.md` — this file
- `web/` — the built web app (`index.html` and assets)
- `LICENSE` — full GNU GPL-3.0-only license text
- `NOTICE` — copyright, license and attribution notices
- `ADDITIONAL_TERMS.md` — GymMane section 7(b) attribution term
- `CREDITS.md` — full credits and third-party licenses
