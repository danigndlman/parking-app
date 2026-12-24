import MapKit
import ParkingCore
import SwiftUI

/// The app's home: a live 3D map with the lobby panel over it.
struct LobbyView: View {
    enum Sheet: Identifiable, Hashable {
        case search(PlacePurpose)
        case list, car, garage, settings
        case spot(ParkingSpot)
        var id: Self { self }
    }

    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var visibleCentre: Coordinate?
    @State private var mapHeading = 0.0
    @State private var isExpanded = false
    @State private var sheet: Sheet?
    /// iOS cannot open the driving screen until the sheet has closed.
    @State private var spotToNavigate: ParkingSpot?

    private var t: Localizer { model.localizer }

    var body: some View {
        GeometryReader { geometry in
            let collapsed = geometry.size.height * 0.58
            let expanded = geometry.size.height * 0.9
            ZStack(alignment: .bottom) {
                map.safeAreaPadding(.bottom, collapsed - 20)
                VStack(spacing: 0) {
                    topButtons
                    Spacer(minLength: 0)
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
    }

    // MARK: - Screens

    private var isNavigating: Binding<Bool> {
        Binding(get: { model.navigation.isActive },
                set: { if !$0 { model.navigation.end() } })
    }

    private func navigate(to spot: ParkingSpot) {
        model.navigation.start(to: spot)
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
        case .spot(let spot):
            SpotDetailView(spot: spot) {
                spotToNavigate = spot
                self.sheet = nil
            }
        }
    }

    // MARK: - Map

    private var map: some View {
        Map(position: $camera) {
            UserAnnotation(anchor: .center) { user in
                carOnMap(course: user.location?.course ?? -1)
            }
            ForEach(model.ranked) { spot in
                Annotation(spot.name, coordinate: spot.coordinate.clCoordinate, anchor: .bottom) {
                    pin(spot)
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
        .onMapCameraChange(frequency: .onEnd) { context in
            visibleCentre = Coordinate(context.camera.centerCoordinate)
            mapHeading = context.camera.heading
        }
    }

    private func carOnMap(course: Double) -> some View {
        ZStack {
            Circle().fill(Color.accentColor.opacity(0.2)).frame(width: 92, height: 92)
            model.carStyle.top
                .resizable()
                .scaledToFit()
                .frame(height: 70)
                .rotationEffect(.degrees(course >= 0 ? course - mapHeading : 0))
        }
        .accessibilityHidden(true)
    }

    private func pin(_ spot: ParkingSpot) -> some View {
        let isFeatured = spot.id == model.featured?.id
        let name = model.isFull(spot) ? "pin-full" : isFeatured ? "pin-best" : "pin-lot"
        return Button { model.selectedID = spot.id } label: {
            Image(name)
                .resizable()
                .scaledToFit()
                .frame(height: isFeatured ? 82 : 52)
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.4, bounce: 0.4), value: isFeatured)
        .accessibilityLabel(spot.name)
    }

    /// Frames the search centre together with the chosen car park, from an angle.
    private func showResults() {
        guard let centre = model.centre, let spot = model.featured else { return }
        let middle = CLLocationCoordinate2D(
            latitude: (centre.latitude + spot.coordinate.latitude) / 2,
            longitude: (centre.longitude + spot.coordinate.longitude) / 2)
        let distance = max(900, centre.distance(to: spot.coordinate) * 5)
        withAnimation(.easeInOut(duration: 0.8)) {
            camera = .camera(MapCamera(centerCoordinate: middle, distance: distance,
                                       heading: 0, pitch: 50))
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
        .floatingSurface(cornerRadius: 20)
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
