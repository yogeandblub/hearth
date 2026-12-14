import SwiftUI

// Generated from the web Grandma (src/components/Grandma.tsx), which is Layer 1 of agent-grandma.svg.
// Coordinates are in her 648 x 700 artboard; GrandmaPart scales them to whatever frame it's given.
enum GrandmaArt {
    static let size = CGSize(width: 648, height: 700)
    private static func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    static func brim(_ p: inout Path) {
        p.move(to: P(133.11, 134.74))
        p.addCurve(to: P(324.00, 91.74), control1: P(168.14, 109.25), control2: P(240.46, 91.74))
        p.addCurve(to: P(514.89, 134.74), control1: P(407.54, 91.74), control2: P(479.86, 109.25))
        p.addCurve(to: P(514.96, 134.75), control1: P(514.92, 134.75), control2: P(514.94, 134.75))
        p.addCurve(to: P(637.38, 325.59), control1: P(587.32, 168.50), control2: P(637.38, 241.27))
        p.addCurve(to: P(424.00, 536.49), control1: P(637.38, 442.06), control2: P(541.85, 536.49))
        p.addCurve(to: P(324.00, 511.94), control1: P(387.87, 536.49), control2: P(353.83, 527.61))
        p.addCurve(to: P(224.00, 536.49), control1: P(294.17, 527.61), control2: P(260.13, 536.49))
        p.addCurve(to: P(10.62, 325.59), control1: P(106.15, 536.49), control2: P(10.62, 442.06))
        p.addCurve(to: P(133.04, 134.75), control1: P(10.62, 241.27), control2: P(60.68, 168.50))
        p.addCurve(to: P(133.11, 134.74), control1: P(133.06, 134.75), control2: P(133.08, 134.75))
        p.closeSubpath()
    }

    static func crown(_ p: inout Path) {
        p.move(to: P(133.11, 124.64))
        p.addCurve(to: P(324.00, 8.09), control1: P(168.14, 55.53), control2: P(240.46, 8.09))
        p.addCurve(to: P(514.89, 124.64), control1: P(407.54, 8.09), control2: P(479.86, 55.53))
        p.addCurve(to: P(514.96, 124.68), control1: P(514.92, 124.65), control2: P(514.94, 124.66))
        p.addCurve(to: P(514.89, 124.66), control1: P(514.94, 124.67), control2: P(514.92, 124.67))
        p.addCurve(to: P(324.00, 81.66), control1: P(479.86, 99.16), control2: P(407.54, 81.66))
        p.addCurve(to: P(133.11, 124.66), control1: P(240.46, 81.66), control2: P(168.14, 99.16))
        p.addCurve(to: P(133.04, 124.68), control1: P(133.08, 124.67), control2: P(133.06, 124.67))
        p.addCurve(to: P(133.11, 124.64), control1: P(133.06, 124.66), control2: P(133.08, 124.65))
        p.closeSubpath()
    }

    static func face(_ p: inout Path) {
        p.move(to: P(116.07, 417.96))
        p.addCurve(to: P(319.64, 252.66), control1: P(116.07, 326.67), control2: P(207.21, 252.66))
        p.addCurve(to: P(523.22, 417.96), control1: P(432.07, 252.66), control2: P(523.22, 326.67))
        p.addCurve(to: P(519.52, 449.49), control1: P(523.22, 428.74), control2: P(521.95, 439.29))
        p.addLine(to: P(519.52, 449.49))
        p.addCurve(to: P(571.86, 543.77), control1: P(551.62, 472.54), control2: P(571.86, 506.24))
        p.addCurve(to: P(416.92, 669.58), control1: P(571.86, 613.25), control2: P(502.49, 669.58))
        p.addCurve(to: P(409.51, 669.43), control1: P(414.43, 669.58), control2: P(411.96, 669.53))
        p.addCurve(to: P(320.21, 692.42), control1: P(384.27, 683.91), control2: P(353.46, 692.42))
        p.addCurve(to: P(231.16, 669.58), control1: P(287.07, 692.42), control2: P(256.35, 683.97))
        p.addCurve(to: P(231.08, 669.58), control1: P(231.13, 669.58), control2: P(231.11, 669.58))
        p.addCurve(to: P(76.14, 543.77), control1: P(145.51, 669.58), control2: P(76.14, 613.25))
        p.addCurve(to: P(121.21, 455.06), control1: P(76.14, 509.15), control2: P(93.36, 477.81))
        p.addCurve(to: P(116.07, 417.96), control1: P(117.85, 443.13), control2: P(116.07, 430.72))
        p.closeSubpath()
    }

    static func glasses(_ p: inout Path) {
        p.move(to: P(170.37, 471.91))
        p.addCurve(to: P(171.61, 458.99), control1: P(170.37, 467.58), control2: P(170.80, 463.08))
        p.addLine(to: P(194.79, 458.99))
        p.addCurve(to: P(192.85, 471.91), control1: P(193.53, 462.98), control2: P(192.85, 467.50))
        p.addCurve(to: P(234.95, 514.00), control1: P(192.85, 495.15), control2: P(211.70, 514.00))
        p.addCurve(to: P(277.05, 471.91), control1: P(258.20, 514.00), control2: P(277.05, 495.15))
        p.addCurve(to: P(275.11, 458.99), control1: P(277.05, 467.50), control2: P(276.37, 462.98))
        p.addLine(to: P(298.29, 458.99))
        p.addCurve(to: P(299.53, 471.91), control1: P(299.10, 463.08), control2: P(299.53, 467.58))
        p.addCurve(to: P(298.75, 481.99), control1: P(299.53, 475.34), control2: P(299.26, 478.70))
        p.addLine(to: P(341.67, 481.99))
        p.addCurve(to: P(340.89, 471.91), control1: P(341.16, 478.70), control2: P(340.89, 475.34))
        p.addCurve(to: P(342.13, 458.99), control1: P(340.89, 467.58), control2: P(341.32, 463.08))
        p.addLine(to: P(365.31, 458.99))
        p.addCurve(to: P(363.37, 471.91), control1: P(364.05, 462.98), control2: P(363.37, 467.50))
        p.addCurve(to: P(405.47, 514.00), control1: P(363.37, 495.15), control2: P(382.22, 514.00))
        p.addCurve(to: P(447.57, 471.91), control1: P(428.72, 514.00), control2: P(447.57, 495.15))
        p.addCurve(to: P(445.63, 458.99), control1: P(447.57, 467.50), control2: P(446.89, 462.98))
        p.addLine(to: P(468.81, 458.99))
        p.addCurve(to: P(470.05, 471.91), control1: P(469.62, 463.08), control2: P(470.05, 467.58))
        p.addCurve(to: P(405.47, 536.49), control1: P(470.05, 507.57), control2: P(441.14, 536.49))
        p.addCurve(to: P(346.38, 497.99), control1: P(379.09, 536.49), control2: P(356.40, 520.66))
        p.addLine(to: P(294.04, 497.99))
        p.addCurve(to: P(234.95, 536.49), control1: P(284.02, 520.66), control2: P(261.33, 536.49))
        p.addCurve(to: P(170.37, 471.91), control1: P(199.28, 536.49), control2: P(170.37, 507.57))
        p.closeSubpath()
    }

    /// Right eye first, then left, as in the artwork
    static let eyes: [CGRect] = [
        CGRect(x: 367.68, y: 396.07, width: 49.24, height: 105.22),
        CGRect(x: 222.36, y: 396.07, width: 49.24, height: 105.22),
    ]
}
