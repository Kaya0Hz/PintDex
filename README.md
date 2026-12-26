# PintDex

A private beer journal for Android and Linux. Snap the label, score the pour, and build a shelf of every beer you have tried. No account, no ads, no tracking: your beers stay on your device.

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1_shelf.jpg" width="260" alt="The shelf of beer cards">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/2_card_front.jpg" width="260" alt="A beer card picked up to read it">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/7_favorites.jpg" width="260" alt="Favorites on the trophy wall">
</p>

## Features

- **A shelf of beer cards**, one or two across on a phone and up to five on a desktop, newest first, or sorted by rating, name or oldest.
- **Pick up a card** to read it, flip it for the scorecard, then swipe it back onto the shelf. On Linux, click a card to flip it.
- **Log every drink** with one tap, or add past drinks on any day.
- **Add a beer** right on its card, with a label photo you frame yourself, five ratings, up to three of 57 flavors, brewery, style, ABV, IBU, notes, where and when you bought it, and what it cost.
- **Card colors by beer type:** green for IPA, blue for lager, dark brown for stout and so on, or purple and green for all of them.
- **A trophy wall** for your favorites, best rated on top.
- **Search and type filters.**
- **Stats:** drinks over time, spending, your taste, top flavors, types, breweries, where you buy, and your top beers.
- **Backups you control:** export every beer with its photos to a file, import it on a new phone, and get a gentle reminder when it's time. You can also export a CSV spreadsheet.
- **Make it yours:** date style, currency, ml or oz, haptics, reduce motion, new beer defaults, saved places and more.

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/4_edit_beer.jpg" width="260" alt="Editing a beer on its card">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/8_flavors.jpg" width="260" alt="Picking flavors">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/5_stats.jpg" width="260" alt="The Stats page">
</p>

## Privacy

No account, no ads, no tracking. PintDex never goes online, and on Android it doesn't even have internet permission. Your beers, photos and settings stay on your device, and backups go only where you save them.

## Install

### Android

Download the latest APK from the [Releases](https://github.com/Kaya0Hz/PintDex/releases) page and open it on your phone. PintDex isn't from the Play Store, so Android will ask you to allow installs from your browser or file app.

### Linux (Docker)

You need Docker and an X11 or XWayland display. `xhost` lets the container open a window; the last line takes that permission back.

```bash
xhost +local:
docker run --rm --init -e DISPLAY=$DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix -v pintdex-data:/data ghcr.io/kaya0hz/pintdex:latest
xhost -local:
```

Your beers are kept in the `pintdex-data` volume. The container draws in software, so it can feel slower than a native app.

## Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.27.4 (the version CI uses). Linux also needs the desktop toolchain (`clang`, `cmake`, `ninja` and the GTK 3 development files), and Android needs the Android SDK.

```bash
flutter pub get
flutter run -d linux    # Linux desktop
flutter run -d android  # Android device or emulator
flutter test
```

To publish a release, see [RELEASING.md](RELEASING.md).

## Changelog and license

See [CHANGELOG.md](CHANGELOG.md) for what changed in each version.

PintDex is released under the [MIT License](LICENSE). It bundles the fonts [Black Ops One](assets/fonts/Black_Ops_One/OFL.txt) (SIL Open Font License 1.1) and [Special Elite](assets/fonts/Special_Elite/LICENSE.txt) (Apache License 2.0).
