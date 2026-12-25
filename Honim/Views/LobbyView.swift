import MapKit
import ParkingCore
import SwiftUI

/// The app's home: a live 3D map with the lobby panel over it.
struct LobbyView: View {
    enum Sheet: Identifiable, Hashable {
        case search(PlacePurpose)
        case list, car, garage, settings, report
        case spot(ParkingSpot)
        var id: Self { self }
    }

    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var visibleCentre: Coordinate?
    @State private var mapHeading = 0.0
    @State private var mapPitch = 0.0
    @State private var mapDistance = 1_000.0
    @State private var isScanning = false
    @State private var preview: RoutePreview?
    @State private var isExpanded = false
    @State private var sheet: Sheet?
    /// iOS cannot open the driving screen until the sheet has closed.
    @State private var spotToNavigate: ParkingSpot?

    private var t: Localizer { model.localizer }

    var body: some View {
        @Bindable var model = model
        GeometryReader { geometry in
            let collapsed = geometry.size.height * 0.6
            let expanded = geometry.size.height * 0.9
            ZStack(alignment: .bottom) {
                map.safeAreaPadding(.bottom, collapsed + 2) // keeps Apple's legal link in sight
                    .safeAreaPadding(.top, 64)
                // Keeps the clock and the buttons readable over the map.
                LinearGradient(colors: [Color("Panel").opacity(0.85), Color("Panel").opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 130)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                VStack(spacing: 0) {
                    topButtons
                    Spacer(minLength: 0)
                    LevelLegend().padding(.bottom, collapsed + 30)
                }
                LobbyPanel(isExpanded: $isExpanded, sheet: $sheet, navigate: navigate)
                    .frame(height: isExpanded ? expanded : collapsed)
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
        .onChange(of: model.state) {
            if model.state == .loaded { showResults() }
        }
        .onChange(of: model.selectedID) {
            if model.selectedID != nil { showResults() }
        }
        .onChange(of: model.filter) { showResults() }
        .task(id: previewKey) { await loadPreview() }
        .task(id: model.state) {
            // Long enough to be seen, even when the answer comes at once.
            if model.state == .searching {
                isScanning = true
            } else {
                try? await Task.sleep(for: .seconds(1.6))
                if !Task.isCancelled { isScanning = false }
            }
        }
        .task {
            // Reports get older, and car parks fill up, while the app is open.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                model.tick()
                await model.refreshCarParks()
            }
        }
        .confirmation($model.notice)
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
        // Waits a moment, because Apple limits how often routes can be requested.
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        let route = try? await RouteService.route(from: here, to: spot.coordinate)
        guard !Task.isCancelled else { return }
        preview = route.map { RoutePreview($0, from: here, to: spot) }
        if let line = preview?.line { show(line) }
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

    // MARK: - Map

    private var map: some View {
        let featured = model.featured
        let pinned = Array(ParkingRanker.spread(model.ranked, keeping: featured, gap: mapDistance * 0.09,
                                                limit: 12).enumerated())
        return Map(position: $camera) {
            KerbLines(kerbs: model.kerbs)
            if isScanning, let centre = model.centre {
                Annotation("", coordinate: centre.clCoordinate, anchor: .center) { SearchRings(pitch: mapPitch) }
            }
            if let line = preview?.line { RouteLine(line: line, width: 9) }
            if let place = carPlace {
                Annotation("", coordinate: place.coordinate.clCoordinate, anchor: .center) {
                    carOnMap(heading: place.heading)
                }
            }
            // Not every place, so that the pins do not hide the map or each other.
            ForEach(pinned, id: \.element.id) { index, spot in
                Annotation(spot.name, coordinate: spot.coordinate.clCoordinate, anchor: .bottom) {
                    pin(spot, isFeatured: spot.id == featured?.id, delay: Double(index) * 0.07)
                }
                .annotationTitles(.hidden)
            }
            if case .destination(let name, let coordinate) = model.area {
                Marker(name, systemImage: "flag.fill", coordinate: coordinate.clCoordinate)
                    .tint(.red)
            }
            if let car = model.car.car {
                Marker(t(.carTitle), systemImage: "car.fill", coordinate: car.coordinate.clCoordinate)
                    .tint(Color("Mint"))
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll,
                            showsTraffic: model.showsTraffic))
        .mapControlVisibility(.hidden)
        .onMapCameraChange(frequency: .continuous) { context in
            mapHeading = context.camera.heading
            mapPitch = context.camera.pitch
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            visibleCentre = Coordinate(context.camera.centerCoordinate)
            mapDistance = context.camera.distance
        }
    }

    private func carOnMap(heading: Double) -> some View {
        ZStack {
            Circle().fill(Color.accentColor.opacity(0.18)).frame(width: 84, height: 84)
                .scaleEffect(y: max(0.4, cos(mapPitch * .pi / 180)))
            CarModelView(style: model.carStyle, heading: heading - mapHeading, pitch: mapPitch)
                .frame(width: 104, height: 104)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pin(_ spot: ParkingSpot, isFeatured: Bool, delay: Double) -> some View {
        Button { model.selectedID = spot.id } label: {
            ParkingPin(symbol: spot.symbol, text: model.driveTimes[spot.id].map { t.minutes($0) },
                       colours: SpotColours(spot.level, isTaken: model.isTaken(spot)),
                       isChosen: isFeatured, delay: delay)
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.4, bounce: 0.4), value: isFeatured)
        .accessibilityLabel(spot.name + ", " + model.status(of: spot))
    }

    /// Frames the search centre together with the chosen place, from an angle.
    private func showResults() {
        guard let centre = model.centre, let spot = model.featured else { return }
        let middle = CLLocationCoordinate2D(
            latitude: (centre.latitude + spot.coordinate.latitude) / 2,
            longitude: (centre.longitude + spot.coordinate.longitude) / 2)
        let distance = max(900, centre.distance(to: spot.coordinate) * 6)
        withAnimation(.easeInOut(duration: 0.8)) {
            camera = .camera(MapCamera(centerCoordinate: middle, distance: distance,
                                       heading: 0, pitch: 42))
        }
    }

    /// Shows the whole way, which can be much longer than the straight line.
    private func show(_ line: [CLLocationCoordinate2D]) {
        guard model.area == .aroundMe, let first = line.first else { return }
        var (south, north, west, east) = (first.latitude, first.latitude, first.longitude, first.longitude)
        for point in line {
            south = min(south, point.latitude)
            north = max(north, point.latitude)
            west = min(west, point.longitude)
            east = max(east, point.longitude)
        }
        let size = Coordinate(latitude: south, longitude: west)
            .distance(to: Coordinate(latitude: north, longitude: east))
        let middle = CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2)
        withAnimation(.easeInOut(duration: 1)) {
            camera = .camera(MapCamera(centerCoordinate: middle, distance: max(900, size * 4.2),
                                       heading: 0, pitch: 42))
        }
    }

    // MARK: - Top

    private var topButtons: some View {
        VStack(spacing: 12) {
            HStack {
                roundButton(t(.homeParkedCar)) { sheet = .car } label: {
                    model.carStyle.side.resizable().scaledToFit().padding(5)
                }
                .overlay(alignment: .topTrailing) {
                    if model.car.car != nil {
                        Circle().fill(Color("Mint")).frame(width: 16, height: 16)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityIdentifier("home.car")
                Spacer()
                Button { sheet = .report } label: {
                    Label(t(.reportButton), systemImage: "megaphone.fill")
                        .font(.headline)
                        .foregroundStyle(Color("Ink"))
                        .padding(.horizontal, 20)
                        .frame(minHeight: 56)
                        .background(Color("Sun"), in: Capsule())
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.report")
                Spacer()
                roundButton(t(.homeSettings)) { sheet = .settings } label: {
                    Image(systemName: "slider.horizontal.3").font(.title3.weight(.semibold))
                }
                .accessibilityIdentifier("home.settings")
            }
            HStack(spacing: 10) {
                if model.area != .aroundMe {
                    chip("location.fill", t(.homeNearMe)) { model.search(.aroundMe) }
                }
                if let target = searchHereTarget {
                    chip("arrow.clockwise", t(.homeSearchHere)) { model.search(.mapArea(target)) }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    /// Offered only when the map was moved well away from the last search.
    private var searchHereTarget: Coordinate? {
        guard let visibleCentre, model.state != .searching else { return nil }
        guard let centre = model.centre else { return visibleCentre }
        return centre.distance(to: visibleCentre) > 1_500 ? visibleCentre : nil
    }

    private func roundButton<Content: View>(_ name: String, action: @escaping () -> Void,
                                            @ViewBuilder label: () -> Content) -> some View {
        Button(action: action) {
            label()
                .frame(width: 56, height: 56)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .floatingSurface(cornerRadius: 28)
        .accessibilityLabel(name)
    }

    private func chip(_ symbol: String, _ label: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .floatingSurface(cornerRadius: 22)
    }
}
