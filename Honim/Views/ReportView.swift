import ParkingCore
import SwiftUI

/// Two large buttons: leaving a space, or passing an open one.
struct ReportView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let t = model.localizer
        VStack(alignment: .leading, spacing: 14) {
            Text(t(.reportTitle)).font(.largeTitle.weight(.heavy)).padding(.top, 28)
            choice(.leaving, t(.reportLeaving), t(.reportLeavingText), "car.side.arrowtriangle.up.fill",
                   Color("Mint"), .white)
                .accessibilityIdentifier("report.leaving")
            choice(.seen, t(.reportSeen), t(.reportSeenText), "eye.fill", Color("Sun"), Color("Ink"))
                .accessibilityIdentifier("report.seen")
            Text(t(.reportNote)).font(.footnote).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color("Panel"))
    }

    private func choice(_ kind: ParkingReport.Kind, _ title: String, _ text: String, _ symbol: String,
                        _ fill: Color, _ ink: Color) -> some View {
        Button {
            model.report(kind)
            dismiss()
        } label: {
            HStack(spacing: 16) {
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .bold))
                    .frame(width: 60, height: 60)
                    .background(ink.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title3.bold())
                    Text(text).font(.subheadline).opacity(0.85)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(ink)
            .padding(16)
            .frame(minHeight: 96)
            .background(fill, in: RoundedRectangle(cornerRadius: 26))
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
