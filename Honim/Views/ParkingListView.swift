import ParkingCore
import SwiftUI

struct ParkingListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        let t = model.localizer
        SheetPage(title: t(.listTitle)) {
            Choices(options: [(.distance, t(.listSortDistance)), (.driveTime, t(.listSortDriveTime))],
                    choice: $model.sortOrder)
            LazyVStack(spacing: 10) {
                ForEach(model.ranked) { row($0, t) }
            }
            Text(t(.spotDisclaimer)).font(.app(.footnote)).opacity(0.7)
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ spot: ParkingSpot, _ t: Localizer) -> some View {
        Button {
            model.selectedID = spot.id
            dismiss()
        } label: {
            HStack(spacing: 14) {
                SpotBadge(spot: spot)
                VStack(alignment: .leading, spacing: 3) {
                    Text(spot.name).font(.app(.headline, .bold)).multilineTextAlignment(.leading)
                    Text(model.status(of: spot) + (model.source(of: spot).map { ", " + $0 } ?? ""))
                        .font(.app(.subheadline, .medium))
                    SpotFacts(spot: spot)
                }
                Spacer(minLength: 0)
            }
            .row()
            .clipShape(Plate(18))
        }
        .buttonStyle(PressStyle())
        .contextMenu {
            Button(model.isTaken(spot) ? t(.spotUnmarkTaken) : t(.spotMarkTaken)) { model.toggleTaken(spot) }
        }
    }
}
