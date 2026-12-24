# Honim (חונים): development rules

iPhone app that finds the nearest car park, navigates to it, and moves on to the next one when it is full. Hebrew and English.

## Core principles
- Native SwiftUI, iOS 17 and later, iPhone only, portrait. SF Symbols and system fonts only.
- No server, no accounts, no analytics, no third-party packages. All map data comes from MapKit.
- Never claim that a car park has free spaces, a price or opening hours: the app does not know.
- The word "free" must not appear in the store name, subtitle or screenshots.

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

## Custom components (only these)
- `LobbyPanel`: the draggable lobby panel. A system sheet cannot stay open under other sheets.
- `StreetScene`, `Confetti`: the car beside a blue and white kerb, and the arrival celebration. Both respect Reduce Motion.
- `ParkingPin`: a car park on the map, with its drive time. `RouteLine`: the way there; only the part ahead is drawn.
- `TripBar`: how far the trip has come, drawn as a kerb. `StreetPhoto`: a Look Around picture; it shows nothing where Apple has none, so the layout must work without them.
- `MainActionStyle`: the one main button per screen; yellow for going to a car park. `floatingSurface`: glass on iOS 26, blur before it.

## Pictures
- `design/car.js` is the 3D car. `design/render-car.js` makes the pictures in `Assets.xcassets/Art` from it. Change the model, not the PNG.
- On the map, while driving and in the garage the car is live 3D: `CarModelView` (SceneKit) with the mesh in `Resources/Models/car.json`, written by `design/export-mesh.mjs`. It uses the map's tilt and heading, and the road's direction.
- Still pictures: stage (large, lines up with `kerb`) and side (buttons), in five colours.

## Recording
- `-demoDrive YES` (debug builds only) makes the app drive its own route. `TourTests` uses it, and the build saves `tour.mp4.*` on the `pictures` branch (join the parts with `cat`). `[recording only]` in the commit message skips the other screen tests.

## Known gotchas
- MapKit does not document whether a route step's instruction belongs to the start or the end of the step. `RouteTracker.placement` works it out from the bends in the road.
- `MKError.placemarkNotFound` means "no car parks here", not a failure.
- Apple limits how often routes can be requested, so drive times load for six car parks only.

## Checks
- `swift test --package-path Packages/ParkingCore`, then build with Xcode 26 or later.
