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
        let isTaken = model.isTaken(spot)
        let colours = SpotColours(spot.level, isTaken: isTaken)
        Image(systemName: isTaken ? "nosign" : spot.level?.symbol ?? spot.symbol)
            .font(.title3.weight(.heavy))
            .foregroundStyle(colours.ink)
            .frame(width: 44, height: 44)
            .background(colours.fill, in: Plate(12))
            .accessibilityHidden(true)
    }
}

/// The top of a card: how full the place is, in one large word on its colour, with who says so
/// and since when. Without a report it stays dark and quiet, so that the colours stand out.
struct LevelBanner: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot
    var isActive = true

    var body: some View {
        let isTaken = model.isTaken(spot)
        let level = isTaken ? nil : spot.level
        let ink = isTaken || level == nil ? Color("Paint") : SpotColours(level).ink
        HStack(spacing: 12) {
            if let level {
                Image(systemName: level.symbol)
                    .font(.app(size: 24)).fontWeight(.black)
                    .foregroundStyle(level.fill)
                    .frame(width: 44, height: 44)
                    .background(ink, in: Circle())
            }
            VStack(alignment: .leading, spacing: -2) {
                Text(model.status(of: spot))
                    .font(.app(size: level == nil ? 19 : 29))
                Text(model.source(of: spot) ?? model.localizer(.levelUnknown))
                    .font(.app(.subheadline, .medium))
                    .opacity(level == nil ? 0.72 : 1)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            Spacer(minLength: 0)
            BayMeter(level: level, ink: ink, isActive: isActive, height: 40)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .frame(height: 74)
        .background(isTaken ? Color.gray : level?.fill ?? Color("PanelFill"))
        .accessibilityElement(children: .combine)
    }
}

/// How full a place is, in a line of a list or a panel.
struct LevelTag: View {
    @Environment(AppModel.self) private var model
    let spot: ParkingSpot

    var body: some View {
        let isTaken = model.isTaken(spot)
        let isKnown = isTaken || spot.level != nil
        let colours = SpotColours(spot.level, isTaken: isTaken)
        Text(model.status(of: spot))
            .font(.app(.subheadline, .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(isKnown ? colours.ink : Color("Paint"))
            .padding(.horizontal, isKnown ? 9 : 0)
            .padding(.vertical, isKnown ? 2 : 0)
            .background(isKnown ? colours.fill : .clear, in: Plate(7))
    }
}

/// A row of parking bays from above: mostly empty, nearly full or full. Without a level the
/// bays are only outlined. The cars drive in one after the other when the bays come into view.
struct BayMeter: View {
    let level: ParkingLevel?
    var ink: Color = Color("Paint")
    var isActive = true
    var height: CGFloat = 30
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isParked = false

    var body: some View {
        let cars = level?.baysInUse ?? 0
        HStack(spacing: 0) {
            line
            ForEach(0..<5, id: \.self) { bay in
                BayCar()
                    .fill(bay == cars - 1 && level == .few ? ink.opacity(0.9) : ink)
                    .padding(.vertical, height * 0.12)
                    .offset(y: isParked && bay < cars ? 0 : height * 1.1)
                    .opacity(bay < cars ? 1 : 0)
                    .animation(reduceMotion ? nil : .smooth(duration: Motion.time(0.55))
                        .delay(Motion.time(Double(bay) * 0.07)), value: isParked)
                    .frame(width: height * 0.6, height: height)
                    .clipped()
                line
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(ink.opacity(0.6)).frame(height: 2) }
        .accessibilityHidden(true)
        .onAppear { isParked = isActive }
        .onChange(of: isActive) { isParked = isActive }
    }

    private var line: some View {
        Rectangle().fill(ink.opacity(0.6)).frame(width: 2, height: height)
    }
}

/// A car from above, with its windows cut out.
struct BayCar: Shape {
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
            ForEach(ParkingLevel.allCases, id: \.self) { item(t($0.nameKey), $0.fill, $0.symbol, $0.ink) }
            item(t(.levelUnknown), Color("CurbBlue"), nil, .white)
        }
        .font(.app(.caption, .semibold))
        .foregroundStyle(Color("Paint"))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .background(Color("Panel"), in: Plate(9))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }

    private func item(_ text: String, _ colour: Color, _ symbol: String?, _ ink: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(colour).frame(width: 16, height: 16)
                .overlay {
                    if let symbol { Image(systemName: symbol).font(.system(size: 9, weight: .black)).foregroundStyle(ink) }
                }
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
        HStack(spacing: 0) {
            choice(.all, t(.filterAll))
            choice(.streets, t(.filterStreets))
            choice(.carParks, t(.filterCarParks))
        }
        .padding(.horizontal, 4)
        .background(Color("Panel"), in: Plate(14))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
    }

    /// The chosen one is underlined like a painted line on the road.
    private func choice(_ filter: ParkingFilter, _ name: String) -> some View {
        let isChosen = model.filter == filter
        return Button {
            withAnimation(Motion.move) { model.filter = filter }
        } label: {
            Text(name)
                .font(.app(.subheadline, .bold))
                .foregroundStyle(Color("Paint").opacity(isChosen ? 1 : 0.66))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 48)
                .overlay(alignment: .bottom) {
                    if isChosen {
                        Rectangle().fill(Color("Paint")).frame(height: 4).padding(.horizontal, 10)
                            .matchedGeometryEffect(id: "chosen", in: selection)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("filter.\(filter.rawValue)")
    }
}
