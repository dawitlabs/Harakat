# Interaction checklist

One row for each pattern in section 02 of the brief.

**Built** means it is in the code and the app compiles. **Tested** names the rule that a Linux test covers. No row has device evidence yet. The app starts on an iPhone 13 Pro Max, but nobody has checked its screens.

| Pattern | Screen | States handled | Accessibility in code | Tested on Linux | Device evidence |
|---|---|---|---|---|---|
| Home and suggestions | `HomeView` | Resume, due, nothing due, suggested topic, newcomer | Rows are buttons with a title and detail | Suggested topic, due list, first set | Not seen yet |
| Bottom navigation | `MainView`, `MoreView` | 0 to 2 pins, reorder, unpin, hidden in a lesson | Native tab bar | Pin limit | Not seen yet |
| Sidebar | `SidebarContainer`, `SidebarView` | Open, partly dragged, cancelled, empty, archive | Escape action, content hidden behind it, focus returns to History | None | Not seen yet |
| Search | `SearchResults` | Results, no match for each scope, cleared | Match is underlined as well as coloured | Matching, vowel differences, scopes, highlight | Not seen yet |
| Collections | `SavedView`, `NotebookView` | Empty, rename, move, remove, delete | Context menu repeats every swipe | Deleting a set clears its notebook link | Not seen yet |
| Title picker | `TopicPicker` | Current topic ticked | Selected trait | Draft counts as work, so it is kept | Not seen yet |
| New thread | Compose button | New set, private practice | Menu with both choices | Private sets are never stored | Not seen yet |
| Thread actions | `SessionActions` | Rename, pin, notebook, share, archive, delete | Same commands in menu, context menu and swipe | Deleting a set keeps learning | Not seen yet |
| Reading surface | `StepViews` | Prompt, wrong, right, revealed, skipped | Marks are described without giving the answer | Spoken descriptions, corrections | Not seen yet |
| Follow-ups | `FollowUpRow` | Unavailable ones hidden, labelled retry | Buttons | Hidden when missing, first score kept | Not seen yet |
| Scroll behaviour | `PracticeThreadView` | Near the end, scrolled away, restored | Labelled arrow button | Last place is saved | Not seen yet |
| Composer | `ComposerBar` | Empty, typed, answered, large text | Labelled icons, send hidden when empty | Guidance for unexpected input | Not seen yet |
| Plus tray | `PlusTray` | Build and scan rows hidden when they can't be used | Native list | Import and unknown words | Not seen yet |
| Mark keyboard | `MarkKeyboard` | Undo, clear, preview, submit, Arabic keyboard | Each key says its name and effect | Mark order, vowel replacement, undo | Not seen yet |
| Dictation and voice | `RecorderView`, `ListeningView` | Empty, recording, recorded, playing, denied, failed | Text for every state | None | Not seen yet |
| Expanded controls | Sheets and dialogs | One sheet at a time, cancel keeps data | Native | None | Not seen yet |
| Settings | `SettingsView` | Every option listed in the brief | Native form | Preferences saved and restored | Not seen yet |
| Recovery | `RootView`, `SaveProblemBanner` | Damaged file, newer file, failed save, denied microphone | Plain text with a next step | Backup, newer file refused, failed save retried | Not seen yet |

## Differences from the brief

- **No speaker button on the first question.** There are no checked recordings, and the brief rules out silent play buttons. **Feel the rhythm** appears once the question is answered.
- **Comparing after a wrong answer hides the sound of the question.** Showing it would give the answer away.
- **Dictation is not offered.** There is no speech recognition in the app.
- **Scanning appears only if iOS reports that it can read Arabic.** Settings says so when it can't.
