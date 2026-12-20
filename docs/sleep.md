# How sleep is judged

**Finding sleep.** A rest is five minutes or more without the wrist turning beyond 5° (van Hees et al., PLoS ONE
2015). Rests become sleep only if heart rate is at least 8% below that day's waking median. Without four waking hours
to compare with, only three hours or more of rest counts.

**Stages.** A network with eight hidden units reads 16 features of movement and heart rate every 30 seconds. A second
step then picks the most likely whole night. `SleepLab` trains it with the same feature code the app runs.

## Measured accuracy

Trained and tested on 31 people who wore an Apple Watch during an overnight lab sleep study. Each person was judged by a
model that had never seen them.

| | Found | Right when claimed | Typical nightly error |
| --- | --- | --- | --- |
| Awake | 52% | 61% | 16 min |
| Light | 70% | 73% | 44 min |
| Deep | 65% | 55% | 32 min |
| REM | 61% | 57% | 38 min |

- Four-stage accuracy 65.6%, Cohen's kappa 0.449. Always answering "light" would score 55.7%.
- 96.9% of sleep was recognised as sleep. A sleep period was found on 30 of 31 nights; the other had too little
  heart rate to judge.
- The network's size and one decoding setting were chosen on these same scores, so expect slightly worse.
- **None of this has been measured on the strap.** Its sensors differ from the Apple Watch's.

## Reproducing it

Download [sleep-accel 1.0.0](https://physionet.org/content/sleep-accel/1.0.0/), average each acceleration file to one
row a second, put all the text files in one folder, then:

```
swift run -c release SleepLab <folder> Sources/StrapCore/SleepModel.swift
```

Data: Walch O. "Motion and heart rate from a wrist-worn wearable and labeled sleep from polysomnography" (2019),
PhysioNet, Open Data Commons Attribution License 1.0.
