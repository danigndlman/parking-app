import ParkingCore
import SwiftUI

/// The choice of streets or car parks, and a card for each place. The card in the middle is
/// the one on the map.
struct LobbyCards: View {
    @Environment(AppModel.self) private var model
    @Binding var sheet: LobbyView.Sheet?
    let navigate: (ParkingSpot) -> Void

    fileprivate static let height: CGFloat = 236
    private var t: Localizer { model.localizer }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                FilterBar()
                reportButton
            }
            .padding(.horizontal, 12)
            Group {
                if let problem {
                    message(problem)
                } else if model.state == .loaded {
                    let spots = spots
                    // A new list starts again at the chosen place. Scrolling there while the cards
                    // change could stop at another card than the place on the map.
                    CardRow(spots: spots, chosen: model.featured?.id, sheet: $sheet, navigate: navigate).id(spots.map(\.id))
                } else {
                    waiting(model.centre == nil ? t(.homeLocating) : t(.homeSearching))
                }
            }
            .frame(height: LobbyCards.height)
            .transition(.opacity)
            LevelLegend()
        }
        .animation(Motion.fade, value: model.state)
    }

    private var reportButton: some View {
        Button { sheet = .report } label: {
            Label(t(.reportButton), systemImage: "megaphone.fill")
                .font(.app(.subheadline, .bold))
                .foregroundStyle(Color("Ink"))
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(Color("Paint"), in: Plate(14))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        .accessibilityIdentifier("home.report")
    }

    // MARK: - Cards

    /// The best ones, and the one that was tapped on the map.
    private var spots: [ParkingSpot] {
        let ranked = model.ranked
        var first = Array(ranked.prefix(14))
        if let chosen = ranked.first(where: { $0.id == model.selectedID }), !first.contains(where: { $0.id == chosen.id }) {
            first.append(chosen)
        }
        return first
    }

    // MARK: - Nothing to show yet

    private func waiting(_ text: String) -> some View {
        VStack(spacing: 0) {
            RunningKerb()
            VStack(spacing: 18) {
                BayMeter(level: nil, height: 62)
                Text(text).font(.app(.headline, .bold))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel"))
        .clipShape(Plate(24))
        .padding(.horizontal, 26)
    }

    private struct Problem {
        let title: String
        let text: String
        let button: String
        let action: () -> Void
    }

    private var problem: Problem? {
        if model.area == .aroundMe, model.location.isDenied {
            return Problem(title: t(.homeDeniedTitle), text: t(.homeDeniedText), button: t(.commonOpenSettings),
                           action: openSystemSettings)
        }
        if model.state == .failed {
            return Problem(title: t(.homeErrorTitle), text: t(.homeErrorText), button: t(.commonRetry)) { model.retry() }
        }
        if model.state == .loaded, model.featured == nil, model.onlyWithRoom || !model.needs.isEmpty {
            return Problem(title: t(model.onlyWithRoom ? .homeNoRoomTitle : .homeEmptyTitle), text: t(.homeNoRoomText),
                           button: t(.homeShowAll)) {
                withAnimation(Motion.move) {
                    model.onlyWithRoom = false
                    model.needs = []
                }
            }
        }
        if model.state == .loaded, model.featured == nil {
            return Problem(title: t(.homeEmptyTitle), text: t(.homeEmptyText), button: t(.homeSearch)) {
                sheet = .search(.destination)
            }
        }
        return nil
    }

    private func message(_ problem: Problem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(problem.title).font(.app(.title3, .bold))
            Text(problem.text).font(.app(.subheadline)).opacity(0.8).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Button(problem.button, action: problem.action).buttonStyle(MainActionStyle())
        }
        .foregroundStyle(Color("Paint"))
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color("Panel"), in: Plate(24))
        .padding(.horizontal, 26)
    }
}

/// The cards beside each other. Swiping to one chooses its place on the map.
private struct CardRow: View {
    @Environment(AppModel.self) private var model
    let spots: [ParkingSpot]
    let chosen: String?
    @Binding var sheet: LobbyView.Sheet?
    let navigate: (ParkingSpot) -> Void
    @State private var shown: String?

    init(spots: [ParkingSpot], chosen: String?, sheet: Binding<LobbyView.Sheet?>, navigate: @escaping (ParkingSpot) -> Void) {
        self.spots = spots
        self.chosen = chosen
        _sheet = sheet
        self.navigate = navigate
        _shown = State(initialValue: chosen)
    }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 10) {
                ForEach(spots) { spot in
                    SpotCard(spot: spot, isShown: spot.id == chosen, open: { sheet = .spot(spot) }, go: { navigate(spot) })
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { card, phase in
                            card.scaleEffect(phase.isIdentity ? 1 : 0.94, anchor: .bottom)
                                .opacity(phase.isIdentity ? 1 : 0.75)
                        }
                }
                seeAll
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 26, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $shown)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .onChange(of: shown) {
            guard let shown, shown != chosen, spots.contains(where: { $0.id == shown }) else { return }
            model.selectedID = shown
        }
        .onChange(of: chosen) {
            guard shown != chosen else { return }
            withAnimation(Motion.move) { shown = chosen }
        }
        .sensoryFeedback(.selection, trigger: shown)
    }

    private var seeAll: some View {
        Button { sheet = .list } label: {
            VStack(spacing: 10) {
                Image(systemName: "list.bullet").font(.title2.bold())
                Text(model.localizer(.lobbySeeAll)).font(.app(.subheadline, .bold)).multilineTextAlignment(.center)
            }
            .foregroundStyle(Color("Paint"))
            .frame(width: 120, height: LobbyCards.height)
            .background(Color("Panel"), in: Plate(24))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("home.list")
    }
}

/// One place to park: how full it is, how far, and the button to go there.
struct SpotCard: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot
    let isShown: Bool
    let open: () -> Void
    let go: () -> Void

    private var t: Localizer { model.localizer }

    var body: some View {
        VStack(spacing: 0) {
            LevelBanner(spot: spot, isActive: isShown)
            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    StreetPhoto(coordinate: spot.coordinate, isWanted: isShown)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(spot.name).font(.app(.title2, .heavy)).lineLimit(1).minimumScaleFactor(0.7)
                            .accessibilityIdentifier(isShown ? "home.featured" : "home.other")
                        SpotFacts(spot: spot, showsDriveTime: false)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 14) {
                        if let time = model.driveTimes[spot.id] {
                            minutes(DisplayMinutes.from(time), model.hasDestination ? "car.fill" : nil, t(.spotDriveTime))
                        }
                        if let walk = model.walkMinutes(from: spot) { minutes(walk, "figure.walk", t(.spotWalk)) }
                    }
                    .fixedSize()
                }
                .frame(height: 62)
                Button(action: go) {
                    RoadLabel(text: t(.lobbyGo))
                }
                .buttonStyle(MainActionStyle())
                .accessibilityLabel(t(.homeNavigate) + ", " + spot.name)
                .accessibilityIdentifier(isShown ? "home.navigate" : "home.navigate.other")
            }
            .padding(16)
        }
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel"))
        .clipShape(Plate(24))
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .accessibilityAction(named: t(.homeDetails), open)
        .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
    }

    /// Two numbers side by side, for driving and walking, need a sign and less room.
    private func minutes(_ count: Int, _ symbol: String?, _ name: String) -> some View {
        VStack(spacing: -3) {
            Text(verbatim: "\(count)")
                .font(.app(size: symbol == nil ? 38 : 30))
                .monospacedDigit()
                .contentTransition(.numericText())
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol) }
                Text(t(.unitMinutesShort))
            }
            .font(.app(.footnote, .bold))
            .opacity(0.72)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name + ", " + t(.unitMinutes, count))
    }
}

/// Distance, drive time and walking time in one line, with what is known about a car park.
struct SpotFacts: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot
    var showsDriveTime = true

    var body: some View {
        Text(texts.joined(separator: "  "))
            .font(.app(.subheadline, .medium))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .opacity(0.8)
    }

    private var texts: [String] {
        let t = model.localizer
        var texts: [String] = []
        if showsDriveTime, let time = model.driveTimes[spot.id] { texts.append(t(.factDrive, t.minutes(time))) }
        if let distance = model.distance(to: spot) {
            if !model.hasDestination {
                texts.append(t.distance(distance))
            } else if showsDriveTime, let walk = model.walkMinutes(from: spot) {
                texts.append(t(.factWalk, t(.unitMinutes, walk)))
            }
        }
        return texts + model.facts(of: spot).prefix(2)
    }
}

@MainActor
func openSystemSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
    }
}
