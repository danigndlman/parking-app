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
    /// The whole way with the other ways beside it, to choose from.
    @State private var showsWays = false
    @State private var sheet: Sheet?
    /// iOS cannot open the driving screen until the sheet has closed.
    @State private var spotToNavigate: ParkingSpot?

    private var t: Localizer { model.localizer }

    var body: some View {
        @Bindable var model = model
        ZStack {
            RoadMap(contents: contents, shot: shot, insets: EdgeInsets(top: 185, leading: 0, bottom: 336, trailing: 0),
                    select: { id in withAnimation(Motion.move) { model.selectedID = id } },
                    chooseWay: { preview?.choose($0) },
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
        .onChange(of: model.askedFor, initial: true) {
            guard let link = model.askedFor else { return }
            model.askedFor = nil
            if !model.navigation.isActive { sheet = link == .car ? .car : nil }
        }
        .onChange(of: model.here, initial: true) {
            if shot == nil, let here = model.here { shot = MapShot.framing([here], minimum: 1_600) }
        }
        .onChange(of: model.state) {
            if model.state == .searching { visibleCentre = nil }
            if model.state == .loaded { showFeatured() }
        }
        .onChange(of: model.featured?.id) {
            showsWays = false
            showFeatured()
        }
        .onChange(of: showsWays) { showsWays ? showWays() : showFeatured() }
        .task(id: previewKey) { await loadPreview() }
        .task(id: showsWays) { await loadWayTimes() }
        .task(id: model.featured?.id) { await model.loadWalk() }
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
        // Only the target while a way is chosen, so that nothing covers the times.
        contents.pins = (showsWays ? shown.filter { $0.id == featured?.id } : shown).map { spot in
            MapPin(id: spot.id, coordinate: spot.coordinate, isCarPark: spot.isCarPark, level: spot.level,
                   isTaken: model.isTaken(spot), isChosen: spot.id == featured?.id,
                   text: spot.id == featured?.id && !showsWays ? plate(for: spot) : nil,
                   label: spot.name + ", " + model.status(of: spot))
        }
        if let preview {
            let ways = preview.routes.enumerated().map { index, way in
                MapRoute(number: preview.spotID + "\(preview.origin.latitude) \(index)", path: way.path)
            }
            contents.route = ways[preview.chosen]
            if showsWays {
                contents.otherRoutes = ways.enumerated().filter { $0.offset != preview.chosen }.map(\.element)
                contents.wayTags = wayTags(preview)
            }
        }
        if case .destination(_, let coordinate) = model.area {
            contents.destination = coordinate
            if !showsWays, let walk = featured.flatMap({ model.walks[$0.id] }) {
                contents.walk = MapRoute(number: "walk " + (featured?.id ?? ""), path: walk.path)
            }
        }
        contents.parkedCar = model.car.car?.coordinate
        contents.searchCentre = isScanning ? model.centre : nil
        contents.car = place.map { MapContents.Car(coordinate: $0.coordinate, heading: $0.heading) }
        contents.carStyle = model.carStyle
        contents.showsTraffic = model.showsTraffic || showsWays
        contents.isNight = MapLight.isNight(at: model.centre)
        return contents
    }

    /// How full it is, and how far to drive.
    private func plate(for spot: ParkingSpot) -> String? {
        let parts = [model.isTaken(spot) ? nil : spot.level.map { t($0.nameKey) }, model.driveTimes[spot.id].map { t.minutes($0) }]
        let text = parts.compactMap { $0 }.joined(separator: ", ")
        return text.isEmpty ? nil : text
    }

    private func wayTags(_ preview: RoutePreview) -> [WayTag] {
        preview.routes.indices.compactMap { index in
            let others = preview.routes.indices.filter { $0 != index }.map { preview.routes[$0].path }
            return RouteChoice.point(of: preview.routes[index].path, apartFrom: others).map {
                WayTag(index: index, coordinate: $0, text: t.minutes(preview.routes[index].time), isChosen: index == preview.chosen)
            }
        }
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
        let chosenName = preview.flatMap { $0.chosen > 0 ? $0.route.name : nil }
        // Waits a moment, because Apple limits how often routes can be requested.
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }
        let routes = try? await RouteService.routes(from: here, to: spot.coordinate)
        guard !Task.isCancelled else { return }
        preview = routes.flatMap { RoutePreview($0, from: here, to: spot, keeping: chosenName) }
        if preview?.hasChoice != true { showsWays = false }
        if showsWays {
            await loadWayTimes()
        } else if model.area == .aroundMe, let path = preview?.route.path, let whole = MapShot.framing(path) {
            // The way can be much longer than the straight line.
            shot = whole
        }
    }

    private func showWays() {
        guard let preview else { return }
        shot = MapShot.framing(preview.routes.flatMap(\.path))
    }

    /// Asked for only when the driver wants to choose, because it takes several requests.
    private func loadWayTimes() async {
        guard showsWays, let asked = preview else { return }
        let times = await RouteService.trafficTimes(of: asked.routes.map { ($0.path, $0.length) })
        guard !Task.isCancelled, preview?.spotID == asked.spotID, preview?.origin == asked.origin else { return }
        // Times with and without traffic cannot be compared, so it is all of them or none.
        if times.allSatisfy({ $0 != nil }) { preview?.set(times) }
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
        var known = isFresh ? preview?.route : nil
        // The estimate with traffic is for the best way.
        if preview?.chosen == 0, known?.trafficTime == nil { known?.trafficTime = model.driveTimes[spot.id] }
        showsWays = false
        model.navigation.start(to: spot, by: known)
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
            // Its level can change while the sheet is open.
            SpotDetailView(spot: model.latest(spot)) {
                spotToNavigate = spot
                self.sheet = nil
            }
        }
    }

    // MARK: - Search another area

    private var chips: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    chip("checkmark", t(.filterRoom), isOn: model.onlyWithRoom, tint: Color("LevelOpen")) {
                        withAnimation(Motion.move) { model.onlyWithRoom.toggle() }
                    }
                    .accessibilityIdentifier("filter.room")
                    if let preview, preview.hasChoice {
                        chip("arrow.triangle.branch", t(.waysChoose, preview.routes.count), isOn: showsWays, tint: Color("CurbBlue")) {
                            showsWays.toggle()
                        }
                        .accessibilityIdentifier("home.ways")
                    }
                    ForEach(model.availableNeeds, id: \.self) { need in
                        chip(need.symbol, t(need.nameKey), isOn: model.needs.contains(need)) {
                            withAnimation(Motion.move) {
                                if model.needs.remove(need) == nil { model.needs.insert(need) }
                            }
                        }
                        .accessibilityIdentifier("need.\(need.rawValue)")
                    }
                    if let target = searchHereTarget {
                        chip("arrow.clockwise", t(.homeSearchHere)) { model.search(.mapArea(target)) }
                    }
                    if model.area != .aroundMe {
                        chip("location.fill", t(.homeNearMe)) { model.search(.aroundMe) }
                    }
                }
            }
            .contentMargins(.horizontal, 12, for: .scrollContent)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            if showsWays, preview?.route.trafficTime != nil {
                Text(t(.waysNote))
                    .font(.app(.footnote, .semibold))
                    .foregroundStyle(Color("Paint"))
                    .padding(.horizontal, 10)
                    .frame(minHeight: 28)
                    .background(Color("Panel"), in: Plate(9))
                    .padding(.horizontal, 12)
                    .transition(.opacity)
            }
        }
        .animation(Motion.land, value: searchHereTarget)
        .animation(Motion.land, value: model.area)
        .animation(Motion.land, value: preview?.hasChoice)
        .animation(Motion.fade, value: showsWays)
    }

    /// Offered only when the map was moved well away from the last search.
    private var searchHereTarget: Coordinate? {
        guard let visibleCentre, model.state != .searching else { return nil }
        guard let centre = model.centre else { return visibleCentre }
        return centre.distance(to: visibleCentre) > 1_200 ? visibleCentre : nil
    }

    /// White, or in its own colour while it is switched on.
    private func chip(_ symbol: String, _ label: String, isOn: Bool = false, tint: Color = Color("CurbBlue"),
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.app(.subheadline, .bold))
                .lineLimit(1)
                .foregroundStyle(isOn ? .white : Color("Ink"))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(isOn ? tint : Color("Paint"), in: Plate(12))
                .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .transition(.scale(scale: 0.7).combined(with: .opacity))
    }
}
