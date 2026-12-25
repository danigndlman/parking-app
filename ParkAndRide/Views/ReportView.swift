import ParkingCore
import SwiftUI

/// How full is this street? Green, orange or red. Or: my space opens up.
struct ReportView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var street: String?

    var body: some View {
        let t = model.localizer
        SheetPage(title: t(.reportTitle)) {
            Label(street ?? t(.reportHere), systemImage: "mappin").font(.app(.headline, .semibold))
            HStack(spacing: 10) {
                ForEach(ParkingLevel.allCases, id: \.self) { bay($0, t) }
            }
            Button { send(.leaving) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "car.side.arrowtriangle.up.fill").font(.title2.bold()).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(t(.reportLeaving)).font(.app(.headline, .bold))
                        Text(t(.reportLeavingText)).font(.app(.subheadline)).opacity(0.75)
                    }
                    Spacer(minLength: 0)
                }
                .padding(18)
                .background(Color("PanelFill"), in: Plate(20))
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("report.leaving")
            Text(t(ReportSharing.isOn ? .reportNoteShared : .reportNote)).font(.app(.footnote)).opacity(0.7)
        }
        .presentationDetents([.height(530), .large])
        .task {
            if let here = model.here { street = await model.streetName(at: here) }
        }
    }

    /// One bay for each answer, tall enough for a thumb.
    private func bay(_ level: ParkingLevel, _ t: Localizer) -> some View {
        Button { send(.level(level)) } label: {
            VStack(spacing: 14) {
                BayMeter(level: level, ink: level.ink, height: 34).scaleEffect(x: 1, y: -1)
                Image(systemName: level.symbol).font(.system(size: 34, weight: .black))
                Text(t(level.nameKey))
                    .font(.app(.headline, .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(level.ink)
            .padding(.top, 16)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .background(level.fill, in: Plate(20))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("report.\(level.rawValue)")
    }

    private func send(_ kind: ParkingReport.Kind) {
        model.report(kind)
        dismiss()
    }
}

extension View {
    /// Shows the app's short confirmation, and takes it away again.
    func confirmation(_ text: Binding<String?>) -> some View {
        overlay {
            if let message = text.wrappedValue {
                Label(message, systemImage: "checkmark")
                    .font(.app(.headline, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 60)
                    .background(Color("LevelOpen"), in: Plate(18))
                    .overlay { Plate(18).strokeBorder(.white, lineWidth: 3) }
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .task(id: message) {
                        AccessibilityNotification.Announcement(message).post()
                        try? await Task.sleep(for: .seconds(Motion.time(2.5)))
                        if !Task.isCancelled { text.wrappedValue = nil }
                    }
            }
        }
        .animation(Motion.land, value: text.wrappedValue)
        .sensoryFeedback(.success, trigger: text.wrappedValue) { _, new in new != nil }
    }
}
