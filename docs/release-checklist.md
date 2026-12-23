# Release checklist

## Blockers

1. **The app has never run on an iPhone.** No phone was connected to this laptop, and there is no iPhone simulator on Linux. Layout, animation, sound, haptics and VoiceOver are all unseen.
2. **The signing account needs a decision.** See below.
3. **The Arabic is unreviewed.** See [content-review.md](content-review.md).
4. **There are no human recordings.** Lessons rely on what learners see and feel.
5. **No beginner has tried it.** The brief asks for five.

## Before it goes on a phone

xtool is signed in with a client's Apple key. Running `xtool dev` now would register `dev.dawit.harakat` in that client's account. Either sign xtool in to the right account first, or decide that this is fine.

Then connect and unlock the iPhone, tap Trust, turn on Developer Mode, and run `xtool dev`.

## First run on the phone

- [ ] The icon looks right on the Home Screen, in light, dark and tinted modes
- [ ] The first question appears straight away, and the lesson text loads
- [ ] سَ, سَّ and سَّا are fully visible, with no mark cut off
- [ ] Tap si, then sa. Close the app and open it. It returns to the same place.
- [ ] Sound Lens plays A, B and both
- [ ] Haptics Lab: strength ladder, texture ladder, touch pad, Stop
- [ ] The strongest tap and hold, a call coming in, and going to the Home Screen while something plays
- [ ] The sidebar follows the finger, and can be cancelled halfway
- [ ] Record, play back, and refuse the microphone
- [ ] Airplane mode from launch to the end of a set

Write down the iPhone model, the iOS version, and what felt different from the description.

## Passed on this laptop, 23 December 2026

- 77 core tests
- Debug and release builds for `arm64-apple-ios`, unsigned. The release app is 6.3 MB.
- The packaged app holds the lesson file, icon, permission text and privacy manifest.

This shows that the code compiles and the rules work. It says nothing about how the app looks or feels.

## Measurements still needed

| Target | Result |
|---|---|
| First question within 1.5 s of a cold launch | Not measured |
| Visible tap feedback within 100 ms | Not measured |
| Smooth scrolling | Not measured |
| 1,000 saved sets load quickly | Load 0.53 s and save 0.28 s, in a debug build on this laptop. Not measured on a phone. |

The `feedback` signpost under `dev.dawit.harakat` marks the time from a tap to feedback. Reading it needs Instruments on a Mac.

## Icon

Edit `Artwork/icon.svg`, then export:

```bash
cd Artwork
rsvg-convert -w 1024 -h 1024 icon.svg | magick - -background '#00695F' -alpha remove -alpha off -define png:color-type=2 AppIcon.png
```

xtool copies the PNG into the app. An App Store upload also needs an asset catalogue, which has to be compiled on a Mac.

## Before a store submission

- [ ] Every blocker above is closed
- [ ] The version and build number in `App/Info.plist` are raised
- [ ] The sentence in Credits about unreviewed Arabic is updated
- [ ] The App Store privacy answers match [privacy-and-licensing.md](privacy-and-licensing.md)
- [ ] `swift test --package-path Packages/HarakatCore` and `xtool dev build -c release` both pass on the final commit
