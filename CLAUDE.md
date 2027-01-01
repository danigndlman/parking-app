# חונים ונוסעים / Park & Ride: development rules

iPhone app that finds parking on the street and in car parks, and shows how full they are: green for room, orange for a few spaces, red for full. It navigates there and moves on to the next place when it is taken. Hebrew and English.

There are two apps. `mobile/` is one app for iPhone and Android (React Native, Expo) begun on 2026-12-28 when the person asked for both phones; its rules are in `mobile/README.md`. The rest of this file is about the SwiftUI app, which stays as it is. The rules about levels, prices, texts and the look hold for both.

## Core principles
- Native SwiftUI, iOS 17 and later, iPhone only, portrait. SF Symbols, and Rubik for all text (`Font.app`), the letters of the logo. In code, where `&` is not allowed, the name is `ParkAndRide`, and `parkandride` in the bundle id.
- No accounts, no analytics, no third-party packages. Maps and routes come from MapKit.
- A level (`ParkingLevel`) always comes from a source: the city's live list, or a driver's report. The screen names the source and its age. Without one the place is blue, "no reports yet". Never guess a level, and never show prices.
- Reports stay on the phone until `ReportContainer` in `project.yml` names an iCloud container (docs/SHARING.md). The texts about reports follow `ReportSharing.isOn`.
- The word "free" must not appear in the store name, subtitle or screenshots.

## Street data
- `Resources/Streets/street-parking.json` comes from OpenStreetMap (ODbL: keep the credit in Settings). `tools/street-parking.py` makes it and explains how to refresh it. Good coverage in Tel Aviv, little elsewhere.
- Where it knows fewer than four streets, `StreetFinder` asks Apple for nearby street names and marks them unverified.

## Car park data
- `CityCarParks` reads layer 970 of Tel Aviv's map service: פנוי, מעט and מלא become the three levels, פעיל means no data, סגור is left out, also when only the note (`hearot_taarif`) says so. The whole list is fetched, so the city never learns the driver's place. A status older than 30 minutes is dropped.
- Everywhere else, and next to the city's list, car parks come from Apple Maps, without a level.

- `Resources/Streets/parking-atlas.json` has 13,702 car parks and the streets of the whole country, from OpenStreetMap, the Survey of Israel and the Ministry of Transport. `tools/parking-atlas.py` makes it. It knows where, how many spaces and whether there is a fee, never how full.

## Structure
- `Packages/ParkingCore`: logic without Apple UI frameworks. Every rule that can be tested goes here.
- `ParkAndRide/App`: app start, `AppModel` (search and results), `Localizer`.
- `ParkAndRide/Services`: location, search, routes, voice, reminders. `ParkAndRide/Views`: one file per screen.
- `project.yml` defines the Xcode project. Run `xcodegen`; never edit or commit `ParkAndRide.xcodeproj`.

- `Shared/`: used by the app and by `Widgets/` (the home screen widget and the drive on the lock screen). The two share data through the app group in `WidgetSnapshot`.
- `ParkAndRide/Intents`: Siri and the Shortcuts app. They use `AppModel.shared`.
- The repository is public or about to be: no keys, no personal details, no raw stock footage.

## Beyond the main screens
- Several ways: Apple gives times with *expected* traffic, never live jams, and only for its best way. `RouteChoice` finds a point that only one way passes, and `RouteService.trafficTimes` asks for both legs. The texts say "expected traffic"; keep that.
- `CarMonitor` learns the car's Bluetooth name while driving, and saves the place when it disconnects. iOS allows this only while the app runs, so outside a drive the person sets up an automation in Shortcuts with `SaveCarIntent`.
- `ParkingNeed` (disabled, charging, covered) appears as a filter only where some car park is known to have it. Chargers come from Apple Maps and OpenStreetMap; the ministry's site refuses automatic downloads.
- Off until reports are shared: `FreedPlaces` (news on the way) and `DriverScore` (points). Off until Apple approves: `CarPlayScene` (docs/CARPLAY.md). Rule only: `ParkingForecast` (docs/FORECAST.md).
- Launch arguments for tests, debug builds only: `-demoDestination "name,latitude,longitude"`, `-demoFasterWay YES`, `-demoCommunity YES`.

## Navigation between screens
- A short opening, then the lobby (`LobbyView` with `LobbyTop` and `LobbyCards`), which is the only root. Search, list, details, my car, garage and settings are sheets. Driving is a full-screen cover.
- Start driving only after a sheet has closed (`onDismiss`); iOS drops a cover presented over a closing sheet.

## Text
- Every text is a `TextKey` with a line in both `Localizable.strings` files. A test checks this.
- Sheets and covers need `.appLanguage(localizer)`, which sets the reading direction.

## Look
- Everything comes from the logo in `design/brand` (their file is `original.jpg`): navy panels (`Panel`, `PanelFill`), white for the one main action (`Paint` with `Ink` text), `CurbBlue`, and the orange road dashes and pin (`Pin`).
- `LevelOpen`, `LevelFew` and `LevelFull` mean only how full a place is (`LevelStyle.swift`). Orange carries dark text. A word or sign always says the same as the colour.
- No system lists, navigation bars, segmented pickers or glass. Sheets are a `SheetPage` with `Rows`, `Fact`, `ActionRow`, `Choices` and `BayToggleStyle`.

## Custom components
- `RoadMap` with `RoadMapDirector`: the one map. It is MapKit's own view with a frame clock, because rebuilding SwiftUI for every camera step made the drive stutter. Do not move the car or the camera through SwiftUI state.
- `MapSigns`: pins in the shape of the logo's pin, the destination, the search waves and the live 3D car.
- `Motion`: every duration goes through it, so that recordings can run in slow motion.
- `LogoMark`: the logo as shapes that build themselves (made by `design/brand/logo.py`). `RoadLabel`, `RoadDashes`: the road of the logo in buttons and under titles.
- `BayScene`: the car in a real 3D bay. `BayMeter`: a row of bays that shows a level. `Kerb`, `RunningKerb`, `TripKerb`: the painted kerb on cards, while loading, and as trip progress.
- `StreetPhoto`: a Look Around picture; it shows nothing where Apple has none, so the layout must work without it.

## Pictures
- `design/car.js` is the 3D car. `design/render-car.js` makes the pictures in `Assets.xcassets/Art` from it. Change the model, not the PNG.
- On the map, while driving and in the garage the car is live 3D: `CarModelView` (SceneKit) with the mesh in `Resources/Models/car.json`, written by `design/export-mesh.mjs`. It uses the map's tilt and heading, and the road's direction.
- Still pictures: side (buttons), in five colours.

## Recording
- `-demoDrive YES` (debug builds only) makes the app drive its own route, and `-demoReports YES` adds made-up reports on streets, which the screen calls examples; say so when showing the video. Car park levels in it are real. `TourTests` uses it. Start the build by hand with `parts` = `["tour"]`, and it saves `tour.mp4.*` on the branch `pictures-tour` (join them with `cat`). The other parts of the build keep their screen pictures on `pictures-<part>`; a new screen test must be added to a part in `build.yml`. The app runs three times slower while recording (`-demoSlow 3`), because a simulator cannot draw every frame; speed the video up by 3. `-mapLight day|night` fixes the map colours.
- On `macos-26-intel`, which always has room, the visit is recorded by the test itself (an mp4 on `pictures-tour`) and runs five times slower. `tools/cut-tour.py` cuts out the waits, speeds up each piece and joins them. The example reports expire after ten real minutes, which is before the arrival, so cut there.
## Advert
- `design/advert` draws the advert as a function of time (`advert.js`) and `film.cjs` films it at 24 frames a second. Everything happens in a toy city, path traced beforehand with `blender/toy.py` from models by Kay Lousberg (City Builder Bits, CC0, github.com/KayKit-Game-Assets; not committed) and moving on every other frame, like stop motion. The phone stands on a roundabout there. The person rejected a blue city drawn in code ("too Claude") and a realistic street: it should look good but not too realistic. Also no huge slanted words, bouncing chips or flat colour backgrounds; short calm lines. `mix.py guitar|funk` cuts the sound from finished CC0 recordings (`sound/SOURCES.md`); the person rejected music synthesized in code. The screens inside the phone are cut from the recording into `screens/<clip>`, which is not committed.
- `design/advert/short` is the 18-second YouTube Short (30 frames a second), asked for as "like the first one": the blue city drawn in code and the yellow car. Keep its words clear of YouTube's own buttons: 120 px at the top, 300 at the bottom, 130 on the right of the lower half. Its last picture leads back into the first.

## Known gotchas
- MapKit does not document whether a route step's instruction belongs to the start or the end of the step. `RouteTracker.placement` works it out from the bends in the road.
- A level gets old while it is on the screen: show a place through `AppModel.latest`, never a kept copy.
- With only an approximate location, "here" (saving the car, reporting) goes through `exactHere`, which asks for the exact place.
- `CardRow` in `LobbyCards` is made anew for every new list (`.id`), or the card shown differs from the pin chosen.
- What arrives from other phones is not trusted: check numbers and names in `SharedReport` before using them (`TrustTests`).
- On Intel Macs Apple's map engine sometimes crashes in the simulator (division by zero in VectorKit), and so does the simulator's own graphics service (`SimMetalHost`): the app then freezes or aborts, and the tests time out. Neither is in the app's code; read the `.ips` on the `pictures-<part>` branch before looking for a bug.
- Apple limits how often routes can be requested, so drive times load for six places only. Street names are limited too.

## Checks
- `swift test --package-path Packages/ParkingCore`, then build with Xcode 26 or later.
