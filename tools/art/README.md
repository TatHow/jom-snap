# Art renders

Every picture in the game is a CC0 Kenney 3D model (kenney.nl) rendered to a large transparent PNG, plus the app
icon, which is one 3D scene. Nothing is drawn as vector art.

Setup (once): make a folder `www/` holding `render.html` and `icon.html` from here, `three/` (the `three` npm
package) and `kenney/<kit>/*.glb` (models from the GitHub mirror `shorepine/kenney`, since kenney.nl blocks
scripted downloads). Point `root` in `render.js` and `icon.js` at that folder. Playwright's Chromium renders it
headless with SwiftShader.

- Tiles and crew: `node render.js jobs.json`, where each job is `{model, out, size, yaw, pitch}` (tiles: 1100 px,
  yaw -28, pitch 16; crew: 1700 px, yaw -22, pitch 12). Trim the transparent edges, pad to a square, and add it
  as a single universal PNG imageset.
- App icon: `node icon.js icon.json`. The fox (Cube Pets) steps out of a tilted polaroid with two Platformer
  stars, over the game's coral-to-orange party gradient. Save it as a 1024 px RGB PNG (no transparency) in
  `AppIcon.appiconset`.
