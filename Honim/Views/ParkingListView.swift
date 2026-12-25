import ParkingCore
import SwiftUI

struct ParkingListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        let t = model.localizer
        NavigationStack {
            List {
                Section {
                    Picker(t(.listSort), selection: $model.sortOrder) {
                        Text(t(.listSortDistance)).tag(ParkingOrder.distance)
                        Text(t(.listSortDriveTime)).tag(ParkingOrder.driveTime)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    ForEach(model.ranked) { spot in
                        row(spot, t)
                    }
                } footer: {
                    Text(t(.spotDisclaimer))
                }
            }
            .navigationTitle(t(.listTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(t(.commonDone)) { dismiss() }
                }
            }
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
                VStack(alignment: .leading, spacing: 4) {
                    Text(spot.name).font(.headline)
                    Text(model.status(of: spot)).font(.subheadline.weight(.semibold))
                    if let source = model.source(of: spot) {
                        Text(source).font(.footnote).foregroundStyle(.secondary)
                    }
                    SpotFacts(spot: spot).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions {
            Button(model.isTaken(spot) ? t(.spotUnmarkTaken) : t(.spotMarkTaken)) {
                model.toggleTaken(spot)
            }
            .tint(.orange)
        }
    }
}
