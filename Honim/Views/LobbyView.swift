import MapKit
import ParkingCore
import SwiftUI

/// The app's home: the map, the search on top, and the places to park as cards below.
/// Swiping to a card shows the way to it on the map.
struct LobbyView: View {
    enum Sheet: Identifiable, Hashable {
        case search(PlacePurpose)
        case list, car, garage, settings, report
        case spot(ParkingSpot)
        var id: Self { self }
    }

    @Environment(AppModel.self) private var model
    @State private var shot: MapShot?
    @State private var visibleCentre: Coordinate?
    @State private var isScanning = false
    @State private var preview: RoutePreview?
    @State private var sheet: Sheet?
    /// iOS cannot open the driving screen until the sheet has closed.
    @State private var spotToNavigate: ParkingSpot?

    private var t: Localizer { model.localizer }

    var body: some View {
        @Bindable var model = model
        ZStack {
            RoadMap(contents: contents, shot: shot, insets: EdgeInsets(top: 130, leading: 0, bottom: 336, trailing: 0),
                    select: { id in withAnimation(Motion.move) { model.selectedID = id } },
                    moved: { centre, byHand in if byHand { visibleCentre = centre } })
                .ignoresSafeArea()
            VStack(spacing: 10) {
                LobbyTop(sheet: $sheet)
                chips
                Spacer(minLength: 0)
                LobbyCards(sheet: $sheet, navigate: navigate)
            }
        }
        .sheet(item: $sheet, onDismiss: startPendingNavigation) { sheet in
            content(of: sheet).appLanguage(t)
        }
        .fullScreenCover(isPresented: isNavigating) {
            NavigationScreen().appLanguage(t)
        }
        .onAppear {
            model.location.requestPermission()
            model.locationChanged()
        }
        .onChange(of: model.location.current) {
            if model.navigation.isActive {
                model.navigation.locationChanged()
            } else {
                model.locationChanged()
            }
        }
        .onChange(of: model.here, initial: true) {
            if shot == nil, let here = model.here { shot = MapShot.framing([here], minimum: 1_600) }
        }
        .onChange(of: model.state) {
            if model.state == .searching { visibleCentre = nil }
            if model.state == .loaded { showFeatured() }
        }
        .onChange(of: model.featured?.id) { showFeatured() }
        .task(id: previewKey) { await loadPreview() }
        .task(id: model.state) {
            // Long enough to be seen, even when the answer comes at once.
            if model.state == .searching {
                isScanning = true
            } else {
                try? await Task.sleep(for: .seconds(Motion.time(1.4)))
                if !Task.isCancelled { isScanning = false }
            }
        }
        .task {
            // Reports get older, and car parks fill up, while the app is open.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                if let centre = model.centre { await model.reports.refresh(around: centre) }
                model.tick()
                await model.refreshCarParks()
            }
        }
        .confirmation($model.notice)
    }

    // MARK: - Map

    private var contents: MapContents {
        let featured = model.featured
        let place = carPlace
        // Not every place, so that the signs do not hide the map or each other.
        let shown = ParkingRanker.spread(model.ranked, keeping: featured, gap: 70, limit: 26)
        var contents = MapContents()
        contents.kerbs = model.kerbs
        contents.pins = shown.map { spot in
            MapPin(id: spot.id, coordinate: spot.coordinate, isCarPark: spot.isCarPark, level: spot.level,
                   isTaken: model.isTaken(spot), isChosen: spot.id == featured?.id,
                   text: spot.id == featured?.id ? model.driveTimes[spot.id].map { t.minutes($0) } : nil,
                   label: spot.name + ", " + model.status(of: spot))
        }
        contents.route = preview.map { MapRoute(number: $0.spotID + "\($0.origin.latitude)", path: $0.line.map { Coordinate($0) }) }
        if case .destination(_, let coordinate) = model.area { contents.destination = coordinate }
        contents.parkedCar = model.car.car?.coordinate
        contents.searchCentre = isScanning ? model.centre : nil
        contents.car = place.map { MapContents.Car(coordinate: $0.coordinate, heading: $0.heading) }
        contents.carStyle = model.carStyle
        contents.showsTraffic = model.showsTraffic
        contents.isNight = MapLight.isNight(at: model.centre)
        return contents
    }

    /// On the road when the GPS position is beside it.
    private var carPlace: (coordinate: Coordinate, heading: Double)? {
        guard let here = model.here else { return nil }
        let moving = (model.location.current?.speed ?? 0) > 1.5 ? model.location.lastCourse : nil
        if let start = preview?.start, start.onRoad.distance(to: here) < 35 {
            return (start.onRoad, moving ?? start.heading)
        }
        return (here, moving ?? model.location.lastCourse ?? 0)
    }

    /// Frames the search centre together with the chosen place.
    private func showFeatured() {
        guard model.state == .loaded, let centre = model.centre, let spot = model.featured else { return }
        shot = MapShot.framing([centre, spot.coordinate])
    }

    // MARK: - The way to the chosen place

    private struct PreviewKey: Equatable {
        let spot: String?
        let latitude: Int
        let longitude: Int
        let isDriving: Bool
    }

    /// Changes with the chosen place, or after about 100 m.
    private var previewKey: PreviewKey {
        PreviewKey(spot: model.featured?.id,
                   latitude: Int(((model.here?.latitude ?? 0) * 1_000).rounded()),
                   longitude: Int(((model.here?.longitude ?? 0) * 1_000).rounded()),
                   isDriving: model.navigation.isActive)
    }

    private func loadPreview() async {
        guard !model.navigation.isActive, let here = model.here, let spot = model.featured else {
            preview = nil
            return
        }
        if preview?.spotID != spot.id { preview = nil }
        // Waits a moment, because Apple limits how often routes can be requested.
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }
        let route = try? await RouteService.route(from: here, to: spot.coordinate)
        guard !Task.isCancelled else { return }
        preview = route.map { RoutePreview($0, from: here, to: spot) }
        // The way can be much longer than the straight line.
        if model.area == .aroundMe, let line = preview?.line, let whole = MapShot.framing(line.map { Coordinate($0) }) {
            shot = whole
        }
    }

    // MARK: - Screens

    private var isNavigating: Binding<Bool> {
        Binding(get: { model.navigation.isActive },
                set: { if !$0 { model.navigation.end() } })
    }

    private func navigate(to spot: ParkingSpot) {
        // The way is already on the map, so the drive can start without waiting for Apple.
        let isFresh = preview.map { shown in
            shown.spotID == spot.id && model.here.map { $0.distance(to: shown.origin) < 60 } == true
        } ?? false
        model.navigation.start(to: spot, by: isFresh ? preview?.route : nil)
    }

    private func startPendingNavigation() {
        guard let spot = spotToNavigate else { return }
        spotToNavigate = nil
        navigate(to: spot)
    }

    @ViewBuilder
    private func content(of sheet: Sheet) -> some View {
        switch sheet {
        case .search(let purpose): DestinationSearchView(purpose: purpose)
        case .list: ParkingListView()
        case .car: ParkedCarView()
        case .garage: GarageView()
        case .settings: SettingsView()
        case .report: ReportView()
        case .spot(let spot):
            SpotDetailView(spot: spot) {
                spotToNavigate = spot
                self.sheet = nil
            }
        }
    }

    // MARK: - Search another area

    private var chips: some View {
        HStack(spacing: 10) {
            if model.area != .aroundMe {
                chip("location.fill", t(.homeNearMe)) { model.search(.aroundMe) }
            }
            if let target = searchHereTarget {
                chip("arrow.clockwise", t(.homeSearchHere)) { model.search(.mapArea(target)) }
            }
        }
        .animation(Motion.land, value: searchHereTarget)
        .animation(Motion.land, value: model.area)
    }

    /// Offered only when the map was moved well away from the last search.
    private var searchHereTarget: Coordinate? {
        guard let visibleCentre, model.state != .searching else { return nil }
        guard let centre = model.centre else { return visibleCentre }
        return centre.distance(to: visibleCentre) > 1_200 ? visibleCentre : nil
    }

    private func chip(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.app(.subheadline, .bold))
                .foregroundStyle(Color("Ink"))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Color("Paint"), in: Plate(12))
                .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
        }
        .buttonStyle(PressStyle())
        .transition(.scale(scale: 0.7).combined(with: .opacity))
    }
}
