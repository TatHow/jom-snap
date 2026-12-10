# Handoff

Update this file at the end of every session: what changed, what's unverified, and what's next.

## Current state (2026-12-10, v1.7.0 on branch `claude/v1.7-portrait-new-games`)
- Released builds: v1.6.0 (current) and v1.5.0. Older releases (v1.1–v1.3) and tags (v1.0–v1.3) are still on GitHub; the next build's cleanup step will delete them.
- **v1.7 is not built yet.** Kelvin asked to see mockups first and to build only when he confirms. The mockups are in the Claude project files under `mockups-v1.7/`.

## What v1.7 adds (unbuilt, so not compiled yet)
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
  - Recognition works by comparing Vision image feature prints of face crops (`ProfileStore.match`).
  - During setup, a saved player is recognized and greeted ("Hi, Kelvin!"). Between rounds, faces are checked again, and if two people's trackers got swapped, they're swapped back.
- Settings key bumped to v6, so settings reset once after updating.
- The build's release job now keeps only the newest two releases.

## Unverified / risks
- The code has never been compiled: there was no Xcode in the cloud container. Expect a round of compile fixes on the first CI build.
- Face recognition uses general image feature prints, not a face-identity model. Tune `ProfileStore.matchThreshold` (0.62) on a device. If it's not reliable enough, bundle a small Core ML face-embedding model.
- All the new modes' timings and sizes (`unit`, `wf`/`hf`) were tuned on paper. Play-test them in a living room and on the iPhone Duo in portrait.

## Next
1. Kelvin reviews the mockups and gives the go-ahead → run Actions → Build IPA on this branch (or merge to main first), then fix any compile errors.
2. Play-test, tune thresholds, then merge to `main`.
