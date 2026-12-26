// SKYFORGE — Apache-2.0
// The Cessna 172S from the outside, built from curves: fuselage with cut windows, wing with separate flaps and
// ailerons, tail, fixed gear and propeller. Overall size, control travel and tyre sizes follow the published figures;
// the shapes between them are our own reading of the type. The paint scheme and registration are invented, and no
// manufacturer marks are used.
import Foundation
import SFFlightModel
import SFInstruments
import SFPreview

enum Cessna172 {
    typealias V = SIMD3<Double>
    typealias P2 = SIMD2<Double>
    typealias C = SIMD3<Float>

    // MARK: Paint

    static let white = C(0.80, 0.80, 0.79), navy = C(0.012, 0.040, 0.130), sky = C(0.10, 0.30, 0.55), silver = C(0.42, 0.44, 0.46)
    static let black = C(0.012, 0.012, 0.013), rubber = C(0.016, 0.016, 0.017), gap = C(0.03, 0.03, 0.032)
    static let steel = C(0.55, 0.56, 0.57), glassTint = C(0.055, 0.075, 0.075)
    static let registration = "N72SKY"

    // MARK: Fuselage

    /// Station x, half width, top z, bottom z, corner exponent (2 = ellipse, higher = squarer), roof width share.
    static let stations: [(x: Double, w: Double, top: Double, bottom: Double, n: Double, roof: Double)] = [
        (2.10, 0.40, -0.285, 0.315, 2.7, 1), (1.95, 0.445, -0.315, 0.365, 2.9, 1), (1.70, 0.490, -0.350, 0.410, 3.1, 1),
        (1.40, 0.524, -0.380, 0.435, 3.3, 1), (1.09, 0.550, -0.405, 0.445, 3.6, 1), (0.93, 0.566, -0.430, 0.445, 3.8, 1),
        (0.80, 0.576, -0.560, 0.445, 4.0, 0.98), (0.62, 0.584, -0.760, 0.445, 4.3, 0.96), (0.42, 0.587, -0.965, 0.440, 4.8, 0.94),
        (0.25, 0.587, -1.015, 0.435, 5.0, 0.93), (-0.20, 0.585, -1.030, 0.430, 5.0, 0.93), (-0.60, 0.578, -1.030, 0.420, 4.8, 0.93),
        (-1.00, 0.553, -1.020, 0.390, 4.4, 0.91), (-1.35, 0.506, -0.960, 0.350, 3.9, 0.88), (-1.70, 0.448, -0.840, 0.305, 3.4, 0.90),
        (-2.05, 0.398, -0.715, 0.255, 3.1, 0.94), (-2.60, 0.330, -0.625, 0.175, 2.9, 0.98), (-3.20, 0.264, -0.565, 0.090, 2.8, 1),
        (-4.00, 0.184, -0.500, -0.030, 2.7, 1), (-4.80, 0.110, -0.450, -0.140, 2.6, 1), (-5.45, 0.052, -0.415, -0.225, 2.4, 1),
        (-5.62, 0.030, -0.400, -0.255, 2.2, 1),
    ]

    struct Section { var w: Double, top: Double, bottom: Double, n: Double, roof: Double }

    /// Monotone cubic through the stations, so the curve never overshoots between them.
    static func section(_ x: Double) -> Section {
        let s = stations
        func curve(_ k: (Int) -> Double) -> Double {
            if x >= s[0].x { return k(0) }
            if x <= s[s.count - 1].x { return k(s.count - 1) }
            let i = s.indices.first { $0 + 1 < s.count && s[$0 + 1].x <= x }!
            func slope(_ j: Int) -> Double { (k(j + 1) - k(j)) / (s[j + 1].x - s[j].x) }
            func tangent(_ j: Int) -> Double {
                if j == 0 { return slope(0) }
                if j == s.count - 1 { return slope(j - 1) }
                let a = slope(j - 1), b = slope(j)
                return a * b <= 0 ? 0 : 2 * a * b / (a + b)
            }
            let h = s[i + 1].x - s[i].x, t = (x - s[i].x) / h, u = 1 - t
            return k(i) * (1 + 2 * t) * u * u + tangent(i) * h * t * u * u + k(i + 1) * t * t * (3 - 2 * t) - tangent(i + 1) * h * t * t * u
        }
        return Section(w: curve { s[$0].w }, top: curve { s[$0].top }, bottom: curve { s[$0].bottom }, n: curve { s[$0].n }, roof: curve { s[$0].roof })
    }

    /// Half width of the skin at height z (0 above the roof and below the belly), `inset` metres inside it.
    static func halfWidth(_ x: Double, _ z: Double, inset: Double = 0) -> Double {
        let s = section(x), top = s.top + inset, bottom = s.bottom - inset
        let c = (top + bottom) / 2, t = (z - c) / ((bottom - top) / 2)
        guard abs(t) < 1 else { return 0 }
        return (s.w - inset) * pow(1 - pow(abs(t), s.n), 1 / s.n) * lean(s, z)
    }
    /// The cabin sides lean in above the window sill.
    static func lean(_ s: Section, _ z: Double) -> Double {
        let sill = -0.40
        guard z < sill, s.top < sill else { return 1 }
        return 1 - (1 - s.roof) * min(1, (sill - z) / 0.6)
    }

    /// Closed ring at station x with `count` evenly spaced points, from the belly up the right side.
    static func ring(_ x: Double, count: Int, inset: Double = 0) -> [V] {
        let s = section(x), top = s.top + inset, bottom = s.bottom - inset, c = (top + bottom) / 2, h = (bottom - top) / 2, w = s.w - inset
        func point(_ a: Double) -> P2 {
            let u = sin(a), v = cos(a)
            let z = c + h * (v < 0 ? -1 : 1) * pow(abs(v), 2 / s.n)
            return P2(w * (u < 0 ? -1 : 1) * pow(abs(u), 2 / s.n) * lean(s, z), z)
        }
        // Right half resampled by arc length, then mirrored.
        let half = count / 2, dense = (0...720).map { point(Double($0) / 720 * .pi) }
        var length = [0.0]
        for i in 1..<dense.count { let d = dense[i] - dense[i - 1]; length.append(length[i - 1] + (d * d).sum().squareRoot()) }
        var out: [P2] = [], i = 0
        for k in 0...half {
            let t = length[720] * Double(k) / Double(half)
            while i < 719 && length[i + 1] < t { i += 1 }
            let f = (t - length[i]) / max(length[i + 1] - length[i], 1e-12)
            out.append(dense[i] + (dense[i + 1] - dense[i]) * f)
        }
        out[0].x = 0; out[half].x = 0
        return out.map { V(x, $0.x, $0.y) } + out[1..<half].reversed().map { V(x, -$0.x, $0.y) }
    }

    static func rows(_ from: Double, _ to: Double, step: Double) -> [Double] {
        let n = max(1, Int((abs(to - from) / step).rounded(.up)))
        return (0...n).map { from + (to - from) * Double($0) / Double(n) }
    }

    // MARK: Openings (signed distance, negative inside)

    static func smoothMax(_ a: Double, _ b: Double, _ k: Double) -> Double {
        let h = max(0, k - abs(a - b)) / k
        return max(a, b) + h * h * k / 4
    }
    /// The windscreen wraps to the front door post, which slopes forward and down.
    static func windscreen(_ p: V) -> Double {
        let post = 0.348 + (p.z + 0.95) / 0.50 * 0.24
        return smoothMax(smoothMax(p.z + 0.452, (post - p.x) * 0.9, 0.10), (0.47 - p.x) - 0.9 * pow(max(0, abs(p.y) - 0.20), 2), 0.08)
    }
    static let doorWindow = [P2(0.542, -0.425), P2(0.322, -0.870), P2(-0.215, -0.870), P2(-0.215, -0.425)]
    static let rearWindow = [P2(-0.345, -0.425), P2(-0.345, -0.865), P2(-0.960, -0.850), P2(-0.840, -0.470)]
    static func sideWindows(_ p: V, _ n: V) -> Double {
        guard abs(n.y) > 0.4 else { return 1 }
        let q = P2(p.x, p.z)
        return min(Shape2D.polygon(doorWindow, round: 0.055, q), Shape2D.polygon(rearWindow, round: 0.070, q))
    }
    static func backWindow(_ p: V) -> Double {
        guard p.x < -0.9 else { return 1 }
        let plan = Shape2D.polygon([P2(-1.17, -0.43), P2(-1.17, 0.43), P2(-1.70, 0.315), P2(-1.70, -0.315)], round: 0.09, P2(p.x, p.y))
        return smoothMax(plan, p.z + 0.62, 0.05)
    }
    static func openings(_ p: V, _ n: V) -> Double { min(windscreen(p), min(sideWindows(p, n), backWindow(p))) }
    static func nearOpening(_ p: V) -> Bool { p.z < -0.36 && p.x < 0.98 && p.x > -1.8 }

    /// Door outline on each side.
    static let door = [P2(0.62, -0.42), P2(0.355, -0.955), P2(-0.265, -0.955), P2(-0.265, 0.02), P2(-0.12, 0.33), P2(0.62, 0.33)]
    static func doorEdge(_ p: V) -> Double { Shape2D.polygon(door, round: 0.05, P2(p.x, p.z)) }

    // MARK: Paint lines

    /// Distances to the navy band (negative inside) and to the top edge of the thin blue line under it.
    static func stripe(_ p: V) -> (navy: Double, sky: Double) {
        let t = (2.2 - p.x) / 7.8                                   // 0 at the nose … 1 at the tail
        let z = 0.10 - 0.05 * t - 0.42 * pow(max(0, t), 1.7), half = 0.030 + 0.085 * pow(max(0, t), 0.8)
        let below = z + half + 0.024 + 0.012 * t
        return (abs(p.z - z) - half, p.z - below)
    }

    // MARK: Build

    static func exterior() -> (body: TriangleSoup, parts: [MovingPart]) {
        var body = TriangleSoup(origin: .zero)
        var parts: [MovingPart] = []
        body.append(fuselage())
        body.append(details())
        wing(&body, &parts)
        tail(&body, &parts)
        gear(&body, &parts)
        propeller(&parts)
        return (body, parts)
    }

    /// The bare fuselage skin before any cut (also the base of the cabin liner).
    static func shell(inset: Double, from x0: Double, to x1: Double, step: Double, count: Int, flipped: Bool = false) -> TriangleSoup {
        var k = MeshKit(white, .skin)
        let g = rows(x0, x1, step: step).map { x -> [V] in let r = ring(x, count: count, inset: inset); return r + [r[0]] }
        k.sheet(g, flipped: flipped)
        return k.soup
    }

    private static func fuselage() -> TriangleSoup {
        var skin = shell(inset: 0, from: 2.10, to: -5.62, step: 0.05, count: 120)
        skin = skin.refined(maxEdge: 0.016) { nearOpening($0) && min(abs(windscreen($0)), min(abs(sideWindows($0, V(0, 1, 0))), abs(backWindow($0)))) < 0.03 }
        let cut = skin.split(openings)
        skin = cut.outside
        let stripe = { (p: V, _: V) in Self.stripe(p) }
        skin = skin.painting(navy) { stripe($0, $1).navy }.seam(sky, width: 0.026) { stripe($0, $1).sky }
        skin = skin.painting(silver) { p, _ in smoothMax(0.335 - 0.115 * max(0, -1.0 - p.x) - p.z, -1.75 - p.x + 0, 0.01) }
        // Seams: firewall, cowling split, doors, baggage door, skin laps. Soft grey: near-black hairlines sparkle.
        let line = C(0.20, 0.20, 0.205)
        let lines: [(V) -> Double] = [
            { doorEdge($0) }, { $0.x - 1.09 }, { max($0.z - 0.03, 1.095 - $0.x) },
            { max(Shape2D.polygon([P2(-1.02, -0.36), P2(-0.52, -0.36), P2(-0.52, 0.10), P2(-1.02, 0.10)], round: 0.03, P2($0.x, $0.z)), $0.y + 0.25) },
        ]
        skin = skin.refined(maxEdge: 0.018) { p in p.x > -1.1 && lines.contains { abs($0(p)) < 0.016 } }
        for f in lines { skin = skin.seam(line, width: 0.0035) { p, _ in f(p) } }
        for x in [-2.05, -2.85, -3.65, -4.45] { skin = skin.seam(C(0.60, 0.60, 0.60), width: 0.003) { p, _ in p.x - x } }

        var k = MeshKit(white, .skin)
        // Window frames: a rolled rubber edge and the reveal towards the cabin.
        k.use(black, .skin, 0.55)
        k.reveal(cut.edge, depth: { _, n in n * -0.024 }, toward: { m in V(0, 0, 0) - m })
        // Glass sits a little inside the skin.
        var glass = cut.inside.painted(glassTint, .canopy)
        for i in glass.positions.indices { glass.positions[i] -= glass.normals[i] * 0.006 }
        k.add(glass)
        // Centre strip of the windscreen and the back window frame are absent on the type; add the wing root fairing.
        k.add(noseBowl())
        // Tail cone cap.
        k.use(white, .skin)
        k.cap(ring(-5.62, count: 40), toward: V(-1, 0, 0))
        k.add(skin)
        return k.soup
    }

    /// Rounded front of the cowling with two cooling inlets and the lower intake.
    private static func noseBowl() -> TriangleSoup {
        var k = MeshKit(white, .skin)
        let r = ring(2.10, count: 160), c = V(0, 0, 0.0)
        func at(_ x: Double, _ s: Double) -> [V] {
            let g = r.map { p in let q = V(0, p.y, p.z) - c; return V(x, c.y + q.y * s, c.z + q.z * s) }
            return g + [g[0]]
        }
        var g: [[V]] = []
        for i in 0...20 { let a = Double(i) / 20 * .pi / 2; g.append(at(2.10 + 0.075 * sin(a), 1 - 0.20 * (1 - cos(a)))) }
        for i in 1...10 { let t = Double(i) / 10; g.append(at(2.175 + 0.012 * t, 0.80 - 0.42 * t)) }
        k.sheet(g)
        let inlet = { (p: V, _: V) -> Double in
            let q = P2(abs(p.y), p.z)
            return min(Shape2D.polygon([P2(0.155, -0.125), P2(0.300, -0.115), P2(0.300, 0.045), P2(0.165, 0.055)], round: 0.045, q),
                       Shape2D.polygon([P2(-0.085, 0.165), P2(0.085, 0.165), P2(0.070, 0.225), P2(-0.070, 0.225)], round: 0.02, P2(p.y, p.z)))
        }
        let cut = k.soup.refined(maxEdge: 0.012).split(inlet)
        var out = MeshKit(white, .skin)
        out.add(cut.outside.painting(navy) { p, _ in stripe(p).navy }.seam(sky, width: 0.026) { p, _ in stripe(p).sky })
        // Rounded lips, dark ducts, and the engine's cooling fins behind them.
        out.use(white, .skin)
        out.reveal(cut.edge, depth: { _, _ in V(-0.012, 0, 0) }, toward: { m in V(0, abs(m.y) > 0.1 ? (m.y > 0 ? 0.23 : -0.23) : 0, abs(m.y) > 0.1 ? -0.035 : 0.195) - m })
        out.use(C(0.02, 0.02, 0.021), .skin, 0.8)
        out.reveal(cut.edge.map { e in CutSegment(a: e.a - V(0.012, 0, 0), b: e.b - V(0.012, 0, 0), na: e.na, nb: e.nb) },
                   depth: { _, _ in V(-0.20, 0, 0) }, toward: { m in V(0, abs(m.y) > 0.1 ? (m.y > 0 ? 0.23 : -0.23) : 0, abs(m.y) > 0.1 ? -0.035 : 0.195) - m })
        for s in [-1.0, 1.0] {
            out.use(C(0.10, 0.10, 0.105), .metal)
            for i in 0..<9 { out.box(V(1.985, s * 0.23, -0.115 + Double(i) * 0.020), V(0.03, 0.085, 0.003), bevel: 0.001) }
            out.use(C(0.02, 0.02, 0.021), .skin, 0.9)
            out.box(V(1.945, s * 0.23, -0.035), V(0.01, 0.10, 0.12))
        }
        out.box(V(1.965, 0, 0.195), V(0.01, 0.11, 0.05))
        out.use(C(0.02, 0.02, 0.021), .skin, 0.9)
        out.lathe(V(2.16, 0, 0), V(1, 0, 0), [P2(0, 0.0), P2(0.02, 0.13)], sides: 40)
        return out.soup
    }

    /// Point and normal on the fuselage side at (x, z); `side` is −1 left, +1 right.
    static func sidePoint(_ x: Double, _ z: Double, side: Double, lift: Double = 0) -> (V, V) {
        func p(_ x: Double, _ z: Double) -> V { V(x, side * halfWidth(x, z), z) }
        let e = 0.004, n = MeshKit.unit(MeshKit.cross(p(x + e, z) - p(x - e, z), p(x, z + e) - p(x, z - e)))
        let out = n.y * side < 0 ? -n : n
        return (p(x, z) + out * lift, out)
    }

    static func text(_ s: String, height: Double, centred: Bool = true) -> [[P2]] {
        let k = height / 6
        var x = centred ? -StrokeFont.width(of: s) * k / 2 : 0, out: [[P2]] = []
        for c in s {
            out += StrokeFont.glyph(c).map { $0.map { P2(x + $0.x * k, $0.y * k) } }
            x += StrokeFont.advance(for: c) * k
        }
        return out
    }

    private static func details() -> TriangleSoup {
        var k = MeshKit(navy, .skin)
        // Registration on both sides, reading forwards on the left and aft on the right.
        for side in [-1.0, 1.0] {
            k.use(navy, .skin)
            k.strokes(text(registration, height: 0.21).map { $0.count > 5 ? MeshKit.rounded($0) : $0 }, width: 0.034, step: 0.02) { q in
                sidePoint(-2.72 + side * q.x, -0.265 - q.y, side: side, lift: 0.0015)
            }
            // Door handle and its recess, hinges, step.
            k.use(gap, .skin, 0.6)
            let h = sidePoint(-0.12, -0.31, side: side)
            k.plate(MeshKit.roundedRect(0.13, 0.045, 0.02), origin: h.0, right: V(1, 0, 0), up: V(0, 0, -1), normal: V(0, side, 0), thickness: 0.002)
            k.use(steel, .metal)
            k.plate(MeshKit.roundedRect(0.10, 0.018, 0.009), origin: h.0 + V(0.005, side * 0.002, 0), right: V(1, 0, 0), up: V(0, 0, -1), normal: V(0, side, 0), thickness: 0.010, bevel: 0.004)
            for z in [-0.30, 0.18] {
                let q = sidePoint(0.632, z, side: side)
                k.cylinder(q.0 + V(0, 0, -0.03), q.0 + V(0, 0, 0.03), 0.008, sides: 10)
            }
            k.use(black, .skin, 0.8)
            k.box(V(0.02, side * 0.70, 0.50), V(0.07, 0.055, 0.006), bevel: 0.004)
            k.use(white, .skin)
            k.sweep(smooth([V(0.02, side * 0.48, 0.40), V(0.02, side * 0.60, 0.47), V(0.02, side * 0.70, 0.495)], 8), sides: 20, flatten: 0.5, up: V(1, 0, 0)) { _ in 0.018 }
        }
        // Exhaust, breather, belly antennas, tail tie-down.
        k.use(C(0.20, 0.17, 0.15), .metal)
        k.sweep(smooth([V(1.42, 0.20, 0.38), V(1.40, 0.20, 0.47), V(1.34, 0.20, 0.55), V(1.25, 0.20, 0.60)], 8), sides: 32, capped: false) { _ in 0.031 }
        k.use(C(0.02, 0.02, 0.02), .skin, 1)
        k.sweep([V(1.34, 0.20, 0.55), V(1.255, 0.20, 0.597)], sides: 16) { _ in 0.028 }
        k.use(white, .skin)
        k.sweep([V(-1.55, 0, 0.32), V(-1.60, 0, 0.42)], sides: 28, flatten: 0.25, up: V(1, 0, 0)) { t in 0.055 - 0.025 * t }
        // Roof: two whip antennas, the GPS dome behind the wing.
        k.sphere(V(-1.02, 0.12, -1.035), 0.05, sides: 24, scale: V(1.3, 1, 0.45))
        k.use(black, .skin)
        for y in [-0.22, 0.22] { k.sweep(smooth([V(-0.98, y, -1.0), V(-1.10, y, -1.18), V(-1.32, y, -1.40)], 8), sides: 12) { t in 0.006 - 0.003 * t } }
        k.use(steel, .metal)
        k.sweep((0...16).map { let a = Double($0) / 16 * 2 * .pi; return V(-4.95 + 0.025 * cos(a), 0, -0.095 + 0.03 * sin(a)) }, sides: 8, capped: false) { _ in 0.005 }
        // Static port and fuel drain.
        for side in [-1.0, 1.0] {
            let q = sidePoint(1.00, 0.14, side: side)
            k.cylinder(q.0 - V(0, side * 0.004, 0), q.0 + V(0, side * 0.002, 0), 0.016, sides: 20, bevel: 0.001)
        }
        return k.soup
    }

    // MARK: Wing

    static func thickness(_ t: Double, _ u: Double) -> Double {
        5 * t * (0.2969 * u.squareRoot() - 0.1260 * u - 0.3516 * u * u + 0.2843 * u * u * u - 0.1030 * u * u * u * u)
    }
    /// Camber line of the four-digit 24xx series.
    static func camber(_ m: Double, _ u: Double) -> Double {
        u < 0.4 ? m / 0.16 * (0.8 * u - u * u) : m / 0.36 * (0.2 + 0.8 * u - u * u)
    }

    /// A lifting surface: leading edge, chord and frame at a span position.
    struct Foil {
        var lead: (Double) -> V, chord: (Double) -> Double, thick: Double, camber: Double
        /// Nose-up angle at a span position, the direction of the upper side and the span direction.
        var twist: (Double) -> Double = { _ in 0 }
        var up: V

        func point(_ s: Double, _ u: Double, _ v: Double) -> V {
            let c = chord(s), i = twist(s)
            let aft = V(-cos(i), 0, 0) + up * -sin(i), n = up * cos(i) + V(-sin(i), 0, 0)
            return lead(s) + aft * (u * c) + n * (v * c)
        }
        func upper(_ u: Double) -> Double { Cessna172.camber(camber, u) + Cessna172.thickness(thick, u) }
        func lower(_ u: Double) -> Double { Cessna172.camber(camber, u) - Cessna172.thickness(thick, u) }

        /// Front part (0 … cut) as an open sheet from the upper cut round the nose to the lower cut, with a dark cove.
        func front(_ k: inout MeshKit, _ spans: [Double], cut: Double, upperCut: Double? = nil, points: Int = 26, cove: C) {
            let uc = upperCut ?? cut
            func ring(_ s: Double) -> [V] {
                var r: [V] = []
                for i in stride(from: points, through: 0, by: -1) { let t = Double(i) / Double(points), u = uc * t * t; r.append(point(s, u, upper(u))) }
                for i in 1...points { let t = Double(i) / Double(points), u = cut * t * t; r.append(point(s, u, lower(u))) }
                return r
            }
            let g = spans.map(ring)
            k.sheet(g)
            for (r, d) in [(g[0], -1.0), (g[g.count - 1], 1.0)] {
                let n = g[g.count - 1][points] - g[0][points]
                k.cap(r, toward: n * d)
            }
            if cut < 0.995 {
                let keep = (k.colour, k.material, k.field)
                k.use(cove, .skin, 0.8)
                for i in 0..<(spans.count - 1) {
                    let m = 0.06
                    let a = [spans[i], spans[i + 1]].map { s in [point(s, uc, upper(uc)), point(s, cut - m, upper(cut - m) - 0.006), point(s, cut - m, lower(cut - m) + 0.006), point(s, cut, lower(cut))] }
                    for j in 0..<3 { k.quad(a[0][j], a[0][j + 1], a[1][j + 1], a[1][j], toward: point(spans[i], 1, 0) - point(spans[i], 0, 0)) }
                }
                k.use(keep.0, keep.1, keep.2)
            }
        }

        /// Movable part from `cut` to the trailing edge with a rounded nose and pressed beads.
        func aft(_ k: inout MeshKit, _ spans: [Double], cut: Double, end: Double = 1, bead: Double = 0, points: Int = 18) {
            let hu = upper(cut), hl = lower(cut), mid = (hu + hl) / 2, half = (hu - hl) / 2
            func ring(_ s: Double) -> [V] {
                let c = chord(s)
                func press(_ u: Double) -> Double {
                    guard bead > 0 else { return 0 }
                    let f = max(0, min(1, (u - cut) / (end - cut))), w = max(0, min(1, (f - 0.18) * 20)) * max(0, min(1, (0.94 - f) * 20))
                    let p = 0.5 + 0.5 * cos(s * 2 * .pi / bead)
                    return -0.0032 / c * w * p * p * p
                }
                var r: [V] = []
                for i in stride(from: points, through: 0, by: -1) { let u = cut + (end - cut) * Double(i) / Double(points); r.append(point(s, u, upper(u) + press(u))) }
                for i in 1..<8 { let a = Double(i) / 8 * .pi; r.append(point(s, cut - half * 0.8 * sin(a), mid + half * cos(a))) }
                for i in 0...points { let u = cut + (end - cut) * Double(i) / Double(points); r.append(point(s, u, lower(u) - press(u))) }
                return r
            }
            let g = spans.map(ring)
            k.sheet(g)
            let n = g[g.count - 1][points] - g[0][points]
            k.cap(g[0], toward: -n); k.cap(g[g.count - 1], toward: n)
        }
    }

    static func wingFoil(side: Double) -> Foil {
        // `s` is the span position |y|. 11.0 m span, 1.63 m chord to 2.5 m, then a taper to 1.13 m.
        Foil(lead: { s in V(0.42 - 0.115 * max(0, s - 2.5) / 2.9, side * s, -0.985 - 0.0303 * (s - 0.55)) },
             chord: { s in 1.63 - 0.50 * max(0, s - 2.5) / 2.9 }, thick: 0.12, camber: 0.02,
             twist: { s in (1.5 - 3.0 * max(0, s - 2.5) / 2.9) * .pi / 180 }, up: V(0, 0, -1))
    }

    static func spans(_ a: Double, _ b: Double, _ step: Double) -> [Double] { rows(a, b, step: step) }

    private static func wing(_ body: inout TriangleSoup, _ parts: inout [MovingPart]) {
        // Centre section over the cabin.
        var k = MeshKit(white, .skin)
        let l = wingFoil(side: -1), r = wingFoil(side: 1)
        for f in [l, r] {
            var w = MeshKit(white, .skin)
            f.front(&w, spans(0, 0.62, 0.15), cut: 1, cove: gap)
            f.front(&w, spans(0.62, 2.60, 0.10), cut: 0.70, upperCut: 0.755, cove: gap)
            f.front(&w, spans(2.60, 2.66, 0.06), cut: 1, cove: gap)
            f.front(&w, spans(2.66, 5.08, 0.10), cut: 0.735, upperCut: 0.755, cove: gap)
            f.front(&w, spans(5.08, 5.36, 0.07), cut: 1, cove: gap)
            var s = w.soup
            // Navy tips, tank and spar seams.
            let side = f.lead(1).y
            for y in [1.55, 3.55] { s = s.seam(C(0.60, 0.60, 0.60), width: 0.003) { p, _ in abs(p.y) - y } }
            s = s.seam(C(0.60, 0.60, 0.60), width: 0.003) { p, n in n.z < 0 && abs(p.y) > 0.62 ? 0.10 - p.x : 1 }
            s = s.painting(navy) { p, _ in 4.86 + (p.x + 0.4) * 0.35 - abs(p.y) }
            s = s.seam(sky, width: 0.035) { p, _ in 4.835 + (p.x + 0.4) * 0.35 - abs(p.y) }
            k.add(s)
            // Tip fairing: the last section shrinks into a drooped, rounded cap.
            var tip = MeshKit(navy, .skin)
            let n = 26
            var g: [[V]] = []
            for j in 0...20 {
                let a = Double(j) / 20 * .pi / 2, out = sin(a), squeeze = max(0.02, cos(a))
                var ring: [V] = []
                for i in stride(from: n, through: -n, by: -1) {
                    let t = Double(abs(i)) / Double(n), u = t * t
                    let c = Cessna172.camber(0.02, u), h = (i >= 0 ? 1.0 : -1.0) * thickness(0.12, u) * squeeze
                    var p = f.point(5.36, u + (0.42 - u) * 0.16 * (1 - squeeze), c * squeeze + h)
                    p.y = (side > 0 ? 1 : -1) * (5.36 + 0.14 * out); p.z += 0.030 * (1 - squeeze)
                    ring.append(p)
                }
                g.append(ring)
            }
            tip.sheet(g)
            k.add(tip.soup)
            let sg = side > 0 ? 1.0 : -1.0
            // Position light, strobe, fuel cap, vent.
            k.use(sg > 0 ? C(0.02, 0.45, 0.12) : C(0.55, 0.02, 0.02), .canopy)
            k.sphere(V(0.235, sg * 5.42, -1.115), 0.032, sides: 20, scale: V(1.5, 1, 0.8))
            k.use(C(0.9, 0.9, 0.9), .metal)
            k.sphere(V(0.225, sg * 5.42, -1.115), 0.015, sides: 12)
            k.use(gap, .skin)
            let capPoint = f.point(1.95, 0.30, f.upper(0.30))
            k.cylinder(capPoint + V(0, 0, 0.004), capPoint - V(0, 0, 0.0015), 0.060, sides: 36, bevel: 0.001)
            k.use(steel, .metal)
            k.cylinder(capPoint + V(0, 0, 0.002), capPoint - V(0, 0, 0.0045), 0.054, sides: 36, bevel: 0.002)
            k.box(capPoint - V(0, 0, 0.0055), V(0.040, 0.007, 0.0025), bevel: 0.002)
            // Struts: streamlined, with cuffs, and the tie-down ring.
            let low = V(0.44, sg * 0.566, 0.340), high = f.point(2.46, 0.27, f.lower(0.27)) + V(0, 0, -0.01)
            k.use(white, .skin)
            k.sweep((0...12).map { low + (high - low) * (Double($0) / 12) }, sides: 40, flatten: 0.36, up: V(1, 0, 0)) { _ in 0.058 }
            for (p, d) in [(low, high - low), (high, low - high)] {
                let u = MeshKit.unit(d)
                k.sweep((0...18).map { p + u * (-0.03 + 0.25 * Double($0) / 18) }, sides: 40, flatten: 0.36, up: V(1, 0, 0)) { t in 0.0580 + 0.036 * pow(1 - t, 2.4) }
            }
            k.use(steel, .metal)
            k.sweep((0...16).map { let a = Double($0) / 16 * 2 * .pi; return high + V(0.10 + 0.022 * cos(a), 0, 0.035 + 0.022 * sin(a)) }, sides: 8, capped: false) { _ in 0.0045 }

            moving(f, side: sg, &parts)
        }
        // Left wing: landing and taxi lights in the leading edge, pitot, stall warning reed.
        for y in [3.08, 3.29] {
            let p = l.point(y, 0.012, 0)
            k.use(C(0.025, 0.025, 0.028), .skin, 0.5)
            k.sphere(p + V(-0.030, 0, 0), 0.066, sides: 28, scale: V(0.55, 1.45, 0.80))
            k.use(C(0.85, 0.86, 0.88), .metal)
            k.sphere(p + V(-0.016, 0, 0), 0.042, sides: 24, scale: V(0.60, 1, 1))
            k.use(glassTint, .canopy)
            k.sphere(p + V(-0.024, 0, 0), 0.071, sides: 28, scale: V(0.60, 1.48, 0.84))
        }
        k.use(steel, .metal)
        let pit = l.point(3.70, 0.22, l.lower(0.22))
        k.use(white, .skin); k.sweep(smooth([pit + V(0, 0, -0.01), pit + V(0.01, 0, 0.09), pit + V(0.03, 0, 0.12)], 8), sides: 24, flatten: 0.4) { _ in 0.018 }
        k.use(steel, .metal); k.cylinder(pit + V(0.02, 0, 0.12), pit + V(0.17, 0, 0.12), 0.011, sides: 14)
        k.use(black, .skin); let reed = l.point(1.05, 0, 0); k.box(reed + V(-0.002, 0, 0.012), V(0.006, 0.045, 0.012), bevel: 0.003)
        body.append(k.soup)
    }

    private static func moving(_ f: Foil, side: Double, _ parts: inout [MovingPart]) {
        // Single-slotted flap: it runs aft on its track, then swings down.
        var flap = MeshKit(white, .skin)
        f.aft(&flap, spans(0.635, 2.59, 0.0125), cut: 0.715, bead: 0.10)
        let a = f.point(0.635, 0.74, f.lower(0.74) - 0.05), b = f.point(2.59, 0.74, f.lower(0.74) - 0.05)
        var axis = MeshKit.unit(b - a); if axis.y < 0 { axis = -axis }
        let d = Double.pi / 180
        parts.append(MovingPart(name: side < 0 ? "Left flap" : "Right flap", mesh: flap.soup, joints: [
            RigJoint(.rotate, .flap, pivot: a, axis: axis, keys: [P2(0, 0), P2(30 * d, 30 * d)]),
            RigJoint(.slide, .flap, axis: V(-1, 0, 0.06), keys: [P2(0, 0), P2(10 * d, 0.10), P2(20 * d, 0.15), P2(30 * d, 0.17)]),
        ]))
        var ail = MeshKit(white, .skin)
        f.aft(&ail, spans(2.675, 5.07, 0.0125), cut: 0.76, bead: 0.10)
        var skin = ail.soup.painting(navy) { p, _ in 4.86 + (p.x + 0.4) * 0.35 - abs(p.y) }
        skin = skin.seam(sky, width: 0.035) { p, _ in 4.835 + (p.x + 0.4) * 0.35 - abs(p.y) }
        let e = f.point(2.675, 0.765, f.upper(0.765) - 0.004), g = f.point(5.07, 0.765, f.upper(0.765) - 0.004)
        var hinge = MeshKit.unit(g - e); if hinge.y < 0 { hinge = -hinge }
        parts.append(MovingPart(name: side < 0 ? "Left aileron" : "Right aileron", mesh: skin,
                                joints: [RigJoint(.rotate, side < 0 ? .leftAileron : .rightAileron, pivot: e, axis: hinge)]))
    }

    // MARK: Tail

    private static func tail(_ body: inout TriangleSoup, _ parts: inout [MovingPart]) {
        var k = MeshKit(white, .skin)
        // Tailplane: 3.45 m span, 1.18 m to 0.80 m chord.
        for side in [-1.0, 1.0] {
            let f = Foil(lead: { s in V(-4.33 - 0.235 * s / 1.725, side * s, -0.315) }, chord: { s in 1.18 - 0.36 * s / 1.725 }, thick: 0.095, camber: 0, up: V(0, 0, -1))
            var w = MeshKit(white, .skin)
            f.front(&w, spans(0, 1.48, 0.09), cut: 0.575, cove: gap)
            f.front(&w, spans(1.48, 1.70, 0.05), cut: 0.40, cove: gap)
            k.add(w.soup)
            k.use(white, .skin); k.sphere(f.point(1.70, 0.21, 0), 0.19, sides: 24, scale: V(1, 0.13, 0.19))
            // Elevator with the balance horn at the tip; the trim tab is on the right one.
            var e = MeshKit(white, .skin)
            let hinge = 0.60
            if side < 0 { f.aft(&e, spans(0.07, 1.48, 0.0125), cut: hinge, bead: 0.10) }
            else {
                f.aft(&e, spans(0.07, 0.40, 0.0125), cut: hinge, bead: 0.10)
                f.aft(&e, spans(0.40, 1.22, 0.0125), cut: hinge, end: 0.855, bead: 0.10)
                f.aft(&e, spans(1.22, 1.48, 0.0125), cut: hinge, bead: 0.10)
            }
            f.aft(&e, spans(1.495, 1.725, 0.04), cut: 0.43)
            // Upper and lower thickness at the hinge are equal, so the axis is on the chord line.
            let p = V(-4.33 - 0.61 * 1.10, 0, -0.315)
            let h = RigJoint(.rotate, .elevator, pivot: p, axis: V(0, 1, 0))
            parts.append(MovingPart(name: side < 0 ? "Left elevator" : "Right elevator", mesh: e.soup, joints: [h]))
            if side > 0 {
                var t = MeshKit(white, .skin)
                f.aft(&t, spans(0.405, 1.215, 0.02), cut: 0.865, points: 8)
                let a = f.point(0.405, 0.865, 0), b = f.point(1.215, 0.865, 0)
                parts.append(MovingPart(name: "Trim tab", mesh: t.soup, joints: [
                    RigJoint(.rotate, .trim, pivot: a, axis: b - a, keys: [P2(-1, -22 * .pi / 180), P2(0, 0), P2(1, 19 * .pi / 180)]), h]))
            }
        }
        // Fin: swept, with a dorsal fillet; `s` runs up from the tailcone.
        let fin = Foil(lead: { s in V(-4.16 - 0.80 * s, 0, -0.40 - 1.055 * s) }, chord: { s in 1.44 - 0.70 * s }, thick: 0.10, camber: 0, up: V(0, 1, 0))
        var v = MeshKit(white, .skin)
        fin.front(&v, spans(0, 0.84, 0.06), cut: 0.60, cove: gap)
        fin.front(&v, spans(0.84, 1, 0.04), cut: 0.36, cove: gap)
        // Dorsal fillet from the cabin's rear slope up to the leading edge.
        v.sheet((0...14).map { i in
            let t = Double(i) / 14, x = -2.95 - 1.45 * t, top = -0.572 - 0.150 * t, base = section(x).top + 0.03
            let w = 0.012 + 0.045 * t
            return (0...8).map { j in let a = Double(j) / 8 * .pi; return V(x, w * cos(a), base + (top - base) * pow(sin(a), 0.7)) }
        })
        // Tip cap.
        let tipLead = fin.point(1, 0, 0)
        v.sphere(tipLead + V(-0.14, 0, 0.0), 0.14, sides: 24, scale: V(1, 0.25, 0.22))
        var finSkin = v.soup
        let top = { (p: V, _: V) in p.z + 0.98 - 0.55 * (p.x + 5.0) }       // a band sweeping up and aft
        func band(_ s: TriangleSoup) -> TriangleSoup {
            s.painting(navy) { p, n in max(top(p, n), -(top(p, n) + 0.34)) }.seam(sky, width: 0.035) { p, n in top(p, n) + 0.42 }
        }
        finSkin = band(finSkin)
        k.add(finSkin)
        // Rudder with its horn balance, down to the tail light.
        var r = MeshKit(white, .skin)
        let rf = Foil(lead: fin.lead, chord: fin.chord, thick: 0.10, camber: 0, up: V(0, 1, 0))
        rf.aft(&r, spans(-0.235, 0.835, 0.012), cut: 0.625, bead: 0.0)
        rf.aft(&r, spans(0.845, 1.0, 0.04), cut: 0.385)
        r.sphere(fin.point(1, 0.70, 0), 0.215, sides: 24, scale: V(1, 0.13, 0.14))
        var rudder = MeshKit(white, .skin); rudder.add(band(r.soup))
        rudder.use(C(0.85, 0.85, 0.85), .canopy); rudder.sphere(fin.point(-0.16, 0.995, 0), 0.028, sides: 16)
        let lo = fin.point(-0.235, 0.625, 0), hi = fin.point(0.835, 0.625, 0)
        // Positive swings the trailing edge right; the hinge leans with the fin.
        parts.append(MovingPart(name: "Rudder", mesh: rudder.soup, joints: [RigJoint(.rotate, .rudder, pivot: lo, axis: hi - lo)]))
        // Beacon on the fin.
        k.use(black, .skin); k.cylinder(tipLead + V(-0.34, 0, 0.0), tipLead + V(-0.34, 0, -0.035), 0.032, sides: 24)
        k.use(C(0.55, 0.02, 0.02), .canopy); k.sphere(tipLead + V(-0.34, 0, -0.045), 0.034, sides: 24, scale: V(1, 1, 1.2))
        body.append(k.soup)
    }

    // MARK: Gear

    static let wheelRadius = 0.218, noseWheelRadius = 0.178
    static let mainHub = V(-0.39, 1.27, 1.25 - wheelRadius), noseHub = V(1.27, 0, 1.25 - noseWheelRadius)

    static func wheel(_ hub: V, _ r: Double, width w: Double) -> TriangleSoup {
        var k = MeshKit(rubber, .skin, 0.85)
        let y = V(0, 1, 0), o = hub - y * (w / 2)
        // Tyre with a rounded shoulder and tread grooves.
        var p = [P2(0.012, r * 0.52), P2(0.0, r * 0.62), P2(0.0, r * 0.80), P2(w * 0.10, r * 0.945), P2(w * 0.24, r * 0.995)]
        for g in [0.36, 0.50, 0.64] { p += [P2(w * (g - 0.022), r), P2(w * (g - 0.018), r * 0.965), P2(w * (g + 0.018), r * 0.965), P2(w * (g + 0.022), r)] }
        p += [P2(w * 0.76, r * 0.995), P2(w * 0.90, r * 0.945), P2(w, r * 0.80), P2(w, r * 0.62), P2(w - 0.012, r * 0.52)]
        k.lathe(o, y, p, sides: 56)
        k.use(C(0.62, 0.63, 0.64), .metal)
        for s in [-1.0, 1.0] {
            let c = hub + y * (s * w * 0.40)
            k.lathe(c - y * (s * 0.03), y * s, [P2(0.03, 0), P2(0.045, r * 0.13), P2(0.030, r * 0.17), P2(0.012, r * 0.42), P2(0.030, r * 0.53)], sides: 36)
            for i in 0..<6 { let a = Double(i) / 6 * 2 * .pi; k.cylinder(c + V(cos(a), 0, sin(a)) * (r * 0.30), c + V(cos(a) * r * 0.30, s * 0.012, sin(a) * r * 0.30), 0.007, sides: 6) }
        }
        return k.soup
    }

    /// Speed fairing: a teardrop shell, open at the bottom so the tyre shows.
    private static func fairing(_ hub: V, _ r: Double, length: Double, half: Double) -> TriangleSoup {
        var k = MeshKit(white, .skin)
        let n = 52
        let g: [[V]] = (0...n).map { i in
            let t = Double(i) / Double(n), u = t * t * (1.6 - 0.6 * t)
            let shape = pow(max(0, sin(.pi * pow(min(1, u), 0.62))), 0.62)
            let x = hub.x + r * 1.42 - length * u, z = hub.z - r * 0.10 - 0.05 * u
            return (0...56).map { j in
                let a = Double(j) / 56 * 2 * .pi
                return V(x, hub.y + half * shape * cos(a) * pow(abs(cos(a)), -0.15), z + r * 1.10 * shape * sin(a))
            }
        }
        k.sheet(g)
        let open = k.soup.refined(maxEdge: 0.02) { $0.z > hub.z + r * 0.3 }.split { p, _ in hub.z + r * 0.42 - p.z }
        var out = MeshKit(white, .skin)
        out.add(open.outside.painting(navy) { p, _ in abs(p.z - hub.z + r * 0.12) - 0.030 })
        out.use(gap, .skin, 0.9)
        out.reveal(open.edge, depth: { _, _ in V(0, 0, -0.05) }, toward: { m in V(hub.x, hub.y, m.z) - m })
        return out.soup
    }

    private static func gear(_ body: inout TriangleSoup, _ parts: inout [MovingPart]) {
        for side in [-1.0, 1.0] {
            let hub = V(mainHub.x, side * mainHub.y, mainHub.z), leg = side < 0 ? 1 : 2
            // Tubular spring leg in its fairing, with a cuff at the belly.
            var k = MeshKit(white, .skin)
            let root = V(-0.36, side * 0.40, 0.40), foot = hub + V(0.01, -side * 0.095, -0.015)
            let path = (0...32).map { i -> V in
                let t = Double(i) / 32
                return root + (foot - root) * t + V(0, 0, -0.055 * sin(.pi * t))
            }
            k.sweep(path, sides: 36, flatten: 0.48, up: V(1, 0, 0)) { t in 0.066 - 0.020 * t }
            k.sweep(Array(path[1...14]), sides: 48, flatten: 0.48, up: V(1, 0, 0)) { t in 0.0573 + 0.090 * pow(1 - t, 2.4) }
            k.use(C(0.20, 0.20, 0.21), .metal)
            k.cylinder(foot, hub + V(0, side * 0.05, 0), 0.022, sides: 20)
            // Brake disc and caliper.
            k.cylinder(hub - V(0, side * 0.078, 0), hub - V(0, side * 0.070, 0), 0.088, sides: 40, bevel: 0.001)
            k.box(hub + V(-0.075, -side * 0.078, 0.01), V(0.028, 0.020, 0.040), bevel: 0.006)
            // The spring leg bends as the wheel comes up; it swings about its root.
            let arm = abs(hub.y) - abs(root.y)
            let bend = RigJoint(.rotate, .strut(leg), pivot: root, axis: V(-side, 0, 0), gain: 1 / arm)
            parts.append(MovingPart(name: side < 0 ? "Left main leg" : "Right main leg", mesh: k.soup, joints: [bend]))
            parts.append(MovingPart(name: side < 0 ? "Left fairing" : "Right fairing", mesh: fairing(hub, wheelRadius, length: 0.94, half: 0.108), joints: [bend]))
            parts.append(MovingPart(name: side < 0 ? "Left wheel" : "Right wheel", mesh: wheel(hub, wheelRadius, width: 0.155),
                                    joints: [RigJoint(.rotate, .wheelSpin, pivot: hub, axis: V(0, -1, 0)), bend]))
        }
        // Nose: oleo with torque links, fork, wheel and fairing.
        var fixed = MeshKit(C(0.70, 0.70, 0.70), .skin)
        let top = V(1.31, 0, 0.36), bottom = V(1.275, 0, 0.80), hub = noseHub
        fixed.cylinder(top, top + (bottom - top) * 0.72, 0.040, sides: 28)
        fixed.use(white, .skin)
        fixed.sweep([V(1.305, 0, 0.42), V(1.30, 0, 0.47)], sides: 28) { t in 0.075 - 0.028 * t }
        body.append(fixed.soup)
        var low = MeshKit(C(0.80, 0.81, 0.82), .metal)
        low.cylinder(top + (bottom - top) * 0.45, bottom, 0.030, sides: 28)
        low.use(white, .skin)
        low.box(bottom + V(0, 0, 0.012), V(0.045, 0.085, 0.022), bevel: 0.010)
        for s in [-1.0, 1.0] { low.sweep(smooth([bottom + V(0, s * 0.082, 0.01), hub + V(0.01, s * 0.086, -0.10), hub + V(0, s * 0.086, 0)], 8), sides: 28, flatten: 0.45) { _ in 0.030 } }
        low.use(steel, .metal)
        low.cylinder(hub - V(0, 0.10, 0), hub + V(0, 0.10, 0), 0.012, sides: 16)
        let pivot = top, axis = MeshKit.unit(top - bottom)
        // Positive steering turns the nose wheel right, seen from above.
        let steer = RigJoint(.rotate, .noseSteer, pivot: pivot, axis: -axis), rise = RigJoint(.slide, .strut(0), axis: axis)
        parts.append(MovingPart(name: "Nose fork", mesh: low.soup, joints: [steer, rise]))
        parts.append(MovingPart(name: "Nose fairing", mesh: fairing(hub, noseWheelRadius, length: 0.84, half: 0.095), joints: [steer, rise]))
        parts.append(MovingPart(name: "Nose wheel", mesh: wheel(hub, noseWheelRadius, width: 0.125),
                                joints: [RigJoint(.rotate, .wheelSpin, pivot: hub, axis: V(0, -1, 0), gain: wheelRadius / noseWheelRadius), steer, rise]))
        var link = MeshKit(C(0.30, 0.30, 0.31), .metal)
        let up = top + (bottom - top) * 0.66
        for s in [-1.0, 1.0] { link.tube(up + V(-0.035, s * 0.028, 0), V(1.165, s * 0.008, 0.72), 0.008, sides: 10); link.tube(V(1.165, s * 0.008, 0.72), bottom + V(-0.03, s * 0.028, 0), 0.008, sides: 10) }
        parts.append(MovingPart(name: "Torque link", mesh: link.soup, joints: [steer]))
    }

    // MARK: Propeller

    static let propCentre = V(2.255, 0, 0), propRadius = 0.965

    private static func propeller(_ parts: inout [MovingPart]) {
        let spin = RigJoint(.rotate, .propeller(0), pivot: propCentre, axis: V(1, 0, 0))
        var hub = MeshKit(white, .skin)
        let back = V(2.185, 0, 0)
        hub.lathe(back, V(1, 0, 0), [P2(0, 0), P2(0, 0.150), P2(0.020, 0.153)] + (0...14).map { i in
            let t = Double(i) / 14; return P2(0.020 + 0.235 * t, 0.153 * pow(max(0, 1 - pow(t, 1.9)), 0.62))
        }, sides: 96)
        var spinner = hub.soup.painting(navy) { p, _ in max(p.x - 2.262, 2.232 - p.x) }
        spinner = spinner.painting(gap) { p, _ in max(p.x - 2.2075, 2.205 - p.x) }
        parts.append(MovingPart(name: "Spinner", mesh: spinner, joints: [spin]))
        var k = MeshKit(C(0.55, 0.56, 0.57), .metal)
        for s in [1.0, -1.0] {
            // Sections from the hub to the tip: chord and blade angle (seen from the front, clockwise from the seat).
            let n = 28
            var g: [[V]] = []
            for i in 0...n {
                let t = Double(i) / Double(n), r = 0.10 + (propRadius - 0.10) * t
                let chord = (0.075 + 0.080 * sin(min(1, t / 0.45) * .pi / 2) - 0.045 * pow(t, 2.2)) * (t > 0.94 ? max(0.12, (1 - pow((t - 0.94) / 0.06, 2.4)).squareRoot()) : 1)
                let thick = 0.034 * pow(1 - t, 1.6) + 0.0075
                let pitch = atan2(1.35 / (2 * .pi), r)                 // about 53 inches of pitch
                g.append((0...20).map { j in
                    let a = Double(j) / 20 * 2 * .pi, u = cos(a) * chord / 2, w = sin(a) * thick / 2 * (sin(a) > 0 ? 1.25 : 0.55)
                    // Blade along ±z; the leading edge moves toward +y at the top (clockwise from the cockpit).
                    return V(propCentre.x + w * cos(pitch) + u * sin(pitch), s * (u * cos(pitch) - w * sin(pitch)), -s * r)
                })
            }
            k.sheet(g)
        }
        var blades = k.soup.painting(black, material: .skin, field: 0.7) { _, n in n.x + 0.05 }     // matt black faces the pilot
        blades = blades.painting(C(0.62, 0.45, 0.03), material: .skin) { p, _ in max(0.895 - abs(p.z), abs(p.z) - 0.935) }
        parts.append(MovingPart(name: "Propeller blades", mesh: blades, joints: [spin], visibility: RigVisibility(.propellerBlur(0), max: 0.6)))
    }
}
