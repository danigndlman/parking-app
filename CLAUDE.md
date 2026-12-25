# Honim (חונים): development rules

iPhone app that finds parking on the street and in car parks, and shows how full they are: green for room, orange for a few spaces, red for full. It navigates there and moves on to the next place when it is taken. Hebrew and English.

## Core principles
- Native SwiftUI, iOS 17 and later, iPhone only, portrait. SF Symbols and system fonts only.
- No accounts, no analytics, no third-party packages. Maps and routes come from MapKit.
- A level (`ParkingLevel`) always comes from a source: the city's live list, or a driver's report. The screen names the source and its age. Without one the place is blue, "no data". Never guess a level, and never show prices.
- Reports stay on the phone until a shared database is chosen. The texts say this (`report.note`, `privacy.text`); change them together with `ReportStore`.
- The word "free" must not appear in the store name, subtitle or screenshots.

## Street data
- `Resources/Streets/street-parking.json` comes from OpenStreetMap (ODbL: keep the credit in Settings). `tools/street-parking.py` makes it and explains how to refresh it. Good coverage in Tel Aviv, little elsewhere.
- Where it knows fewer than four streets, `StreetFinder` asks Apple for nearby street names and marks them unverified.

## Car park data
- `CityCarParks` reads layer 970 of Tel Aviv's map service: פנוי, מעט and מלא become the three levels, פעיל means no data, סגור is left out. The whole list is fetched, so the city never learns the driver's place. A status older than 30 minutes is dropped.
- Everywhere else, and next to the city's list, car parks come from Apple Maps, without a level.

## Structure
- `Packages/ParkingCore`: logic without Apple UI frameworks. Every rule that can be tested goes here.
- `Honim/App`: app start, `AppModel` (search and results), `Localizer`.
- `Honim/Services`: location, search, routes, voice, reminders. `Honim/Views`: one file per screen.
- `project.yml` defines the Xcode project. Run `xcodegen`; never edit or commit `Honim.xcodeproj`.

## Navigation between screens
- A short opening, then the lobby (`LobbyView` with `LobbyPanel`), which is the only root. Search, list, details, my car, garage and settings are sheets. Driving is a full-screen cover.
- Start driving only after a sheet has closed (`onDismiss`); iOS drops a cover presented over a closing sheet.

## Text
- Every text is a `TextKey` with a line in both `Localizable.strings` files. A test checks this.
- Sheets and covers need `.appLanguage(localizer)`, which sets the reading direction.

## Colour
- `CurbBlue` sits behind white text. `AccentColor` is for controls and has its own dark value.
- `LevelOpen`, `LevelFew` and `LevelFull` mean only how full a place is (`LevelStyle.swift`). Orange carries dark text. A word or sign always says the same as the colour.

## Custom components (only these)
- `LobbyPanel`: the draggable lobby panel. A system sheet cannot stay open under other sheets.
- `StreetScene`, `Confetti`: the car beside a blue and white kerb, and the arrival celebration. Both respect Reduce Motion.
- `KerbLines`: streets where parking is allowed, as blue dashes, or a solid line in the colour of the level.
- `BayMeter`: a row of parking bays that shows a level; `LevelLegend`, `FilterBar`, `SearchRings`: the colour key, the choice of streets or car parks, and the rings while searching.
- `ParkingPin`: a place on the map, with its drive time. `RouteLine`: the way there; only the part ahead is drawn.
- `TripBar`: how far the trip has come, drawn as a kerb. `StreetPhoto`: a Look Around picture; it shows nothing where Apple has none, so the layout must work without them.
- `MainActionStyle`: the one main button per screen; yellow for going to a space. `floatingSurface`: glass on iOS 26, blur before it.

## Pictures
- `design/car.js` is the 3D car. `design/render-car.js` makes the pictures in `Assets.xcassets/Art` from it. Change the model, not the PNG.
- On the map, while driving and in the garage the car is live 3D: `CarModelView` (SceneKit) with the mesh in `Resources/Models/car.json`, written by `design/export-mesh.mjs`. It uses the map's tilt and heading, and the road's direction.
- Still pictures: stage (large, lines up with `kerb`) and side (buttons), in five colours.

## Recording
- `-demoDrive YES` (debug builds only) makes the app drive its own route, and `-demoReports YES` adds made-up reports on streets, which the screen calls examples; say so when showing the video. Car park levels in it are real. `TourTests` uses it, and the build saves `tour.mp4.*` on the `pictures` branch (join the parts with `cat`). `[recording only]` in the commit message skips the other screen tests.

## Known gotchas
- MapKit does not document whether a route step's instruction belongs to the start or the end of the step. `RouteTracker.placement` works it out from the bends in the road.
- Apple limits how often routes can be requested, so drive times load for six places only. Street names are limited too.

## Checks
- `swift test --package-path Packages/ParkingCore`, then build with Xcode 26 or later.
