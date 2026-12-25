import ParkingCore
import SwiftUI

/// The colours of the parking levels. Colour never stands alone: a word or a sign says the same.
extension ParkingLevel {
    var fill: Color {
        switch self {
        case .open: return Color("LevelOpen")
        case .few: return Color("LevelFew")
        case .full: return Color("LevelFull")
        }
    }

    /// Text on top of `fill`.
    var ink: Color { self == .few ? Color("Ink") : .white }

    var symbol: String {
        switch self {
        case .open: return "checkmark"
        case .few: return "exclamationmark"
        case .full: return "xmark"
        }
    }

    var nameKey: TextKey {
        switch self {
        case .open: return .levelOpen
        case .few: return .levelFew
        case .full: return .levelFull
        }
    }

    /// Of five bays in the drawing. Not a count of real spaces.
    var baysInUse: Int {
        switch self {
        case .open: return 1
        case .few: return 4
        case .full: return 5
        }
    }
}

/// The colours of one place: by its level, blue without one, grey once marked as taken.
struct SpotColours {
    let fill: Color
    let ink: Color

    init(_ level: ParkingLevel?, isTaken: Bool = false) {
        fill = isTaken ? .gray : level?.fill ?? Color("CurbBlue")
        ink = isTaken ? .white : level?.ink ?? .white
    }
}

extension ParkingSpot {
    /// A road for a street, and a garage for a car park.
    var symbol: String { isCarPark ? "parkingsign" : "road.lanes" }
}

/// The coloured square in front of a place in a list.
struct SpotBadge: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot

    var body: some View {
        let colours = SpotColours(spot.level, isTaken: model.isTaken(spot))
        Image(systemName: spot.symbol)
            .font(.title3.bold())
            .foregroundStyle(colours.ink)
            .frame(width: 44, height: 44)
            .background(colours.fill, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityHidden(true)
    }
}

/// A row of parking bays from above: mostly empty, nearly full or full.
struct BayMeter: View {
    let level: ParkingLevel
    var ink: Color = .white
    var height: CGFloat = 30

    var body: some View {
        HStack(spacing: 0) {
            line
            ForEach(0..<5, id: \.self) { bay in
                ZStack {
                    if bay < level.baysInUse {
                        BayCar().fill(ink).padding(.vertical, height * 0.12)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .frame(width: height * 0.72, height: height)
                line
            }
        }
        .animation(.spring(duration: 0.5, bounce: 0.25), value: level)
        .accessibilityHidden(true)
    }

    private var line: some View {
        Capsule().fill(ink.opacity(0.55)).frame(width: 2, height: height)
    }
}

/// A car from above, with its windows cut out.
private struct BayCar: Shape {
    func path(in rect: CGRect) -> Path {
        let width = min(rect.width * 0.66, rect.height * 0.56)
        let body = CGRect(x: rect.midX - width / 2, y: rect.minY, width: width, height: rect.height)
        var path = Path(roundedRect: body, cornerRadius: width * 0.34)
        var windows = Path()
        windows.addRoundedRect(in: CGRect(x: body.minX + width * 0.17, y: body.minY + body.height * 0.24,
                                          width: width * 0.66, height: body.height * 0.15),
                               cornerSize: CGSize(width: width * 0.1, height: width * 0.1))
        windows.addRoundedRect(in: CGRect(x: body.minX + width * 0.2, y: body.minY + body.height * 0.72,
                                          width: width * 0.6, height: body.height * 0.1),
                               cornerSize: CGSize(width: width * 0.08, height: width * 0.08))
        path = path.subtracting(windows)
        return path
    }
}

/// What the colours on the map mean.
struct LevelLegend: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let t = model.localizer
        HStack(spacing: 13) {
            ForEach(ParkingLevel.allCases, id: \.self) { item(t($0.nameKey), $0.fill) }
            item(t(.levelUnknown), Color("CurbBlue"))
        }
        .font(.footnote.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 14)
        .frame(height: 34)
        .floatingSurface(cornerRadius: 17)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }

    private func item(_ text: String, _ colour: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(colour).frame(width: 11, height: 11)
            Text(text)
        }
    }
}

/// Everything, streets or car parks.
struct FilterBar: View {
    @Environment(AppModel.self) private var model
    @Namespace private var selection

    var body: some View {
        let t = model.localizer
        HStack(spacing: 4) {
            choice(.all, t(.filterAll), "sparkle.magnifyingglass")
            choice(.streets, t(.filterStreets), "road.lanes")
            choice(.carParks, t(.filterCarParks), "parkingsign")
        }
        .padding(4)
        .background(Color("PanelFill"), in: Capsule())
    }

    private func choice(_ filter: ParkingFilter, _ name: String, _ symbol: String) -> some View {
        let isChosen = model.filter == filter
        return Button {
            withAnimation(.spring(duration: 0.35, bounce: 0.2)) { model.filter = filter }
        } label: {
            Label(name, systemImage: symbol)
                .font(.subheadline.bold())
                .foregroundStyle(isChosen ? .white : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background {
                    if isChosen {
                        Capsule().fill(Color("CurbBlue")).matchedGeometryEffect(id: "chosen", in: selection)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("filter.\(filter.rawValue)")
    }
}

/// Rings that spread over the map while the app looks for parking.
struct SearchRings: View {
    let pitch: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSpread = false

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { ring in
                Circle()
                    .fill(Color("CurbBlue").opacity(0.16))
                    .overlay(Circle().strokeBorder(Color("CurbBlue").opacity(0.7), lineWidth: 3))
                    .scaleEffect(isSpread ? 1 : 0.12)
                    .opacity(isSpread ? 0 : 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 1.8).repeatForever(autoreverses: false)
                        .delay(Double(ring) * 0.6), value: isSpread)
            }
        }
        .frame(width: 420, height: 420)
        .scaleEffect(y: max(0.4, cos(pitch * .pi / 180))) // lies on the ground
        .opacity(reduceMotion ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { isSpread = true }
    }
}
