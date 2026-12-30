// SKYFORGE — Apache-2.0
// The SF.260's outside: skin, glazing and paint cut into the geometry, and every moving part on its hinge.
// The colours follow the Italian Air Force's MM55121: light grey, a black fin, spine and lower cowling, and black tip
// tanks with an orange band. The unit badge is a plain shield, not a copy of the real one.
import Foundation
import SFFlightModel
import SFInstruments
import SFPreview

enum SF260Paint {
    typealias C = SIMD3<Float>
    static let grey = C(0.490, 0.502, 0.462), black = C(0.020, 0.020, 0.021), orange = C(0.80, 0.150, 0.008)
    static let seam = C(0.17, 0.17, 0.165), rubber = C(0.016, 0.016, 0.017), glass = C(0.03, 0.045, 0.05)
    static let steel = C(0.42, 0.42, 0.44), aluminium = C(0.60, 0.60, 0.62), chrome = C(0.74, 0.74, 0.76)
    static let zinc = C(0.30, 0.33, 0.17), white = C(0.80, 0.80, 0.78), leg = C(0.38, 0.40, 0.40)
    static let red = C(0.62, 0.015, 0.018), green = C(0.0, 0.27, 0.075), blue = C(0.012, 0.045, 0.26), gold = C(0.60, 0.37, 0.11), sky = C(0.20, 0.52, 0.66)
    static let clear = C(0.85, 0.85, 0.82), navGreen = C(0.01, 0.42, 0.08), blade = C(0.022, 0.022, 0.023), bladeTip = C(0.76, 0.50, 0.03)
}

enum SF260Exterior {
    typealias V = SIMD3<Double>
    typealias P2 = SIMD2<Double>
    typealias S = SF260Shape
    typealias T = SeminoleShape
    typealias X = SeminoleExterior
    typealias P = SF260Paint

    struct Build { var body = MeshKit(); var parts: [MovingPart] = [] }

    static func build() -> Build {
        var b = Build()
        fuselage(&b)
        wing(&b)
        tail(&b)
        gear(&b)
        propeller(&b)
        details(&b.body)
        b.body.soup = worn(b.body.soup)
        for i in b.parts.indices { b.parts[i].mesh = worn(b.parts[i].mesh) }
        return b
    }

    /// The canopy rides back on its rails, a little uphill over the spine.
    static let canopyJoint = RigJoint(.slide, .switch("canopy"), axis: V(-1, 0, -0.055), keys: [P2(0, 0), P2(1, 0.86)])

    // MARK: Rivets and wear

    /// A panel joint with a row of flush rivets on each side of it.
    private static func seam(_ k: inout MeshKit, _ path: [(p: V, n: V)], width: Double = 0.0032, colour: SIMD3<Float>? = nil) {
        if let colour { X.seam(&k, path, width: width, colour: colour); return }
        X.seam(&k, path)
        let pitch = 0.026
        k.use(P.grey * 0.80, .skin, 0.35)
        var left = pitch / 2
        for i in 1..<path.count {
            let a = path[i - 1], b = path[i], d = b.p - a.p, l = MeshKit.length(d)
            guard l > 1e-6 else { continue }
            let t = d / l
            while left < l {
                let n = MeshKit.unit(a.n + (b.n - a.n) * (left / l)), side = MeshKit.unit(MeshKit.cross(n, t)), c = a.p + t * left + n * 0.0007
                for s in [-0.0095, 0.0095] {
                    let q = c + side * s
                    let r = (0..<6).map { j -> V in let g = Double(j) * .pi / 3; return q + (t * cos(g) + side * sin(g)) * 0.0021 }
                    k.triangle(r[0], r[1], r[2], n, n, n); k.triangle(r[0], r[2], r[3], n, n, n); k.triangle(r[0], r[3], r[4], n, n, n); k.triangle(r[0], r[4], r[5], n, n, n)
                }
                left += pitch
            }
            left -= l
        }
    }

    private static func noise(_ p: V) -> Double {
        func h(_ x: Double, _ y: Double, _ z: Double) -> Double { let v = sin(x * 127.1 + y * 311.7 + z * 74.7) * 43_758.5453; return v - v.rounded(.down) }
        let i = V(p.x.rounded(.down), p.y.rounded(.down), p.z.rounded(.down)), f0 = p - i, f = f0 * f0 * (V(repeating: 3) - f0 * 2)
        func e(_ y: Double, _ z: Double) -> Double { T.mix(h(i.x, i.y + y, i.z + z), h(i.x + 1, i.y + y, i.z + z), f.x) }
        return T.mix(T.mix(e(0, 0), e(1, 0), f.y), T.mix(e(0, 1), e(1, 1), f.y), f.z)
    }
    /// Paint that has flown: faint patches, streaks along the airflow, oil and soot behind the exhausts, dust below.
    static func worn(_ s: TriangleSoup) -> TriangleSoup {
        var o = s
        o.vertexAlbedo = s.positions.indices.map { i in
            let c = s.colour(i / 3, i % 3)
            guard s.material[i / 3] == .skin else { return c }
            let q = s.positions[i], p = V(Double(q.x), Double(q.y), Double(q.z))
            let patch = noise(p * 2.3) * 0.6 + noise(p * 7.0 + V(3, 9, 4)) * 0.4, streak = noise(p * V(0.9, 16, 16) + V(1, 5, 2))
            var k = 1 - 0.11 * (patch - 0.35) - 0.11 * max(0, streak - 0.45)
            if abs(p.y) < 0.62 {
                let low = T.smooth(0.22, 0.52, p.z)
                k -= 0.16 * low * (0.35 + streak)
                for y in [-0.30, 0.30] where p.x < 0.88 && p.z > 0.2 {
                    let back = 0.88 - p.x, wide = 0.05 + 0.055 * back, d = (p.y - y) / wide, e = (p.z - 0.50) / 0.22
                    k -= 0.62 * exp(-d * d - e * e * 0.3) * exp(-back / 1.5) * (0.6 + 0.5 * streak)
                }
            }
            let l = Float(max(0.25, k)), dark = c.max() < 0.05
            // Black paint fades to grey instead.
            if dark { let up = Float(0.012 * patch + 0.010 * streak); return c + SIMD3(up, up, up * 0.94) }
            return c * SIMD3(l, l * (l < 1 ? 1 - (1 - l) * 0.05 : 1), l * (1 - max(0, 1 - l) * 0.16))
        }
        return o
    }

    // MARK: Fuselage

    /// Distance to one of the numbers on the side, reading toward the tail on the left and toward the nose on the right.
    private static func onSide(_ p: V, _ text: String, right: (x: Double, z: Double), left: Double, height: Double, stroke: Double) -> Double {
        let wide = StrokeFont.width(of: text) * height / 6, x = p.y > 0 ? p.x - right.x : left - p.x
        guard x > -0.1, x < wide + 0.1, abs(p.y) > 0.02 else { return 1 }
        return X.lettering(text, P2(x, right.z - p.z), height: height, stroke: stroke)
    }
    /// Centre lines of the painted digits in a box 0.125 wide and 0.245 high, corners rounded like the stencils.
    private static let digits: [Character: [[P2]]] = {
        func arc(_ c: P2, _ r: P2, _ a0: Double, _ a1: Double) -> [P2] { (0...7).map { let a = (a0 + (a1 - a0) * Double($0) / 7) * .pi / 180; return c + r * P2(cos(a), sin(a)) } }
        let r = P2(0.055, 0.060)
        let zero = arc(P2(0.070, 0.185), r, 0, 90) + arc(P2(0.055, 0.185), r, 90, 180) + arc(P2(0.055, 0.060), r, 180, 270) + arc(P2(0.070, 0.060), r, 270, 360)
        return ["0": [zero + [zero[0]]], "7": [[P2(0, 0.245), P2(0.125, 0.245), P2(0.035, 0)]],
                "3": [arc(P2(0.055, 0.190), P2(0.050, 0.055), 170, 90) + arc(P2(0.070, 0.190), P2(0.055, 0.055), 90, -90) + [P2(0.045, 0.135)],
                      [P2(0.045, 0.135)] + arc(P2(0.065, 0.0675), P2(0.060, 0.0675), 90, -90) + arc(P2(0.055, 0.0675), P2(0.055, 0.0675), 270, 190)]]
    }()
    private static func number(_ p: V, _ text: String, right: (x: Double, z: Double), left: Double) -> Double {
        let x = p.y > 0 ? p.x - right.x : left - p.x, z = right.z - p.z
        guard x > -0.12, x < 0.46, z > -0.12, z < 0.38, abs(p.y) > 0.02 else { return 1 }
        var best = 1.0
        for (i, c) in text.enumerated() { for l in digits[c] ?? [] { for k in 1..<l.count { best = min(best, T.segment(P2(x - 0.020 - 0.187 * Double(i), z - 0.020), l[k - 1], l[k])) } } }
        return best - 0.0195
    }
    private static func numbers(_ p: V) -> Double {
        min(number(p, "70", right: (-3.300, 0.275), left: -1.990), number(p, "30", right: (-2.350, 0.215), left: -2.940))
    }
    private static func small(_ p: V) -> Double {
        min(onSide(p, "SF 260 EA", right: (-3.690, 0.245), left: -3.375, height: 0.048, stroke: 0.0085),
            onSide(p, "M.M. 55121", right: (-3.690, 0.320), left: -3.375, height: 0.048, stroke: 0.0085))
    }
    private static func roundel(_ p: V) -> Double {
        guard abs(p.y) > 0.05 else { return 1 }
        let d = P2(p.x + 2.665, p.z - 0.100)
        return (d * d).sum().squareRoot()
    }

    private static func fuselage(_ b: inout Build) {
        // The cowling rolls over a small radius onto its front face, then rows every 5 cm.
        var rows: [[V]] = []
        let n = 112
        for i in 0...5 { rows.append(T.ring(S.body(S.noseX), x: S.noseX, count: n, grow: -0.030 - 0.055 * Double(5 - i) / 5)) }
        for i in 1...7 { let a = Double(i) / 7 * .pi / 2, x = S.noseX - 0.030 * (1 - cos(a)); rows.append(T.ring(S.body(x), x: x, count: n, grow: -0.030 * (1 - sin(a)))) }
        var x = S.noseX - 0.030
        while x > -1.7 { x -= 0.045; rows.append(T.ring(S.body(x), x: x, count: n)) }
        while x > S.tailX { x = max(S.tailX, x - 0.08); rows.append(T.ring(S.body(x), x: x, count: n)) }
        var k = MeshKit(P.grey, .skin)
        k.loft(rows)
        k.cap(rows[0], toward: V(1, 0, 0)); k.cap(rows[rows.count - 1], toward: V(-1, 0, 0))
        var skin = k.soup

        // Black nose ring and lower cowling, black tail cone, black canopy roof.
        func cowl(_ p: V) -> Double {
            let bowl = 1.755 - p.x, low = max(0.79 - p.x, (0.105 - 0.29 * (p.x - 0.83)) - p.z)
            return min(bowl, low)
        }
        skin = skin.painting(P.black, field: 0.45) { p, _ in cowl(p) }
        skin = skin.painting(P.black, field: 0.45) { p, _ in max(p.x + 4.02, -1 - p.z) }
        skin = skin.refined(maxEdge: 0.03) { abs(T.polygon(P2($0.x, $0.z), S.canopy, round: 0.02)) < 0.05 }
            .painting(P.black, field: 0.15) { p, _ in p.z > -0.1 ? 1 : T.polygon(P2(p.x, p.z), S.canopy, round: 0.020) - 0.006 }

        // Numbers, roundels and lettering.
        skin = skin.refined(maxEdge: 0.04) { numbers($0) < 0.09 || abs(roundel($0) - 0.09) < 0.07 }.refined(maxEdge: 0.012) { abs(numbers($0)) < 0.03 || (0.03..<0.16).contains(roundel($0)) }
        skin = skin.painting(P.black, field: 0.4) { p, _ in numbers(p) }
        for (r, c) in [(0.134, P.red), (0.089, P.white), (0.061, P.green)] { skin = skin.painting(c, field: 0.25) { p, _ in roundel(p) - r } }
        skin = skin.refined(maxEdge: 0.012) { small($0) < 0.03 }.refined(maxEdge: 0.005) { abs(small($0)) < 0.010 }.painting(P.black, field: 0.4) { p, _ in small(p) }

        // Windows: opening, dark seal round it, glass set 4 mm in.
        let cut = X.opening(skin, depth: 0.010, wall: P.black, wallField: 0.8) { S.windows($0) }
        skin = cut.skin.refined(maxEdge: 0.016) { S.windows($0) < 0.03 }.painting(P.black, field: 0.75) { p, _ in S.windows(p) - 0.007 }
        // Cooling inlets each side of the spinner.
        func inlet(_ p: V) -> Double { p.x < 1.84 ? 1 : T.box(P2(abs(p.y), p.z), P2(0.212, -0.265), P2(0.034, 0.090), round: 0.032) }
        let mouths = X.opening(skin, depth: 0.12, wall: P.black, wallField: -0.4, inlet)
        // Nose wheel well. The piece cut out becomes the two doors.
        let well = X.opening(mouths.skin, depth: 0.24, wall: P.zinc, wallField: -0.5) { p in p.z < 0.1 ? 1 : T.box(P2(p.x, p.y), P2(1.075, 0), P2(0.455, 0.100), round: 0.03) }
        // Cowl flap at the back of the lower cowling.
        func gill(_ p: V) -> Double { p.z < 0.2 ? 1 : T.box(P2(p.x, abs(p.y)), P2(0.885, 0.245), P2(0.075, 0.100), round: 0.012) }
        let gills = X.opening(well.skin, depth: 0.05, wall: P.black, wallField: -0.4, gill)

        // What slides back with the canopy.
        func part(_ s: TriangleSoup) -> (moving: TriangleSoup, fixed: TriangleSoup) { let c = s.refined(maxEdge: 0.03) { abs(S.slides($0)) < 0.04 }.split { p, _ in S.slides(p) }; return (c.inside, c.outside) }
        let glass = X.sunk(cut.hole, 0.004).painted(P.glass, .canopy, field: 0)
        let hull = part(gills.skin), walls = part(cut.walls), panes = part(glass)
        var out = MeshKit()
        out.add(hull.fixed); out.add(walls.fixed)
        out.add(mouths.walls); out.add(X.sunk(mouths.hole, 0.12).painted(P.black, .skin, field: -0.7))
        out.add(well.walls); out.add(X.sunk(well.hole, 0.24).painted(P.zinc, .skin, field: -0.65))
        out.add(gills.walls); out.add(X.sunk(gills.hole, 0.05).painted(P.black, .skin, field: -0.8))
        // Cylinder fins in the dark behind the inlets.
        out.use(P.steel, .skin, -0.45)
        for s in [-1.0, 1.0] { for i in 0..<12 { out.box(V(S.noseX - 0.10, s * 0.212, -0.345 + Double(i) * 0.0145), V(0.020, 0.034, 0.0018), bevel: 0.0005) } }

        joints(&out)
        out.add(panes.fixed)                               // glass last
        b.body.add(out.soup)

        var top = MeshKit(); top.add(hull.moving); top.add(walls.moving)
        // Grab handle and the lock at the front of each rail.
        for s in [-1.0, 1.0] {
            let y = S.halfWidth(0.02, z: -0.172)
            top.use(P.aluminium, .metal); top.box(V(0.02, s * (y + 0.004), -0.1775), V(0.050, 0.004, 0.009), bevel: 0.003)
        }
        top.add(panes.moving)
        b.parts.append(MovingPart(name: "canopy", mesh: top.soup, joints: [canopyJoint]))

        // Clamshell nose doors: open with the first and last part of the travel.
        let halves = well.hole.refined(maxEdge: 0.03) { abs($0.y) < 0.04 }.split { p, _ in p.y }
        for (s, soup, name) in [(1.0, halves.outside, "right nose door"), (-1.0, halves.inside, "left nose door")] {
            b.parts.append(MovingPart(name: name, mesh: lined(soup.split { p, _ in 0.002 - p.y * s }.inside, P.zinc), joints: [
                RigJoint(.rotate, .gear, pivot: V(1.10, s * 0.100, 0.350), axis: V(-s, 0, s * 0.29), keys: [P2(0, 0), P2(0.15, 92 * .pi / 180), P2(1, 92 * .pi / 180)])]))
        }
        let plate = gills.hole.split { p, _ in gill(p) + 0.004 }.inside
        let hz = S.body(0.955).bot
        b.parts.append(MovingPart(name: "cowl flap", mesh: lined(plate, P.aluminium * 0.7), joints: [
            RigJoint(.rotate, .cowlFlap(0), pivot: V(0.958, 0, hz - 0.020), axis: V(0, 1, 0), keys: [P2(0, 0), P2(1, 24 * .pi / 180)])]))

        spine(&b.body)
    }

    /// A door: the skin itself with a painted inner face.
    private static func lined(_ s: TriangleSoup, _ c: SIMD3<Float>) -> TriangleSoup {
        var back = X.sunk(s, 0.006)
        for i in back.normals.indices { back.normals[i] = -back.normals[i] }
        for t in 0..<back.triangleCount { back.positions.swapAt(3 * t + 1, 3 * t + 2) }
        var o = s
        o.append(back.painted(c, .skin, field: -0.1))
        return o
    }

    /// Panel joints, fasteners, vents and the refuelling and service doors.
    private static func joints(_ out: inout MeshKit) {
        func normal(_ x: Double, _ a: Double) -> (p: V, n: V) {
            let s = S.body(x), p = T.point(s, x: x, angle: a), t = T.point(s, x: x, angle: a + 0.02) - T.point(s, x: x, angle: a - 0.02), l = T.point(S.body(x - 0.01), x: x - 0.01, angle: a) - p
            var m = MeshKit.unit(MeshKit.cross(t, l)); if MeshKit.dot(m, V(0, p.y, p.z - s.line)) < 0 { m = -m }
            return (p, m)
        }
        func around(_ x: Double, _ a0: Double, _ a1: Double, _ n: Int = 90) -> [(p: V, n: V)] { (0...n).map { normal(x, a0 + (a1 - a0) * Double($0) / Double(n)) } }
        func side(_ pts: [P2], _ sgn: Double) -> [(p: V, n: V)] {
            var o: [(p: V, n: V)] = []
            for i in 1..<pts.count {
                let e = pts[i] - pts[i - 1], n = max(2, Int((e * e).sum().squareRoot() / 0.02))
                for j in (i == 1 ? 0 : 1)...n {
                    let q = pts[i - 1] + e * (Double(j) / Double(n)), y = S.halfWidth(q.x, z: q.y)
                    let dx = (S.halfWidth(q.x + 0.01, z: q.y) - S.halfWidth(q.x - 0.01, z: q.y)) / 0.02, dz = (S.halfWidth(q.x, z: q.y + 0.004) - S.halfWidth(q.x, z: q.y - 0.004)) / 0.008
                    o.append((V(q.x, sgn * y, q.y), MeshKit.unit(V(-dx, sgn, -dz))))
                }
            }
            return o
        }
        for x in [1.755, 0.83, -2.02, -2.98, -3.86] { seam(&out, around(x, 0, 2 * .pi, 110)) }
        seam(&out, around(0.655, 0.35, .pi - 0.35, 50)); seam(&out, around(-1.55, -0.9, .pi + 0.9, 90))
        for s in [1.0, -1.0] {
            seam(&out, side([P2(1.75, -0.155), P2(0.84, -0.120)], s))                        // upper cowl joint
            seam(&out, side([P2(0.80, -0.045), P2(-1.5, -0.045), P2(-3.8, 0.125)], s))       // long skin joint
            seam(&out, side([P2(0.80, 0.265), P2(0.25, 0.285)], s))
            // Fasteners along the cowling's paint edge.
            out.use(P.aluminium, .metal)
            for i in 0..<9 { let x = 1.70 - Double(i) * 0.105, z = 0.085 - 0.29 * (x - 0.83), y = S.halfWidth(x, z: z); out.cylinder(V(x, s * (y - 0.002), z), V(x, s * (y + 0.0016), z), 0.0055, sides: 10) }
            // Flush air scoop on the cowl side, slots of the avionics bay, oval vent low on the tail.
            let y = S.halfWidth(0.735, z: -0.045)
            out.use(P.black, .skin, -0.7); out.box(V(0.720, s * (y + 0.0010), -0.040), V(0.050, 0.0016, 0.011), bevel: 0.001)
            out.use(P.grey * 0.8, .skin, 0.3); out.box(V(0.735, s * (y + 0.004), -0.054), V(0.052, 0.004, 0.003), bevel: 0.001)
        }
        for i in 0..<7 {
            let z = 0.000 + Double(i) * 0.019, y = S.halfWidth(-3.17, z: z)
            out.use(P.black, .skin, -0.3); out.box(V(-3.17, y + 0.0008, z), V(0.115, 0.0016, 0.0034), bevel: 0.0008)
        }
        do {
            let z = 0.330, y = S.halfWidth(-2.40, z: z)
            out.use(P.steel, .metal); out.sphere(V(-2.40, y - 0.004, z), 0.080, sides: 24, scale: V(1, 0.14, 0.72))
            out.use(P.black, .skin, -0.3); for i in -3...3 { out.box(V(-2.40, y + 0.0078, z + Double(i) * 0.014), V(0.060 - abs(Double(i)) * 0.010, 0.0016, 0.003), bevel: 0.0008) }
        }
        // Entry step and hand hold behind the wing on both sides.
        for s in [-1.0, 1.0] {
            let y = S.halfWidth(-1.28, z: 0.18)
            out.use(P.black, .skin, -0.5); out.box(V(-1.28, s * (y + 0.0006), 0.18), V(0.060, 0.0016, 0.024), bevel: 0.001)
        }
    }

    /// The black spine from the canopy to the fin, with the blade aerial.
    private static func spine(_ k: inout MeshKit) {
        let top = [P2(-1.42, -0.408), P2(-1.62, -0.412), P2(-2.40, -0.392), P2(-3.10, -0.372), P2(-3.95, -0.36)]
        let wide = [P2(-1.42, 0.205), P2(-1.62, 0.190), P2(-2.40, 0.110), P2(-3.10, 0.055), P2(-3.95, 0.030)]
        k.use(P.black, .skin, 0.45)
        k.loft((0...50).map { i -> [V] in
            let x = T.mix(-1.42, -3.95, Double(i) / 50), t = T.curve(top, x), foot = S.body(x).top + 0.055, w = T.curve(wide, x)
            return (0...28).map { j in let a = Double(j) / 28 * .pi, c = cos(a); return V(x, w * (c < 0 ? -1 : 1) * pow(abs(c), 0.8), foot - (foot - t) * pow(sin(a), 0.75)) }
        }, closed: false, toward: V(0, 0, -1))
        blade(&k, x: -2.665, z: -0.375, height: 0.195, chord: 0.100, up: -1, c: P.black)
    }

    private static func blade(_ k: inout MeshKit, x: Double, z: Double, height h: Double, chord c: Double, up: Double, c colour: SIMD3<Float>) {
        k.use(colour, .skin, 0.4)
        let g = (0...6).map { i -> [V] in
            let t = Double(i) / 6
            return (0..<20).map { j in let a = Double(j) / 20 * 2 * .pi; return V(x - 0.16 * h * t + c * (1 - 0.18 * t) * cos(a), 0.011 * (1 - 0.3 * t) * sin(a), z + up * (h * t - 0.006)) }
        }
        k.loft(g); k.cap(g[6], toward: V(0, 0, up))
    }

    // MARK: Wing and tip tanks

    /// Wing section as an open strip: upper surface from `cut` forward, round the nose, lower surface back to `cut`.
    private static func section(_ y: Double, cut: Double) -> [V] {
        let u = X.chordwise(0, cut, 30), top = X.chordwise(0, cut < 1 ? cut + 0.013 : 1, 30)
        return top.reversed().map { S.wingPoint(y, $0, side: -1) } + u.dropFirst().map { S.wingPoint(y, $0, side: 1) }
    }

    private static func wing(_ b: inout Build) {
        var half = MeshKit(P.grey, .skin)
        let cutU = S.hingeU + 0.015
        func run(_ y0: Double, _ y1: Double, _ n: Int, cut: Double) {
            let rows = (0...n).map { section(T.mix(y0, y1, Double($0) / Double(n)), cut: cut) }
            half.use(P.grey, .skin); X.sheet(&half, rows)
            if cut < 1 { half.use(P.black, .skin, -0.5) }
            for i in 0..<n { half.quad(rows[i][0], rows[i + 1][0], rows[i + 1][60], rows[i][60], toward: V(-1, 0, 0)) }
        }
        run(S.rootY, S.flapY.0, 6, cut: 1); run(S.flapY.0, S.flapY.1, 20, cut: cutU); run(S.flapY.1, S.aileronY.0, 1, cut: 1)
        run(S.aileronY.0, S.aileronY.1, 18, cut: cutU); run(S.aileronY.1, S.tipY + 0.05, 3, cut: 1)
        half.use(P.grey, .skin, -0.3)
        for (y, toward) in [(S.flapY.0, 1.0), (S.flapY.1, -1), (S.aileronY.0, 1), (S.aileronY.1, -1)] {
            let a = X.chordwise(cutU, 1, 8)
            for i in 1..<a.count { half.quad(S.wingPoint(y, a[i - 1], side: -1), S.wingPoint(y, a[i], side: -1), S.wingPoint(y, a[i], side: 1), S.wingPoint(y, a[i - 1], side: 1), toward: V(0, toward, 0)) }
        }
        // Black strip along the leading edge, wider at the root.
        func lead(_ p: V) -> Double { let s = S.wing(p.y); return (s.lead - p.x) - (p.y < 1.02 ? 0.105 : 0.034) }
        var skin = half.soup.refined(maxEdge: 0.02) { abs(lead($0)) < 0.05 && $0.y < 1.2 }.painting(P.black, field: 0.6) { p, _ in lead(p) }
        // Main gear well: a slot for the leg and a round for the wheel, mostly under the fuselage side.
        func well(_ p: V) -> Double {
            guard p.z > S.wing(p.y).z + 0.01 else { return 1 }
            let q = P2(p.x, p.y)
            return min(T.segment(q, P2(-0.22, 0.715), P2(-0.22, 0.745)) - 0.208, T.box(q, P2(-0.22, 0.95), P2(0.105, 0.29), round: 0.04))
        }
        skin = skin.refined(maxEdge: 0.05) { $0.y < 0.62 }.split { p, _ in S.halfWidth(p.x, z: p.z, grow: -0.006) - p.y }.inside
        let cut = X.opening(skin, depth: 0.145, wall: P.zinc, wallField: -0.45, well)
        var out = MeshKit()
        out.add(cut.skin); out.add(cut.walls); out.add(X.sunk(cut.hole, 0.145).painted(P.zinc, .skin, field: -0.55))

        func span(_ u: Double, _ side: Double, _ y0: Double, _ y1: Double) -> [(p: V, n: V)] {
            (0...50).map { (S.wingPoint(T.mix(y0, y1, Double($0) / 50), u, side: side), V(0, 0.11 * side, side)) }
        }
        func chord(_ y: Double, _ side: Double, _ u0: Double, _ u1: Double) -> [(p: V, n: V)] {
            (0...30).map { let u = T.mix(u0, u1, Double($0) / 30), p = S.wingPoint(y, u, side: side), t = S.wingPoint(y, min(1, u + 0.01), side: side) - S.wingPoint(y, max(0, u - 0.01), side: side)
                return (p, MeshKit.unit(V(-t.z, 0, t.x) * (t.x < 0 ? side : -side))) }
        }
        for s in [-1.0, 1.0] {
            seam(&out, span(0.40, s, 0.62, 3.80)); seam(&out, span(0.16, s, 1.1, 3.80))
            for y in [1.30, 2.17, 2.95, 3.73] { seam(&out, chord(y, s, 0.02, S.hingeU - 0.02)) }
        }
        for y in [1.55, 2.45, 3.35] {
            let c = S.wingPoint(y, 0.55, side: 1)
            seam(&out, (0...24).map { i in let a = Double(i) / 24 * 2 * .pi; var p = c + V(cos(a), sin(a), 0) * 0.055; p.z = S.wingPoint(p.y, 0.55 - cos(a) * 0.055 / S.wing(y).chord, side: 1).z; return (p, V(0, 0.11, 1)) })
        }
        // Wing tank filler on top.
        let f = S.wingPoint(1.75, 0.30, side: -1)
        out.use(P.aluminium, .metal); out.cylinder(f + V(0, 0, 0.004), f + V(0, 0, -0.003), 0.038, sides: 28)
        out.use(P.red, .skin, 0.4); out.box(f + V(0, 0, -0.004), V(0.026, 0.005, 0.0025), bevel: 0.001)
        // Root fillet behind the trailing edge.
        out.use(P.grey, .skin)
        out.loft((0...14).map { i -> [V] in
            let t = Double(i) / 14, x = T.mix(-0.85, -1.62, t), e = 1 - t * t, z = S.wingPoint(0.56, 0.86, side: -1).z
            return (0...10).map { j in let u = Double(j) / 10, zz = z - 0.085 * e * (1 - u) * (1 - u), y = S.halfWidth(x, z: zz) - 0.012; return V(x, y + 0.17 * e * u * u, zz + 0.012 * t) }
        }, closed: false, toward: V(0, 0, -1))
        tank(&out)
        let whole = out.soup
        b.body.add(whole); b.body.add(whole.mirroredY())

        // Walkways on both roots: the crew climbs in from either side.
        for s in [-1.0, 1.0] {
            b.body.use(P.rubber, .crackle, 0.95)
            b.body.loft((0...8).map { i in (0...24).map { j in let q = S.wingPoint(T.mix(0.60, 0.92, Double(i) / 8), T.mix(0.20, 0.72, Double(j) / 24), side: -1, lift: 0.0015); return V(q.x, s * q.y, q.z) } }, closed: false, toward: V(0, 0, -1))
        }
        surfaces(&b)
    }

    /// Fuel tank on the tip: black nose and tail, orange between them, with the position light on its side.
    private static func tank(_ k: inout MeshKit) {
        let c = V(S.tankX, S.tankY, S.tankZ), l = S.tankLength, r = S.tankRadius
        // Full nose, long pointed tail.
        func radius(_ t: Double) -> Double { t < 0.42 ? r * pow(max(0, 1 - pow(1 - t / 0.42, 2.25)), 0.56) : r * max(0, 1 - pow((t - 0.42) / 0.58, 1.75)) }
        let ts = (0...60).map { i -> Double in let u = Double(i) / 60; return u < 0.5 ? 0.42 * (1 - cos(u * .pi)) : 0.42 + 0.58 * (2 * u - 1) }
        for (t0, t1, colour) in [(0.0, 0.31, P.black), (0.31, 0.71, P.orange), (0.71, 1.0, P.black)] {
            let q = [t0] + ts.filter { $0 > t0 + 1e-4 && $0 < t1 - 1e-4 } + [t1]
            k.use(colour, .skin, colour == P.orange ? 0.05 : 0.42)
            // Slopes from the whole curve keep the shine continuous across the colours.
            for i in 1..<q.count {
                func ring(_ t: Double) -> (Double, Double, V) { let e = 1e-3, a = min(1, t + e), z = max(0, t - e), s = (radius(a) - radius(z)) / (l * (a - z)); return (c.x + l * (0.5 - t), radius(t), MeshKit.unit(V(s, 0, 1))) }
                let (x0, r0, n0) = ring(q[i - 1]), (x1, r1, n1) = ring(q[i])
                for j in 0..<48 {
                    let a = Double(j) / 48 * 2 * .pi, d = Double(j + 1) / 48 * 2 * .pi
                    func p(_ x: Double, _ rr: Double, _ g: Double) -> V { V(x, c.y + rr * cos(g), c.z + rr * sin(g)) }
                    func n(_ m: V, _ g: Double) -> V { V(m.x, m.z * cos(g), m.z * sin(g)) }
                    k.triangle(p(x0, r0, a), p(x0, r0, d), p(x1, r1, d), n(n0, a), n(n0, d), n(n1, d))
                    k.triangle(p(x0, r0, a), p(x1, r1, d), p(x1, r1, a), n(n0, a), n(n1, d), n(n1, a))
                }
            }
        }
        // Teardrop fairing with the light: green on the right. The left one is recoloured in `details`.
        let y = c.y + radius(0.52) - 0.006, x = c.x + l * (0.5 - 0.52)
        k.use(P.orange, .skin, 0.05); k.sphere(V(x, y, c.z), 0.040, sides: 20, scale: V(2.1, 0.55, 0.95))
        k.use(P.aluminium, .metal); k.cylinder(V(c.x + 0.10, c.y, c.z - radius(0.44) + 0.003), V(c.x + 0.10, c.y, c.z - radius(0.44) - 0.004), 0.034, sides: 28)
        for t in [0.31, 0.71] { seam(&k, (0...60).map { let a = Double($0) / 60 * 2 * .pi, d = V(0, cos(a), sin(a)); return (V(c.x + l * (0.5 - t), c.y, c.z) + d * radius(t), d) }) }
    }

    /// Flap or aileron: round nose, sharp trailing edge, closed ends.
    private static func trailing(_ y0: Double, _ y1: Double, rows n: Int) -> TriangleSoup {
        var k = MeshKit(P.grey, .skin)
        let gap = 0.002, us = (0...12).map { T.mix(S.hingeU + 0.035, 1, pow(Double($0) / 12, 0.85)) }
        func strip(_ y: Double) -> [V] {
            let a = S.wingPoint(y, us[0], side: -1, lift: -gap), b = S.wingPoint(y, us[0], side: 1, lift: -gap), c = (a + b) / 2, r = MeshKit.length(a - b) / 2
            let up = (a - b) / (2 * r), ahead = V(-up.z, 0, up.x) * (up.z < 0 ? 1 : -1)
            let nose = (1..<10).map { i -> V in let t = Double(i) / 10 * .pi; return c + up * (r * cos(t)) + ahead * (r * 1.15 * sin(t)) }
            return us.reversed().map { S.wingPoint(y, $0, side: -1, lift: -gap * (1 - $0)) } + nose + us.map { S.wingPoint(y, $0, side: 1, lift: -gap * (1 - $0)) }
        }
        let rows = (0...n).map { strip(T.mix(y0, y1, Double($0) / Double(n))) }
        X.sheet(&k, rows)
        for i in 0..<n { k.quad(rows[i][0], rows[i + 1][0], rows[i + 1][rows[0].count - 1], rows[i][rows[0].count - 1], toward: V(-1, 0, 0)) }
        k.cap(rows[0], toward: V(0, -1, 0)); k.cap(rows[n], toward: V(0, 1, 0))
        return k.soup
    }

    private static func surfaces(_ b: inout Build) {
        func beads(_ k: inout MeshKit, _ y0: Double, _ n: Int, _ step: Double) {
            for i in 0..<n { let y = y0 + Double(i) * step; seam(&k, (0...8).map { (S.wingPoint(y, T.mix(0.83, 0.98, Double($0) / 8), side: -1), MeshKit.unit(V(-0.2, 0, -1))) }, width: 0.005, colour: P.grey * 0.72) }
        }
        var flap = MeshKit(); flap.add(trailing(S.flapY.0 + 0.006, S.flapY.1 - 0.006, rows: 18)); beads(&flap, 0.80, 7, 0.20)
        var ail = MeshKit(); ail.add(trailing(S.aileronY.0 + 0.006, S.aileronY.1 - 0.006, rows: 16)); beads(&ail, 2.32, 7, 0.20)
        // Ground-adjustable tab and static wicks.
        let e = S.wingPoint(2.75, 1, side: 0)
        ail.use(P.aluminium, .metal); ail.box(e + V(-0.018, 0, 0), V(0.020, 0.10, 0.0010), bevel: 0.0004)
        ail.use(P.black, .skin, 0.8)
        for y in [3.05, 3.35, 3.62] { let q = S.wingPoint(y, 1, side: 0); ail.tube(q, q + V(-0.10, 0, 0.004), 0.0022, sides: 6) }
        func hinge(_ y0: Double, _ y1: Double, _ drop: Double) -> (V, V) {
            let a = S.wingPoint(y0, S.hingeU + 0.035, side: 1) + V(0, 0, drop), c = S.wingPoint(y1, S.hingeU + 0.035, side: 1) + V(0, 0, drop)
            return (a, c - a)
        }
        let f = hinge(S.flapY.0, S.flapY.1, 0.042), a = hinge(S.aileronY.0, S.aileronY.1, -0.010)
        flap.use(P.grey * 0.8, .skin)
        for y in [0.78, 1.38, 2.00] {
            let p = S.wingPoint(y, S.hingeU + 0.035, side: 1)
            flap.plate([P2(-0.025, 0.046), P2(0.025, 0.046), P2(0.13, -0.008), P2(-0.01, -0.012)], origin: V(p.x, y - 0.004, p.z), right: V(-1, 0, 0), up: V(0, 0, 1), normal: V(0, 1, 0), thickness: 0.008)
        }
        func m(_ v: V) -> V { V(v.x, -v.y, v.z) }
        // A positive angle takes the trailing edge down on both sides: the axis always runs to the right.
        b.parts.append(MovingPart(name: "right flap", mesh: flap.soup, joints: [RigJoint(.rotate, .flap, pivot: f.0, axis: f.1)]))
        b.parts.append(MovingPart(name: "left flap", mesh: flap.soup.mirroredY(), joints: [RigJoint(.rotate, .flap, pivot: m(f.0), axis: -m(f.1))]))
        b.parts.append(MovingPart(name: "right aileron", mesh: ail.soup, joints: [RigJoint(.rotate, .rightAileron, pivot: a.0, axis: a.1)]))
        b.parts.append(MovingPart(name: "left aileron", mesh: ail.soup.mirroredY(), joints: [RigJoint(.rotate, .leftAileron, pivot: m(a.0), axis: -m(a.1))]))
    }

    // MARK: Tail

    /// A point of the fin or rudder: `x` between the leading and trailing edge, `side` −1 left, +1 right.
    private static func finPoint(_ z: Double, _ x: Double, _ side: Double) -> V {
        let f = S.fin(z), c = min(1.05, f.lead - f.trail), u = max(0, 1 - (x - f.trail) / c)
        return V(x, side * T.symmetric(u, 0.090) * c, z)
    }
    private static func badge(_ p: V) -> Double {
        // A shield: square shoulders, pointed foot.
        T.polygon(P2(p.x + 3.990, p.z + 0.790), [P2(-0.085, -0.105), P2(0.085, -0.120), P2(0.092, 0.060), P2(0.050, 0.098), P2(0.004, 0.122), P2(-0.045, 0.098), P2(-0.083, 0.070)])
    }
    private static func tail(_ b: inout Build) {
        var out = MeshKit()
        do {        // Fin, black up to the slanted grey cap.
            var k = MeshKit(P.grey, .skin)
            let rows = (0...44).map { i -> [V] in
                let z = T.mix(0.02, S.finTop, Double(i) / 44), f = S.fin(z)
                let xs = X.chordwise(0, 1, 26).map { f.lead + (f.hinge - f.lead) * $0 }
                return xs.reversed().map { finPoint(z, $0, -1) } + xs.dropFirst().map { finPoint(z, $0, 1) }
            }
            X.sheet(&k, rows)
            k.use(P.black, .skin, -0.5); for i in 1..<rows.count { k.quad(rows[i - 1][0], rows[i][0], rows[i][52], rows[i - 1][52], toward: V(-1, 0, 0)) }
            k.use(P.grey, .skin); k.cap(rows[44], toward: V(0, 0, -1))
            var s = k.soup.painting(P.black, field: 0.42) { p, _ in S.finCap + 0.03 * (p.x + 4.05) - p.z }
            // Unit badge, simplified: a shield with a globe and a gold wing.
            s = s.refined(maxEdge: 0.02) { badge($0) < 0.05 }.refined(maxEdge: 0.007) { badge($0) < 0.02 }
            s = s.painting(P.white, field: 0.2) { p, _ in badge(p) }.painting(P.blue, field: 0.2) { p, _ in max(badge(p) + 0.013, -0.862 - p.z) }
            s = s.painting(P.sky, field: 0.2) { p, _ in let d = P2(p.x + 3.968, p.z + 0.775); return (d * d).sum().squareRoot() - 0.038 }
            s = s.painting(P.gold, field: 0.2) { p, _ in
                let q = P2(p.x, p.z)
                return max(min(T.segment(q, P2(-4.040, -0.845), P2(-4.028, -0.765)) - 0.013, T.segment(q, P2(-4.028, -0.765), P2(-3.985, -0.718)) - 0.014, T.segment(q, P2(-4.030, -0.785), P2(-3.945, -0.815)) - 0.006), badge(p) + 0.018)
            }
            out.add(s)
            for z in [-0.42, -0.80] { for q in [-1.0, 1.0] { let f = S.fin(z); seam(&out, (0...16).map { (finPoint(z, T.mix(f.lead - 0.01, f.hinge + 0.01, Double($0) / 16), q), V(0, q, 0)) }, colour: P.black * 2.6) } }
        }
        do {        // Tailplane, fixed part.
            var k = MeshKit(P.grey, .skin)
            func run(_ y0: Double, _ y1: Double, _ n: Int, round: Bool = false) {
                let rows = (0...n).map { i -> [V] in
                    let t = Double(i) / Double(n), y = T.mix(y0, y1, round ? sin(t * .pi / 2) : t), u = X.chordwise(0, S.elevatorU(y), 22)
                    return u.reversed().map { S.stabPoint(y, $0, -1) } + u.dropFirst().map { S.stabPoint(y, $0, 1) }
                }
                k.use(P.grey, .skin); X.sheet(&k, rows)
                k.use(P.black, .skin, -0.4); for i in 0..<n { k.quad(rows[i][0], rows[i + 1][0], rows[i + 1][44], rows[i][44], toward: V(-1, 0, 0)) }
            }
            run(-(S.stabSpan - 0.10), S.stabSpan - 0.10, 44)
            for s in [-1.0, 1.0] { run(s * (S.stabSpan - 0.10), s * (S.stabSpan - 0.0004), 10, round: true) }
            out.add(k.soup)
            for s in [-1.0, 1.0] { for y in [-1.1, -0.65, 0.65, 1.1] { seam(&out, (0...14).map { (S.stabPoint(y, T.mix(0.01, S.elevatorU(y) - 0.01, Double($0) / 14), s), V(0, 0, s)) }) } }
        }
        b.body.add(out.soup)

        do {        // Rudder with its horn at the top.
            var k = MeshKit(P.grey, .skin)
            let rows = (0...34).map { i -> [V] in
                let z = T.mix(-0.062, S.finTop + 0.004, Double(i) / 34), f = S.fin(z), x0 = f.hinge - 0.022
                let xs = (0...10).map { T.mix(x0, f.trail, Double($0) / 10) }, r = abs(finPoint(z, x0, 1).y)
                let nose = (1..<8).map { j -> V in let t = Double(j) / 8 * .pi; return V(x0 + sin(t) * r * 1.1, -cos(t) * r, z) }
                return xs.reversed().map { finPoint(z, $0, -1) } + nose + xs.map { finPoint(z, $0, 1) }
            }
            X.sheet(&k, rows)
            let last = rows[0].count - 1
            for i in 1..<rows.count { k.quad(rows[i - 1][0], rows[i][0], rows[i][last], rows[i - 1][last], toward: V(-1, 0, 0)) }
            k.cap(rows[0], toward: V(0, 0, 1)); k.cap(rows[34], toward: V(0, 0, -1))
            for z in [-0.34, -0.62, -0.90, -1.165] { for s in [-1.0, 1.0] { let f = S.fin(z); seam(&k, (0...8).map { (finPoint(z, T.mix(f.hinge - 0.03, f.trail + 0.01, Double($0) / 8), s), V(0, s, 0)) }, width: 0.005, colour: P.grey * (z < -1.1 ? 1.35 : 0.72)) } }
            k.use(P.black, .skin, 0.7)
            for z in [-0.92, -1.10] { let f = S.fin(z); k.sweep([V(f.trail, 0, z), V(f.trail - 0.06, 0, z + 0.005), V(f.trail - 0.12, 0, z + 0.035)], sides: 6) { _ in 0.0025 } }
            let foot = S.fin(-0.062), head = S.fin(-1.30)
            // Positive: trailing edge to the right (+y). Turning −x toward +y is negative about +z.
            b.parts.append(MovingPart(name: "rudder", mesh: k.soup, joints: [RigJoint(.rotate, .rudder, pivot: V(foot.hinge, 0, -0.062), axis: -(V(foot.hinge, 0, -0.062) - V(head.hinge, 0, -1.30)))]))
        }
        // Elevator, two halves on one tube, with a trim tab on each.
        let y0 = 0.115, y1 = S.stabSpan - 0.004, tabY = (0.22, 0.80), tabT = 0.68
        let pivot = V(S.elevatorX - 0.015, 0, S.stabZ)
        let hinge = RigJoint(.rotate, .elevator, pivot: pivot, axis: V(0, 1, 0))
        var k = MeshKit(P.grey, .skin), tabs = MeshKit(P.grey, .skin)
        func at(_ y: Double, _ t: Double, _ s: Double) -> V { let q = S.stab(y), x = T.mix(pivot.x, q.lead - q.chord, t); return S.stabPoint(y, (q.lead - x) / q.chord, s) }
        func strip(_ y: Double, _ t0: Double, _ t1: Double) -> [V] {
            let xs = (0...8).map { T.mix(t0, t1, Double($0) / 8) }, a = at(y, t0, -1), r = S.stabZ - a.z
            let nose = (1..<6).map { j -> V in let q = Double(j) / 6 * .pi; return V(a.x + sin(q) * r, y, S.stabZ - cos(q) * r) }
            return xs.reversed().map { at(y, $0, -1) } + nose + xs.map { at(y, $0, 1) }
        }
        func surface(_ m: inout MeshKit, _ a: Double, _ c: Double, _ n: Int, _ t0: Double, _ t1: Double) {
            let rows = (0...n).map { strip(T.mix(a, c, Double($0) / Double(n)), t0, t1) }, last = rows[0].count - 1, s = c > a ? 1.0 : -1
            X.sheet(&m, rows)
            for i in 0..<n { m.quad(rows[i][0], rows[i + 1][0], rows[i + 1][last], rows[i][last], toward: V(-1, 0, 0)) }
            m.cap(rows[0], toward: V(0, -s, 0)); m.cap(rows[n], toward: V(0, s, 0))
        }
        for s in [-1.0, 1.0] {
            surface(&k, s * y0, s * tabY.0, 3, 0, 1); surface(&k, s * tabY.0, s * tabY.1, 12, 0, tabT - 0.02); surface(&k, s * tabY.1, s * y1, 16, 0, 1)
            surface(&tabs, s * (tabY.0 + 0.004), s * (tabY.1 - 0.004), 12, tabT, 1)
        }
        k.use(P.black, .skin, 0.8); for s in [-1.0, 1.0] { for y in [1.05, 1.35] { let e = S.stabPoint(s * y, 1, 0); k.sweep([e, e + V(-0.05, 0, 0.006), e + V(-0.10, 0, 0.030)], sides: 6) { _ in 0.0022 } } }
        k.use(P.steel, .metal); k.cylinder(pivot + V(0, -0.14, 0), pivot + V(0, 0.14, 0), 0.016)
        b.parts.append(MovingPart(name: "elevator", mesh: k.soup, joints: [hinge]))
        let tp = V(at(0.5, tabT, 0).x, 0, S.stabZ)
        // Nose-up trim takes the tab down, which holds the elevator up.
        b.parts.append(MovingPart(name: "trim tab", mesh: tabs.soup, joints: [RigJoint(.rotate, .trim, pivot: tp, axis: V(0, -1, 0), gain: 0.28), hinge]))
    }

    // MARK: Propeller

    private static func propeller(_ b: inout Build) {
        let hub = S.hub, spin = RigJoint(.rotate, .propeller(0), pivot: hub, axis: V(1, 0, 0), gain: 1), base = V(1.968, 0, hub.z)
        var s = MeshKit(P.black, .skin, 0.35)
        s.lathe(base, V(1, 0, 0), [P2(-0.012, 0.10), P2(-0.012, 0.158), P2(-0.004, 0.164), P2(0.012, S.spinnerRadius)], sides: 56)
        s.lathe(base, V(1, 0, 0), (0...22).map { let t = Double($0) / 22; return P2(0.012 + 0.390 * t, S.spinnerRadius * pow(max(0, 1 - pow(t, 1.9)), 0.72)) }, sides: 56)
        for d in [-1.0, 1.0] { s.cylinder(V(hub.x, d * 0.128, hub.z), V(hub.x, d * 0.1615, hub.z), 0.058, sides: 24) }
        s.use(P.aluminium, .metal); for i in 0..<10 { let a = (Double(i) + 0.5) / 10 * 2 * .pi; s.cylinder(base + V(0.008, cos(a) * 0.1655, sin(a) * 0.1655), base + V(0.008, cos(a) * 0.1675, sin(a) * 0.1675), 0.0045, sides: 8) }
        let r0 = 0.125, r1 = S.propellerRadius, lead = tan(15.5 * .pi / 180) * 0.762
        let chordKeys = [P2(1.0, 0.070), P2(0.985, 0.112), P2(0.93, 0.138), P2(0.75, 0.158), P2(0.50, 0.166), P2(0.32, 0.146), P2(0.19, 0.092), P2(0.13, 0.078)]
        let thickKeys = [P2(1.0, 0.055), P2(0.75, 0.075), P2(0.50, 0.115), P2(0.32, 0.22), P2(0.19, 0.68), P2(0.13, 1.0)]
        func ring(_ r: Double) -> [V] {
            let f = r / S.propellerRadius, c = T.curve(chordKeys, f), t = T.curve(thickKeys, f), a = atan(lead / max(r, 0.20)), cs = cos(a), sn = sin(a)
            return (0..<32).map { i in
                let q = Double(i) / 32 * 2 * .pi, u = 0.5 + 0.5 * cos(q)
                let bulge = t > 0.6 ? sin(q) : (sin(q) > 0 ? 1.45 : -0.55) * abs(T.symmetric(1 - u, 1) / 0.5)
                let along = (u - 0.62) * c, lift = bulge * c * t / 2
                return V(hub.x + along * sn + lift * cs, r, hub.z + along * cs - lift * sn)
            }
        }
        var blade = MeshKit(P.blade, .skin, 0.38)
        blade.loft((0...34).map { ring(T.mix(r0, r1, pow(Double($0) / 34, 0.92))) }); blade.cap(ring(r1), toward: V(0, 1, 0))
        let painted = blade.soup.painting(P.bladeTip, field: 0.38) { p, _ in 0.880 - p.y }
        let half = RigTransform.rotate(.pi, axis: V(1, 0, 0), pivot: hub)
        for (n, second) in [("A", false), ("B", true)] {
            // Coarser pitch turns the leading edge forward. Full travel is fine to coarse, 16.5 degrees.
            let pitch = RigJoint(.rotate, .bladePitch(0), pivot: hub, axis: V(0, second ? -1 : 1, 0), keys: [P2(0, 0), P2(1, 16.5 * .pi / 180)])
            b.parts.append(MovingPart(name: "propeller blade \(n)", mesh: second ? painted.transformed(half) : painted, joints: [pitch, spin], visibility: RigVisibility(.propellerBlur(0), max: 0.97)))
        }
        b.parts.append(MovingPart(name: "spinner", mesh: s.soup, joints: [spin]))
    }

    // MARK: Landing gear

    private static func gear(_ b: inout Build) {
        // Nose leg: folds back under the engine, once the doors are open. It steers and its strut compresses.
        let np = V(1.46, 0, 0.215), axle = V(1.46, 0, S.groundZ - 0.168)
        let retract = RigJoint(.rotate, .gear, pivot: np, axis: V(0, 1, 0), keys: [P2(0, -90 * .pi / 180), P2(0.15, -90 * .pi / 180), P2(1, 0)])
        let steer = RigJoint(.rotate, .noseSteer, pivot: axle, axis: V(0, 0, 1)), press = RigJoint(.slide, .strut(0), axis: V(0, 0, -1))
        var up = MeshKit(P.leg, .skin, 0.3)
        up.cylinder(V(np.x, 0, np.z - 0.03), V(np.x, 0, 0.520), 0.032, sides: 24); up.cylinder(V(np.x, 0, 0.500), V(np.x, 0, 0.540), 0.039, sides: 24)
        up.cylinder(V(np.x, -0.092, np.z), V(np.x, 0.092, np.z), 0.020, sides: 16)
        up.sweep([V(np.x - 0.02, 0, 0.44), V(np.x - 0.20, 0, 0.372), V(np.x - 0.38, 0, 0.330)], sides: 10) { _ in 0.0125 }
        up.use(P.steel, .metal); up.cylinder(V(np.x - 0.20, -0.018, 0.372), V(np.x - 0.20, 0.018, 0.372), 0.011)
        // Red and white ended strut in front, which swings against the leg on the way up, and the taxi light.
        var stay = MeshKit(P.white, .skin, 0.3)
        stay.sweep([V(np.x + 0.030, 0.052, 0.415), V(np.x + 0.225, 0.052, 0.570)], sides: 10, flatten: 0.5) { _ in 0.015 }
        stay.use(P.red, .skin, 0.3); stay.sweep([V(np.x + 0.225, 0.052, 0.570), V(np.x + 0.300, 0.052, 0.630)], sides: 10, flatten: 0.5) { _ in 0.0155 }
        stay.use(P.white, .skin, 0.3); stay.sweep([V(np.x + 0.300, 0.052, 0.630), V(np.x + 0.345, 0.052, 0.666)], sides: 10, flatten: 0.5) { _ in 0.015 }
        up.use(P.black, .skin, 0.6); up.lathe(V(np.x + 0.045, -0.058, 0.40), V(1, 0, 0), [P2(-0.035, 0), P2(-0.030, 0.018), P2(0.006, 0.038), P2(0.016, 0.038), P2(0.016, 0.033)], sides: 28)
        up.use(P.clear, .metal); up.lathe(V(np.x + 0.045, -0.058, 0.40), V(1, 0, 0), [P2(0.008, 0.033), P2(0.014, 0.020), P2(0.016, 0)], sides: 28)
        var low = MeshKit(P.chrome, .metal); low.cylinder(V(np.x, 0, 0.42), V(np.x, 0, 0.650), 0.024, sides: 24)
        low.use(P.white, .skin, 0.3); low.box(V(np.x, 0, 0.660), V(0.032, 0.060, 0.018), bevel: 0.008)
        for s in [-1.0, 1.0] {
            low.sweep([V(np.x, s * 0.054, 0.660), V(np.x, s * 0.060, 0.750), V(axle.x, s * 0.060, axle.z + 0.018)], sides: 14, flatten: 0.42, up: V(1, 0, 0)) { 0.029 - 0.007 * $0 }
            low.sweep([V(np.x + 0.034, s * 0.018, 0.530), V(np.x + 0.110, s * 0.010, 0.592), V(np.x + 0.030, s * 0.020, 0.655)], sides: 8) { _ in 0.0075 }
        }
        low.use(P.steel, .metal); low.cylinder(axle + V(0, -0.074, 0), axle + V(0, 0.074, 0), 0.012)
        var nw = MeshKit(); X.wheel(&nw, at: axle, radius: 0.168, width: 0.100)
        b.parts.append(MovingPart(name: "nose leg", mesh: up.soup, joints: [retract]))
        b.parts.append(MovingPart(name: "nose stay", mesh: stay.soup, joints: [RigJoint(.rotate, .gear, pivot: V(np.x + 0.030, 0.052, 0.415), axis: V(0, 1, 0), keys: [P2(0, -47 * .pi / 180), P2(0.5, -47 * .pi / 180), P2(1, 0)]), retract]))
        b.parts.append(MovingPart(name: "nose fork", mesh: low.soup, joints: [steer, press, retract]))
        b.parts.append(MovingPart(name: "nose wheel", mesh: nw.soup, joints: [RigJoint(.rotate, .wheelSpin, pivot: axle, axis: V(0, -1, 0)), steer, press, retract]))

        // Main legs: a leading arm to a trailing wheel, folding inward. The grey door travels with the leg.
        // The wheel ends up between the skins and the leg flush with the lower one, along the wing's dihedral.
        let pivot = V(-0.22, 1.135, 0.410), axleZ = S.groundZ - 0.196, wheelC = V(-0.22, 1.043, axleZ), folded = 82 * Double.pi / 180
        var leg = MeshKit(P.leg, .skin, 0.3)
        leg.cylinder(pivot + V(0, 0, -0.03), V(pivot.x, pivot.y, 0.655), 0.034, sides: 24)
        leg.cylinder(V(pivot.x, pivot.y, 0.625), V(pivot.x, pivot.y, 0.665), 0.041, sides: 24)
        leg.cylinder(pivot + V(-0.105, 0, 0), pivot + V(0.105, 0, 0), 0.024, sides: 18)
        leg.use(P.black, .skin, 0.7); leg.sweep([V(pivot.x - 0.035, pivot.y, 0.46), V(pivot.x - 0.050, pivot.y - 0.01, 0.62), V(pivot.x - 0.055, pivot.y - 0.03, 0.80)], sides: 8) { _ in 0.0055 }
        leg.use(P.leg, .skin, 0.35)
        leg.plate([P2(-0.110, 0.030), P2(0.125, 0.030), P2(0.105, 0.330), P2(0.075, 0.345), P2(-0.095, 0.345), P2(-0.105, 0.330)], origin: V(pivot.x, pivot.y + 0.044, 0.425), right: V(1, 0, 0), up: V(0, 0, 1), normal: V(0, 1, 0), thickness: 0.007, bevel: 0.003)
        for z in [0.52, 0.64] { leg.cylinder(V(pivot.x, pivot.y + 0.02, z), V(pivot.x, pivot.y + 0.046, z), 0.009, sides: 10) }
        var slider = MeshKit(P.chrome, .metal)
        slider.cylinder(V(pivot.x, pivot.y, 0.56), V(pivot.x, pivot.y, axleZ - 0.02), 0.026, sides: 24)
        slider.use(P.leg, .skin, 0.3); slider.box(V(pivot.x, pivot.y, axleZ), V(0.034, 0.030, 0.034), bevel: 0.010)
        for s in [-1.0, 1.0] { slider.sweep([V(pivot.x + 0.038, pivot.y + s * 0.020, 0.640), V(pivot.x + 0.120, pivot.y + s * 0.010, 0.715), V(pivot.x + 0.034, pivot.y + s * 0.020, 0.810)], sides: 8) { _ in 0.0078 } }
        slider.use(P.steel, .metal); slider.cylinder(V(pivot.x, pivot.y, axleZ), wheelC, 0.016); slider.box(wheelC + V(-0.075, 0.056, 0.040), V(0.030, 0.017, 0.038), bevel: 0.005)
        var mw = MeshKit(); X.wheel(&mw, at: wheelC, radius: 0.196, width: 0.130)
        mw.use(P.chrome, .metal); mw.cylinder(wheelC + V(0, 0.050, 0), wheelC + V(0, 0.056, 0), 0.088, sides: 36)
        // Side brace: a tube hinged in the wing outboard of the leg and a rod hinged on the leg, sliding in it. Both follow
        // the line between their hinges, whatever the leg's angle.
        let onLeg = V(pivot.x + 0.057, pivot.y - 0.030, 0.600), inWing = V(pivot.x + 0.057, pivot.y + 0.070, 0.365)
        func line(_ g: Double) -> V {
            let a = folded * (1 - g), r = onLeg - pivot
            return pivot + V(r.x, r.y * cos(a) - r.z * sin(a), r.y * sin(a) + r.z * cos(a)) - inWing
        }
        func swing(_ g: Double) -> Double { atan2(line(g).z, line(g).y) - atan2(line(1).z, line(1).y) }
        let steps = (0...12).map { Double($0) / 12 }, along = MeshKit.unit(line(1))
        var tube = MeshKit(P.leg, .skin, 0.3), rod = MeshKit(P.chrome, .metal)
        tube.cylinder(inWing, inWing + along * 0.150, 0.0125, sides: 14); tube.cylinder(inWing + V(-0.018, 0, 0), inWing + V(0.018, 0, 0), 0.016, sides: 14)
        rod.cylinder(onLeg, onLeg - along * 0.170, 0.0075, sides: 12); rod.cylinder(onLeg + V(-0.057, 0, 0), onLeg + V(0.014, 0, 0), 0.010, sides: 12)
        for side in [1.0, -1.0] {
            func f(_ s: TriangleSoup) -> TriangleSoup { side > 0 ? s : s.mirroredY() }
            func p(_ v: V) -> V { V(v.x, v.y * side, v.z) }
            let n = side > 0 ? "right" : "left"
            let fold = RigJoint(.rotate, .gear, pivot: p(pivot), axis: V(side, 0, 0), keys: [P2(0, folded), P2(1, 0)]), strut = RigJoint(.slide, .strut(side > 0 ? 2 : 1), axis: V(0, 0, -1))
            b.parts.append(MovingPart(name: "\(n) main leg", mesh: f(leg.soup), joints: [fold]))
            b.parts.append(MovingPart(name: "\(n) main brace", mesh: f(tube.soup), joints: [RigJoint(.rotate, .gear, pivot: p(inWing), axis: V(side, 0, 0), keys: steps.map { P2($0, swing($0)) })]))
            b.parts.append(MovingPart(name: "\(n) main brace rod", mesh: f(rod.soup), joints: [RigJoint(.rotate, .gear, pivot: p(onLeg), axis: V(side, 0, 0), keys: steps.map { P2($0, swing($0) - folded * (1 - $0)) }), fold]))
            b.parts.append(MovingPart(name: "\(n) main axle", mesh: f(slider.soup), joints: [strut, fold]))
            b.parts.append(MovingPart(name: "\(n) main wheel", mesh: f(mw.soup), joints: [RigJoint(.rotate, .wheelSpin, pivot: p(wheelC), axis: V(0, -1, 0)), strut, fold]))
        }
    }

    // MARK: Small fittings

    private static func details(_ k: inout MeshKit) {
        // Position lights in the tank fairings: red left, green right. White light in the tail cone.
        for s in [-1.0, 1.0] {
            k.use(s > 0 ? P.navGreen : P.red, .skin, 0.06); k.sphere(V(S.tankX - 0.018, s * (S.tankY + S.tankRadius + 0.012), S.tankZ), 0.018, sides: 16, scale: V(1.6, 0.9, 0.9))
        }
        k.use(P.clear, .skin, 0.06); k.sphere(V(S.tailX - 0.004, 0, 0.182), 0.020, sides: 14)
        // Air scoop for the induction and oil cooler under the cowling.
        k.use(P.black, .skin, 0.42)
        let scoop = (0...24).map { i -> [V] in
            let t = Double(i) / 24, x = T.mix(1.815, 1.05, t), top = S.body(x).bot - 0.035, h = 0.135 * pow(max(0, 1 - t), 0.6) + 0.030, w = 0.125 + 0.03 * t
            return (0..<36).map { j in let a = Double(j) / 36 * 2 * .pi, c = cos(a), s = sin(a); return V(x, w * (c < 0 ? -1 : 1) * pow(abs(c), 0.55), top + h / 2 + h / 2 * (s < 0 ? -1 : 1) * pow(abs(s), 0.55)) }
        }
        // Two halves, clear of the nose wheel well between them.
        var duct = MeshKit(P.black, .skin, 0.42); duct.loft(scoop)
        let mouth = scoop[0], mid = mouth.reduce(V.zero, +) / Double(mouth.count)
        duct.loft([mouth, mouth.map { mid + ($0 - mid) * 0.86 }, mouth.map { mid + ($0 - mid) * 0.82 + V(-0.10, 0, 0) }]); duct.use(P.black, .skin, -0.85); duct.cap(mouth.map { mid + ($0 - mid) * 0.82 + V(-0.10, 0, 0) }, toward: V(1, 0, 0))
        k.add(duct.soup.split { p, _ in p.x < 1.545 ? 0.106 - abs(p.y) : -1 }.inside)
        // Two exhaust stubs behind the cowling.
        for s in [-1.0, 1.0] {
            let e = V(0.98, s * 0.30, 0.335)
            k.use(SIMD3(0.10, 0.085, 0.075), .metal); k.sweep([e + V(0.08, 0, -0.06), e, e + V(-0.07, 0, 0.060), e + V(-0.17, 0, 0.092)], sides: 20, capped: false) { _ in 0.030 }
            k.use(SIMD3(0.02, 0.018, 0.016), .skin, -0.8); k.cylinder(e + V(-0.155, 0, 0.087), e + V(-0.162, 0, 0.089), 0.027, sides: 20)
        }
        // Belly: beacon, aerial plate, cooling scoop behind the wing.
        k.use(P.aluminium, .metal); k.cylinder(V(-2.14, 0, 0.49), V(-2.14, 0, 0.522), 0.042)
        k.use(P.red, .skin, 0.08); k.lathe(V(-2.14, 0, 0.522), V(0, 0, 1), [P2(0, 0.038), P2(0.035, 0.036), P2(0.056, 0.026), P2(0.064, 0)], sides: 24)
        blade(&k, x: -2.55, z: 0.455, height: 0.085, chord: 0.135, up: 1, c: P.white * 0.8)
        k.use(P.grey, .skin)
        k.loft((0...12).map { i -> [V] in let t = Double(i) / 12, x = T.mix(-1.42, -1.75, t), h = 0.075 * sin(.pi * pow(t, 0.7)) + 0.002; return (0..<28).map { j in let a = Double(j) / 28 * 2 * .pi; return V(x, 0.095 * sin(.pi * (0.15 + 0.7 * t)) * cos(a), S.body(x).bot + h * sin(a)) } })
        k.use(P.steel, .metal); k.sweep([V(-4.02, 0, 0.33), V(-4.10, 0, 0.385), V(-4.17, 0, 0.375)], sides: 10) { _ in 0.010 }
        // Pitot tube under the left wing, stall vane on the right leading edge and vents by the windscreen.
        let pm = S.wingPoint(-2.95, 0.30, side: 1)
        k.use(P.grey, .skin); k.sweep([pm + V(0, 0, -0.01), pm + V(0.02, 0, 0.12)], sides: 14, flatten: 0.35) { _ in 0.028 }
        k.use(P.black, .skin, 0.5); k.sweep([pm + V(-0.02, 0, 0.12), pm + V(0.19, 0, 0.12)], sides: 14) { _ in 0.011 }
        let sv = S.wingPoint(2.40, 0.006, side: 1); k.use(P.steel, .metal); k.box(sv + V(0.006, 0, 0.006), V(0.016, 0.018, 0.0008), bevel: 0.0003)
        k.use(P.white, .skin, 0.3); k.sweep([V(-0.12, 0, S.body(-0.12).top + 0.004), V(-0.11, 0, S.body(-0.11).top - 0.050), V(-0.03, 0, S.body(-0.03).top - 0.075)], sides: 10, flatten: 0.4) { _ in 0.012 }
        k.use(P.white, .skin, 0.3); k.sphere(V(0.74, 0.12, -0.424), 0.050, sides: 18, scale: V(1, 1, 0.35))
    }
}
