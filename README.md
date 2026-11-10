# PintDex

A private beer journal for Android and Linux. Snap the label, score the pour, and build a shelf of every beer you have tried. No account, no ads, no tracking: your beers stay on your device.

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1_shelf.jpg" width="260" alt="The shelf of beer cards">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/2_card_front.jpg" width="260" alt="A beer card picked up to read it">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/5_stats.jpg" width="260" alt="The Stats page">
</p>

## Features

- **A shelf of beer cards**, one or two across, newest first, or sorted by rating, name or oldest.
- **Pick up a card** to read it, flip it for the scorecard, then swipe it back onto the shelf.
- **Log every drink** with one tap, or add past drinks on any day.
- **Add a beer** with a label photo you frame yourself, five ratings, up to three flavors, brewery, style, ABV, IBU, notes, where and when you bought it, and what it cost.
- **Favorites, search and type filters.**
- **Stats:** drinks over time, spending, your taste, top flavors, types, breweries, where you buy, and your top beers.
- **Backups you control:** export every beer with its photos to a file, import it on a new phone, and get a gentle reminder when it's time. You can also export a CSV spreadsheet.
- **Make it yours:** date style, currency, ml or oz, haptics, reduce motion, new beer defaults, saved places and more.

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/3_card_back.jpg" width="260" alt="The back of a beer card">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/4_edit_beer.jpg" width="260" alt="Editing a beer">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/6_settings.jpg" width="260" alt="Settings">
</p>

## Privacy

PintDex has no account, no ads, no tracking and no internet permission. Your beers, photos and settings are stored only in the app's private storage on your device, and backups go only where you save them.

## Install

### Android

Download the latest APK from the [Releases](https://github.com/Kaya0Hz/PintDex/releases) page and install it on your device.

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

## Releasing

Android only installs an update signed with the same key as the installed app, so releases need one permanent signing key. Tag builds fail without it. One-time setup, outside this repo:

```bash
keytool -genkeypair -v -keystore pintdex-release.jks -alias pintdex -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=PintDex"
base64 -w0 pintdex-release.jks
```

Use a password of letters and numbers. Add two repository secrets: `RELEASE_KEYSTORE_BASE64` (the output of the second command) and `RELEASE_KEYSTORE_PASSWORD`. Never commit the key, and keep a safe backup of it and its password: if it is lost, existing installs can never be updated.

Then tag a commit and push the tag to trigger CI:

```bash
git tag -a v1.0.0 -m "v1.0.0"
git push origin v1.0.0
```

This builds the release APK and AAB, attaches them to a GitHub Release, and publishes the Linux Docker image.

## Changelog and license

See [CHANGELOG.md](CHANGELOG.md) for what changed in each version.

PintDex is released under the [MIT License](LICENSE). It bundles the fonts [Black Ops One](assets/fonts/Black_Ops_One/OFL.txt) (SIL Open Font License 1.1) and [Special Elite](assets/fonts/Special_Elite/LICENSE.txt) (Apache License 2.0).
