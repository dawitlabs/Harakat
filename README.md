# Harakat

A native iPhone app that teaches beginners to read Arabic vowel marks. It covers the difference between سَ, سَا and سَّ, one five-question set at a time.

- iPhone, iOS 17 or later. Swift and SwiftUI, built on Linux with SwiftPM and xtool.
- No account, network, tracking or AI.
- No outside packages.

## Commands

Run these from the project root.

```bash
swift test --package-path Packages/HarakatCore   # grading, sessions, storage, haptic patterns
xtool dev build                                  # unsigned debug app in xtool/Harakat.app
xtool dev build -c release                       # unsigned release app
xtool dev                                        # signs, installs and opens it on a connected iPhone
```

Before the first `xtool dev`, read "Before it goes on a phone" in [docs/release-checklist.md](docs/release-checklist.md). It registers the bundle ID in whichever Apple account xtool is signed in to.

## Where things are

| Path | What it holds |
|---|---|
| `Packages/HarakatCore` | Everything that runs without an iPhone: Arabic text, lessons, grading, review dates, saving, haptic patterns. Tested on Linux. |
| `Packages/HarakatCore/Sources/HarakatCore/Resources/curriculum.json` | All 84 lesson items. Edit this file to change a lesson. |
| `Sources/Harakat/Practice` | The lesson thread, answer bar, mark keyboard and Sound Lens |
| `Sources/Harakat/Library` | Home, history, lessons, saved, review, progress |
| `Sources/Harakat/Listening` | Letter chart, listening, recording, import and scanning |
| `Sources/Harakat/Haptics` | Haptics Lab |
| `Sources/Harakat/Services` | Core Haptics, the iPhone voice, the recorder |
| `App` | Info.plist additions and the privacy manifest |
| `Artwork` | Icon source and export |

## 45-second demo

1. Open the app for the first time. It starts on سَ. Tap **si**, read the correction, then tap **sa**.
2. Tap **Try a longer sound**. Tap **Add alif** and watch سَ become سَا. Tap **Double the s** to see سَّ instead, then go back to **Add alif** and tap **Check**.
3. Tap **Compare**, then **Play both**. The bar that gets longer is the sound you hold.
4. Tap **Done** to close it. Open the menu at the top left, search for `salam` and tap السَّلَامُ. The bars show the s held first and the ā held later.

## More

- [Interaction checklist](docs/interaction-checklist.md)
- [Content review](docs/content-review.md)
- [Accessibility](docs/accessibility.md)
- [Privacy and licensing](docs/privacy-and-licensing.md)
- [Release checklist and blockers](docs/release-checklist.md)
- [Decisions](docs/decisions.md) and [gotchas](docs/gotchas.md)
