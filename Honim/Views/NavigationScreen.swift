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
            UserAnnotation()
            if let line = session.route?.line {
                MapPolyline(coordinates: line)
                    .stroke(Color("CurbBlue"), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
            }
            if let spot = session.spot {
                Marker(spot.name, systemImage: "parkingsign", coordinate: spot.coordinate.clCoordinate)
                    .tint(Color("CurbBlue"))
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll, showsTraffic: model.showsTraffic))
        .mapControlVisibility(.hidden)
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in isFollowing = false })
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
                                       distance: 700, heading: heading, pitch: 50))
        }
    }

    // MARK: - Top: the next turn

    @ViewBuilder
    private var banner: some View {
        if session.phase == .driving {
            HStack(spacing: 16) {
                Image(systemName: symbol)
                    .font(.system(.largeTitle, weight: .bold))
                    .frame(minWidth: 48)
                    // A right turn points right in Hebrew too.
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if let progress = session.progress {
                        Text(t.distance(progress.distanceToManeuver))
                            .font(.title.bold())
                            .monospacedDigit()
                    }
                    Text(session.nextManeuver?.instruction ?? t(.navContinue))
                        .font(.headline)
                        .lineLimit(3)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(18)
            .background(Color("CurbBlue"), in: RoundedRectangle(cornerRadius: 22))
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
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .floatingSurface()
        .overlay(alignment: .topTrailing) {
            if !isFollowing, session.phase == .driving { recenterButton.offset(y: -64) }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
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
            CurbProgress(fraction: progress.fraction)
        }
        Button { session.goToNextSpot() } label: {
            Label(t(.navFull), systemImage: "arrow.triangle.swap")
        }
        .buttonStyle(MainActionStyle())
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
        Text(t(.navArrived)).font(.title2.bold())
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
