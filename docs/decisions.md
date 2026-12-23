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
- The other screens keep the old look until this one is approved. `PracticeThreadView` and its parts stay until then.
