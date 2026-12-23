# Decisions

- **Progress is one JSON file, not SwiftData.** The Linux iOS SDK has no SwiftData macro plugin. The file is written atomically with a backup, and the brief allows this.
- **Adding a required field to `AppState` needs a new version number and a migration.** Without them, older files read as damaged.
- **The store refuses to save until it has loaded.** Otherwise a file from a newer app version could be overwritten with an empty one.
- **Grading compares exact Arabic marks. Search ignores them.** They use separate code so a forgiving search can never mark an answer right.
- **Building a reading question closes its choices.** The build prompt names the sound, so the choices would be free.
- **Three misses show the answer.** The question then counts as unfinished and comes back tomorrow.
- **Leaving a set for Home clears the active set.** The next launch opens Home, with Resume at the top. Closing the app in the middle of a set reopens that set.
- **The iPhone voice is off by default and only reads whole words.** It is computer-made and nobody has checked it.
- **Built-in haptic recipes can't be changed.** Editing one makes a copy. "Restore built-in choices" resets what lessons and Sound Lens use and keeps personal recipes.
- **Holds stop after 3 seconds and previews after 10.** These are product choices, not iPhone limits.
- **English stays left to right on every iPhone, and digits are always Western.** Arabic text sets its own direction.

## Lesson screen: the letter is the screen (23 December 2026)

- Dawit rejected the first interface, which was stock SwiftUI. He chose a new direction from references: one huge letter, plus a sound you can drag across.
- The ground is near black and white. The vowel mark is the only colour. A right answer floods the screen from the mark.
- Red-orange never means "wrong". A wrong answer slides the mark to where that answer would put it, then back, with a written correction.
- The letters are drawn as outlines from a bundled typeface, so the mark can be coloured and moved apart from its letter. The system font can't promise that.
- The typeface is Vazirmatn at weight 640, cut down to Arabic (45 KB). Rubik and El Messiri were rejected because they misplaced marks. All 107 readings in the lessons were checked for a clean split between letters and marks.

## The whole app in the lesson's style (23 December 2026)

- Dawit approved the lesson screen, so every screen now uses it. The old thread, answer bar and mark keyboard are gone.
- **The coloured mark is `#F5410F` in light mode, not `#FF4A1C`.** The first one was 3.0 to 1 on the ground, right at the limit for large shapes. Small text uses the darker `#C9330A`.
- **Counts are drawn as strokes,** the same ones that stand for a consonant in the sound strip.
- **A wrong build stays on screen.** The correction names a mark that was placed, so clearing the letter would make it meaningless.
- **A dragged mark floats above the finger** and snaps to the nearest letter, so the finger never covers it.
- **The icon is حَ,** the first letter and vowel of ḥarakāt. Its stroke is drawn larger than in the typeface so it survives at 20 points.
- **`ScreenCheck` exists only in debug builds.** It opens one screen with made-up progress in a throwaway folder, for screenshots.

## Writing by hand (23 December 2026)

- **The app reads strokes itself.** The reader is in `HarakatCore/Writing`, works offline and never sends or saves the ink. It knows five marks and three long vowels, not every Arabic letter.
- **Tracing the letter is practice and is never graded.** The question already shows the letter, so only the marks and long vowels decide the answer.
- **Place decides the meaning.** The same short line is fatḥah above and kasrah below. A curl is ḍammah above a letter and wāw after it.
- **A stroke the app can't read is refused, not guessed.** A wrong guess would mark a right answer wrong.
- **Each mark is written in one stroke.** Tests use strokes drawn by formulas, so the limits in `StrokeShape` may need tuning to real fingers.
- **Words longer than four letters are written in parts,** so each letter stays big enough for a finger.

## Widgets and reminders (23 December 2026)

- **Reminders are local notifications, not Apple push.** Push needs a server and a network connection, and Harakat has neither. On the Lock Screen they look the same.
- **A reminder and a widget ask, and never tell.** They show the marked letter and the question. The choices open the app with that answer given.
- **Reminders only come on days when something is due, and stop after 14 days without opening the app.**
- **No URL scheme is registered.** Widget links reach the app without one, so other apps can't open answers.
- **New settings are optional values.** A required one would make older saved progress read as damaged.
- **The widget's App Group is worked out from the app's own ID,** because xtool may put a prefix on it. Without the group, widgets show readings but no due count.
- **No buttons that work inside the widget, no Siri and no Control Center control.** They need App Intents data that Apple's Mac tools generate.
