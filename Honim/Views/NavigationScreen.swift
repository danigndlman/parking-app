import MapKit
import ParkingCore
import SwiftUI

struct NavigationScreen: View {
    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var isFollowing = true

    private var t: Localizer { model.localizer }
    private var session: NavigationSession { model.navigation }

    var body: some View {
        @Bindable var session = model.navigation
        Map(position: $camera) {
            if let line = session.route?.line {
                MapPolyline(coordinates: line)
                    .stroke(.white, style: StrokeStyle(lineWidth: 17, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: line)
                    .stroke(Color("CurbBlue"), style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
            }
            if let spot = session.spot {
                Annotation(spot.name, coordinate: spot.coordinate.clCoordinate, anchor: .bottom) {
                    Image("pin-best").resizable().scaledToFit().frame(height: 92)
                }
                .annotationTitles(.hidden)
            }
            UserAnnotation(anchor: .center) { _ in
                // Seen from behind, because the map turns with the car.
                model.carStyle.rear.resizable().scaledToFit().frame(width: 92)
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll,
                            showsTraffic: model.showsTraffic))
        .mapControlVisibility(.hidden)
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in isFollowing = false })
        .overlay {
            if session.phase == .arrived {
                StreetScene(car: model.carStyle, carWidth: 290, drivesIn: true)
                    .overlay(Confetti())
                    .ignoresSafeArea(edges: .top)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.4), value: session.phase)
        .sensoryFeedback(.success, trigger: session.phase) { _, phase in phase == .arrived }
        .safeAreaInset(edge: .top, spacing: 0) { banner }
        .safeAreaInset(edge: .bottom, spacing: 0) { panel }
        .onAppear { follow() }
        .onChange(of: session.progress) { follow() }
        .onChange(of: session.spot) { isFollowing = true }
        .alert(t(.navNoMore), isPresented: $session.ranOutOfSpots) {
            Button(t(.commonClose), role: .cancel) {}
        }
    }

    /// Keeps the driver on screen, with the road ahead pointing up.
    private func follow() {
        guard isFollowing, let current = model.location.current else { return }
        let onRoute = (session.progress?.distanceFromRoute ?? .infinity) < 40
        let heading = onRoute ? session.progress?.heading ?? 0 : max(0, current.course)
        withAnimation(.linear(duration: 0.9)) {
            camera = .camera(MapCamera(centerCoordinate: current.coordinate,
                                       distance: 420, heading: heading, pitch: 62))
        }
    }

    // MARK: - Top: the next turn

    @ViewBuilder
    private var banner: some View {
        if session.phase == .driving {
            VStack(spacing: 0) {
                HStack(spacing: 18) {
                    Image(systemName: symbol)
                        .font(.system(size: 46, weight: .black))
                        .frame(minWidth: 56)
                        // A right turn points right in Hebrew too.
                        .environment(\.layoutDirection, .leftToRight)
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        if let progress = session.progress {
                            Text(t.distance(progress.distanceToManeuver))
                                .font(.largeTitle.weight(.heavy))
                                .monospacedDigit()
                        }
                        Text(session.nextManeuver?.instruction ?? t(.navContinue))
                            .font(.title3.weight(.medium))
                            .lineLimit(3)
                    }
                    Spacer(minLength: 0)
                }
                .padding(18)
                if let following = session.followingManeuver {
                    Text(t(.navThen, following.instruction))
                        .font(.subheadline)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color("CurbShade"))
                }
            }
            .foregroundStyle(.white)
            .background(Color("CurbBlue").gradient)
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .accessibilityElement(children: .combine)
        }
    }

    private var symbol: String {
        switch session.nextManeuver?.direction {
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
                    if !isFollowing { recenterButton }
                }
                .padding(.horizontal, 14)
                .offset(y: -86)
            }
        }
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
        .overlay(Circle().strokeBorder(Color("CurbBlue"), lineWidth: 5))
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var driving: some View {
        Text(session.spot?.name ?? "").font(.headline).lineLimit(1)
        if let progress = session.progress, let time = session.remainingTime {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(t.minutes(time)).font(.title.bold())
                Text(t.distance(progress.remaining))
                Text(t(.navArrival, t.time(Date().addingTimeInterval(time))))
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .combine)
            CurbProgress(fraction: progress.fraction, car: model.carStyle)
        }
        Button { session.goToNextSpot() } label: {
            Label(t(.navFull), systemImage: "arrow.triangle.swap")
        }
        .buttonStyle(MainActionStyle(tone: .sun))
        .accessibilityIdentifier("nav.next")
        HStack {
            Button {
                model.voiceEnabled.toggle()
                if !model.voiceEnabled { session.stopSpeaking() }
            } label: {
                Label(model.voiceEnabled ? t(.navMute) : t(.navUnmute),
                      systemImage: model.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
            }
            Spacer()
            endButton
        }
        .frame(minHeight: 44)
    }

    @ViewBuilder
    private var arrived: some View {
        Text(t(.navArrived)).font(.largeTitle.weight(.heavy))
        if let name = session.spot?.name { Text(name).font(.headline) }
        Text(t(.navArrivedText)).foregroundStyle(.secondary)
        Button {
            guard let coordinate = model.here ?? session.spot?.coordinate else { return }
            model.car.park(at: coordinate, placeName: session.spot?.name)
            session.end()
        } label: {
            Label(t(.navSavePark), systemImage: "car.fill")
        }
        .buttonStyle(MainActionStyle())
        HStack {
            Button(t(.navFull)) { session.goToNextSpot() }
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
