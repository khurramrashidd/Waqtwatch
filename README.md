# WaqtWatch

Clocks, alarms, timers and stopwatches that work offline. Designed and developed by Ibtidaa Tech. Version 1.0.0+1.

- Local and world clock, meeting planner, desk clock, sun and moon
- Alarms with repeat days; several timers and stopwatches at once
- Laps, sessions, CSV export
- Focus rounds, intervals, countdown days, game clock, home-screen widget

## Run

```
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run
```

## Release signing

Create `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. The build uses it when it exists and the debug key when it does not. Never commit that file or the keystore.

Alarms use the USE_EXACT_ALARM permission, which Google Play allows for alarm and timer apps. The Play Console asks you to declare it when you upload.

## Update lock

When Google Play has a newer version, the app reminds once a day for 7 days and then locks until it is updated. The number of days is `kUpdateGraceDays` in `lib/kit/update_rule.dart`. With no internet the app opens normally.

To see the screens on a test build:

```
flutter run --dart-define=UPDATE_DEMO=remind
flutter run --dart-define=UPDATE_DEMO=lock
```

## Data sources

Weather: MET Norway, CC BY 4.0. Place name: BigDataCloud. Font: Figtree, SIL Open Font License 1.1.

`store/icon-512.png` is the Play Store icon.

## Licence

© 2026 Ibtidaa Tech. All rights reserved. The code is here to read. To use, copy or change it, ask ibtidaatech@gmail.com
first. Parts made by others keep their own licences. See [LICENSE](LICENSE).
