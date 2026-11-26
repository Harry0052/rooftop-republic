# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never run on a physical phone or tablet. | Dragging cards and bridges, telling a building tap from a bridge drag, and pinching all depend on feel. Everything was tested with scripted touches on a software renderer. | Run `docs/MANUAL_TEST.md` on real devices. |
| 2 | Small buildings at the default zoom. | On a 390-point-wide phone a roof cell is about 50 points wide at the default zoom (Canal Heights, the wider district, a little less). Touch areas cover the whole cell and the building on it, and pinch zoom goes to 2.4x, but the blueprint names tiny hit areas as a top risk. | Watch players on small phones; consider starting zoomed in on the part being built. |
| 3 | Audio has not been listened to by a person. | All sounds and the evening tune are synthesised by code and checked only numerically. Coin and build sounds play often and must not grate. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.rooftoprepublic`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore (Android App Bundle) and a Mac with Xcode (iOS). | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 6 | The pace has only been played by a script. | The reference player finishes both districts in about fifteen minutes of flawless play (`docs/city_report.txt`). How long people take is unknown; prices are first guesses. |
| 7 | Launch content is the blueprint's release set: two districts, five building types, three quests, one bridge upgrade. | The long-term list (a third district, skyline themes, eight types, a museum of your skyline) is not built. |
| 8 | Once both districts are complete there is nothing new to do. | The city keeps earning and can be rearranged. |
| 9 | Earnings while away use the device clock. | The game is offline by design. Setting the clock forward skips waiting (at most two hours count per absence); setting it back loses nothing. |
| 10 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 11 | Shape edges are not anti-aliased (the Compatibility renderer has no 2D MSAA). | Slightly visible on low-density tablets. |
| 12 | English only. | All text is in code and data; no localisation tables yet. |
| 13 | A tapped card stays selected after placing, until tapped again or coins run short. | Handy for building several of one kind; the card shows a teal outline while it is selected. |
| 14 | The debug APK manifest lists `android.permission.DUMP` (from Godot's debug template). | Confirm it is absent from the release build's manifest before upload. |
| 15 | Safe-area insets were only exercised with simulated values. | Real cut-out shapes should be checked on a notched device. |
