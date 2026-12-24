import ParkingCore
import SwiftUI

struct GarageView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let t = model.localizer
        VStack(spacing: 0) {
            StreetScene(car: model.carStyle, drivesIn: true)
                .id(model.carStyle)
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(t(.garageTitle)).font(.title.bold())
                    Text(t(.garageText)).foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    ForEach(CarStyle.allCases) { style in
                        choice(style, t)
                    }
                }
                Button(t(.commonDone)) { dismiss() }
                    .buttonStyle(MainActionStyle())
            }
            .padding(22)
            .background(Color("Panel"))
        }
        .sensoryFeedback(.selection, trigger: model.carStyle)
    }

    private func choice(_ style: CarStyle, _ t: Localizer) -> some View {
        let isSelected = style == model.carStyle
        return Button { model.carStyle = style } label: {
            style.side
                .resizable()
                .scaledToFit()
                .padding(6)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Color("PanelFill"), in: RoundedRectangle(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 3)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t(style.nameKey))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
