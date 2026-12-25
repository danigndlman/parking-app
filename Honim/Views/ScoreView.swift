import ParkingCore
import SwiftUI

/// The driver's points and badges.
struct ScoreView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let t = model.localizer
        let score = model.score.score
        SheetPage(title: t(.scoreTitle), isInside: true) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(score.points)").font(.app(size: 64)).monospacedDigit()
                Text(t(.scorePoints)).font(.app(.title3, .bold))
            }
            .accessibilityElement(children: .combine)
            if let next = score.next {
                Text(t(.scoreNext, next.rawValue - score.reports, t(next.nameKey))).font(.app(.headline, .semibold))
            }
            VStack(spacing: 10) {
                ForEach(DriverScore.Badge.allCases, id: \.self) { badge in
                    let isEarned = score.badges.contains(badge)
                    HStack(spacing: 14) {
                        Image(systemName: isEarned ? badge.symbol : "lock.fill")
                            .font(.title2.weight(.heavy)).frame(width: 40).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(t(badge.nameKey)).font(.app(.headline, .bold))
                            Text(t(.scoreReports, badge.rawValue)).font(.app(.subheadline)).opacity(0.8)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(16)
                    .foregroundStyle(isEarned ? .white : Color("Paint").opacity(0.7))
                    .background(isEarned ? Color("CurbBlue") : Color("PanelFill"), in: Plate(18))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(isEarned ? .isSelected : [])
                }
            }
            Text(t(.scoreNote)).font(.app(.footnote)).opacity(0.7)
        }
    }
}

extension DriverScore.Badge {
    var nameKey: TextKey {
        switch self {
        case .first: return .badgeFirst
        case .regular: return .badgeRegular
        case .guide: return .badgeGuide
        case .legend: return .badgeLegend
        }
    }

    var symbol: String {
        switch self {
        case .first: return "flag.fill"
        case .regular: return "road.lanes"
        case .guide: return "signpost.right.fill"
        case .legend: return "crown.fill"
        }
    }
}
