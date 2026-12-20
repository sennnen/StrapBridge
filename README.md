# StrapBridge

An iPhone app that syncs a WHOOP MG over Bluetooth, keeps every raw record on the phone, and shows your
recovery, sleep, effort and trends. It also writes the readings to Apple Health. No account and no server.
Not affiliated with WHOOP.

- `Sources/StrapCore`: framing, packets, sync logic, storage and derived figures. No Bluetooth.
- `Sources/StrapLink`: CoreBluetooth pairing, reconnecting and syncing.
- `App`: the iPhone app and the Apple Health writer.
- `Sources/StrapRecorder`: the same sync on a Mac, for collecting recordings. Run `Tools/recorder.sh`.
- `Sources/SleepLab`: trains and scores the sleep model on public lab recordings.
- [What reaches Apple Health](docs/apple-health.md), [how sleep is judged](docs/sleep.md),
  [how recovery and effort are scored](docs/scores.md), [how the app is worded](docs/copy.md) and [looks](docs/design.md), and
  [where the knowledge came from](docs/sources.md).

Tested against one MG on firmware 50.44.1.0. The strap bonds with one device at a time. Syncing tells the
strap its history has been collected, so whichever device syncs holds that stretch of data.

```
swift test
xcodegen generate
```

## Licence

StrapBridge is free software under the [GNU General Public License, version 3](LICENSE): you may use,
change and share it, and anything you share that is built from it must be shared under the same licence.
It isn't made by or affiliated with WHOOP, and it isn't a medical device.
