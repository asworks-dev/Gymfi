# Credits

## GymFi

GymFi is the original GymFi app, now combined with GymMane by InlitX.

- GymFi: https://github.com/asworks-dev/Gymfi
- Original GymFi app and Flutter code: Copyright (C) 2026 GymFi contributors
- License: GNU GPL-3.0-only (see [LICENSE](LICENSE))

The original GymFi app provides the food diary, training log, strength ranks,
progress stats, reports, AI assistant, backup and restore, and the Flutter
app structure. Its own code and design are licensed under GPL-3.0-only.

## GymMane

GymFi combines the original GymFi app with GymMane by InlitX.
**Based on GymMane by InlitX**

- GymMane: https://github.com/InlitX/GymMane
- Copyright (C) 2026 InlitX
- License: GNU GPL-3.0-only, with the additional attribution term in
  [ADDITIONAL_TERMS.md](ADDITIONAL_TERMS.md)

GymFi reuses GymMane 2.7.0's exercise library (converted to
`assets/data/exercises.json`), the exercise illustrations in `assets/art/`,
the body drawings (`lib/data/body_svg.dart`, `lib/data/body_svg_female.dart`,
`lib/data/body_art.dart`), the body map and exercise animation widgets
(`lib/widgets/body_map.dart`, `lib/widgets/exercise_art.dart`,
`lib/widgets/rank_body_map.dart`), and `assets/img/runner.png`. Much of the
workout flow and screen design follows GymMane. In particular, the Consistency
page (`lib/screens/consistency_screen.dart`) is modelled on GymMane 2.7.0's
home page, and the progress/activity screen (`lib/screens/activity_screen.dart`)
adapts GymMane 2.7.0's progress page, restyled in GymFi's palette.

## Exercise illustrations

The exercise art in `assets/art/` comes from
[Workout Guide](https://github.com/bryllim/workout-guide) by
[Bryl Lim](https://bryllim.com), which builds on pose artwork from
[Everkinetic](https://github.com/everkinetic/data).

Both are licensed under
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), and GymFi's
copy stays under that same license — the rest of the app is GPL-3.0-only.

**Changes made.** Each Workout Guide frame is a 512 × 512 SVG holding a single
`<path>`. That path data was lifted into one plain-text file per exercise —
three lines, one per frame — so the app draws it with `path_drawing` and tints
it with the current theme instead of shipping a fixed-colour image. The
geometry is untouched.

Every exercise in the catalogue names the illustration it uses in its `art:`
field, and the files under `assets/art/` are named after the Workout Guide
exercise they come from, so any frame can be traced back to its original.
Several exercises share one illustration when they are the same movement done
with different equipment.

**Taken straight from Everkinetic.** 88 illustrations that Workout Guide does
not use come directly from the Everkinetic `dist/svg/` drawings: each
exercise's two poses (`NNNN-relaxation.svg` and `NNNN-tension.svg`) were
rasterized, cropped to the same box so they stay aligned, recoloured for
monochrome display and vector-traced with potrace into a single path per pose,
the same treatment Workout Guide gives its Everkinetic frames. Those files hold
two lines instead of three.

**From Open Exercise Art.** `reverse-pec-deck` and `bayesian-cable-curl` start from
single drawings of [Open Exercise Art](https://github.com/AlexMollard/Open-Exercise-Art)
by Alex Mollard, under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/):
`reverse-pec-deck.svg` and `one-arm-cable-curl.svg`. The other two frames of each were made
by moving the arms and the machine parts of that same drawing; the body and the line weight
are unchanged.

## Fonts

Plus Jakarta Sans, by The Plus Jakarta Sans Project Authors
(https://github.com/tokotype/PlusJakartaSans), under the SIL Open Font
License 1.1 (`assets/fonts/OFL.txt`).

## GymFi assets

The GymFi app icon, the icon glyphs in `assets/glyphs/` and the tier medals
in `assets/medals/` are part of GymFi.
