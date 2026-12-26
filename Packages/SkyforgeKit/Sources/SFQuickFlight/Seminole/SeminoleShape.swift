// SKYFORGE — Apache-2.0
// The Seminole's outside shape as functions: fuselage and nacelle sections, wing and tail aerofoils, window outlines.
// The skin, the cabin lining behind it and the instrument panel all read the same functions, so they fit together.
//
// Overall span, length, height, wing area and propeller diameter are the published ones (see `Seminole`). Sections,
// wheelbase, track and tail span are estimates by eye and are not surveyed.
import Foundation

enum SeminoleShape {
    typealias V = SIMD3<Double>
    typealias P2 = SIMD2<Double>

    static let groundZ = 1.12
    static let engineY = 1.68, hubZ = -0.02, hubX = 1.50, propellerRadius = 0.94

    // MARK: Helpers

    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
    static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

    /// Monotone cubic through keys sorted by falling x; never overshoots a key.
    static func curve(_ k: [P2], _ x: Double) -> Double {
        if x >= k[0].x { return k[0].y }
        if x <= k[k.count - 1].x { return k[k.count - 1].y }
        var i = 0
        while i < k.count - 2 && x < k[i + 1].x { i += 1 }
        func slope(_ j: Int) -> Double { (k[j + 1].y - k[j].y) / (k[j + 1].x - k[j].x) }
        func tangent(_ j: Int) -> Double {
            if j == 0 { return slope(0) }
            if j == k.count - 1 { return slope(j - 1) }
            let a = slope(j - 1), b = slope(j)
            return a * b <= 0 ? 0 : 2 * a * b / (a + b)
        }
        let a = k[i], b = k[i + 1], h = b.x - a.x, t = (x - a.x) / h, t2 = t * t, t3 = t2 * t
        return (2 * t3 - 3 * t2 + 1) * a.y + (t3 - 2 * t2 + t) * h * tangent(i) + (3 * t2 - 2 * t3) * b.y + (t3 - t2) * h * tangent(i + 1)
    }

    /// Signed distance to a polygon with corners rounded by `r` (negative inside). The polygon is the outline before rounding out.
    static func polygon(_ p: P2, _ v: [P2], round r: Double = 0) -> Double {
        var d = Double.infinity, inside = false, j = v.count - 1
        for i in v.indices {
            let e = v[j] - v[i], w = p - v[i]
            let b = w - e * min(1, max(0, (w * e).sum() / (e * e).sum()))
            d = min(d, (b * b).sum())
            if (v[i].y > p.y) != (v[j].y > p.y), p.x < (v[j].x - v[i].x) * (p.y - v[i].y) / (v[j].y - v[i].y) + v[i].x { inside.toggle() }
            j = i
        }
        return (inside ? -1 : 1) * d.squareRoot() - r
    }
    static func box(_ p: P2, _ c: P2, _ half: P2, round r: Double) -> Double {
        let q = P2(abs(p.x - c.x) - half.x + r, abs(p.y - c.y) - half.y + r), o = P2(max(q.x, 0), max(q.y, 0))
        return (o * o).sum().squareRoot() + min(max(q.x, q.y), 0) - r
    }
    static func segment(_ p: P2, _ a: P2, _ b: P2) -> Double {
        let e = b - a, w = p - a, l = (e * e).sum()
        let q = w - e * (l > 0 ? min(1, max(0, (w * e).sum() / l)) : 0)
        return (q * q).sum().squareRoot()
    }

    // MARK: Bodies

    struct Section { var w: Double, top: Double, bot: Double, n: Double, line: Double }

    private static func column(_ k: [[Double]], _ i: Int) -> [P2] { k.map { P2($0[0], $0[i]) } }

    // x, half width, top, bottom, exponent, waterline (height of the widest point).
    private static let bodyKeys: [[Double]] = [
        [2.80, 0.24, -0.20, 0.235, 2.2, 0.03], [2.45, 0.345, -0.283, 0.285, 2.4, 0.02], [2.05, 0.430, -0.365, 0.330, 2.7, -0.01],
        [1.60, 0.500, -0.420, 0.360, 3.0, -0.02], [1.25, 0.535, -0.450, 0.375, 3.1, -0.03], [1.12, 0.543, -0.478, 0.380, 3.1, -0.04],
        [0.80, 0.555, -0.655, 0.382, 3.0, -0.07], [0.50, 0.560, -0.790, 0.382, 3.0, -0.09], [0.20, 0.560, -0.832, 0.380, 3.0, -0.10],
        [-0.30, 0.560, -0.840, 0.375, 3.0, -0.10], [-0.80, 0.553, -0.822, 0.365, 3.0, -0.11], [-1.30, 0.530, -0.765, 0.340, 2.9, -0.12],
        [-1.90, 0.460, -0.660, 0.280, 2.7, -0.14], [-2.80, 0.330, -0.530, 0.140, 2.4, -0.17], [-3.80, 0.205, -0.440, -0.030, 2.2, -0.22],
        [-4.80, 0.105, -0.385, -0.180, 2.0, -0.27], [-5.40, 0.045, -0.360, -0.270, 2.0, -0.31], [-5.55, 0.020, -0.345, -0.295, 2.0, -0.32]]
    private static let bodyColumns = (1...5).map { column(bodyKeys, $0) }
    static let noseX = 2.78, tailX = -5.55

    static func body(_ x: Double) -> Section {
        let c = bodyColumns.map { curve($0, x) }
        var s = Section(w: c[0], top: c[1], bot: c[2], n: c[3], line: c[4])
        // The nose closes in a full, rounded tip.
        let k = max(0, (x - 2.15) / (noseX - 2.15))
        if k > 0 {
            let r = pow(max(0, 1 - pow(min(k, 1), 2.3)), 1 / 2.0), z = mix(s.line, 0.06, k)
            s.w *= r; s.top = z + (s.top - z) * r; s.bot = z + (s.bot - z) * r; s.line = z
        }
        return s
    }

    // Relative to the engine's own centre plane.
    private static let nacelleKeys: [[Double]] = [
        [1.44, 0.262, -0.235, 0.235, 2.7, 0.00], [1.25, 0.285, -0.268, 0.290, 2.8, 0.01], [0.95, 0.300, -0.290, 0.335, 2.9, 0.02],
        [0.55, 0.302, -0.292, 0.350, 2.9, 0.03], [0.15, 0.290, -0.262, 0.345, 2.8, 0.04], [-0.30, 0.255, -0.195, 0.315, 2.6, 0.07],
        [-0.75, 0.185, -0.100, 0.265, 2.4, 0.09], [-1.10, 0.105, -0.010, 0.205, 2.2, 0.10], [-1.42, 0.012, 0.085, 0.115, 2.0, 0.10]]
    private static let nacelleColumns = (1...5).map { column(nacelleKeys, $0) }
    static let nacelleFront = 1.44, nacelleAft = -1.42
    static func nacelle(_ x: Double) -> Section {
        let c = nacelleColumns.map { curve($0, x) }
        return Section(w: c[0], top: c[1], bot: c[2], n: c[3], line: c[4])
    }

    /// Points round a section. `grow` moves the outline out (or in when negative).
    static func ring(_ s: Section, x: Double, centreY: Double = 0, count: Int, grow: Double = 0) -> [V] {
        (0..<count).map { i in point(s, x: x, angle: Double(i) / Double(count) * 2 * .pi, centreY: centreY, grow: grow) }
    }
    static func point(_ s: Section, x: Double, angle a: Double, centreY: Double = 0, grow: Double = 0) -> V {
        let c = cos(a), q = sin(a), e = 2 / s.n
        let h = q >= 0 ? s.bot - s.line : s.line - s.top
        return V(x, centreY + max(0, s.w + grow) * (c >= 0 ? 1 : -1) * pow(abs(c), e), s.line + max(0, h + grow) * (q >= 0 ? 1 : -1) * pow(abs(q), e))
    }
    /// Half width of the body at a height.
    static func halfWidth(_ x: Double, z: Double, grow: Double = 0) -> Double {
        let s = body(x), h = max(1e-6, (z >= s.line ? s.bot - s.line : s.line - s.top) + grow)
        return max(0, s.w + grow) * pow(max(0, 1 - pow(min(1, abs(z - s.line) / h), s.n)), 1 / s.n)
    }

    // MARK: Windows (side view outlines, both sides alike)

    static let windscreen: [P2] = [P2(1.150, -0.505), P2(0.905, -0.440), P2(0.545, -0.745), P2(0.520, -1.0), P2(1.150, -1.0)]
    static let sideWindows: [[P2]] = [
        [P2(0.800, -0.405), P2(0.755, -0.440), P2(0.475, -0.675), P2(0.075, -0.695), P2(0.075, -0.405)],
        [P2(-0.055, -0.405), P2(-0.055, -0.695), P2(-0.735, -0.680), P2(-0.735, -0.405)],
        [P2(-0.865, -0.405), P2(-0.865, -0.668), P2(-1.130, -0.632), P2(-1.420, -0.405)]]
    static let windowRound = 0.030

    /// Distance to the nearest window outline (negative inside). `grow` widens the openings.
    static func windows(_ p: V, grow: Double = 0) -> Double {
        let q = P2(p.x, p.z)
        // A post down the middle of the windscreen.
        var d = max(polygon(q, windscreen, round: 0.012), 0.020 - abs(p.y))
        if p.x < 0.95 { for w in sideWindows { d = min(d, polygon(q, w, round: windowRound)) } }
        return d - grow
    }

    // MARK: Aerofoils

    // NACA 65-015 half thickness (chords), rounded from the tables in Abbott and von Doenhoff, Theory of Wing Sections.
    private static let thickness: [P2] = [
        P2(1.0, 0), P2(0.95, 0.00690), P2(0.90, 0.01641), P2(0.85, 0.02691), P2(0.80, 0.03766), P2(0.75, 0.04797), P2(0.70, 0.05750),
        P2(0.65, 0.06594), P2(0.60, 0.07289), P2(0.55, 0.07802), P2(0.50, 0.07960), P2(0.45, 0.07985), P2(0.40, 0.07930),
        P2(0.35, 0.07722), P2(0.30, 0.07400), P2(0.25, 0.06860), P2(0.20, 0.06160), P2(0.15, 0.05290), P2(0.10, 0.04190), P2(0.075, 0.03560),
        P2(0.05, 0.02860), P2(0.025, 0.02010), P2(0.0125, 0.01450), P2(0.0075, 0.01180), P2(0.005, 0.00990), P2(0, 0)]
    /// Half thickness of the 15 % section at `u` (0 leading … 1 trailing edge). Rounded like a square root at the nose.
    static func wingHalfThickness(_ u: Double) -> Double {
        if u < 0.0125 { return 0.01450 * (max(0, u) / 0.0125).squareRoot() }
        return max(0.0012, curve(thickness, u))
    }
    /// Uniform-load (a = 1) camber line for a design lift coefficient of 0.4.
    static func wingCamber(_ u: Double) -> Double {
        let x = min(1 - 1e-6, max(1e-6, u))
        return -0.4 / (4 * .pi) * ((1 - x) * log(1 - x) + x * log(x))
    }
    static func symmetric(_ u: Double, _ t: Double) -> Double {
        let x = min(1, max(0, u))
        return max(0.0010, 5 * t * (0.2969 * x.squareRoot() - 0.1260 * x - 0.3516 * x * x + 0.2843 * x * x * x - 0.1036 * x * x * x * x))
    }

    // MARK: Wing

    static let semiSpan = 5.875, rootY = 0.40
    struct Station { var lead: Double, chord: Double, z: Double, twist: Double, thick: Double }
    static func wing(_ y: Double) -> Station {
        let a = abs(y)
        var chord = a < 2.1 ? 1.60 : mix(1.60, 1.07, (a - 2.1) / (semiSpan - 2.1))
        var lead = 0.295 - max(0, a - 2.1) * 0.052
        // The root glove runs forward into the fuselage.
        let g = 1 - smooth(0.45, 1.25, a)
        lead += 0.26 * g; chord += 0.26 * g
        var thick = 1.0 - 0.18 * g
        // Rounded tip.
        let k = max(0, (a - 5.60) / (semiSpan - 5.60))
        if k > 0 {
            let r = max(0, 1 - k * k).squareRoot(), c = chord
            chord = c * mix(0.55, 1, r); lead -= c * 0.30 * (1 - r)
            thick *= max(0.02, r) * c / chord
        }
        return Station(lead: lead, chord: chord, z: 0.255 - (a - 0.55) * tan(7 * .pi / 180), twist: -3 * .pi / 180 * max(0, (a - 0.55) / (semiSpan - 0.55)) + 2 * .pi / 180, thick: thick)
    }
    /// A point of the wing: `u` along the chord, `side` −1 upper, +1 lower, 0 the camber line. `h` lifts it off the skin.
    static func wingPoint(_ y: Double, _ u: Double, side: Double, lift h: Double = 0) -> V {
        let s = wing(y)
        let z = -wingCamber(u) * s.chord + side * (wingHalfThickness(u) * s.chord * s.thick + h)
        let x = (0.3 - u) * s.chord, c = cos(s.twist), q = sin(s.twist)
        return V(s.lead - 0.3 * s.chord + x * c + z * q, y, s.z + z * c - x * q)
    }

    // MARK: Fin and tailplane

    static let stabilatorZ = -1.445, stabilatorPivotX = -5.115, stabilatorSpan = 1.72
    /// Fin leading and trailing edge at a height.
    static func fin(_ z: Double) -> (lead: Double, trail: Double) {
        let k = (z + 0.30) / (-1.40 + 0.30)
        // A small dorsal fillet at the foot.
        let fillet = 0.50 * pow(max(0, 1 - k / 0.30), 2)
        return (mix(-4.06, -4.80, k) + fillet, mix(-5.52, -5.66, k))
    }
    static let rudderHinge = 0.63
}
