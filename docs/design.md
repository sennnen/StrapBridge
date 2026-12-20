# App design

Every page has the same shape: **its answer in words on the flowing red light, then the evidence on one dark sheet that
rises over it.** The rules behind it, and the 532 articles they came from, are in `docs/guidelines.md`.

- **Today:** recovery in words and why. On the sheet: heart rate live, HRV and resting heart rate, each with a word
  against usual; last night's sleep with its stages named on their rows; effort against a usual day, with sleep and
  workouts named on the line; workouts and steps.
- **Detail pages** (recovery, a night, effort, a workout, a trend) lead with their own finding, then a chart whose
  title says what it shows and changes to a readout under the finger, then plain rows.
- **Trends:** recovery a night as bars of three heights, then one row per measure on one template: name, what it has
  been doing lately, average, and a small chart over the usual band. Each opens its full chart.
- **Apple's components:** tab bar, navigation bar, segmented picker, lists, forms, switch, buttons and Swift Charts.
  Liquid Glass only on navigation. Drawn by hand: the light, the sheet, the range bar and the beating dot.
- **Colour:** white text; red is effort; blue is deep sleep and time asleep, only on the sheet. Sleep stages get
  lighter nearer waking. The tab bar stays white.
- **One flourish:** the recovery words settle in when Today opens. Reduce Motion stills them and the light.
- **Tried and rejected:** 3D, flat blocks, a 24-hour loop, a score ring, a sunrise, a day-by-day strip, plain black,
  neon, fabric, a recovery number, a stress score, imitations of Apple's controls, and glass panels for content.
