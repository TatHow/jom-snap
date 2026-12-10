# Handoff

Update this file at the end of every session: what changed, what's unverified, and what's next.

## Current state (2026-12-10: v1.7.1 released from branch `claude/v1.7-portrait-new-games`; 1.8 work continues there, not built)
- Released builds: v1.7.0 (current, built from this branch on 2026-12-10 after Kelvin confirmed) and v1.6.0. The build's cleanup step deleted everything older.
- Only the `-xcode16` IPA works. The Xcode 26 build has failed since at least v1.6: the type checker timed out on the reveal-label expression in `GameScreenView.swift`, and the workflow hid the failure (`|| true`) and shipped an IPA with no binary. 1.7.1 on this branch splits that expression and makes the workflow fail properly; it still needs to be built after Kelvin confirms. It has not been play-tested on a device yet. The mockups are in the Claude project files under `mockups-v1.7/`.

## 1.8 work in progress (on the same branch, after v1.7.1 was released)
Kelvin's new flow (2026-12-10). Mockups: project files `mockups-v1.8/`.
- **Title screen** (`Phase.title`, `TitleOverlay`): camera off; big Start; saved players bottom right (first 4, then "+N", tap → players page on the phone); gear on the phone.
- **Start** (`GameEngine.startFromTitle`) asks for camera access, turns the camera on (default now ultra-wide) and opens the **staging screen** (`Phase.setup`, `StagingOverlay`). There is no separate menu phase or "raise both hands to lock in" any more: picking a game locks in whoever is in frame (`lockPlayers`).
- Staging keeps matching faces to profiles (every 0.35 s until each person has 3 looks, then every 2 s), with see-through profile pictures over heads. The old "settled" lock is gone, so wrong early guesses fix themselves. Still no visible face checks once a game starts.
- **Game picker along the top** (Kelvin: "top, not the middle"): one row of 5 tiles (landscape) or 2 × 2 (portrait), see-through, with ◀ ▶ arrows that wrap (`MenuPages`, `MenuLayout`). Dodge & Grab's stages page the same way; ◀ on the first stage page goes back.
- **Hand pointer** (Kelvin: "literal hand location, no virtual hand"): the main player's right wrist (left only if the right isn't seen), pushed a little toward the fingers, mapped from camera to screen with the same fill-crop the view uses (`GameEngine.screenPoint`, `viewAspect` reported by the TV view, or the phone in tabletop). It only counts with the forearm raised (wrist above elbow). Hold 5 s on a tile or arrow to pick (`GameEngine.pickHold`). Unverified: Vision's left/right with a mirrored picture (`Gestures.pointingHand` swaps them when `mirrorView` is on).
- **Phone menus are all themed** now (`PhoneViews.swift`): our own page stack (`PanelHost`/`PanelPage`) instead of NavigationStack, cards/toggles/pill choices instead of Form, "tap again to confirm" instead of alerts. Players page is a card grid with drag and drop (`.draggable`/`.dropDestination`, `ProfileStore.move(_:to:)`), edit page with retake photo (`ProfileStore.updatePhoto`).
- **Art** (Kelvin: "no vector art, get free art online"): the title crew (`Crew*`) and every game tile (`Tile*`, `ModeKind.art`) are Kenney 3D models, **CC0, by Kenney (kenney.nl)**: Cube Pets, Platformer Kit, Holiday Kit, Mini Arena, Mini Arcade, Blaster Kit. kenney.nl itself is blocked here, so they came from the GitHub mirror `shorepine/kenney` and were rendered to 1000+ px transparent PNGs with three.js in headless Chromium (soft key light, 3/4 view, trimmed). To add more: render the `.glb` the same way and add a single-PNG universal imageset.
- **Title screen** follows Kelvin's reference: warm studio, logo with a lens "o", crew on a podium around Snappy, polaroids, big START ("PRESS TO PLAY"), Gallery, player badges, corner brackets. No "How to play" button (Kelvin).
- **AirPlay**: `UIApplicationSupportsMultipleScenes` must be true, or iOS never creates the TV scene and mirrors the phone at its own shape. The phone stays dark (title screen too) while the TV plays. With the iOS 27 SDK, also call `registerSceneAccessory(.externalNonInteractive(...))`.
- **Real screenshots without a device**: `.github/workflows/screenshots.yml` builds Debug for the simulator and saves screenshots as an artifact (no IPA, no release). Start it by hand, or push a commit whose message contains `[shots]`. The simulator has no camera, so `ScreenshotDemo` (Debug only, bottom of `GameEngine.swift`) feeds a plain room picture with three pretend bodies and sample profiles when launched with `-JomSnapDemo title|staging|players|settings` and `-JomSnapDemoPortrait YES|NO`.

## What v1.7 adds
- Nine new games, all on the same engine: Hole in the Wall, Laser Grid, Mirror Me, Paint Splat, Hot Potato, Rubber Band Jump (lompat getah), Team Shape, Rhythm Dodge, Boss Battle. Also Party mode (3 random games, one scoreboard).
- Touch Zones was not re-added. It was folded into Dodge & Grab's stars in v1.5.
- Tabletop mode now works upright (portrait) as well as landscape, with a "Tabletop screen" setting: follow the phone, portrait, or landscape. TV mode stays landscape.
- UI pass:
  - Snappy, a camera mascot drawn in code.
  - Big GO! and SNAP! splashes.
  - The game menu is now a paged board of 6 tiles per page, with NEW! badges.
  - Before each game there's a how-to-play screen where every player raises both hands to say they're ready.
- Profiles:
  - Host panel → Players → Profiles. Create a profile with a name and a 3-2-1 photo from the game camera, rename it, delete it, save a guest from the current session as a profile, or delete all face data.
  - **1.7.1: a real face-recognition model.** `JomSnap/Resources/FaceEmbedder.mlpackage` is FaceNet (facenet-pytorch InceptionResnetV1, VGGFace2 weights), converted by `tools/convert_face_model.py` in the `face-model.yml` workflow (runs on pushes that change the converter, and commits the package). Input: 160x160 RGB face. Output: 512 numbers, compared by cosine similarity (same person about 0.6 to 0.9, strangers under 0.35). `Camera/FaceRecognizer.swift` straightens the face by the eye line, crops it and runs the model. It is not called `FaceEmbedder` because Xcode generates a class with the model's name. The build fails if `FaceEmbedder.mlmodelc` is missing from the app. **Licence:** VGGFace2 is a research dataset; swap the model before any App Store release.
  - Profiles store `embeddings` (signatures). Profiles saved by 1.7.0 (old Vision feature prints) rebuild their signature from the saved photo on first launch.
  - Setup matching (Kelvin's rule: profiles are made ahead of time, faces matched only at setup): each person's signatures over several frames vs every profile (`ProfileStore.similarity`, median), best pairs overall win, threshold 0.45, locks after 6 frames. The host can fix a match in "Who's who".
  - **Fix for "wrong players getting points":** body tracking can swap two people who cross paths. At every snapshot, and about once a second during play, `IdentityCheck.swaps` compares the face at each body with each player's profile and session faces. If a face clearly belongs to another player (similarity ≥ 0.6, beating the runner-up by 0.15), the two tracks are swapped back before scoring. This is silent: no pop-ups or name changes, the profile picture just stays on the right person. Kelvin found visible mid-game face checks confusing, so keep it silent.
  - Each player's profile picture and name float above their head during setup and play (`PlayerTagsLayer`).
- **Main player and priority (1.7.1, Kelvin).** The Profiles screen is a drag-to-reorder priority list (`ProfileStore.move`; array order = priority). The main player is the highest-priority person in frame, guests below all profiles. A kid becomes main player only when nobody higher is playing. The main player wears a crown over their tag and is the only one who can skip (T-pose), pause, continue from results, or take the menu cursor first.
- **Pause gesture (1.7.1, Kelvin: "the game pauses and no one knows why").** Old: both hands on head, anyone, any time (fired by accident in poses). New: the main player crosses forearms in an X in front of the chest for 2 s, only between rounds (how-to-play, reveal, scoreboard). A "Pausing..." meter names who is doing it first, and the pause screen says who paused. The phone's Pause button still works any time.
- Settings key bumped to v6, so settings reset once after updating.
- The build's release job now keeps only the newest two releases.

## Unverified / risks
- Face model thresholds (`ProfileStore.matchThreshold` 0.45, `sureThreshold` 0.6, `IdentityCheck.margin` 0.15) are from FaceNet's typical numbers, not measured on device. Kids who look alike and faces far from the camera (under ~40 px wide are skipped) are the likely weak spots.
- `Gestures.armsCrossed` thresholds are untested on a real pose stream.
- All the new modes' timings and sizes (`unit`, `wf`/`hf`) were tuned on paper. Play-test them in a living room and on the iPhone Duo in portrait.

## Next
1. Kelvin reviews the 1.8 mockups; bump to 1.8.0 and build only when he confirms. Then tune thresholds and timings from his feedback.
2. Merge this branch to `main` once Kelvin is happy.
