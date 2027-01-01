# Changelog

## [1.1.2] — 2027-01-01

### Changed
- Android's own backup to Google is off for PintDex, so your beers and photos aren't copied there. Export a backup before you change phones
- Back, Cancel or a tap beside a half-filled beer asks before throwing it away
- A price that can mean two amounts, like 1,200, asks which one you mean instead of saving 1.20

### Fixed
- If Android closes the app while the camera is open or the app is in the background, the half-filled beer and the photo come back
- If Android closes the app on the "Save as" screen, the backup is still saved. A save that fails no longer leaves an empty file
- Erase all data also removes the copies of photos and imported backups in the app's cache. They are now cleared after each save and import too
- The Settings gear and the Search, New beer, Edit beer and Flavors titles are clear of the clock and battery. On phones with a tall status bar the gear was hard to tap
- Notes on the back of the card start after the paper's red line, not on it

### Build
- Releases also have a smaller APK for each processor type, numbered the way F-Droid needs
- The release APK can be rebuilt byte for byte (apart from the signature) with the same source folder path, for F-Droid's reproducible builds

## [1.1.1] — 2026-12-26

### Changed
- The flavor picker matches the other pages: dark planks with sprayed hops, stencilled names, painted strips and dark shelves. A picked flavor glows green
- Every small window, from "Delete beer?" to renaming a place, is a dark board with painted buttons; the ones that delete something are red. The date and time pickers and the messages at the bottom match too

## [1.1.0] — 2026-12-26

A new look for every page, 33 new flavors and card colors by beer type.

### Added
- Card colors by type: each beer type has its own colors on the front and back of its card (green for IPA, blue for lager, dark brown for stout and so on; sour keeps the original purple and green), including the paint splash on its notes. Turn it off in Settings > Cards & dates to make every card purple and green
- After an update, the app shows what is new; a first install gets the full welcome
- 33 new flavors, from apple and grapefruit to bourbon, marshmallow and hibiscus

### Changed
- Add/Edit beer is now the card itself: pick the type on the painted strips and the card takes its colors, tap a spot to write on a slip of paper (Next goes on to the following one, and breweries you have used are suggested), and flip it to score with the mugs and fill in purchase info, notes and drinks. The style has its own spot while editing. A swipe down no longer closes a half-filled beer
- The flavor picker is a pantry: flavors stand on shelves in groups with tags to jump between them, and your picks sit in a tasting paddle that stays in view
- Settings has its own look: dark boards with stencilled titles, painted sliders and paint strips to choose from
- The licenses list opens from a small line at the bottom of Settings
- Stats opens with a pub chalkboard that counts drinks, beers and favorites in tally marks. Your top flavors show their icons, and beer types their card colors
- Favorites is a trophy wall: your best rated favorite hangs on chains under a crown, the rest on string below it, ranked. It no longer follows the shelf's sort
- Add/Edit beer lies on a dark workbench with hops sprayed on the wood
- Cards flip like solid wooden boards, with a visible side and shading as they turn
- Beer cards and the backup reminder have a plain painted black board in place of the leather grain

### Fixed
- On a computer, a flipped card no longer turns back by itself when the shelf's order changes
- Tapping around while a beer is being saved or deleted can no longer close the wrong window
- Large text no longer squeezes the numbers at the top of the shelf
- A beer whose photo file is gone shows the empty photo while editing, instead of an empty frame
- With large text, typing a purchase or drink time no longer runs out of its window
- On the shelf, a long search or many picked types no longer pushes the button that clears it off the screen
- With large text, the words on a beer card no longer run over their spots, and on small phones the values on Stats are no longer squeezed out of their rows
- The lines around a card's Drink and Edit buttons fade smoothly from one color to the other instead of going dark in the middle

## [1.0.0] — 2026-11-11

The first official release. Earlier 0.1.x builds were never used outside development; their history is in git.

### Added
- A shelf of beer cards, one or two across, newest first by default, or sorted 10 to 1, A-Z or oldest first (the choice is remembered). Each card shows the photo, type, ABV, IBU, brewery, last drink and three flavors on the front, and the five ratings, purchase info, notes and the last five drinks on the back
- Pick up a card (Android): tapping it lifts it into a big copy over the darkened shelf, where a tap flips it; tap outside, swipe it down or go back to put it back. The Linux desktop flips cards in place
- DRINK on a card logs a drink now, with a light haptic buzz
- Add/Edit beer: title up to 40 characters, type, photo (framed by dragging and pinching), brewery, style, ABV, IBU, notes up to 70 characters, five ratings, up to three flavors, where it was bought (with saved places), purchase date and optional time, serving size and prices. A total cost you enter is what the card and Stats count; without one they use the price per unit for each drink
- Drinks in Add/Edit beer: every drink, add past drinks on any day (time optional) or remove one. A new beer's first drink is its purchase date when one is set, otherwise the moment it is saved. Drinks and dates without a time show only the day
- Delete a beer from Edit beer, after a confirmation; it removes the app's copy of the photo, never the one in your gallery
- Favorites, search and type filters
- Stats: a summary, beers / drinks / favorites / average, a rating bar, highlights (most drunk, last drink, top favorite), drinks per month for the last year, spending, your taste (average sweet, bitter, body, acidity and top flavors), types and top breweries, where you buy, and top beers (five, then "Show all"). Tap a beer to pick it up
- Backups: export to wherever you choose (Android "Save as" screen) with every photo included, import to restore (a file that isn't a PintDex backup is refused and changes nothing), "Last backup" date, and a home screen reminder when it is time to back up again (5+ beers and none yet, 5 new beers, or 30 days; "Later" waits a week)
- Export a CSV spreadsheet of beers, ratings and drinks for Excel or Google Sheets
- Settings:
  - Shelf: cards across, sort, open on Favorites
  - Cards & dates: "1 Oct 2026" or "Oct 1, 2026" (times follow the phone's 24-hour setting), currency ($ € £ ¥ kr), ml or US fl oz
  - Feel: haptic buzz, reduce motion, home tips, home slogan (new each launch, keep one, or off)
  - Stats: show or hide drinks over time, spending, your taste, types & breweries, and where you buy
  - New beer defaults: serving size and "Bought at"
  - Saved places: rename (also renames them on your beers) or delete
  - Backup, About (version, release notes, licenses) and Erase all data (offers a backup first, then asks you to type ERASE; settings stay)
- Grunge neon look throughout, hop badge app icon, and F-Droid fastlane metadata

### Changed
- Wide windows (the Linux desktop) are a full wall of cards, 3 to 5 across to suit the window, with the header and bottom menu centered at their natural shape instead of stretched, and Stats and Settings as centered columns. The old side panel is gone
- Add/Edit beer draws the photo inside the card's own frame: the photo shows through the frame's window at the card's exact shape, so what you frame there is what the card shows. The "Drag / pinch to frame" hint sits under the frame instead of on the photo
- Smoother scrolling and a smaller download: the artwork is sized to how it is drawn (the release APK went from 123 MB to 48 MB), and shelf cards no longer build their hidden back
- Fonts are Special Elite (typewriter) and Black Ops One (stencil), both openly licensed and credited on the licenses page
- No account, no ads, no tracking and no internet permission: beers, photos and settings stay in the app's private storage
