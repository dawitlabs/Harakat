# Privacy and licensing

## Privacy

- The app makes no network requests and has no account, ads, analytics or tracking.
- Answers, notes and settings are in one file in the app's own storage. iPhone backups include it.
- Reminders are off until someone turns them on. They are set on the phone, with no push server.
- Widgets read a copy of the review dates from storage that only Harakat and its widget can open. Answers and notes are not copied.
- Voice recordings go to a temporary folder. They are deleted when the recorder closes, and any left over are deleted at the next launch.
- A scanned photo is read on the phone and not kept.
- Private practice stays in memory and is never written.
- Problem reports stay on the phone and are included in **Export my data**.
- The app asks for the microphone or camera only when someone taps to use it.
- Learner text and audio are never logged.

`App/PrivacyInfo.xcprivacy` declares no tracking and no collected data. It lists system uptime (reason 35F9.1), which times haptic playback.

## Licensing

| Part | Source |
|---|---|
| Lessons | Written for Harakat |
| Icon | The letter حَ from Vazirmatn, with its stroke redrawn larger. The font licence allows logos. The source is `Artwork/icon.svg`. |
| Fonts and symbols | Apple's system fonts and SF Symbols, used through the system and not bundled. The large Arabic letters use a bundled open typeface, described below |
| Speech | The iPhone's own Arabic voice, off by default. Not bundled. |
| Packages | None from outside this repository |

Apple does not allow SF Symbols in app icons or logos. The icon does not use one.

## Bundled typeface

`App/HarakatLetters.ttf` is a cut-down copy of Vazirmatn, © 2015 The Vazirmatn Project Authors, under the SIL Open Font License 1.1. The licence ships in the app as `HarakatLetters-OFL.txt`.
