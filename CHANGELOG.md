# Changelog

## [Unreleased]

### Added
- Pick up a shelf card to read it (Android): tapping a card lifts it out of the shelf into a big copy over the dimmed shelf, where a tap flips it. Tap outside, swipe it down or go back to put it back in its slot. DRINK, EDIT and the favorite star still work on the small cards. The Linux desktop still flips cards in place
- Delete a beer: "Delete beer" at the bottom of Edit beer asks first, then removes the beer, its drinks and the app's copy of its photo (photos in your gallery are never touched). Deleting from a beer's own page closes that page
- Purchase time: after picking the purchase date, a time picker follows (Skip keeps just the date), and "Add time" / "At 6:30 PM" under the date changes it on its own. The beer page shows the time when one is set
- Drinks in Add/Edit beer: see every drink (newest five, then "Show all"), add a past drink on any day (time optional) or remove one, so re-added beers can carry their real history. A new beer's first drink is its purchase date when one is set, otherwise the moment it is saved; DRINK still logs a drink now. Drinks added without a time show only the day on the card

### Fixed
- Deleting one drink from a beer's page no longer also deletes other drinks logged at the same moment
- Export backup works on Android: it opens the system "Save as" screen (file_selector has no save dialog on Android, so the button silently did nothing). Export and import failures now show a message
- Backups now include the beer photos, so restoring after a reinstall brings them back (older backups without photos still import)
- Beer cards are drawn at their design size and scaled as a whole, so text, art and spacing stay in proportion on any shelf width (two cards on a Galaxy S22 Ultra no longer misalign or overflow, front or back)
- Speed lines beside the hop badge (front and back of the card) use the intended three-streak art instead of a squashed single line
- Drink count text is smaller (59px) and sits between the mug and the notch on the ticket, so long counts no longer cover the art
- Flavor icon glow no longer flickers: it is pre-baked (`tool/art/generate_flavor_glows.py`) instead of blurred live
- Moving and pinching the photo in Add/Edit beer: drags no longer scroll the sheet or get caught by the preview/reset buttons, the photo always fills its frame, and the card shows the same framing as the editor

### Changed
- Two-card shelf on phones uses tight margins (lined up with the masthead) and an 8px gap, so cards are about 12% bigger
- The purchase date button shows just the date with its year ("Sep 30, 2025"), so it is no longer cut off on narrow phones
- Dates in the app show the year ("Jun 30, 2025" instead of "Mon, Jun 30"), so drinks and purchases from past years are clear
- Notes can be up to 70 characters (was 60), and the card shows all of them
- Removed the purchase banner pin and the theme picker; PintDex has one design
- Beers without a photo show the PintDex can (`assets/cards/shared/default-photo-v1.png`) instead of the card design reference sheet
- The home tips no longer mention long-pressing a card to log a drink (there is no long-press); they say how a tap works instead

## [0.1.3] — 2026-10-18

### Added
- Grunge neon UI kit (`lib/widgets/grunge/`): cement page background, cracked-board panels with spray-painted frames, spray-paint section headers, neon buttons, divider and 13 spray-paint icons in green and purple (`assets/ui/`)
- Reproducible art generator for the kit (`tool/art/generate_ui_assets.py`) and a side-by-side comparison sheet (`tool/art/compare_sheet.py`)
- Opt-in screen capture harness (`test/visual/screen_capture_test.dart`) for visual review of every screen
- F-Droid fastlane metadata (`fastlane/metadata/android/en-US`): title, descriptions, store icon, changelog
- Hop badge launcher icon (replaces the default Flutter icon)

### Fixed
- Back-card score rows no longer throw an `ArgumentError` from an inverted `clamp` on narrow shelf cards
- Front card stats ("Brewery:" wrapping to "Brewe/ry:", text spilling over the flavor row) on 2-column phone shelves: stat text now scales with the card
- Chip labels now use Special Elite instead of falling back to the platform font
- Stencil text (spray headers, neon buttons, card rating and drink tickets) now uses Black Ops One (SIL OFL 1.1), which covers apostrophes, hyphens, slashes and accents, so beer names like "Founder's Hop-Head" and ratings like "8/10" render fully; Special Elite remains the fallback for rarer characters. Replaces the unlicensed Army Rust font
- Back-card center lines now use the dedicated left/right line assets instead of a mirrored shared asset
- `BOUGHT AT` / notes text on the back card now starts below the purchase/notes banners instead of hiding behind them
- Header slogan wraps to two lines and shrinks instead of cutting off
- Shelf 1/2-column setting is now honored on phones (single column only forced below 320px)
- Photo capture failures on device now show an error message instead of silently doing nothing
- Shelf scrolling: oversized artwork now decodes at display size and unused bundled assets were pruned from the APK
- Redesigned the Add/Edit beer sheet: title + type chips on top, card-framed photo beside brewery/style/ABV/IBU/notes, 2-column ratings grid, flavor picker popup with 3 slots, and renamed `Product format` to `Serving size`

### Changed
- Settings page restyled to match the home screen: cement background, sprayed panels, neon switches, toggles and buttons; fixes the ListTile ink assertion on its switches
- Replaced the placeholder theme set with `Rustic Pub` and `Neon Graffiti`
- Swapped the in-app mark to the custom beer icon asset
- Started the pub/label visual direction for the new UI
- Added a true desktop split shelf view with a right-hand summary/detail pane
- Restyled stats and settings cards to match the darker tavern theme
- Beer detail page now matches the home shelf: cement background, hop badge header with a sprayed title, neon heart/edit actions and Drink again button, and grunge panels for ratings, notes, details, purchase and drink history
- Stats page now matches the home screen: cement wall, spray-framed panels, mini neon counters, neon rating bar, ranked top beers (also fixes "1 drinks")
- Add/edit beer sheet and flavor picker restyled to the grunge neon look: cement background, sprayed panels and headers, neon inputs, chips, buttons and icons, and full-width rating rows
- Version synced to `0.1.3+4` so versionCode increases with each tag
- Android build no longer embeds the encrypted dependency metadata blob (F-Droid requirement)

## [0.1.2] — 2026-06-17

### Fixed
- Dockerfile: `libasound2` → `libasound2t64` (Ubuntu 24.04 transition)
- Dockerfile: added `ca-certificates` for Flutter download TLS verification
- Dockerfile: added `git safe.directory` and `--no-analytics` to fix Flutter version detection

## [0.1.1] — 2026-06-16

### Fixed
- `DropdownButtonFormField` compatibility with Flutter 3.27 (`initialValue` → `value`)
- Android NDK pinned to 27.0.12077973 for plugin compatibility
- Dart SDK constraint lowered to `^3.6.0` for local toolchain compat
- `flutter_lints` downgraded to `^5.0.0` (Dart 3.6 compat)
- `path` dependency pinned to `^1.9.0` (flutter_test SDK constraint)
- Docker image build: switched from upstream `cirruslabs/flutter` image to self-contained Flutter install
- CI workflow permissions syntax fixed
- HEALTHCHECK changed to verify binary exists instead of `--help` on GUI app

### Added
- `AGENTS.md` — context file for future OpenCode sessions
- `CHANGELOG.md`

## [0.1.0] — 2026-06-16

### Added
- Initial release
- Local-only beer tracking (photos, ratings, notes, purchase details)
- Drink history logging
- Search, sort, and filter
- Stats page
- Theme presets (6 themes)
- Backup/import
- CI: Docker image publish to GHCR
- CI: Android APK + AAB build with GitHub Release on tags
