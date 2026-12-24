import SwiftUI

/// The blue and white kerb that marks legal parking in Israel, used as a progress
/// bar: the painted part is the way already driven.
struct CurbProgress: View {
    let fraction: Double
    let car: CarStyle
    private let stones = 16
    private let carWidth: CGFloat = 78

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geometry in
                car.side
                    .resizable()
                    .scaledToFit()
                    .flipsForRightToLeftLayoutDirection(true)
                    .frame(width: carWidth)
                    .padding(.leading, max(0, (geometry.size.width - carWidth) * min(1, max(0, fraction))))
            }
            .frame(height: 42)
            kerb
        }
        .animation(.linear(duration: 0.9), value: fraction)
        .accessibilityHidden(true)
    }

    private var kerb: some View {
        HStack(spacing: 0) {
            ForEach(0..<stones, id: \.self) { index in
                Rectangle().fill(color(index))
            }
        }
        .frame(height: 13)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.2)))
    }

    private func color(_ index: Int) -> Color {
        let isPainted = Double(index) + 0.5 <= fraction * Double(stones)
        guard isPainted else { return Color(.systemGray4) }
        return index.isMultiple(of: 2) ? Color("CurbBlue") : .white
    }
}
