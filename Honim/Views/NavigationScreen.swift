import MapKit
import ParkingCore
import SwiftUI

struct NavigationScreen: View {
    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var isFollowing = true
    @State private var mapHeading = 0.0
    @State private var mapPitch = 56.0

    private var t: Localizer { model.localizer }
    private var session: NavigationSession { model.navigation }
    /// The target, with its level as it is now: a car park can fill up on the way.
    private var spot: ParkingSpot? { session.spot.map { model.latest($0) } }

    var body: some View {
        @Bindable var model = model
        @Bindable var session = model.navigation
        Map(position: $camera) {
            // Fainter than in the lobby, so that the route stands out.
            KerbLines(kerbs: model.kerbs, opacity: 0.4)
            if let line = session.lineAhead {
                RouteLine(line: line, width: 15)
            }
            if let spot {
                Annotation(spot.name, coordinate: spot.coordinate.clCoordinate, anchor: .bottom) {
                    ParkingPin(symbol: spot.symbol, text: spot.name, colours: SpotColours(spot.level), isChosen: true)
                }
                .annotationTitles(.hidden)
            }
            if !isFollowing, let place = carPlace {
                Annotation("", coordinate: place.coordinate.clCoordinate, anchor: .center) {
                    car(heading: place.heading)
                }
            }
        }
        .onMapCameraChange(frequency: .continuous) { context in
            mapHeading = context.camera.heading
            mapPitch = context.camera.pitch
        }
        .overlay {
            // The map moves under the car. This is smoother than moving the car
            // on the map once a second.
            if isFollowing, let place = carPlace { car(heading: place.heading) }
        }
        // Keeps the car low on the screen, to leave room for the road ahead.
        .safeAreaPadding(.top, isFollowing ? 170 : 0)
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll,
                            showsTraffic: model.showsTraffic))
        .mapControlVisibility(.hidden)
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in isFollowing = false })
        .overlay {
            if session.phase == .arrived {
                StreetScene(car: model.carStyle, drivesIn: true)
                    .overlay(Confetti())
                    .padding(.bottom, -36) // behind the panel's round corners
                    .ignoresSafeArea(edges: .top)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.4), value: session.phase)
        .sensoryFeedback(.success, trigger: session.phase) { _, phase in phase == .arrived }
        .safeAreaInset(edge: .top, spacing: 0) { banner }
        .safeAreaInset(edge: .bottom, spacing: 0) { panel }
        .onAppear { follow(animated: false) }
        .task {
            // The map drops a camera set before it is on screen, and a parked car sends no updates.
            try? await Task.sleep(for: .milliseconds(500))
            follow()
        }
        .onChange(of: session.progress) { follow() }
        .onChange(of: session.spot) { isFollowing = true }
        .alert(t(.navNoMore), isPresented: $session.ranOutOfSpots) {
            Button(t(.commonClose), role: .cancel) {}
        }
        .confirmation($model.notice)
    }

    /// Keeps the driver on screen, with the road ahead pointing up.
    private func follow(animated: Bool = true) {
        guard isFollowing, let place = carPlace else { return }
        withAnimation(animated ? .linear(duration: 0.95) : nil) {
            camera = .camera(MapCamera(centerCoordinate: place.coordinate.clCoordinate,
                                       distance: 340, heading: place.heading, pitch: 56))
        }
    }

    /// On the road and facing along it, unless the driver has really left the route.
    private var carPlace: (coordinate: Coordinate, heading: Double)? {
        guard let current = model.location.current else { return nil }
        if let progress = session.progress, progress.distanceFromRoute < 35 {
            return (progress.onRoad, progress.heading)
        }
        return (Coordinate(current.coordinate), model.location.lastCourse ?? mapHeading)
    }

    private func car(heading: Double) -> some View {
        CarModelView(style: model.carStyle, heading: heading - mapHeading, pitch: mapPitch)
            .frame(width: 190, height: 190)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - Top: the next turn

    @ViewBuilder
    private var banner: some View {
        if session.phase == .driving {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    Image(systemName: symbol(for: session.nextManeuver?.direction))
                        .font(.system(size: 52, weight: .black))
                        .frame(width: 92, height: 92)
                        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 24))
                        // A right turn points right in Hebrew too.
                        .environment(\.layoutDirection, .leftToRight)
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        if let progress = session.progress {
                            Text(t.distance(progress.distanceToManeuver))
                                .font(.system(size: 44, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText(countsDown: true))
                                .animation(.snappy, value: progress.distanceToManeuver)
                        }
                        Text(session.nextManeuver.map { $0.street ?? $0.instruction } ?? t(.navContinue))
                            .font(.title2.weight(.semibold))
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .accessibilityLabel(session.nextManeuver?.instruction ?? t(.navContinue))
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                if let following = session.followingManeuver {
                    HStack(spacing: 8) {
                        Text(t(.navThen, ""))
                        Image(systemName: symbol(for: following.direction))
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityHidden(true)
                        Text(following.street ?? following.instruction)
                            .accessibilityLabel(following.instruction)
                    }
                    .font(.headline)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(Color("CurbShade"))
                }
            }
            .foregroundStyle(.white)
            .background(Color("CurbBlue"))
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .accessibilityElement(children: .combine)
        }
    }

    private func symbol(for direction: TurnDirection?) -> String {
        switch direction {
        case .left: return "arrow.turn.up.left"
        case .right: return "arrow.turn.up.right"
        case .slightLeft: return "arrow.up.left"
        case .slightRight: return "arrow.up.right"
        case .uTurn: return "arrow.uturn.down"
        case .straight, nil: return "arrow.up"
        }
    }

    // MARK: - Bottom

    private var panel: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch session.phase {
            case .idle, .routing:
                HStack(spacing: 12) {
                    ProgressView()
                    Text(t(.navCalculating))
                    Spacer()
                    endButton
                }
            case .driving:
                driving
            case .arrived:
                arrived
            case .failed:
                failed
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32)
                .fill(Color("Panel"))
                .shadow(color: .black.opacity(0.18), radius: 16, y: -6)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            if session.phase == .driving {
                HStack {
                    speedometer
                    Spacer()
                    quickReport
                    if !isFollowing { recenterButton }
                }
                .padding(.horizontal, 14)
                .offset(y: -112) // clear of the map's legal link
            }
        }
    }

    /// How full is this street? One tap, without reading.
    private var quickReport: some View {
        HStack(spacing: 6) {
            Text(t(.reportQuick)).font(.subheadline.bold()).padding(.leading, 12)
            ForEach(ParkingLevel.allCases, id: \.self) { level in
                Button { model.report(.level(level)) } label: {
                    Image(systemName: level.symbol)
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(level.ink)
                        .frame(width: 46, height: 46)
                        .background(level.fill, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t(level.nameKey))
                .accessibilityIdentifier("nav.report.\(level.rawValue)")
            }
        }
        .padding(5)
        .background(Color("Panel"), in: Capsule())
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
    }

    private var speedometer: some View {
        let metresPerSecond = max(0, model.location.current?.speed ?? 0)
        return VStack(spacing: 0) {
            Text(verbatim: "\(Int((metresPerSecond * 3.6).rounded()))")
                .font(.title2.weight(.heavy))
                .monospacedDigit()
            Text(t(.navSpeedUnit)).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(width: 72, height: 72)
        .background(Color("Panel"), in: Circle())
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var driving: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                if let progress = session.progress, let time = session.remainingTime {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(t.minutes(time)).font(.largeTitle.weight(.heavy))
                        Text(t.distance(progress.remaining)).font(.title3.weight(.semibold))
                    }
                    Text(t(.navArrival, t.time(Date().addingTimeInterval(time))))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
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
                roundIcon(model.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                          Color.primary, Color("PanelFill"))
            }
            .accessibilityLabel(model.voiceEnabled ? t(.navMute) : t(.navUnmute))
            Button { session.end() } label: { roundIcon("xmark", .white, .red) }
                .accessibilityLabel(t(.navEnd))
                .accessibilityIdentifier("nav.end")
        }
        .buttonStyle(.plain)
        TripBar(fraction: tripFraction, car: model.carStyle)
        if let spot {
            let colours = SpotColours(spot.level)
            HStack(spacing: 10) {
                Label(model.status(of: spot), systemImage: spot.symbol)
                    .font(.subheadline.bold())
                    .foregroundStyle(colours.ink)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(colours.fill, in: Capsule())
                Text(spot.name).font(.headline)
                Spacer(minLength: 0)
            }
            .animation(.easeInOut, value: spot.level)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .accessibilityElement(children: .combine)
        }
        Button { session.goToNextSpot() } label: {
            Label(t(.navTaken), systemImage: "arrow.triangle.swap")
        }
        .buttonStyle(MainActionStyle(tone: .sun))
        .accessibilityIdentifier("nav.next")
    }

    private var tripFraction: Double { session.progress?.fraction ?? 0 }

    private func roundIcon(_ symbol: String, _ colour: Color, _ fill: Color) -> some View {
        Image(systemName: symbol)
            .font(.title3.bold())
            .foregroundStyle(colour)
            .frame(width: 54, height: 54)
            .background(fill, in: Circle())
            .contentShape(Circle())
    }

    @ViewBuilder
    private var arrived: some View {
        Text(t(.navArrived)).font(.largeTitle.weight(.heavy))
        if let name = session.spot?.name { Text(name).font(.headline) }
        Text(t(.navArrivedText)).foregroundStyle(.secondary)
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
        .frame(minHeight: 44)
    }

    @ViewBuilder
    private var failed: some View {
        Text(t(.navFailedTitle)).font(.title2.bold())
        Text(t(.navFailedText)).foregroundStyle(.secondary)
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
        Button(t(.navEnd), role: .destructive) { session.end() }
            .accessibilityIdentifier("nav.end")
    }

    private var recenterButton: some View {
        Button {
            isFollowing = true
            follow()
        } label: {
            Image(systemName: "location.fill")
                .frame(width: 50, height: 50)
                .contentShape(Rectangle())
        }
        .floatingSurface()
        .accessibilityLabel(t(.navRecenter))
    }
}
