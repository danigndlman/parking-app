import ParkingCore
import SwiftUI

/// Greeting, search, the driver's own places, the best place to park and recents.
struct LobbyPanel: View {
    @Environment(AppModel.self) private var model
    @Binding var isExpanded: Bool
    @Binding var sheet: LobbyView.Sheet?
    let navigate: (ParkingSpot) -> Void

    private var t: Localizer { model.localizer }

    var body: some View {
        VStack(spacing: 0) {
            grabber
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    header
                    searchField
                    shortcuts
                    FilterBar()
                    nearest
                    others
                    recent
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .background(Color("Panel"))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
        .shadow(color: .black.opacity(0.18), radius: 16, y: -6)
        .ignoresSafeArea(edges: .bottom)
    }

    private func setExpanded(_ value: Bool) {
        withAnimation(.spring(duration: 0.4, bounce: 0.2)) { isExpanded = value }
    }

    private var grabber: some View {
        Button { setExpanded(!isExpanded) } label: {
            Capsule()
                .fill(Color.secondary.opacity(0.45))
                .frame(width: 44, height: 5)
                .frame(maxWidth: .infinity, minHeight: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(DragGesture(minimumDistance: 14).onEnded { drag in
            setExpanded(drag.translation.height < 0)
        })
        .accessibilityLabel(isExpanded ? t(.lobbyCollapse) : t(.lobbyExpand))
    }

    // MARK: - Greeting and search

    private var header: some View {
        Text(title).font(.title.weight(.heavy)).lineLimit(2).minimumScaleFactor(0.7)
    }

    private var title: String {
        switch model.area {
        case .aroundMe: return t(Greeting.key(hour: Calendar.current.component(.hour, from: Date())))
        case .destination(let name, _): return t(.homeNearDestination, name)
        case .mapArea: return t(.homeArea)
        }
    }

    private var searchField: some View {
        Button { sheet = .search(.destination) } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").foregroundStyle(.tint)
                Text(t(.homeSearch)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .font(.title3.weight(.medium))
            .padding(.horizontal, 18)
            .frame(minHeight: 52)
            .background(Color("PanelFill"), in: Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.search")
    }

    // MARK: - Home, work and saved places

    private var shortcuts: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                shortcut(t(.lobbyHome), "house.fill", Color("CurbBlue"),
                         place: model.places.saved.home, purpose: .home)
                shortcut(t(.lobbyWork), "briefcase.fill", Color("Violet"),
                         place: model.places.saved.work, purpose: .work)
                ForEach(model.places.saved.favourites) { place in
                    shortcut(place.name, "star.fill", .orange, place: place, purpose: .favourite)
                }
                tile(t(.lobbyAdd), nil, "plus", Color("Mint")) { sheet = .search(.favourite) }
                    .accessibilityLabel(t(.placeAddFavourite))
            }
            .padding(.horizontal, 18)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -18)
    }

    private func shortcut(_ name: String, _ symbol: String, _ color: Color,
                          place: Place?, purpose: PlacePurpose) -> some View {
        tile(name, detail(place, purpose), symbol, color) {
            if let place { model.go(to: place) } else { sheet = .search(purpose) }
        }
        .contextMenu {
            if let place {
                if purpose != .favourite {
                    Button(t(.placeChange)) { sheet = .search(purpose) }
                }
                Button(t(.placeRemove), role: .destructive) { remove(place, purpose) }
            }
        }
    }

    private func detail(_ place: Place?, _ purpose: PlacePurpose) -> String? {
        guard let place else { return t(.lobbySetPlace) }
        return purpose == .favourite ? nil : place.name
    }

    private func remove(_ place: Place, _ purpose: PlacePurpose) {
        model.places.change {
            switch purpose {
            case .home: $0.home = nil
            case .work: $0.work = nil
            case .favourite: $0.removeFavourite(place)
            case .destination: break
            }
        }
    }

    private func tile(_ title: String, _ detail: String?, _ symbol: String, _ color: Color,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .foregroundStyle(color)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.subheadline.bold())
                    if let detail {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: 110, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - The best place to park

    @ViewBuilder
    private var nearest: some View {
        if model.area == .aroundMe, model.location.isDenied {
            message(t(.homeDeniedTitle), t(.homeDeniedText), button: t(.commonOpenSettings)) {
                openSystemSettings()
            }
        } else if model.centre == nil {
            waiting(t(.homeLocating))
        } else if model.state == .failed {
            message(t(.homeErrorTitle), t(.homeErrorText), button: t(.commonRetry)) { model.retry() }
        } else if model.state == .searching || model.state == .idle {
            waiting(t(.homeSearching))
        } else if let spot = model.featured {
            hero(spot)
        } else {
            message(t(.homeEmptyTitle), t(.homeEmptyText), button: t(.homeSearch)) {
                sheet = .search(.destination)
            }
        }
    }

    private func hero(_ spot: ParkingSpot) -> some View {
        let colours = SpotColours(spot.level, isTaken: model.isTaken(spot))
        let fill = colours.fill
        return VStack(spacing: 10) {
            HStack(spacing: 14) {
                StreetPhoto(coordinate: spot.coordinate)
                VStack(alignment: .leading, spacing: 3) {
                    Label(model.status(of: spot), systemImage: spot.symbol)
                        .font(.headline)
                    Text(spot.name).font(.title2.bold()).lineLimit(2).minimumScaleFactor(0.8)
                    SpotFacts(spot: spot, showsDriveTime: false)
                }
                Spacer(minLength: 0)
                if let time = model.driveTimes[spot.id] {
                    Text(t.minutes(time))
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityLabel(t(.spotDriveTime) + ", " + t.minutes(time))
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .contentShape(Rectangle())
            .onTapGesture { sheet = .spot(spot) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(t(.homeDetails))
            .accessibilityIdentifier("home.featured")
            if let level = spot.level, !model.isTaken(spot), let source = model.source(of: spot) {
                HStack(spacing: 12) {
                    BayMeter(level: level, ink: colours.ink)
                    Text(source).font(.subheadline.weight(.medium)).lineLimit(2).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
            }
            Button { navigate(spot) } label: {
                Label(t(.lobbyGo), systemImage: "location.north.fill")
            }
                // Yellow would get lost on orange.
                .buttonStyle(MainActionStyle(tone: spot.level == .few ? .ink : .sun))
                .accessibilityLabel(t(.homeNavigate))
                .accessibilityIdentifier("home.navigate")
        }
        .foregroundStyle(colours.ink)
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 30)
                .fill(fill)
                .overlay {
                    RoundedRectangle(cornerRadius: 30).fill(LinearGradient(
                        colors: [.white.opacity(0.16), .clear, .black.opacity(0.14)],
                        startPoint: .top, endPoint: .bottom))
                }
                .shadow(color: fill.opacity(0.35), radius: 14, y: 8)
        }
    }

    private func waiting(_ text: String) -> some View {
        HStack(spacing: 12) {
            ProgressView().tint(.white)
            Text(text).font(.headline).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, minHeight: 150)
        .background(Color("CurbBlue"), in: RoundedRectangle(cornerRadius: 26))
    }

    private func message(_ title: String, _ text: String, button: String,
                         action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.bold())
            Text(text).foregroundStyle(.secondary)
            Button(button, action: action).buttonStyle(MainActionStyle()).padding(.top, 6)
        }
        .padding(18)
        .background(Color("PanelFill"), in: RoundedRectangle(cornerRadius: 26))
    }

    // MARK: - Lists

    @ViewBuilder
    private var others: some View {
        let spots = model.ranked.filter { $0.id != model.featured?.id }.prefix(8)
        if model.state == .loaded, !spots.isEmpty {
            HStack {
                Text(t(.lobbyOthers)).font(.headline)
                Spacer()
                Button(t(.lobbySeeAll)) { sheet = .list }.accessibilityIdentifier("home.list")
            }
            VStack(spacing: 0) {
                ForEach(spots) { spot in
                    row(spot)
                    if spot.id != spots.last?.id { Divider().padding(.leading, 54) }
                }
            }
        }
    }

    private func row(_ spot: ParkingSpot) -> some View {
        Button {
            model.selectedID = spot.id
            setExpanded(false)
        } label: {
            HStack(spacing: 14) {
                SpotBadge(spot: spot)
                VStack(alignment: .leading, spacing: 2) {
                    Text(spot.name).font(.headline).lineLimit(1)
                    Text(model.status(of: spot)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if let time = model.driveTimes[spot.id] {
                    Text(t.minutes(time)).font(.headline).monospacedDigit()
                }
            }
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var recent: some View {
        if !model.places.saved.recent.isEmpty {
            HStack {
                Text(t(.lobbyRecent)).font(.headline)
                Spacer()
                Button(t(.lobbyRecentClear)) { model.places.change { $0.clearRecent() } }
            }
            VStack(spacing: 0) {
                ForEach(model.places.saved.recent) { place in
                    Button { model.go(to: place) } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "clock").foregroundStyle(.secondary)
                            Text(place.name).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Distance, drive time and walking time in one line.
struct SpotFacts: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot
    var showsDriveTime = true

    var body: some View {
        let t = model.localizer
        HStack(spacing: 14) {
            if showsDriveTime, let time = model.driveTimes[spot.id] {
                Label(t.minutes(time), systemImage: "car.fill")
                    .accessibilityLabel(t(.spotDriveTime) + ", " + t.minutes(time))
            }
            if let distance = model.distance(to: spot) {
                if model.hasDestination {
                    let walk = t(.unitMinutes, DisplayMinutes.walking(metres: distance))
                    Label(walk, systemImage: "figure.walk")
                        .accessibilityLabel(t(.spotWalk) + ", " + walk)
                } else {
                    Label(t.distance(distance), systemImage: "arrow.up.right")
                        .accessibilityLabel(t(.spotDistance) + ", " + t.distance(distance))
                }
            }
        }
        .font(.subheadline.weight(.medium))
        .monospacedDigit()
        .lineLimit(1)
    }
}

@MainActor
func openSystemSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
    }
}
