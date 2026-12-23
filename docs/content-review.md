# Content review

All 84 items are marked `unreviewed`. A proficient Arabic reader has to check them before release. Automated tests check structure, not whether the Arabic is right.

| Unit | Items |
|---|---|
| Short vowels | 13 |
| Length | 13 |
| Sukūn | 11 |
| Shaddah | 12 |
| Sun letters | 12 |
| Moon letters | 12 |
| Transfer | 11 |

## What the reviewer checks for each item

- [ ] `arabic` is correct Modern Standard Arabic, with every mark that belongs there.
- [ ] `romanised` matches the marked reading, including the last short vowel.
- [ ] `meaning` is right, or empty for a sound fragment.
- [ ] Only one choice is correct.
- [ ] Each `hint` explains the mistake a learner makes by picking that choice.
- [ ] `praise` and `why` are true and use simple English.
- [ ] `contrast`, `another` and `opposite` are useful comparisons.
- [ ] Nothing accepted as right is wrong, and nothing right is refused.

Also check the letter chart (`Content/LetterChart.swift`) and the sound key (`Arabic/Romanisation.swift`).

## Recording a review

1. Fix the item in `Packages/HarakatCore/Sources/HarakatCore/Resources/curriculum.json`.
2. Change its `review` value from `unreviewed` once it is checked. The allowed values are in `Content/LessonItem.swift`.
3. Raise `version` at the top of the file.
4. Run `swift test --package-path Packages/HarakatCore`.
5. When every item is reviewed, update the sentence in Settings, Credits that says it hasn't been checked.

Keep item IDs the same. Saved progress points to them.

## Audio

There are no recordings. Each item has an empty `audio` list. Before any are added, keep a record of the speaker, their permission to redistribute, and the checked start and end of each sound.
