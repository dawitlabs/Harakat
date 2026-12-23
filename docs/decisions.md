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
