import ParkingCore
import SwiftUI

/// The driver's car on a turntable, and its colours.
struct GarageView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var isInside = false
    @State private var turned = 0.0
    @GestureState private var drag = 0.0

    var body: some View {
        let t = model.localizer
        SheetPage(title: t(.garageTitle), isInside: isInside) {
            Text(t(.garageText)).opacity(0.8)
            CarModelView(style: model.carStyle, heading: 215 + turned + drag, pitch: 72)
                .frame(maxWidth: .infinity)
                .frame(height: 330)
                .background { turntable }
                .contentShape(Rectangle())
                .gesture(DragGesture()
                    .updating($drag) { value, drag, _ in drag = value.translation.width * -0.6 }
                    .onEnded { turned += $0.translation.width * -0.6 })
                .accessibilityHidden(true)
            HStack(spacing: 8) {
                ForEach(CarStyle.allCases) { choice($0, t) }
            }
        } footer: {
            Button(t(.commonDone)) { dismiss() }
                .buttonStyle(MainActionStyle())
                .padding(20)
        }
        .sensoryFeedback(.selection, trigger: model.carStyle)
    }

    /// A parking bay seen from the side of the car.
    private var turntable: some View {
        Ellipse().fill(Color("PanelFill"))
            .overlay { Ellipse().strokeBorder(Color("Pin"), style: StrokeStyle(lineWidth: 4, dash: [16, 12])).padding(10) }
            .frame(height: 150)
            .offset(y: 62)
    }

    private func choice(_ style: CarStyle, _ t: Localizer) -> some View {
        let isSelected = style == model.carStyle
        return Button { withAnimation(Motion.fade) { model.carStyle = style } } label: {
            style.side
                .resizable()
                .scaledToFit()
                .padding(6)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Color("PanelFill"), in: Plate(14))
                .overlay { Plate(14).strokeBorder(isSelected ? Color("Paint") : .clear, lineWidth: 3) }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(t(style.nameKey))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
