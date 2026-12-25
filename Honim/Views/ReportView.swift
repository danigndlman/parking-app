import ParkingCore
import SwiftUI

/// How full is this street? Green, orange or red. Or: my space opens up.
struct ReportView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var street: String?

    var body: some View {
        let t = model.localizer
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(t(.reportTitle)).font(.title.weight(.heavy))
                Text(street ?? t(.reportHere)).font(.headline).foregroundStyle(.secondary)
            }
            .padding(.top, 28)
            ForEach(ParkingLevel.allCases, id: \.self) { level in
                button(.level(level), level.fill, level.ink) {
                    Text(t(level.nameKey)).font(.title2.bold())
                    Spacer(minLength: 8)
                    BayMeter(level: level, ink: level.ink, height: 40)
                }
                .accessibilityIdentifier("report.\(level.rawValue)")
            }
            button(.leaving, Color("PanelFill"), .primary) {
                Image(systemName: "car.side.arrowtriangle.up.fill").font(.title2.bold())
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(t(.reportLeaving)).font(.headline)
                    Text(t(.reportLeavingText)).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityIdentifier("report.leaving")
            Text(t(.reportNote)).font(.footnote).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .presentationDetents([.height(500)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color("Panel"))
        .task {
            if let here = model.here { street = await model.streetName(at: here) }
        }
    }

    private func button<Label: View>(_ kind: ParkingReport.Kind, _ fill: Color, _ ink: Color,
                                     @ViewBuilder label: () -> Label) -> some View {
        Button {
            model.report(kind)
            dismiss()
        } label: {
            HStack(spacing: 14, content: label)
                .foregroundStyle(ink)
                .padding(.horizontal, 20)
                .frame(minHeight: 72)
                .background(fill, in: RoundedRectangle(cornerRadius: 24))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// Shows the app's short confirmation, and takes it away again.
    func confirmation(_ text: Binding<String?>) -> some View {
        overlay {
            if let message = text.wrappedValue {
                Label(message, systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 54)
                    .background(Color("Mint"), in: Capsule())
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .task(id: message) {
                        AccessibilityNotification.Announcement(message).post()
                        try? await Task.sleep(for: .seconds(2.5))
                        if !Task.isCancelled { text.wrappedValue = nil }
                    }
            }
        }
        .animation(.spring(duration: 0.35, bounce: 0.3), value: text.wrappedValue)
        .sensoryFeedback(.success, trigger: text.wrappedValue) { _, new in new != nil }
    }
}
