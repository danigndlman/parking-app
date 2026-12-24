import MapKit
import ParkingCore
import SwiftUI

struct HomeView: View {
    private enum Sheet: Identifiable {
        case search, list, car, settings
        case spot(ParkingSpot)

        var id: String {
            switch self {
            case .search: return "search"
            case .list: return "list"
            case .car: return "car"
            case .settings: return "settings"
            case .spot(let spot): return spot.id
            }
        }
    }

    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var visibleCentre: Coordinate?
    @State private var sheet: Sheet?
    /// iOS cannot open the navigation screen until the sheet has closed.
    @State private var spotToNavigate: ParkingSpot?

    private var t: Localizer { model.localizer }

    private func startPendingNavigation() {
        guard let spot = spotToNavigate else { return }
        spotToNavigate = nil
        model.navigation.start(to: spot)
    }

    var body: some View {
        map
            .safeAreaInset(edge: .top, spacing: 0) { topBar }
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomCard }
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
    }

    private var isNavigating: Binding<Bool> {
        Binding(get: { model.navigation.isActive },
                set: { if !$0 { model.navigation.end() } })
    }

    @ViewBuilder
    private func content(of sheet: Sheet) -> some View {
        switch sheet {
        case .search: DestinationSearchView()
        case .list: ParkingListView()
        case .car: ParkedCarView()
        case .settings: SettingsView()
        case .spot(let spot):
            SpotDetailView(spot: spot) {
                spotToNavigate = spot
                self.sheet = nil
            }
        }
    }

    // MARK: - Map

    private var map: some View {
        @Bindable var model = model
        return Map(position: $camera, selection: $model.selectedID) {
            UserAnnotation()
            ForEach(model.ranked) { spot in
                Marker(spot.name, systemImage: "parkingsign", coordinate: spot.coordinate.clCoordinate)
                    .tint(model.isFull(spot) ? Color.gray : Color("CurbBlue"))
                    .tag(spot.id)
            }
            if case .destination(let name, let coordinate) = model.area {
                Marker(name, systemImage: "flag.fill", coordinate: coordinate.clCoordinate)
                    .tint(.red)
            }
            if let car = model.car.car {
                Marker(t(.carTitle), systemImage: "car.fill", coordinate: car.coordinate.clCoordinate)
                    .tint(.green)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll, showsTraffic: model.showsTraffic))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            visibleCentre = Coordinate(context.region.center)
        }
    }

    /// Frames the search centre together with the car park in the card.
    private func showResults() {
        guard let centre = model.centre, let spot = model.featured else { return }
        let metres = max(600, centre.distance(to: spot.coordinate) * 2.8)
        let middle = CLLocationCoordinate2D(
            latitude: (centre.latitude + spot.coordinate.latitude) / 2,
            longitude: (centre.longitude + spot.coordinate.longitude) / 2)
        withAnimation {
            camera = .region(MKCoordinateRegion(center: middle, latitudinalMeters: metres,
                                                longitudinalMeters: metres))
        }
    }

    // MARK: - Top

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button { sheet = .search } label: {
                    HStack {
                        Image(systemName: "magnifyingglass")
                        Text(searchText).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 50)
                    .contentShape(Rectangle())
                }
                .floatingSurface()
                .accessibilityIdentifier("home.search")

                roundButton("car.fill", t(.homeParkedCar)) { sheet = .car }
                    .accessibilityIdentifier("home.car")
                roundButton("gearshape", t(.homeSettings)) { sheet = .settings }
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
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var searchText: String {
        switch model.area {
        case .aroundMe: return t(.homeSearch)
        case .destination(let name, _): return t(.homeNearDestination, name)
        case .mapArea: return t(.homeArea)
        }
    }

    /// Offered only when the map was moved well away from the last search.
    private var searchHereTarget: Coordinate? {
        guard let visibleCentre, model.state != .searching else { return nil }
        guard let centre = model.centre else { return visibleCentre }
        return centre.distance(to: visibleCentre) > 1_200 ? visibleCentre : nil
    }

    private func roundButton(_ symbol: String, _ label: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 50, height: 50)
                .contentShape(Rectangle())
        }
        .floatingSurface()
        .accessibilityLabel(label)
    }

    private func chip(_ symbol: String, _ label: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .floatingSurface(cornerRadius: 22)
    }

    // MARK: - Bottom

    private var bottomCard: some View {
        Group {
            if model.area == .aroundMe, model.location.isDenied {
                message(t(.homeDeniedTitle), t(.homeDeniedText), button: t(.commonOpenSettings)) {
                    openSystemSettings()
                }
            } else if model.centre == nil {
                waiting(t(.homeLocating))
            } else if model.state == .failed {
                message(t(.homeErrorTitle), t(.homeErrorText), button: t(.commonRetry)) {
                    model.retry()
                }
            } else if model.state == .searching || model.state == .idle {
                waiting(t(.homeSearching))
            } else if let spot = model.featured {
                result(spot)
            } else {
                message(t(.homeEmptyTitle), t(.homeEmptyText), button: t(.homeSearch)) {
                    sheet = .search
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .floatingSurface()
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func result(_ spot: ParkingSpot) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { sheet = .spot(spot) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(cardTitle(for: spot))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(spot.name)
                        .font(.title2.bold())
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    SpotFacts(spot: spot)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(t(.homeDetails))
            .accessibilityIdentifier("home.featured")

            Button { model.navigation.start(to: spot) } label: {
                Label(t(.homeNavigate), systemImage: "location.north.fill")
            }
            .buttonStyle(MainActionStyle())
            .accessibilityIdentifier("home.navigate")

            HStack {
                Button(t(.homeShowAll, model.spots.count)) { sheet = .list }
                    .accessibilityIdentifier("home.list")
                Spacer()
                Button(t(.homeSaveHere)) { sheet = .car }
            }
            .frame(minHeight: 32)
        }
    }

    private func cardTitle(for spot: ParkingSpot) -> String {
        if model.isFull(spot) { return t(.spotFull) }
        let nearest = model.centre.flatMap {
            ParkingRanker.rank(model.spots, from: $0, full: model.full).first
        }
        guard spot.id == nearest?.id else { return t(.homeSelected) }
        return model.hasDestination ? t(.homeNearestToDestination) : t(.homeNearest)
    }

    private func waiting(_ text: String) -> some View {
        HStack(spacing: 12) {
            ProgressView()
            Text(text)
        }
    }

    private func message(_ title: String, _ text: String, button: String,
                         action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.bold())
            Text(text).foregroundStyle(.secondary)
            Button(button, action: action)
                .buttonStyle(MainActionStyle())
                .padding(.top, 6)
        }
    }
}

/// Distance, drive time and walking time in one line.
struct SpotFacts: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot

    var body: some View {
        let t = model.localizer
        HStack(spacing: 16) {
            if let distance = model.distance(to: spot) {
                if model.hasDestination {
                    Label(t(.unitMinutes, DisplayMinutes.walking(metres: distance)),
                          systemImage: "figure.walk")
                        .accessibilityLabel(t(.spotWalk) + ", "
                            + t(.unitMinutes, DisplayMinutes.walking(metres: distance)))
                } else {
                    Label(t.distance(distance), systemImage: "arrow.up.right")
                        .accessibilityLabel(t(.spotDistance) + ", " + t.distance(distance))
                }
            }
            if let time = model.driveTimes[spot.id] {
                Label(t.minutes(time), systemImage: "car.fill")
                    .accessibilityLabel(t(.spotDriveTime) + ", " + t.minutes(time))
            }
        }
        .font(.subheadline.weight(.medium))
        .monospacedDigit()
    }
}

@MainActor
func openSystemSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
    }
}
