import ActivityKit
import ParkingCore
import SwiftUI
import WidgetKit

/// The drive on the lock screen and in the Dynamic Island: the next turn, the time that is left
/// and how full the place is.
struct DriveLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DriveActivityAttributes.self) { context in
            DriveCard(spotName: context.attributes.spotName, state: context.state)
                .environment(\.layoutDirection, context.attributes.isRightToLeft ? .rightToLeft : .leftToRight)
                .activityBackgroundTint(Color("Panel"))
                .activitySystemActionForegroundColor(Color("Paint"))
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { TurnArrow(symbol: state.symbol, size: 34).padding(.leading, 6) }
                DynamicIslandExpandedRegion(.trailing) { Text(state.minutes).font(.app(.title2, .heavy)).padding(.trailing, 6) }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 0) {
                        Text(state.distance).font(.app(.title2, .heavy))
                        Text(state.street).font(.app(.subheadline, .medium)).lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.attributes.spotName).font(.app(.subheadline, .bold)).lineLimit(1)
                        Spacer(minLength: 8)
                        LevelWord(state: state)
                    }
                    .environment(\.layoutDirection, context.attributes.isRightToLeft ? .rightToLeft : .leftToRight)
                }
            } compactLeading: {
                TurnArrow(symbol: state.symbol, size: 15)
            } compactTrailing: {
                Text(state.distance).font(.app(.subheadline, .bold)).monospacedDigit()
            } minimal: {
                TurnArrow(symbol: state.symbol, size: 14)
            }
            .keylineTint(Color("Pin"))
        }
    }
}

private struct DriveCard: View {
    let spotName: String
    let state: DriveActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                TurnArrow(symbol: state.symbol, size: 40).frame(width: 52)
                VStack(alignment: .leading, spacing: -1) {
                    Text(state.distance).font(.app(size: 30)).monospacedDigit()
                    Text(state.street).font(.app(.subheadline, .semibold)).lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(state.minutes).font(.app(.title2, .heavy)).monospacedDigit()
                    Text(state.arrival).font(.app(.footnote)).opacity(0.75)
                }
            }
            // The road of the logo, driven so far.
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color("PanelFill"))
                    Capsule().fill(Color("Pin")).frame(width: max(6, geometry.size.width * state.fraction))
                }
            }
            .frame(height: 6)
            HStack(spacing: 8) {
                Text(spotName).font(.app(.headline, .bold)).lineLimit(1)
                Spacer(minLength: 0)
                LevelWord(state: state)
            }
        }
        .foregroundStyle(Color("Paint"))
        .minimumScaleFactor(0.75)
        .padding(16)
    }
}

private struct TurnArrow: View {
    let symbol: String
    let size: CGFloat

    var body: some View {
        Image(systemName: symbol).font(.system(size: size, weight: .black)).foregroundStyle(Color("Pin"))
            // A right turn points right in Hebrew too.
            .environment(\.layoutDirection, .leftToRight)
    }
}

private struct LevelWord: View {
    let state: DriveActivityAttributes.ContentState

    var body: some View {
        let level = state.level.flatMap(ParkingLevel.init(rawValue:))
        HStack(spacing: 5) {
            if let level { Image(systemName: level.symbol).font(.system(size: 12, weight: .black)) }
            Text(state.levelName).font(.app(.subheadline, .bold)).lineLimit(1)
        }
        .foregroundStyle(level?.ink ?? Color("Paint"))
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(level?.fill ?? Color("PanelFill"), in: Capsule())
    }
}
