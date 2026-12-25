import SwiftUI

/// The pin of the logo. Its tip is the place.
struct PinShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        let middle = CGPoint(x: rect.midX, y: rect.minY + radius)
        let tip = CGPoint(x: rect.midX, y: rect.maxY)
        let lower = rect.minY + radius + (rect.height - radius) * 0.42
        var path = Path()
        path.move(to: tip)
        path.addCurve(to: CGPoint(x: rect.minX, y: middle.y), control1: CGPoint(x: rect.midX - radius * 0.3, y: rect.maxY - radius * 0.35),
                      control2: CGPoint(x: rect.minX, y: lower))
        path.addArc(center: middle, radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addCurve(to: tip, control1: CGPoint(x: rect.maxX, y: lower),
                      control2: CGPoint(x: rect.midX + radius * 0.3, y: rect.maxY - radius * 0.35))
        path.closeSubpath()
        return path
    }
}
