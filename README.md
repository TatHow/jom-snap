# Jom Snap!

A living-room party game for iPhone. The camera watches up to 4 players, shapes appear on screen,
and every round ends in a snapshot that scores where each body is.

**Version 1.2** includes:

- **Onboarding**: step into frame, get a colored ring, a cartoon face avatar is captured automatically,
  raise both hands to lock in (or the match starts 10 s after the first player is ready).
  Setup hints for distance, lighting and too many people.
- **Box Dodge**: telegraph, live, snapshot, reveal and scoreboard beats; 19-point body tracking;
  head −3, torso −2, arms/legs −1, clean round +5; outline check with person masks;
  3 clean rounds in a row double the next bonus; difficulty ramps each round.
- **AirPlay TV screen**: turn on Screen Mirroring and the TV gets its own full-screen game view
  while the phone shows host controls.
- **Touch Zones**: bubbles appear around each player; put the named body part (hand, head, foot, knee) inside.
- **Game menu** driven by gestures: raise a hand to point, hold still for 1.5 s to pick (tap fallback on the phone).
- Gestures: hands on head (pause), T-pose (skip), both hands up (resume / game menu).
- Snapshot gallery with Save to Photos and Share, optional durian box skin, back / ultra wide / front camera.

## Building

GitHub Actions (`.github/workflows/build-ipa.yml`) generates the Xcode project with XcodeGen and
builds an **unsigned** `.ipa` on every push to `main` and attaches it to the GitHub Release for the
current version (see Releases).

## Sideloading

The IPA is unsigned; a sideloading tool signs it with your Apple ID:

- **Sideloadly** (Mac/Windows): plug in the iPhone, drag the IPA in, sign in with your Apple ID, Start.
- **AltStore / SideStore**: open the IPA from Files with AltStore, or use My Apps → +.

Then on the iPhone: Settings → General → VPN & Device Management → trust your Apple ID, and turn on
Developer Mode (Settings → Privacy & Security) if asked. Free Apple IDs need re-signing every 7 days.
