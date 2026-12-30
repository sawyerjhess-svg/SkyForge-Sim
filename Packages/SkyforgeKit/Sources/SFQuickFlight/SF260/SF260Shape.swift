// SKYFORGE — Apache-2.0
// The SF.260's outside shape as functions: fuselage and canopy sections, wing and tail aerofoils, window outlines. The
// skin, the cabin lining and the panel read the same functions, so they fit together.
//
// Span, length, height, wing area and propeller diameter are the published ones (see `SF260`). Sections, wheelbase,
// track and the lines of the canopy and tail are estimates by eye and are not surveyed.
import Foundation

enum SF260Shape {
    typealias V = SIMD3<Double>
    typealias P2 = SIMD2<Double>
    typealias T = SeminoleShape                     // shared curves, distances and section rings
    typealias Section = SeminoleShape.Section

    static let groundZ = 1.02
    static let hub = V(2.04, 0, -0.245), propellerRadius = 0.965, spinnerRadius = 0.166
    static let noseX = 1.955, tailX = -4.56, firewallX = 0.83

    // x, half width, top, bottom, exponent, waterline.
    private static let bodyKeys: [[Double]] = [
        [1.955, 0.250, -0.425, 0.000, 2.5, -0.230], [1.88, 0.300, -0.428, 0.055, 2.6, -0.215], [1.72, 0.375, -0.430, 0.150, 2.8, -0.170],
        [1.45, 0.450, -0.431, 0.255, 3.0, -0.110], [1.10, 0.510, -0.429, 0.355, 3.1, -0.050], [0.83, 0.538, -0.426, 0.425, 3.1, -0.010],
        [0.63, 0.550, -0.432, 0.470, 2.9, 0.010], [0.35, 0.556, -0.562, 0.520, 2.6, 0.030], [0.05, 0.558, -0.680, 0.560, 2.5, 0.040],
        [-0.35, 0.555, -0.745, 0.585, 2.45, 0.045], [-0.80, 0.538, -0.712, 0.588, 2.4, 0.050], [-1.15, 0.505, -0.612, 0.578, 2.35, 0.055],
        [-1.45, 0.460, -0.455, 0.562, 2.35, 0.060], [-1.62, 0.430, -0.360, 0.550, 2.4, 0.065], [-2.30, 0.320, -0.265, 0.490, 2.4, 0.085],
        [-3.10, 0.205, -0.155, 0.420, 2.3, 0.110], [-3.70, 0.130, -0.072, 0.372, 2.2, 0.130], [-4.10, 0.082, -0.012, 0.330, 2.1, 0.145],
        [-4.40, 0.048, 0.050, 0.290, 2.0, 0.160], [-4.56, 0.020, 0.130, 0.235, 2.0, 0.180]]
    private static let bodyColumns = (1...5).map { i in bodyKeys.map { P2($0[0], $0[i]) } }
    static func body(_ x: Double) -> Section {
        let c = bodyColumns.map { T.curve($0, x) }
        return Section(w: c[0], top: c[1], bot: c[2], n: c[3], line: c[4])
    }
    static func halfWidth(_ x: Double, z: Double, grow: Double = 0) -> Double {
        let s = body(x), h = max(1e-6, (z >= s.line ? s.bot - s.line : s.line - s.top) + grow)
        return max(0, s.w + grow) * pow(max(0, 1 - pow(min(1, abs(z - s.line) / h), s.n)), 1 / s.n)
    }

    // MARK: Canopy (side view outlines, both sides alike)

    static let windscreen = [P2(0.225, -0.178), P2(0.500, -0.178), P2(0.600, -0.290), P2(0.632, -0.400), P2(0.632, -1), P2(0.030, -1), P2(0.075, -0.634)]
    static let canopy = [P2(0.115, -0.195), P2(-0.660, -0.195), P2(-0.960, -0.215), P2(-1.420, -0.375), P2(-1.420, -1), P2(-0.055, -1), P2(-0.035, -0.660)]
    /// Everything that slides aft with the canopy. In front it meets the fixed windscreen arch.
    static let sliding = [P2(0.168, -0.162), P2(-0.660, -0.162), P2(-0.970, -0.183), P2(-1.440, -0.345), P2(-1.520, -0.390), P2(-1.520, -1), P2(-0.055, -1), P2(0.010, -0.660)]
    /// Lower edge of the painted canopy roof.
    private static let roof = [P2(0.10, -0.560), P2(-0.03, -0.585), P2(-0.34, -0.632), P2(-0.81, -0.588), P2(-1.236, -0.455), P2(-1.436, -0.398)]

    /// Distance to the nearest window outline (negative inside). `grow` widens the openings.
    static func windows(_ p: V, grow: Double = 0) -> Double {
        let q = P2(p.x, p.z)
        guard p.z < -0.10, p.x < 0.75, p.x > -1.6 else { return 1 - grow }
        return min(T.polygon(q, windscreen, round: 0.016), max(T.polygon(q, canopy, round: 0.020), T.curve(roof, p.x) - p.z)) - grow
    }
    static func slides(_ p: V) -> Double { p.z > -0.1 ? 1 : T.polygon(P2(p.x, p.z), sliding) }

    // MARK: Wing

    static let tipY = 3.94, tankY = 4.0, tankX = -0.02, tankLength = 1.65, tankRadius = 0.175, rootY = 0.36
    static let tankZ = wing(4.0).z
    struct Station { var lead: Double, chord: Double, z: Double, twist: Double, thick: Double }
    static func wing(_ y: Double) -> Station {
        let a = min(abs(y), 4.0), t = a / 4.0
        var chord = T.mix(1.60, 0.784, t), lead = T.mix(0.44, 0.296, t)
        // The root glove runs forward into the fuselage.
        let g = 1 - T.smooth(0.50, 0.95, a)
        lead += 0.13 * g; chord += 0.13 * g
        // NACA 64-212 root, 64-210 tip, washed out toward the tip.
        return Station(lead: lead, chord: chord, z: 0.470 - a * tan(6.333 * .pi / 180), twist: (2.0 - 2.75 * t) * .pi / 180, thick: T.mix(0.80, 0.667, t))
    }
    /// A point of the wing: `u` along the chord, `side` −1 upper, +1 lower, 0 the camber line. `h` lifts it off the skin.
    static func wingPoint(_ y: Double, _ u: Double, side: Double, lift h: Double = 0) -> V {
        let s = wing(y)
        let z = -T.wingCamber(u) * 0.5 * s.chord + side * (T.wingHalfThickness(u) * s.chord * s.thick + h)
        let x = (0.3 - u) * s.chord, c = cos(s.twist), q = sin(s.twist)
        return V(s.lead - 0.3 * s.chord + x * c + z * q, y, s.z + z * c - x * q)
    }
    static let flapY = (0.62, 2.16), aileronY = (2.19, 3.72), hingeU = 0.745

    // MARK: Tail

    static let finTop = -1.385, finCap = -1.165, finFoot = -0.050
    /// Leading edge, hinge and trailing edge of the fin and rudder at a height.
    static func fin(_ z: Double) -> (lead: Double, hinge: Double, trail: Double) {
        let k = [P2(0.30, -2.98), P2(-0.36, -3.10), P2(-0.40, -3.225), P2(-0.45, -3.330), P2(-0.52, -3.425), P2(-0.62, -3.525), P2(-1.165, -4.045), P2(-1.385, -4.255)]
        let t = (z + 0.05) / (-1.107)
        return (T.curve(k, z), -3.88 - 0.44 * t, -4.34 - 0.345 * t)
    }
    static let stabZ = 0.055, stabSpan = 1.505, elevatorX = -4.405
    static func stab(_ y: Double) -> (lead: Double, chord: Double, thick: Double) {
        let a = abs(y), t = a / stabSpan, k = max(0, (a - (stabSpan - 0.10)) / 0.10), r = max(0, 1 - k * k).squareRoot()
        let c = T.mix(0.95, 0.55, t)
        return (-4.65 + c - 0.12 * (1 - r), c - 0.12 * (1 - r), max(0.02, r))
    }
    /// Where along the chord the fixed part ends: the elevator's hinge runs straight across.
    static func elevatorU(_ y: Double) -> Double { let q = stab(y); return (q.lead - elevatorX) / q.chord }
    static func stabPoint(_ y: Double, _ u: Double, _ side: Double) -> V {
        let q = stab(y)
        return V(q.lead - u * q.chord, y, stabZ + side * T.symmetric(u, 0.10) * q.chord * q.thick)
    }
}
