# Handoff

Update this file at the end of every session: what changed, what's unverified, and what's next.

## Current state (2026-12-10, v1.7.0 on branch `claude/v1.7-portrait-new-games`)
- Released builds: v1.7.0 (current, built from this branch on 2026-12-10 after Kelvin confirmed) and v1.6.0. The build's cleanup step deleted everything older.
- Only the `-xcode16` IPA works. The Xcode 26 build has failed since at least v1.6: the type checker timed out on the reveal-label expression in `GameScreenView.swift`, and the workflow hid the failure (`|| true`) and shipped an IPA with no binary. 1.7.1 on this branch splits that expression and makes the workflow fail properly; it still needs to be built after Kelvin confirms. It has not been play-tested on a device yet. The mockups are in the Claude project files under `mockups-v1.7/`.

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
  - Recognition compares Vision image feature prints of face crops.
  - **1.7.1 change (Kelvin's feedback: v1.7.0 kept confusing people).** Faces are used only during setup, to match people to profiles created ahead of time. Each person's prints over several frames are compared to every profile (`ProfileStore.cost`, median distance), and the closest pairs overall win, each profile used once (`GameEngine.matchProfiles`). A match locks after 6 prints. The host can fix any match in the phone's "Who's who" picker, which locks it and teaches the profile that print. Once the match starts there are no face checks at all: the game follows bodies only.
  - Each player's profile picture and name float above their head during setup and play (`PlayerTagsLayer`).
- Settings key bumped to v6, so settings reset once after updating.
- The build's release job now keeps only the newest two releases.

## Unverified / risks
- Face recognition uses general image feature prints, not a face-identity model. Tune `ProfileStore.matchThreshold` (now 0.75, which only rules out clear strangers) on a device. If it's not reliable enough, bundle a small Core ML face-embedding model.
- All the new modes' timings and sizes (`unit`, `wf`/`hf`) were tuned on paper. Play-test them in a living room and on the iPhone Duo in portrait.

## Next
1. Kelvin play-tests v1.7.0. Then tune thresholds and timings from his feedback.
2. Merge this branch to `main` once Kelvin is happy.
