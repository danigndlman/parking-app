import SwiftUI

/// The blue and white kerb that marks legal parking in Israel, used as a progress
/// bar: the painted part is the way already driven.
struct CurbProgress: View {
    let fraction: Double
    private let stones = 14

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<stones, id: \.self) { index in
                Rectangle().fill(color(index))
            }
        }
        .frame(height: 10)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.primary.opacity(0.25)))
        .accessibilityHidden(true)
    }

    private func color(_ index: Int) -> Color {
        let isPainted = Double(index) + 0.5 <= fraction * Double(stones)
        guard isPainted else { return Color(.systemGray4) }
        return index.isMultiple(of: 2) ? Color("CurbBlue") : .white
    }
}
