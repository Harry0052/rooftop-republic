# Manual test plan (physical devices)

Automated tests cover the rules, the save file and a scripted play-through.
They cannot judge feel, frame rate, sound or real fingers. Run this list on
real hardware before publishing. Mark each line PASS / FAIL and note the
device.

Suggested devices: one small Android phone (about 5.5", mid-range), one recent
iPhone with a notch or Dynamic Island, and one tablet if you intend to support
tablets.

## Install and first launch

- [ ] Fresh install starts with no network connection and reaches the home screen.
- [ ] Nothing important sits under the notch, status bar or home indicator.
- [ ] A new player follows the three guided steps (house, bridge, shop) without being told anything (watch, do not coach).
- [ ] The first bridge's commuters are noticed.

## Core feel

- [ ] Dragging a card: the building lifts above the finger and is visible; free cells light up; it lands on the cell it was over.
- [ ] Tap a card, then a cell, also works, and is understood.
- [ ] Dragging from a roof starts a bridge, not a scroll; the roofs it could join light up; the teal preview is clear.
- [ ] Buildings are easy to tap at the default zoom on the small phone; pinch zoom feels natural and taps still hit what is under the finger.
- [ ] Panning the zoomed city with one finger on the sky works and does not start bridges by accident.
- [ ] A refusal (no route, not enough coins, too wide for rope) is read and understood.
- [ ] Tapping a house explains its happiness; the four symbols are told apart without colour.
- [ ] Taking a bridge down: the warning names what it cuts off; the cut-off roofs and closed shops are obvious afterwards.
- [ ] Frame rate looks smooth with a full district and commuters on every bridge.

## Time and interruptions

- [ ] Phone call / notification shade: the game is paused when you return; nothing was lost.
- [ ] Press the home button, wait two minutes, reopen: a welcome-back note says what the city earned.
- [ ] Leave the app closed overnight: the note says time away counts for up to two hours.
- [ ] Set the device clock back a day and open the app: nothing is lost and nothing breaks.
- [ ] The daily gift can be claimed once a day.
- [ ] Android back button: closes a sheet or a selected card, then pauses, closes dialogs, leaves the app from home.
- [ ] Rotate the device: the game stays in portrait.

## Settings

- [ ] Music and sound sliders change volume independently; both at zero is silent.
- [ ] Vibration off stops all vibration.
- [ ] Reduce motion stills the commuters, birds and swaying trees; the game is still fully playable.
- [ ] Larger text applies on the next screen and nothing is clipped.
- [ ] How to play opens the short guide.
- [ ] Reset progress asks first, then starts a new city but keeps settings.
- [ ] Privacy and Credits & licences open and scroll.

## Progress

- [ ] Each quest and each district pays its reward once.
- [ ] Canal Heights opens when the Old Quarter is complete; steel bridges can be built after the third quest.
- [ ] Close and reopen the app at several points: buildings, bridges, coins, quests, districts and settings are all as they were.

## Sound (not yet reviewed by ear)

- [ ] Music loops without a gap or click, and is restful over ten minutes.
- [ ] Coin and build sounds are pleasant when heard dozens of times.
- [ ] The refusal sound is gentle.
