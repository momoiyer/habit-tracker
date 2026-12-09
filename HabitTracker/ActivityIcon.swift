import SwiftUI

struct ActivityIcon: View {
    static let tooth = "tooth"

    let symbol: String
    var size: CGFloat = 18

    var body: some View {
        if symbol == Self.tooth {
            Tooth()
                .stroke(style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round, lineJoin: .round))
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            Image(systemName: symbol)
        }
    }

    private struct Tooth: Shape {
        func path(in rect: CGRect) -> Path {
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
            }

            var path = Path()
            path.move(to: point(0.50, 0.20))
            path.addCurve(to: point(0.12, 0.34), control1: point(0.27, 0.04), control2: point(0.11, 0.13))
            path.addCurve(to: point(0.30, 0.90), control1: point(0.13, 0.50), control2: point(0.24, 0.88))
            path.addCurve(to: point(0.50, 0.62), control1: point(0.39, 0.96), control2: point(0.42, 0.62))
            path.addCurve(to: point(0.70, 0.90), control1: point(0.58, 0.62), control2: point(0.61, 0.96))
            path.addCurve(to: point(0.88, 0.34), control1: point(0.76, 0.88), control2: point(0.87, 0.50))
            path.addCurve(to: point(0.50, 0.20), control1: point(0.89, 0.13), control2: point(0.73, 0.04))
            path.closeSubpath()
            return path
        }
    }
}
