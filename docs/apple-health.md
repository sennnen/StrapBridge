# What reaches Apple Health

Every type in the iOS 27.2 HealthKit headers was considered. Types not listed are things a wrist strap does not measure.

## Written

Compiled for iPhone, with the export rules tested against a stand-in for Apple Health. **Not yet run on an iPhone.**

| Type | How | Confidence |
| --- | --- | --- |
| Heart rate | Every second, grouped by minute | Live and stored values matched in 227 of 245 shared seconds |
| Heartbeat series | Beat intervals; bad ones marked as gaps | Beats appear when the wrist is still and vanish when it moves |
| HRV, SDNN and (iOS 27) RMSSD | Five-minute windows with enough clean beats | Formulas tested on made-up beats. No real window has been calm enough to give a figure yet |
| Sleep and stages | [docs/sleep.md](sleep.md) | Measured on lab data, not on the strap |
| Resting heart rate | Slowest half hour asleep | Awaiting a first night |
| Respiratory rate | From how breathing speeds and slows the heart, asleep only | Synthetic tests only; awaiting a night |
| Steps | The strap's own counter | Other projects agree on the field; awaiting a counted walk |
| Workouts | Ten minutes or more above 40% of heart rate reserve, while moving | Synthetic tests only. Always saved as "Other" |
| Active energy | Keytel et al. 2005, during workouts only | Estimate; needs age, sex and weight |
| Heart rate recovery, physical effort | From workouts | Estimate; skipped if Apple refuses the type |
| VO2 max | Uth et al. 2004, weekly | Rough estimate from resting heart rate and age |
| Blood oxygen | The strap's own percentage, asleep only | Off by default: never compared with an oximeter |

## How nothing gets lost or doubled

- The strap is told to move on only after its records are safely on disk. A failed save ends the sync. Records are
  numbered, so a missing one is noticed and the batch is requested once more.
- Each kind of data remembers how far it has got. An export that fails halfway is repeated, and replaces what it wrote.
- A kind you allow later starts from your first record.
- If the strap's clock is more than five minutes out, nothing is exported until it is right. **Known gap:** the clock is
  only checked while the app is open, and records already stamped wrongly keep their wrong time.

## Not written, and why

- **Wrist temperature, ECG, atrial fibrillation burden, walking heart rate average, heart rate alerts.** Apple's
  documentation says apps cannot save them. Skin temperature is shown in the app instead. Saving it as body
  temperature would be false, because skin is cooler.
- **Resting energy.** It would come from a formula about you, not from the strap.
- **Walking distance and speed.** The strap has no position, and stride length would be a guess.
- **Stand hours, exercise minutes, move minutes.** Apple's own ring measurements.
