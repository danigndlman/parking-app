import SwiftUI

/// The shapes of the logo, from `design/brand/logo.py`, on a board of 1260 by 1230.
enum LogoPart {
    static let letter = VectorShape(
        "M 92 1149 L 92 320 C 92 180 180 100 320 100 L 640 100 C 730 100 800 122 862 164 L 1011 256 L 1011 " +
        "505 L 1052 517 C 1052 740 920 862 740 895 C 650 912 632 960 628 1030 C 620 1112 575 1149 500 1149 Z " +
        "M 312 630 C 370 600 430 582 520 580 L 625 580 C 705 580 760 525 760 447 C 760 370 705 314 625 314 L " +
        "352 314 C 326 314 312 328 312 355 Z")
    static let road = VectorShape(
        "M 90 1151 C 245 925 480 730 760 612 L 1000 510 L 1053 516 C 900 625 760 735 660 845 C 570 945 520 " +
        "1040 483 1151 Z")
    static let tail = VectorShape(
        "M 1026 527 L 1101 471 C 1085 490 1062 509 1026 527 Z")
    static let roof = VectorShape(
        "M 224 806 C 228 745 246 704 292 682 C 350 656 425 635 481 634 C 512 640 534 668 556 694")
    static let body = VectorShape(
        "M 222 804 L 560 690 C 470 745 380 805 303 862 C 278 882 258 898 262 918 L 268 947 L 232 981 C 212 " +
        "978 200 925 190 880 C 183 848 200 824 222 804 Z M 159 808 C 160 792 192 780 210 784 L 216 816 C 196 " +
        "828 160 832 159 808 Z M 556 683 C 566 664 602 654 612 662 C 617 676 588 684 562 694 Z")
    static let lamp = VectorShape(
        "M 213 850 C 222 832 290 832 305 861 C 284 878 240 884 222 872 C 214 866 211 858 213 850 Z")
    static let pin = VectorShape(
        "M 1010 518 C 960 462 852 340 852 256 C 852 199.2 882.3 146.7 931.5 118.3 C 980.7 89.9 1041.3 89.9 " +
        "1090.5 118.3 C 1139.7 146.7 1170 199.2 1170 256 C 1170 340 1063 462 1010 518 Z")
    static let ring = VectorShape(
        "M 1049 262 C 1050.9 250.5 1047.5 238.7 1039.8 229.9 C 1032.1 221.1 1020.8 216.3 1009.1 216.7 C " +
        "997.4 217.1 986.5 222.8 979.4 232.1 C 972.4 241.4 969.9 253.4 972.6 264.8 C 975.3 276.2 983 285.7 " +
        "993.6 290.8 C 1004.1 295.9 1016.4 295.9 1027 291")
    static let laneA = VectorShape(
        "M 1040 224 L 1100 190")
    static let laneB = VectorShape(
        "M 1026 286 C 1048 310 1056 330 1060 362")
    static let dashes = [
        VectorShape("M 271 1149 L 311 1079 C 330 1078 342 1080 353 1086 L 325 1149 Z"),
        VectorShape("M 358 1017 C 380 985 403 957 430 929 L 459 938 C 436 965 415 994 395 1026 C 382 1026 370 1023 358 1017 Z"),
        VectorShape("M 488 870 C 512 846 538 823 565 803 L 584 811 C 560 832 537 855 515 879 Z"),
        VectorShape("M 630 751 L 700 705 L 711 712 L 645 759 Z"),
        VectorShape("M 764 662 L 822 629 L 828 634 L 777 668 Z"),
        VectorShape("M 877 598 L 988 537 L 886 601 Z")
    ]
    /// The middle of the road, for uncovering it from the bottom up.
    static let way = VectorShape("M 200 1240 C 330 1010 560 770 1040 500")
}

/// A shape written like an SVG path, with absolute M, L, C and Z only.
struct VectorShape: Shape {
    private let path: Path

    init(_ text: String) {
        var path = Path()
        var numbers: [Double] = []
        var command: Character = "M"
        func point(_ index: Int) -> CGPoint { CGPoint(x: numbers[index], y: numbers[index + 1]) }
        func finish() {
            switch (command, numbers.count) {
            case ("M", 2): path.move(to: point(0))
            case ("L", 2): path.addLine(to: point(0))
            case ("C", 6): path.addCurve(to: point(4), control1: point(0), control2: point(2))
            case ("Z", _): path.closeSubpath()
            default: break
            }
            numbers = []
        }
        for word in text.split(separator: " ") {
            if let number = Double(word) {
                numbers.append(number)
            } else if let letter = word.first {
                finish()
                command = letter
            }
        }
        finish()
        self.path = path
    }

    func path(in rect: CGRect) -> Path {
        path.applying(CGAffineTransform(scaleX: rect.width / 1260, y: rect.width / 1260))
    }
}

/// The logo's sign. It stands on white. With `isBuilt` false it is empty, and it builds itself
/// when that changes: the letter, the road, the car and then the pin.
struct LogoMark: View {
    var isBuilt = true
    let width: CGFloat

    private var scale: CGFloat { width / 1260 }
    private var blue: LinearGradient {
        LinearGradient(colors: [Color(red: 0, green: 0.19, blue: 0.47), Color(red: 0, green: 0.29, blue: 0.65),
                                Color(red: 0, green: 0.41, blue: 0.89)],
                       startPoint: UnitPoint(x: 0.07, y: 0.73), endPoint: UnitPoint(x: 0.84, y: 0.5))
    }
    private var orange: LinearGradient {
        LinearGradient(colors: [Color(red: 1, green: 0.48, blue: 0.04), Color(red: 1, green: 0.38, blue: 0)],
                       startPoint: UnitPoint(x: 0.7, y: 0.08), endPoint: UnitPoint(x: 0.87, y: 0.42))
    }

    var body: some View {
        ZStack {
            LogoPart.letter.fill(blue, style: FillStyle(eoFill: true))
                .scaleEffect(isBuilt ? 1 : 0.86)
                .opacity(isBuilt ? 1 : 0)
                .animation(.smooth(duration: Motion.time(0.45)), value: isBuilt)
            road
            car
                .offset(x: isBuilt ? 0 : -420 * scale, y: isBuilt ? 0 : 420 * scale)
                .opacity(isBuilt ? 1 : 0)
                .animation(.smooth(duration: Motion.time(0.75)).delay(Motion.time(0.4)), value: isBuilt)
            pin
                .offset(y: isBuilt ? 0 : -760 * scale)
                .opacity(isBuilt ? 1 : 0)
                .animation(.spring(duration: Motion.time(0.6), bounce: 0.42).delay(Motion.time(0.85)), value: isBuilt)
        }
        .frame(width: width, height: width * 1230 / 1260)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private var road: some View {
        ZStack {
            LogoPart.road.fill(.white)
            ForEach(LogoPart.dashes.indices, id: \.self) { LogoPart.dashes[$0].fill(orange) }
            LogoPart.tail.fill(orange)
        }
        .mask {
            LogoPart.way
                .trim(from: 0, to: isBuilt ? 1 : 0)
                .stroke(style: StrokeStyle(lineWidth: 520 * scale))
                .animation(.easeInOut(duration: Motion.time(0.7)).delay(Motion.time(0.2)), value: isBuilt)
        }
    }

    private var car: some View {
        ZStack {
            LogoPart.roof.stroke(.white, style: StrokeStyle(lineWidth: 19 * scale, lineJoin: .round))
            LogoPart.body.fill(.white)
            LogoPart.lamp.fill(blue)
        }
    }

    private var pin: some View {
        ZStack {
            LogoPart.pin.stroke(.white, style: StrokeStyle(lineWidth: 38 * scale, lineJoin: .round))
            LogoPart.pin.fill(orange)
            Circle().fill(.white)
                .overlay {
                    // The small map inside the pin, drawn on the board and cut to the circle.
                    ZStack {
                        LogoPart.ring.stroke(lineWidth: 25 * scale)
                        LogoPart.laneA.stroke(lineWidth: 17 * scale)
                        LogoPart.laneB.stroke(lineWidth: 21 * scale)
                    }
                    .foregroundStyle(Color(red: 0.04, green: 0.33, blue: 0.72))
                    .frame(width: width, height: width * 1230 / 1260)
                    .offset(x: (630 - 1011) * scale, y: (615 - 256) * scale)
                }
                .clipShape(Circle())
                .frame(width: 206 * scale, height: 206 * scale)
                .position(x: 1011 * scale, y: 256 * scale)
        }
    }
}

/// The dashes of the logo's road. They can run towards the space.
struct RoadDashes: View {
    var isRunning = false
    var weight: CGFloat = 4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                path.move(to: CGPoint(x: 0, y: weight / 2))
                path.addLine(to: CGPoint(x: geometry.size.width, y: weight / 2))
            }
            .stroke(Color("Pin"), style: StrokeStyle(lineWidth: weight, dash: [weight * 3, weight * 2.2], dashPhase: phase))
        }
        .frame(height: weight)
        .accessibilityHidden(true)
        .onAppear {
            guard isRunning, !reduceMotion else { return }
            withAnimation(.linear(duration: Motion.time(0.6)).repeatForever(autoreverses: false)) { phase = -weight * 5.2 }
        }
    }
}
