# Accessibility

Everything here is in the code. None of it has been checked on a phone.

| Area | What the app does |
|---|---|
| VoiceOver questions | Reads the letters and names their marks. It does not say the answer. |
| VoiceOver feedback | Announces the correction or praise, then moves to Continue, or back to the question after a miss. |
| Dragging marks | A tap does the same. VoiceOver changes the letter with a swipe up or down, then hears where the mark goes. |
| Gestures | Every swipe, drag and long press also has a button or menu item. |
| Touch pad | Direct touch for VoiceOver, plus sliders and timed Play buttons that do the same thing. |
| Timeline | Events can be selected and nudged with the adjustable action, and edited as numbers. |
| Text size | Text and controls scale. At the accessibility sizes the lesson and Compare scroll, and the choices stack. |
| Reduce Motion | Springs are switched off. The spring demo fades instead. |
| Colour | Red-orange never means wrong. A word, a line or a position always goes with the colour. |
| Increase Contrast | Quiet buttons gain an outline. |
| Haptics | Each one repeats something already shown or written. |

Contrast, worked out from the colour values:

| Pair | Light | Dark |
|---|---|---|
| Text on the ground | 16.9 | 17.5 |
| Text on the flood | 5.1 | 5.6 |
| Large mark on the ground | 3.3 | 5.8 |
| White mark on the flood | 3.7 | 3.4 |
| Small coloured marks and text (`#C9330A`, `#FF7A55`) | 4.7 | 6.3 on a card |

The large marks need 3 to 1. Text needs 4.5 to 1.

## To check on a phone

Captured on an iPhone 13 Pro Max on 23 December 2026 at the third largest text size: home, lessons, a question, an answer and the builder. Lesson, answer, builder, finish and home were also drawn in the space of a 375 point iPhone. The other screens, and everything below, are still open.

- [ ] VoiceOver through a whole set, including a wrong answer
- [ ] The largest accessibility text size on the smallest iPhone, on every screen and sheet
- [ ] Stacked marks (سَّ, سِّ) are not clipped at the top or bottom
- [ ] Reduce Motion, Increase Contrast and Reduce Transparency
- [ ] An iPhone set to Arabic: English stays left to right and digits stay as 1, 2, 3
- [ ] Voice Control and an external keyboard
