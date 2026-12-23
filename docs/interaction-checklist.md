# Interaction checklist

One row for each pattern in section 02 of the brief.

**Built** means it is in the code and the app compiles. **Tested** names the rule that a Linux test covers. **Drawn** means the screen was captured from an iPhone 13 Pro Max on iOS 27.0 on 23 December 2026 and looked right. Nobody has worked through its taps, drags or VoiceOver yet.

| Pattern | Screen | States handled | Accessibility in code | Tested on Linux | Device evidence |
|---|---|---|---|---|---|
| Home and suggestions | `HomeView` | Resume, due, nothing due, suggested topic, newcomer | Rows are buttons with a title and detail | Suggested topic, due list, first set | Drawn |
| Bottom navigation | `MainView`, `MoreView` | 0 to 2 pins, reorder, unpin, hidden in a lesson | Native tab bar | Pin limit | Drawn |
| Sidebar | `SidebarContainer`, `SidebarView` | Open, partly dragged, cancelled, empty, archive | Escape action, content hidden behind it, focus returns to History | None | Drawn |
| Search | `SearchResults` | Results, no match for each scope, cleared | Match is underlined as well as coloured | Matching, vowel differences, scopes, highlight | Not seen yet |
| Collections | `SavedView`, `NotebookView` | Empty, rename, move, remove, delete | Context menu repeats every swipe | Deleting a set clears its notebook link | Drawn |
| Title picker | `TopicPicker` | Current topic ticked | Selected trait | Draft counts as work, so it is kept | Drawn |
| New thread | Compose button | New set, private practice | Menu with both choices | Private sets are never stored | Not seen yet |
| Thread actions | `SessionActions` | Rename, pin, notebook, share, archive, delete | Same commands in menu, context menu and swipe | Deleting a set keeps learning | Not seen yet |
| Reading surface | `LetterLessonView`, `AnswerPanel` | Prompt, wrong, right, revealed, skipped | Marks are described without giving the answer | Spoken descriptions, corrections | Drawn |
| Follow-ups | `AnswerPanel` | Unavailable ones hidden, the letter changes to the example and back | Buttons, spoken when they open | Hidden when missing, first score kept | Drawn |
| Earlier answers | `AnswersView` | Right, corrected, unfinished, second look | List rows, each opens its example | First score kept | Drawn |
| Composer | `LessonTyping`, `LessonWays` | Empty, typed, guidance, wrong | Labelled send button, off when empty | Guidance for unexpected input | Drawn |
| Plus tray | `PlusTray` | Build and scan rows hidden when they can't be used | Native list | Import and unknown words | Not seen yet |
| Mark keyboard | `LetterBuilder` | Drag onto a letter, tap, undo, start over, Arabic keyboard | Every drag is also a tap. Each key says its name and effect | Mark order, vowel replacement, undo, dropping on one letter | Drawn |
| Handwriting | `LetterWriter` | Traced, mark placed, unreadable, too small, undo, start over, long words in parts | Build it has the same marks as buttons. Each result is spoken | Every mark and long vowel, shaky strokes, scribbles refused, tracing, word parts | Not seen yet |
| Dictation and voice | `RecorderView`, `ListeningView` | Empty, recording, recorded, playing, denied, failed | Text for every state | None | Not seen yet |
| Expanded controls | Sheets and dialogs | One sheet at a time, cancel keeps data | Native | None | Not seen yet |
| Widgets | `ReadingView` | Something due, nothing due, newcomer, lessons missing | Letter and marks are described, never the answer | Which reading, due count, change through the day | Not seen yet |
| Reminders | `RemindersSection`, `Reminders` | Off, on, refused, example, answer from the Lock Screen | Native controls | Which days, two week limit, passed time, links checked | Not seen yet |
| Settings | `SettingsView` | Every option listed in the brief | Native form | Preferences saved and restored | Drawn |
| Recovery | `RootView`, `SaveProblemBanner` | Damaged file, newer file, failed save, denied microphone | Plain text with a next step | Backup, newer file refused, failed save retried | Not seen yet |

## Differences from the brief

- **The lesson is one screen, not a scrolling thread.** Dawit chose this on 23 December 2026. Past answers are in **Your answers**, in the lesson menu.
- **The learner's choice moves the mark on the letter instead of appearing in a bubble.**
- **No speaker button on the first question.** There are no checked recordings, and the brief rules out silent play buttons. The sound strip appears once the question is answered. Drag across it to feel the rhythm.
- **Comparing after a wrong answer hides the sound of the question.** Showing it would give the answer away.
- **Dictation is not offered.** There is no speech recognition in the app.
- **Scanning appears only if iOS reports that it can read Arabic.** Settings says so when it can't.
