# Jom Snap! — notes for Claude sessions

Jom Snap! is an iPhone camera party game, written in SwiftUI. Apple Vision tracks body poses, the TV gets its own screen over AirPlay, and every round ends in a snapshot that scores body parts. The design doc is a PDF in the Claude project, not in this repo.

More than one Claude account works on this repo. Read `docs/HANDOFF.md` first, and update it before you finish a session.

## Rules from Kelvin (the owner)
- **Never run the IPA build until Kelvin confirms.** Send mockup screenshots first. The build is `.github/workflows/build-ipa.yml`, started by hand (`workflow_dispatch`).
- Keep only the current release and one older one. The build's release job deletes older releases and `v*` tags automatically.
- Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` for each release. The build names the release `v<MARKETING_VERSION>`.
- Work on a branch (`claude/...`) and merge to `main` when Kelvin is happy. Don't push straight to `main`.
- The UI takes inspiration from party/sports games (bright, bouncy, mascot-hosted). Art comes from free CC0 packs, not vector art drawn in code (Kelvin, 2026-12-10). Kenney is preferred; `tools/art/README.md` shows how the 3D models (and the app icon) are rendered to HD PNGs. Credit art and music in docs/HANDOFF.md. Everything must look HD and crisp. Don't copy other games' characters or assets.
- Music is CC0 from OpenGameArt, one looping track per screen (`Audio/Music.swift`). New tracks go through `tools/make_music.py` so they loop without a click.
- The main player's hand picks on the staging and results screens. The hold time is a setting (`pointerHold`, default 3 s); use `GameEngine.pickHold`, never a fixed number.
- No iOS-style menus (Form/List/navigation bars/alerts). Every phone screen uses the themed blocks in `UI/PhoneViews.swift` (`ThemeScreen`, `ThemeCard`, `ThemeRow`, `ThemeToggle`, `ThemeChoice`, `ThemeButton`, `ConfirmButton`).

## Building
- The project is generated: `xcodegen generate` turns `project.yml` into `JomSnap.xcodeproj`, which is not committed. Info.plist keys live in `project.yml`.
- The IPA build runs on GitHub's `xcode-27` runner and pins Xcode 27.2 and XcodeGen 2.49.0, so a runner image update can't change the build. Xcode 27 (the iOS 27 SDK) is needed for the TV screen: from iOS 27, AirPlay only gets its own screen when `PhoneHostingController` registers it with `registerSceneAccessory`; without it iOS mirrors the phone. Keep the Info.plist scene entry too, for iOS 26 and earlier.
- GitHub's `xcode-27` machines sometimes never pick a job up (cancelled after 15 minutes: "not acquired by Runner of type hosted"). So the screenshot job runs on `macos-26` with Xcode 26.6 and the `SDK_BEFORE_IOS27` flag, which makes the iOS 27 call by name through the Objective-C runtime (`PhoneHostingController.registerByName`), and a separate `xcode27` job in the same workflow compile-checks with Xcode 27.2. The IPA build has the same fallback: dispatch it with `-f inputs[xcode]=26` only when Xcode 27 machines aren't available, and say so to Kelvin.
- There is no Mac or Swift toolchain in Claude's cloud container. Compile errors only show up in the GitHub Actions build. To check Swift syntax there, a tree-sitter parse catches syntax errors but not type errors.
- There are no unit tests yet.
- To show Kelvin real screens without a device, run `.github/workflows/screenshots.yml` (simulator, Debug, no IPA or release; a pushed commit message containing `[shots]` also starts it). It also records short Dodge & Grab clips (the `dodge` demo scene), shows the Settings crash log card, crashes once on purpose (`crashtest`) and copies the game's own log into the artifact (`shots/logs/`).
- Crashes: the game keeps its own log (`Diagnostics.swift`, Documents/Logs, visible in the Files app; inside LiveContainer it's under LiveContainer, Data, Application, the game's folder, Documents, Logs). Settings has a Share log button. A crash adds the Swift error line, the exception reason or the signal, and a backtrace. To turn backtrace addresses into code: the launch line gives the binary's load address and UUID; take address - load address + 0x100000000 and run `llvm-symbolizer --obj=<binary> <address>` with the release IPA's `Payload/JomSnap.app/JomSnap` (it keeps function names), or the `dsym` artifact of the build run for file and line.

## Code map
- `JomSnap/App/Diagnostics.swift`: the game's own log and crash catcher (see Building). Log only rare events with `Diagnostics.log` (screens, rotation, camera, audio, game steps), never per frame, and never player names or pictures.
- `JomSnap/Game/GameEngine.swift`: the whole game loop, a singleton on the main thread. Phases: title (camera off) → setup (the staging screen: live camera, face matching, game picker along the top) → modeIntro (how to play + ready) → telegraph → live → snapshot → reveal → scoreboard → results (live camera again, hand-picked "what's next" tiles). Also covers Party mode, gesture menus, the music cue for each screen (`updateMusic`), and profile recognition hooks.
- `JomSnap/Modes/GameMode.swift`: the `GameMode` protocol, `ModeKind` (every game), `MenuPages`/`MenuLayout`, `RoundContext` (with `aspect`, `wf`/`hf`, `unit` for sizing in landscape or portrait), plus Dodge & Grab, Statue Tag and Funny Faces.
- `JomSnap/Modes/MoreModes.swift`: the v1.7 games (Hole in the Wall, Laser Grid, Mirror Me, Paint Splat, Hot Potato, Rubber Band Jump, Team Shape, Rhythm Dodge, Boss Battle).
- `JomSnap/Game/Models.swift`: joints, poses, body parts and penalties, `GameSettings` (saved under the key `JomSnap.settings.v6`; it decodes field by field, so add new fields to its `init(from:)` instead of bumping the key), and `DrawItem` (every shape a mode can draw).
- `JomSnap/Game/Profiles.swift`: `ProfileStore`, players created ahead of time, each with a photo and Vision feature prints. Faces are matched to profiles only during setup; after that the game follows bodies. Don't add visible face checks mid-game: Kelvin found them confusing. The only mid-game use is the silent track-swap fix (`IdentityCheck`). Profile order is the main-player priority.
- `JomSnap/Camera/FaceRecognizer.swift`: runs the bundled FaceNet Core ML model (`Resources/FaceEmbedder.mlpackage`, made by `tools/convert_face_model.py` via `.github/workflows/face-model.yml`) and `IdentityCheck`.
- `JomSnap/Camera/`: the camera session (1080p video, full-res stills, rotation), plus Vision jobs: person outlines, faces, face prints, profile shots.
- `JomSnap/Audio/`: `Music` (looping background tracks, crossfades, ducking) and `SoundFX` (synthesized effects, built once, plus the announcer voice).
- `JomSnap/UI/`: `GameScreenView` (TV and phone game canvas, HUD), `GameUI` (Snappy mascot, GO!/SNAP! splash, `TitleOverlay`, `StagingOverlay` with see-through `PickerTileView`s and the `HandPointer`, how-to-play), `ModeShapes` (drawing for v1.7 modes), `BoxCharacter` (box buddies, `ShapesLayer`), `Overlays` (pause, scoreboard, `ResultsOverlay`), `PhoneViews` (host panel, gallery, profiles, settings).

## Conventions
- Positions in `DrawItem`s and poses are normalized to the camera image (0...1, top-left origin). Sizes are in camera-height units, and `aspect` (width / height) keeps circles round.
- Judging always runs on the phone's own camera frame. TV lag only shifts warnings (`settings.tvDelay`).
- Tabletop mode (no AirPlay) plays on the phone's screen with upper-body scoring, in portrait or landscape (`OrientationLock` in `AppDelegate.swift`). TV mode is always landscape.
- Comments explain why, in plain words. Keep the bright party style: `Theme`, `PillBanner`, `partyCard`.
