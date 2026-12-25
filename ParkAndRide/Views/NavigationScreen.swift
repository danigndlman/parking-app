import MapKit
import ParkingCore
import SwiftUI

extension TurnDirection {
    var symbol: String {
        switch self {
        case .left: return "arrow.turn.up.left"
        case .right: return "arrow.turn.up.right"
        case .slightLeft: return "arrow.up.left"
        case .slightRight: return "arrow.up.right"
        case .uTurn: return "arrow.uturn.down"
        case .straight: return "arrow.up"
        }
    }
}

struct NavigationScreen: View {
    @Environment(AppModel.self) private var model
    @State private var isFollowing = true

    private var t: Localizer { model.localizer }
    private var session: NavigationSession { model.navigation }
    /// The target, with its level as it is now: a car park can fill up on the way.
    private var spot: ParkingSpot? { session.spot.map { model.latest($0) } }

    var body: some View {
        @Bindable var model = model
        @Bindable var session = model.navigation
        RoadMap(contents: contents, drive: session, isFollowing: isFollowing,
                insets: EdgeInsets(top: 0, leading: 0, bottom: 250, trailing: 0),
                moved: { _, byHand in if byHand { isFollowing = false } })
            .ignoresSafeArea()
            .overlay {
                if session.phase == .arrived {
                    BayScene(car: model.carStyle, drivesIn: true)
                        .padding(.bottom, 190)
                        .background(Color("Panel"))
                        .ignoresSafeArea()
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .top) { banner }
            .overlay(alignment: .bottom) { panel }
            .animation(Motion.fade, value: session.phase)
            .animation(Motion.land, value: session.fasterWay?.minutesSaved)
            .animation(Motion.land, value: model.news?.id)
            .sensoryFeedback(.success, trigger: session.phase) { _, phase in phase == .arrived }
            .onChange(of: session.spot) { isFollowing = true }
            .alert(t(.navNoMore), isPresented: $session.ranOutOfSpots) {
                Button(t(.commonClose), role: .cancel) {}
            }
            .confirmation($model.notice)
    }

    private var contents: MapContents {
        var contents = MapContents()
        // Only streets with a report, so that the way stands out.
        contents.kerbs = model.kerbs.filter { $0.level != nil }
        if let spot {
            contents.pins = [MapPin(id: spot.id, coordinate: spot.coordinate, isCarPark: spot.isCarPark, level: spot.level,
                                    isChosen: true, text: spot.name, label: spot.name + ", " + model.status(of: spot))]
        }
        if session.route != nil {
            contents.route = MapRoute(number: "\(session.routeNumber)", path: session.path)
        }
        if let way = session.fasterWay {
            contents.otherRoutes = [MapRoute(number: "faster \(session.routeNumber)", path: way.route.path)]
        }
        contents.carStyle = model.carStyle
        contents.showsTraffic = model.showsTraffic
        contents.isNight = MapLight.isNight(at: model.here)
        return contents
    }

    // MARK: - Top: the next turn

    @ViewBuilder
    private var banner: some View {
        if session.phase == .driving {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Image(systemName: (session.nextManeuver?.direction ?? .straight).symbol)
                        .font(.system(size: 50, weight: .black))
                        .frame(width: 76, height: 76)
                        // A right turn points right in Hebrew too.
                        .environment(\.layoutDirection, .leftToRight)
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: -2) {
                        if let progress = session.progress {
                            Text(t.distance(progress.distanceToManeuver))
                                .font(.app(size: 42))
                                .monospacedDigit()
                                .contentTransition(.numericText(countsDown: true))
                                .animation(Motion.move, value: t.distance(progress.distanceToManeuver))
                        }
                        Text(session.nextManeuver.map { $0.street ?? $0.instruction } ?? t(.navContinue))
                            .font(.app(.title3, .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .accessibilityLabel(session.nextManeuver?.instruction ?? t(.navContinue))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                if let following = session.followingManeuver {
                    HStack(spacing: 8) {
                        Text(t(.navThen, ""))
                        Image(systemName: following.direction.symbol)
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityHidden(true)
                        Text(following.street ?? following.instruction)
                            .accessibilityLabel(following.instruction)
                        Spacer(minLength: 0)
                    }
                    .font(.app(.subheadline, .bold))
                    .lineLimit(1)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 38)
                    .background(Color("PanelFill"))
                }
            }
            .foregroundStyle(Color("Paint"))
            .background(Color("Panel"))
            .clipShape(Plate(22))
            .shadow(color: .black.opacity(0.32), radius: 14, y: 6)
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .animation(Motion.move, value: session.followingManeuver)
            .accessibilityElement(children: .combine)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    // MARK: - Bottom

    private var panel: some View {
        VStack(spacing: 12) {
            if session.phase == .driving {
                // One offer at a time. A free place matters more than a few minutes.
                if let news = model.news {
                    offer("parkingsign", t(.newsTitle), t(.newsText, news.name), t(.newsTake), id: "nav.news",
                          tint: SpotColours(news.level, isTaken: false).fill, take: model.takeNews, decline: model.declineNews)
                } else if let way = session.fasterWay {
                    offer("arrow.triangle.branch", t(.navFaster), t(.navFasterText, way.minutesSaved), t(.navFasterTake),
                          id: "nav.faster", tint: Color("CurbBlue"), take: session.takeFasterWay, decline: session.declineFasterWay)
                }
            }
            if session.phase == .driving {
                HStack(alignment: .bottom) {
                    speedometer
                    Spacer()
                    if !isFollowing { recenterButton }
                    quickReport
                }
                .padding(.horizontal, 12)
            }
            VStack(spacing: 0) {
                if session.phase == .driving {
                    TripKerb(fraction: session.progress?.fraction ?? 0)
                } else if session.phase == .routing {
                    RunningKerb()
                }
                VStack(alignment: .leading, spacing: 14) {
                    switch session.phase {
                    case .idle, .routing:
                        HStack {
                            Text(t(.navCalculating)).font(.app(.headline, .bold))
                            Spacer()
                            endButton
                        }
                    case .driving: driving
                    case .arrived: arrived
                    case .failed: failed
                    }
                }
                .padding(18)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Color("Paint"))
            .background(Color("Panel"))
            .clipShape(Plate(26))
            .shadow(color: .black.opacity(0.3), radius: 14, y: 4)
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 4)
    }

    /// Another way or another place, taken with one tap. It leaves by itself.
    private func offer(_ symbol: String, _ title: String, _ text: String, _ button: String, id: String, tint: Color,
                       take: @escaping () -> Void, decline: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title2.weight(.heavy)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.app(.title3, .heavy))
                    Text(text).font(.app(.subheadline, .medium)).opacity(0.85)
                }
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Button(action: decline) { square("xmark") }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(t(.commonClose))
            }
            Button(button, action: take)
                .buttonStyle(MainActionStyle())
                .accessibilityIdentifier(id)
        }
        .padding(14)
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel"), in: Plate(22))
        .overlay { Plate(22).strokeBorder(tint, lineWidth: 3) }
        .shadow(color: .black.opacity(0.3), radius: 14, y: 4)
        .padding(.horizontal, 12)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// How full is this street? One tap, without reading.
    private var quickReport: some View {
        HStack(spacing: 6) {
            Text(t(.reportQuick)).font(.app(.subheadline, .bold)).padding(.leading, 10)
            ForEach(ParkingLevel.allCases, id: \.self) { level in
                Button { model.report(.level(level)) } label: {
                    Image(systemName: level.symbol)
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(level.ink)
                        .frame(width: 48, height: 48)
                        .background(level.fill, in: Plate(12))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(t(level.nameKey))
                .accessibilityIdentifier("nav.report.\(level.rawValue)")
            }
        }
        .padding(6)
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel"), in: Plate(17))
        .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
    }

    private var speedometer: some View {
        let metresPerSecond = max(0, model.location.current?.speed ?? 0)
        return VStack(spacing: -2) {
            Text(verbatim: "\(Int((metresPerSecond * 3.6).rounded()))")
                .font(.app(.title2, .heavy))
                .monospacedDigit()
            Text(t(.navSpeedUnit)).font(.app(.caption2, .bold)).opacity(0.7)
        }
        .frame(width: 60, height: 60)
        .foregroundStyle(Color("Paint"))
        .background(Color("Panel"), in: Plate(17))
        .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var driving: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                if let progress = session.progress, let time = session.remainingTime {
                    Text(t.minutes(time)).font(.app(size: 34))
                        .contentTransition(.numericText(countsDown: true))
                    Text(t.distance(progress.remaining) + ", " + t(.navArrival, t.time(Date().addingTimeInterval(time))))
                        .font(.app(.subheadline, .medium))
                        .opacity(0.75)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button {
                model.voiceEnabled.toggle()
                if !model.voiceEnabled { session.stopSpeaking() }
            } label: {
                square(model.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
            }
            .accessibilityLabel(model.voiceEnabled ? t(.navMute) : t(.navUnmute))
            Button { session.end() } label: { square("xmark") }
                .accessibilityLabel(t(.navEnd))
                .accessibilityIdentifier("nav.end")
        }
        .buttonStyle(PressStyle())
        if let spot {
            HStack(spacing: 10) {
                SpotBadge(spot: spot)
                VStack(alignment: .leading, spacing: 0) {
                    Text(spot.name).font(.app(.headline, .bold))
                    LevelTag(spot: spot)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Button { session.goToNextSpot() } label: {
                    Text(t(.navTaken))
                        .font(.app(.subheadline, .bold))
                        .foregroundStyle(Color("Ink"))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(Color("Paint"), in: Plate(14))
                }
                .buttonStyle(PressStyle())
                .fixedSize()
                .accessibilityIdentifier("nav.next")
            }
            .animation(Motion.fade, value: spot.level)
        }
    }

    private func square(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.title3.bold())
            .frame(width: 52, height: 52)
            .background(Color("PanelFill"), in: Plate(15))
    }

    @ViewBuilder
    private var arrived: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t(.navArrived)).font(.app(size: 38))
            if let name = session.spot?.name { Text(name).font(.app(.title3, .bold)) }
            Text(t(.navArrivedText)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
        }
        Button {
            model.park(in: session.spot)
            session.end()
        } label: {
            Label(t(.navSavePark), systemImage: "car.fill")
        }
        .buttonStyle(MainActionStyle())
        .accessibilityIdentifier("nav.savePark")
        HStack {
            Button(t(.navTaken)) { session.goToNextSpot() }
            Spacer()
            endButton
        }
        .bold()
        .frame(minHeight: 44)
    }

    @ViewBuilder
    private var failed: some View {
        Text(t(.navFailedTitle)).font(.app(.title2, .bold))
        Text(t(.navFailedText)).opacity(0.75)
        Button(t(.commonRetry)) { session.retry() }
            .buttonStyle(MainActionStyle())
        HStack {
            if let spot = session.spot {
                Menu(t(.spotOpenIn)) { OpenInButtons(spot: spot) }
            }
            Spacer()
            endButton
        }
        .frame(minHeight: 44)
    }

    private var endButton: some View {
        Button(t(.navEnd)) { session.end() }
            .accessibilityIdentifier("nav.end")
    }

    private var recenterButton: some View {
        Button { isFollowing = true } label: {
            Image(systemName: "location.fill")
                .font(.title3.bold())
                .foregroundStyle(Color("Ink"))
                .frame(width: 60, height: 60)
                .background(Color("Paint"), in: Plate(17))
                .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(t(.navRecenter))
    }
}
