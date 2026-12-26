// SKYFORGE — Apache-2.0
// The Seminole's outside: skin, glazing and paint cut into the geometry, and every moving part on its hinge.
// The paint scheme and the registration are SkyForge's own. The registration ends in three letters, which no real
// United States registration does, and there are no manufacturer marks.
import Foundation
import SFFlightModel
import SFInstruments
import SFPreview

enum SeminolePaint {
    typealias C = SIMD3<Float>
    static let white = C(0.80, 0.80, 0.78), navy = C(0.010, 0.026, 0.095), gold = C(0.56, 0.31, 0.055)
    static let seam = C(0.20, 0.20, 0.21), rubber = C(0.016, 0.016, 0.017), black = C(0.022, 0.022, 0.024)
    static let glass = C(0.03, 0.045, 0.05), chrome = C(0.74, 0.74, 0.76), steel = C(0.42, 0.42, 0.44), aluminium = C(0.60, 0.60, 0.62)
    static let zinc = C(0.30, 0.33, 0.17), red = C(0.70, 0.02, 0.015), green = C(0.01, 0.42, 0.08), clear = C(0.85, 0.85, 0.82)
    static let blade = C(0.030, 0.030, 0.032), bladeTip = C(0.72, 0.72, 0.70), soot = C(0.05, 0.045, 0.04)
}

enum SeminoleExterior {
    typealias V = SIMD3<Double>
    typealias P2 = SIMD2<Double>
    typealias S = SeminoleShape
    typealias P = SeminolePaint

    struct Build { var body = MeshKit(); var parts: [MovingPart] = [] }

    static func build() -> Build {
        var b = Build()
        let hull = fuselage()
        b.body.add(hull.skin)
        noseDoors(hull.doors, &b)
        b.body.add(wingFixed())
        b.body.add(finFixed())
        for side in [1.0, -1.0] { nacelle(side, &b) }
        details(&b.body)
        surfaces(&b)
        tail(&b)
        gear(&b)
        for side in [1.0, -1.0] { propeller(side, &b) }
        return b
    }

    // MARK: Tools

    /// A smooth surface through open strips (a wing wrapped from its trailing edge round the nose and back). One side of
    /// the whole sheet is outward, so thin trailing edges keep their facing.
    static func sheet(_ k: inout MeshKit, _ g: [[V]]) {
        let rows = g.count, cols = g[0].count
        var n = g, facing = 0.0
        for i in 0..<rows {
            let c = g[i].reduce(V.zero, +) / Double(cols)
            for j in 0..<cols {
                let v = MeshKit.cross(g[min(i + 1, rows - 1)][j] - g[max(i - 1, 0)][j], g[i][min(j + 1, cols - 1)] - g[i][max(j - 1, 0)])
                facing += MeshKit.dot(v, g[i][j] - c)
                n[i][j] = MeshKit.length(v) > 1e-13 ? MeshKit.unit(v) : (i > 0 ? n[i - 1][j] : V(0, 0, -1))
            }
        }
        if facing < 0 { for i in 0..<rows { for j in 0..<cols { n[i][j] = -n[i][j] } } }
        for i in 1..<rows {
            for j in 1..<cols {
                let (a, b, c, d) = (g[i - 1][j - 1], g[i - 1][j], g[i][j], g[i][j - 1]), (na, nb, nc, nd) = (n[i - 1][j - 1], n[i - 1][j], n[i][j], n[i][j - 1])
                k.triangle(a, b, c, na, nb, nc); k.triangle(a, c, d, na, nc, nd)
            }
        }
    }

    /// A dark hairline lying on the skin: panel joints, door gaps.
    static func seam(_ k: inout MeshKit, _ line: [(p: V, n: V)], width: Double = 0.0035, lift: Double = 0.0006, colour: SIMD3<Float> = P.seam) {
        guard line.count > 1 else { return }
        k.use(colour, .skin, 0.7)
        var l: [V] = [], r: [V] = []
        for i in line.indices {
            let d = MeshKit.unit(line[min(i + 1, line.count - 1)].p - line[max(i - 1, 0)].p), s = MeshKit.unit(MeshKit.cross(d, line[i].n)) * (width / 2)
            let p = line[i].p + line[i].n * lift
            l.append(p + s); r.append(p - s)
        }
        for i in 1..<line.count {
            k.triangle(l[i - 1], r[i - 1], r[i], line[i - 1].n, line[i - 1].n, line[i].n)
            k.triangle(l[i - 1], r[i], l[i], line[i - 1].n, line[i].n, line[i].n)
        }
    }

    /// Cuts an opening with depth: the skin inside `f` goes, walls run `depth` inward along the skin's normal.
    private static func opening(_ s: TriangleSoup, depth: Double, wall: SIMD3<Float>, wallField: Float = -0.6, _ f: (V) -> Double) -> (skin: TriangleSoup, hole: TriangleSoup, walls: TriangleSoup) {
        let near = s.refined(maxEdge: 0.05) { abs(f($0)) < 0.10 }.refined(maxEdge: 0.016) { abs(f($0)) < 0.03 }
        let cut = near.split { p, _ in f(p) }
        var w = MeshKit(wall, .skin, wallField)
        for e in cut.edge {
            let a = e.a - e.na * depth, b = e.b - e.nb * depth
            var n = MeshKit.cross(e.b - e.a, e.na)
            guard MeshKit.length(n) > 1e-9 else { continue }
            n = MeshKit.unit(n)
            // Walls face into the opening.
            if f((e.a + e.b) / 2 + n * 0.004) > 0 { n = -n }
            w.quad(e.a, e.b, b, a, toward: n)
        }
        return (cut.outside, cut.inside, w.soup)
    }
    private static func sunk(_ s: TriangleSoup, _ d: Double) -> TriangleSoup {
        var o = s
        for i in o.positions.indices { o.positions[i] -= o.normals[i] * Float(d) }
        return o
    }

    /// Paints between two edges (where both functions are negative). Each cut is exact on its own, so no refining is needed.
    static func band(_ s: TriangleSoup, _ c: SIMD3<Float>, _ a: (V) -> Double, _ b: (V) -> Double) -> TriangleSoup {
        let x = s.split { p, _ in a(p) }, y = x.inside.split { p, _ in b(p) }
        var out = x.outside
        out.append(y.outside); out.append(y.inside.painted(c))
        return out
    }

    /// Distance to lettering whose capitals are `height` tall, `width` strokes; `p` runs right and up from the start.
    static func lettering(_ text: String, _ p: P2, height: Double, stroke: Double) -> Double {
        let s = height / 6
        guard p.y > -height, p.y < 2 * height, p.x > -height, p.x < StrokeFont.width(of: text) * s + height else { return height }
        var x = 0.0, d = height
        for c in text.uppercased() {
            for l in StrokeFont.glyph(c) where l.count > 1 {
                for i in 1..<l.count { d = min(d, S.segment(p, P2(x + l[i - 1].x, l[i - 1].y) * s, P2(x + l[i].x, l[i].y) * s)) }
            }
            x += StrokeFont.advance(for: c)
        }
        return d - stroke / 2
    }

    // MARK: Fuselage

    static let registration = "N44SKY"

    /// Height of the paint's lower edge along the side: level at the nose, sweeping up to the tail.
    private static func sweep(_ x: Double) -> Double { S.curve([P2(2.8, 0.03), P2(1.6, -0.04), P2(0.2, -0.12), P2(-1.6, -0.21), P2(-3.4, -0.29), P2(-5.6, -0.40)], x) }

    private static func livery(_ s: TriangleSoup) -> TriangleSoup {
        func body(_ p: V) -> Double { S.curve([P2(2.8, 0.17), P2(1.6, 0.15), P2(0.0, 0.115), P2(-2.0, 0.09), P2(-4.2, 0.12), P2(-5.6, 0.20)], p.x) }
        let navy = band(s, P.navy, { sweep($0.x) - $0.z }, { $0.z - sweep($0.x) - body($0) })
        return band(navy, P.gold, { sweep($0.x) + body($0) + 0.016 - $0.z }, { $0.z - sweep($0.x) - body($0) - 0.040 })
    }

    private static func fuselage() -> (skin: TriangleSoup, doors: TriangleSoup) {
        var rows: [[V]] = []
        let count = 96
        // Close rows over the rounded nose, then every 5 cm along the cabin and 8 cm down the cone.
        var xs = (0...16).map { S.noseX - 0.62 * pow(Double($0) / 16, 1.9) }
        var x = 2.16
        while x > -1.6 { x -= 0.05; xs.append(x) }
        while x > S.tailX + 0.09 { x -= 0.09; xs.append(max(x, S.tailX)) }
        for x in xs { rows.append(S.ring(S.body(x), x: x, count: count)) }
        var k = MeshKit(P.white, .skin)
        k.loft(rows)
        k.cap(rows[rows.count - 1], toward: V(-1, 0, 0))
        var skin = livery(k.soup)

        // Registration on both sides of the tail cone, following the skin, on the white above the stripe.
        func placed(_ p: V) -> Double {
            let s0 = -2.95, ww = StrokeFont.width(of: registration) * 0.155 / 6
            guard p.x > s0 - 0.1, p.x < s0 + ww + 0.1 else { return 1 }
            return lettering(registration, P2(p.y > 0 ? p.x - s0 : s0 + ww - p.x, -0.325 - p.z), height: 0.155, stroke: 0.026)
        }
        skin = skin.refined(maxEdge: 0.05) { placed($0) < 0.12 }.refined(maxEdge: 0.012) { abs(placed($0)) < 0.035 }.painting(P.navy) { p, _ in placed(p) }

        // Windows: opening, black seal round it, glass set 5 mm in.
        let cut = opening(skin, depth: 0.012, wall: P.black, wallField: 0.8) { S.windows($0) }
        skin = cut.skin.refined(maxEdge: 0.016) { S.windows($0) < 0.03 }.painting(P.black, field: 0.75) { p, _ in S.windows(p) - 0.011 }
        // Nose wheel well. The piece cut out becomes the two doors.
        let well = opening(skin, depth: 0.22, wall: P.zinc, wallField: -0.5) { p in p.z < 0.2 ? 1 : S.box(P2(p.x, p.y), P2(1.70, 0), P2(0.56, 0.112), round: 0.03) }
        skin = well.skin
        var out = MeshKit()
        out.add(skin); out.add(cut.walls); out.add(well.walls)
        out.add(sunk(well.hole, 0.22).painted(P.zinc, .skin, field: -0.65))
        out.add(sunk(cut.hole, 0.005).painted(P.glass, .canopy, field: 0))

        // Joints: nose cone, frames, the cabin door over the right wing, the baggage door.
        func around(_ x: Double, _ a0: Double, _ a1: Double, _ n: Int = 60) -> [(p: V, n: V)] {
            (0...n).map { i in
                let a = a0 + (a1 - a0) * Double(i) / Double(n), s = S.body(x), s2 = S.body(x - 0.01)
                let p = S.point(s, x: x, angle: a), t = S.point(s, x: x, angle: a + 0.02) - S.point(s, x: x, angle: a - 0.02), l = S.point(s2, x: x - 0.01, angle: a) - p
                var m = MeshKit.unit(MeshKit.cross(t, l)); if MeshKit.dot(m, V(0, p.y, p.z - s.line)) < 0 { m = -m }
                return (p, m)
            }
        }
        /// A line on the side skin through (x, z) points.
        func side(_ pts: [P2], _ sgn: Double) -> [(p: V, n: V)] {
            var o: [(p: V, n: V)] = []
            for i in 1..<pts.count {
                let n = max(2, Int(((pts[i] - pts[i - 1]) * (pts[i] - pts[i - 1])).sum().squareRoot() / 0.02))
                for j in (i == 1 ? 0 : 1)...n {
                    let q = pts[i - 1] + (pts[i] - pts[i - 1]) * (Double(j) / Double(n)), y = S.halfWidth(q.x, z: q.y)
                    let dx = (S.halfWidth(q.x + 0.01, z: q.y) - S.halfWidth(q.x - 0.01, z: q.y)) / 0.02, dz = (S.halfWidth(q.x, z: q.y + 0.004) - S.halfWidth(q.x, z: q.y - 0.004)) / 0.008
                    o.append((V(q.x, sgn * y, q.y), MeshKit.unit(V(-dx, sgn, -dz))))
                }
            }
            return o
        }
        for x in [2.02, -1.72, -2.86, -4.05] { seam(&out, around(x, 0, 2 * .pi, 96)) }
        seam(&out, around(1.24, -0.62, .pi + 0.62, 72))
        let door = MeshKit.roundedRect(0.98, 0.80, 0.07).map { P2(0.36 + $0.x, -0.335 - $0.y) }
        var doorLine = door.map { P2(min($0.x, 0.80 + (-0.40 - $0.y) * ($0.y < -0.40 ? -1.05 : 0)), max($0.y, -0.735)) }
        doorLine.append(doorLine[0])
        seam(&out, side(doorLine, 1), width: 0.005)
        for s in [1.0, -1.0] {      // nose baggage-size access panels
            var r = MeshKit.roundedRect(0.42, 0.20, 0.03).map { P2(1.72 + $0.x, -0.23 + $0.y) }; r.append(r[0])
            seam(&out, side(r, s))
        }
        // Aft baggage door on the right, behind the cabin.
        var bag = MeshKit.roundedRect(0.40, 0.42, 0.05).map { P2(-1.42 + $0.x * 0.8, -0.12 + $0.y) }; bag.append(bag[0])
        seam(&out, side(bag, 1), width: 0.005)
        // Door handle: a flush recess and a chrome paddle.
        let hy = S.halfWidth(0.02, z: -0.235)
        out.use(P.black, .skin, 0.7); out.box(V(-0.02, hy + 0.001, -0.235), V(0.062, 0.003, 0.020), bevel: 0.002)
        out.use(P.chrome, .metal); out.box(V(-0.025, hy + 0.006, -0.235), V(0.050, 0.004, 0.011), bevel: 0.003)
        return (out.soup, well.hole)
    }

    /// Clamshell doors: open with the first and last part of the travel, one hinge along each side of the well.
    private static func noseDoors(_ hole: TriangleSoup, _ b: inout Build) {
        let halves = hole.refined(maxEdge: 0.03) { abs($0.y) < 0.04 }.split { p, _ in p.y }
        for (s, soup, name) in [(1.0, halves.outside, "right nose door"), (-1.0, halves.inside, "left nose door")] {
            let gap = soup.split { p, _ in 0.002 - p.y * s }.inside
            // The inside of the door is primer.
            var back = sunk(gap, 0.006)
            for i in back.normals.indices { back.normals[i] = -back.normals[i] }
            for t in 0..<back.triangleCount { back.positions.swapAt(3 * t + 1, 3 * t + 2) }
            var door = gap; door.append(back.painted(P.zinc, .skin, field: -0.1))
            b.parts.append(MovingPart(name: name, mesh: door, joints: [
                RigJoint(.rotate, .gear, pivot: V(1.7, s * 0.112, S.body(1.7).bot - 0.004), axis: V(-s, 0, 0), keys: [P2(0, 0), P2(0.18, 94 * .pi / 180), P2(1, 94 * .pi / 180)])]))
        }
    }

    // MARK: Wing

    /// Chord positions, tight round the nose.
    private static func chordwise(_ from: Double, _ to: Double, _ n: Int) -> [Double] {
        (0...n).map { i in let t = Double(i) / Double(n); return from + (to - from) * (1 - cos(t * .pi / 2)) }
    }
    static let flapY = (0.66, 3.50), aileronY = (3.53, 5.46), hingeU = 0.755

    /// Wing section as an open strip: upper surface from `cut` forward, round the nose, lower surface back to `cut`.
    private static func section(_ y: Double, cut: Double) -> [V] {
        // The upper skin reaches over the nose of the flap or aileron.
        let u = chordwise(0, cut, 30), top = chordwise(0, cut < 1 ? cut + 0.013 : 1, 30)
        return top.reversed().map { S.wingPoint(y, $0, side: -1) } + u.dropFirst().map { S.wingPoint(y, $0, side: 1) }
    }

    private static func wingLivery(_ s: TriangleSoup) -> TriangleSoup {
        // Right side only: the left wing is its mirror image.
        band(s.painting(P.navy) { p, _ in 5.30 - p.y }, P.gold, { 5.235 - $0.y }, { $0.y - 5.265 })
    }

    private static func wingFixed() -> TriangleSoup {
        var half = MeshKit(P.white, .skin)
        func run(_ y0: Double, _ y1: Double, _ n: Int, cut: Double) {
            let ys = (0...n).map { S.mix(y0, y1, Double($0) / Double(n)) }
            let rows = ys.map { section($0, cut: cut) }
            half.colour = P.white; half.field = 0
            sheet(&half, rows)
            // The shroud over a surface's nose, or the blunt trailing edge.
            half.colour = cut < 1 ? P.black : P.white; half.field = cut < 1 ? -0.5 : 0
            for i in 0..<n { half.quad(rows[i][0], rows[i + 1][0], rows[i + 1][60], rows[i][60], toward: V(-1, 0, 0)) }
            half.colour = P.white; half.field = 0
        }
        func rib(_ y: Double, _ toward: Double) {           // closes the ends of the cut-outs
            let a = [hingeU + 0.015] + chordwise(hingeU + 0.015, 1, 8).dropFirst()
            half.field = -0.3
            for i in 1..<a.count { half.quad(S.wingPoint(y, a[i - 1], side: -1), S.wingPoint(y, a[i], side: -1), S.wingPoint(y, a[i], side: 1), S.wingPoint(y, a[i - 1], side: 1), toward: V(0, toward, 0)) }
            half.field = 0
        }
        run(S.rootY, flapY.0, 6, cut: 1)
        run(flapY.0, flapY.1, 26, cut: hingeU + 0.015)
        run(flapY.1, aileronY.0, 1, cut: 1)
        run(aileronY.0, aileronY.1, 18, cut: hingeU + 0.015)
        run(aileronY.1, 5.60, 3, cut: 1)
        // Rounded tip, rows closing up toward the end.
        let tip = (0...12).map { 5.60 + (S.semiSpan - 5.60) * sin(Double($0) / 12 * .pi / 2) }
        sheet(&half, tip.map { section(min($0, S.semiSpan - 0.0006), cut: 1) })
        rib(flapY.0, 1); rib(flapY.1, -1); rib(aileronY.0, 1); rib(aileronY.1, -1)

        // Main gear well in the underside: a slot for the leg and a round for the wheel.
        func well(_ p: V) -> Double {
            guard p.z > S.wing(p.y).z - S.wingCamber(0.5) * 1.6 else { return 1 }
            let q = P2(p.x, p.y)
            return min(S.segment(q, P2(-0.44, 0.86), P2(-0.44, 0.88)) - 0.215, S.box(q, P2(-0.44, 1.25), P2(0.115, 0.42), round: 0.05))
        }
        // Nothing of the wing inside the cabin.
        let clear = half.soup.refined(maxEdge: 0.06) { $0.y < 0.64 }.split { p, _ in S.halfWidth(p.x, z: p.z, grow: -0.006) - p.y }.inside
        let cut = opening(clear, depth: 0.14, wall: P.zinc, wallField: -0.45, well)
        var out = MeshKit()
        out.add(wingLivery(cut.skin)); out.add(cut.walls)
        out.add(sunk(cut.hole, 0.14).painted(P.zinc, .skin, field: -0.55))

        // Joints, tank and inspection panels.
        func span(_ u: Double, _ side: Double, _ y0: Double, _ y1: Double) -> [(p: V, n: V)] {
            (0...50).map { let y = S.mix(y0, y1, Double($0) / 50); return (S.wingPoint(y, u, side: side), V(0, 0.12 * side, side)) }
        }
        func chord(_ y: Double, _ side: Double, _ u0: Double, _ u1: Double) -> [(p: V, n: V)] {
            (0...30).map { let u = S.mix(u0, u1, Double($0) / 30), p = S.wingPoint(y, u, side: side), t = S.wingPoint(y, min(1, u + 0.01), side: side) - S.wingPoint(y, max(0, u - 0.01), side: side)
                return (p, MeshKit.unit(V(-t.z, 0, t.x) * (t.x < 0 ? side : -side))) }
        }
        for s in [-1.0, 1.0] {
            seam(&out, span(0.40, s, 0.60, 5.45)); seam(&out, span(0.13, s, 2.02, 5.45))
            for y in [2.10, 3.10, 4.10, 5.10] { seam(&out, chord(y, s, 0.02, hingeU - 0.02)) }
            seam(&out, chord(5.60, s, 0.02, 0.98))
        }
        for y in [2.55, 3.45, 4.55] {                       // round inspection covers underneath
            let c = S.wingPoint(y, 0.56, side: 1)
            seam(&out, (0...24).map { i in let a = Double(i) / 24 * 2 * .pi; var p = c + V(cos(a), sin(a), 0) * 0.062; p.z = S.wingPoint(p.y, 0.56 - cos(a) * 0.062 / S.wing(y).chord, side: 1).z; return (p, V(0, 0.12, 1)) })
        }
        var both = out.soup
        both.append(out.soup.mirroredY())
        var k = MeshKit(); k.add(both)
        // Black walkway on the right wing root.
        k.use(P.rubber, .skin, 0.95)
        k.loft((0...10).map { i in (0...24).map { j in S.wingPoint(S.mix(0.60, 0.98, Double(i) / 10), S.mix(0.17, 0.735, Double(j) / 24), side: -1, lift: 0.0015) } }, closed: false, toward: V(0, 0, -1))
        return k.soup
    }

    /// Flap or aileron: round nose, sharp trailing edge, closed ends.
    private static func trailing(_ y0: Double, _ y1: Double, rows n: Int, gap: Double) -> TriangleSoup {
        var k = MeshKit(P.white, .skin)
        let us = (0...12).map { S.mix(hingeU + 0.035, 1, pow(Double($0) / 12, 0.85)) }
        func strip(_ y: Double) -> [V] {
            let a = S.wingPoint(y, us[0], side: -1, lift: -gap), b = S.wingPoint(y, us[0], side: 1, lift: -gap), c = (a + b) / 2, r = MeshKit.length(a - b) / 2
            let up = (a - b) / (2 * r), ahead = V(-up.z, 0, up.x) * (up.z < 0 ? 1 : -1)
            let nose = (1..<10).map { i -> V in let t = Double(i) / 10 * .pi; return c + up * (r * cos(t)) + ahead * (r * 1.15 * sin(t)) }
            return us.reversed().map { S.wingPoint(y, $0, side: -1, lift: -gap * (1 - $0)) } + nose + us.map { S.wingPoint(y, $0, side: 1, lift: -gap * (1 - $0)) }
        }
        let rows = (0...n).map { strip(S.mix(y0, y1, Double($0) / Double(n))) }
        sheet(&k, rows)
        for i in 0..<n { k.quad(rows[i][0], rows[i + 1][0], rows[i + 1][rows[0].count - 1], rows[i][rows[0].count - 1], toward: V(-1, 0, 0)) }
        k.cap(rows[0], toward: V(0, -1, 0)); k.cap(rows[n], toward: V(0, 1, 0))
        return k.soup
    }

    private static func surfaces(_ b: inout Build) {
        var flap = MeshKit(); flap.add(trailing(flapY.0 + 0.006, flapY.1 - 0.006, rows: 22, gap: 0.002))
        // Stiffening beads, as on the real pressed skins.
        for i in 0..<14 {
            let y = 0.80 + Double(i) * 0.20
            seam(&flap, (0...10).map { let u = S.mix(0.83, 0.985, Double($0) / 10); return (S.wingPoint(y, u, side: -1), MeshKit.unit(V(-0.2, 0, -1))) }, width: 0.006, colour: P.white * 0.72)
        }
        var ail = MeshKit(); ail.add(wingLivery(trailing(aileronY.0 + 0.006, aileronY.1 - 0.006, rows: 16, gap: 0.002)))
        for i in 0..<9 {
            let y = 3.65 + Double(i) * 0.20
            seam(&ail, (0...10).map { let u = S.mix(0.83, 0.985, Double($0) / 10); return (S.wingPoint(y, u, side: -1), MeshKit.unit(V(-0.2, 0, -1))) }, width: 0.006, colour: (y > 5.24 ? P.navy : P.white) * 0.72)
        }
        // Static wicks.
        ail.use(P.black, .skin, 0.8)
        for y in [4.7, 5.1, 5.4] { let e = S.wingPoint(y, 1, side: 0); ail.tube(e, e + V(-0.11, 0, 0.004), 0.0022, sides: 6) }
        func hinge(_ y0: Double, _ y1: Double, _ u: Double, _ drop: Double) -> (V, V) {
            let a = S.wingPoint(y0, u, side: 1) + V(0, 0, drop), c = S.wingPoint(y1, u, side: 1) + V(0, 0, drop)
            return (a, c - a)
        }
        // The flap pivots below the wing, so it moves back as it drops and opens its slot. Its brackets hang underneath.
        let f = hinge(flapY.0, 2.1, hingeU + 0.035, 0.050), a = hinge(aileronY.0, aileronY.1, hingeU + 0.03, -0.012)
        flap.use(P.white, .skin)
        for y in [0.86, 1.33, 2.05, 2.75, 3.38] {
            let p = S.wingPoint(y, hingeU + 0.035, side: 1)
            flap.plate([P2(-0.03, 0.055), P2(0.03, 0.055), P2(0.155, -0.008), P2(-0.01, -0.012)], origin: V(p.x, y - 0.004, p.z), right: V(-1, 0, 0), up: V(0, 0, 1), normal: V(0, 1, 0), thickness: 0.008)
        }
        func m(_ v: V) -> V { V(v.x, -v.y, v.z) }
        // A positive angle takes the trailing edge down on both sides: the axis always runs to the right.
        b.parts.append(MovingPart(name: "right flap", mesh: flap.soup, joints: [RigJoint(.rotate, .flap, pivot: f.0, axis: f.1)]))
        b.parts.append(MovingPart(name: "left flap", mesh: flap.soup.mirroredY(), joints: [RigJoint(.rotate, .flap, pivot: m(f.0), axis: -m(f.1))]))
        b.parts.append(MovingPart(name: "right aileron", mesh: ail.soup, joints: [RigJoint(.rotate, .rightAileron, pivot: a.0, axis: a.1)]))
        b.parts.append(MovingPart(name: "left aileron", mesh: ail.soup.mirroredY(), joints: [RigJoint(.rotate, .leftAileron, pivot: m(a.0), axis: -m(a.1))]))
    }

    // MARK: Tail

    private static func finPoint(_ z: Double, _ u: Double, _ side: Double) -> V {
        let f = S.fin(z), c = f.lead - f.trail
        return V(f.lead - u * c, side * S.symmetric(u, 0.095) * c, z)
    }
    private static func finPaint(_ s: TriangleSoup) -> TriangleSoup {
        // Navy sweeps up from the tail cone, with a gold line above it.
        func d(_ p: V, _ o: Double) -> Double { -0.94 + o + (p.x + 5.0) * 0.55 - p.z }
        return band(s.painting(P.navy) { p, _ in -d(p, 0) }, P.gold, { d($0, 0.047) }, { -d($0, 0.075) })
    }

    private static func finFixed() -> TriangleSoup {
        let u = chordwise(0, S.rudderHinge, 22)
        var k = MeshKit(P.white, .skin)
        let rows = (0...36).map { i -> [V] in
            let z = S.mix(-0.30, -1.405, Double(i) / 36)
            return u.reversed().map { finPoint(z, $0, -1) } + u.dropFirst().map { finPoint(z, $0, 1) }
        }
        sheet(&k, rows)
        k.use(P.black, .skin, -0.5)
        for i in 1..<rows.count { k.quad(rows[i - 1][0], rows[i][0], rows[i][44], rows[i - 1][44], toward: V(-1, 0, 0)) }
        var out = MeshKit(); out.add(finPaint(k.soup))
        // Cap fairing that carries the tailplane.
        out.use(P.white, .skin)
        out.loft((0...20).map { i -> [V] in
            let t = Double(i) / 20, x = S.mix(-4.70, -5.68, t), r = 0.062 * pow(sin(.pi * pow(t, 0.62)), 0.75) + 0.0005
            return (0..<24).map { j in let a = Double(j) / 24 * 2 * .pi; return V(x, r * cos(a), -1.412 + 0.62 * r * sin(a)) }
        })
        // Red beacon.
        out.use(P.aluminium, .metal); out.cylinder(V(-4.98, 0, -1.445), V(-4.98, 0, -1.492), 0.034)
        out.use(P.red, .skin, 0.08); out.lathe(V(-4.98, 0, -1.492), V(0, 0, -1), [P2(0, 0.031), P2(0.035, 0.030), P2(0.058, 0.022), P2(0.068, 0)], sides: 20)
        for z in [-0.72, -1.06] {
            for s in [-1.0, 1.0] { seam(&out, (0...16).map { (finPoint(z, S.mix(0.01, S.rudderHinge - 0.01, Double($0) / 16), s), V(0, s, 0)) }) }
        }
        return out.soup
    }

    private static func tail(_ b: inout Build) {
        // Rudder.
        do {
            var k = MeshKit(P.white, .skin)
            let u0 = S.rudderHinge + 0.03, us = (0...10).map { S.mix(u0, 1, Double($0) / 10) }
            let rows = (0...30).map { i -> [V] in
                let z = S.mix(-0.405, -1.385, Double(i) / 30), a = finPoint(z, u0, -1), c = V(a.x, 0, z), r = abs(a.y)
                let nose = (1..<8).map { j -> V in let t = Double(j) / 8 * .pi; return c + V(sin(t) * r * 1.1, -cos(t) * r, 0) }
                return us.reversed().map { finPoint(z, $0, -1) } + nose + us.map { finPoint(z, $0, 1) }
            }
            sheet(&k, rows)
            for i in 1..<rows.count { k.quad(rows[i - 1][0], rows[i][0], rows[i][rows[0].count - 1], rows[i - 1][rows[0].count - 1], toward: V(-1, 0, 0)) }
            k.cap(rows[0], toward: V(0, 0, 1)); k.cap(rows[30], toward: V(0, 0, -1))
            var r = MeshKit(); r.add(finPaint(k.soup))
            for i in 0..<6 {
                let z = -0.55 - Double(i) * 0.14
                for s in [-1.0, 1.0] { seam(&r, (0...6).map { (finPoint(z, S.mix(0.72, 0.98, Double($0) / 6), s), V(0, s, 0)) }, width: 0.006, colour: P.seam * 1.6) }
            }
            // White tail light at the foot.
            r.use(P.clear, .skin, 0.06); r.sphere(finPoint(-0.44, 1, 0) + V(-0.006, 0, 0), 0.020, sides: 12)
            let foot = finPoint(-0.405, S.rudderHinge + 0.012, 0), head = finPoint(-1.385, S.rudderHinge + 0.012, 0)
            // Positive: trailing edge to the right (+y). Turning −x toward +y is negative about +z.
            b.parts.append(MovingPart(name: "rudder", mesh: r.soup, joints: [RigJoint(.rotate, .rudder, pivot: V(foot.x, 0, foot.z), axis: -(V(foot.x, 0, foot.z) - V(head.x, 0, head.z)))]))
        }
        // One-piece tailplane with the anti-servo tab along its trailing edge.
        let span = S.stabilatorSpan, z0 = S.stabilatorZ
        func st(_ y: Double) -> (lead: Double, chord: Double, t: Double) {
            let a = abs(y), k = max(0, (a - (span - 0.16)) / 0.16), r = max(0, 1 - k * k).squareRoot()
            let c = 0.80 - 0.10 * a / span
            return (-4.915 - 0.03 * a - 0.18 * (1 - r), c - 0.24 * (1 - r), max(0.02, r))
        }
        func pt(_ y: Double, _ u: Double, _ s: Double) -> V { let q = st(y); return V(q.lead - u * q.chord, y, z0 + s * S.symmetric(u, 0.10) * q.chord * q.t) }
        let tabU = 0.80, tabY = 1.42
        var k = MeshKit(P.white, .skin)
        func run(_ y0: Double, _ y1: Double, _ n: Int, _ cut: Double, round: Bool = false) {
            let u = chordwise(0, cut, 22)
            let rows = (0...n).map { i -> [V] in
                let t = Double(i) / Double(n), y = S.mix(y0, y1, round ? sin(t * .pi / 2) : t)
                return u.reversed().map { pt(y, $0, -1) } + u.dropFirst().map { pt(y, $0, 1) }
            }
            sheet(&k, rows)
            if cut < 1 { k.use(P.black, .skin, -0.4); for i in 0..<n { k.quad(rows[i][0], rows[i + 1][0], rows[i + 1][44], rows[i][44], toward: V(-1, 0, 0)) }; k.use(P.white, .skin) }
        }
        run(-tabY, tabY, 40, tabU)
        for s in [-1.0, 1.0] {
            run(s * tabY, s * (span - 0.16), 4, 1); run(s * (span - 0.16), s * (span - 0.0004), 10, 1, round: true)
            let ends = [tabU, 0.9, 1.0]
            for i in 1..<3 { k.quad(pt(s * tabY, ends[i - 1], -1), pt(s * tabY, ends[i], -1), pt(s * tabY, ends[i], 1), pt(s * tabY, ends[i - 1], 1), toward: V(0, -s, 0)) }
        }
        var e = MeshKit()
        e.add([1.0, -1.0].reduce(k.soup) { o, q in band(o.painting(P.navy) { p, _ in 1.50 - p.y * q }, P.gold, { 1.452 - $0.y * q }, { $0.y * q - 1.480 }) })
        for s in [-1.0, 1.0] {
            seam(&e, (0...40).map { (pt(S.mix(-1.6, 1.6, Double($0) / 40), 0.32, s), V(0, 0, s)) })
            for y in [-1.0, -0.5, 0.5, 1.0] { seam(&e, (0...14).map { (pt(y, S.mix(0.01, tabU - 0.01, Double($0) / 14), s), V(0, 0, s)) }) }
        }
        let hinge = RigJoint(.rotate, .elevator, pivot: V(S.stabilatorPivotX, 0, z0), axis: V(0, 1, 0))
        b.parts.append(MovingPart(name: "stabilator", mesh: e.soup, joints: [hinge]))
        // Tab.
        var t = MeshKit(P.white, .skin)
        let us = (0...6).map { S.mix(tabU + 0.018, 1, Double($0) / 6) }
        let rows = (0...30).map { i -> [V] in
            let y = S.mix(-tabY + 0.006, tabY - 0.006, Double(i) / 30), a = pt(y, us[0], -1), r = z0 - a.z
            let nose = (1..<6).map { j -> V in let q = Double(j) / 6 * .pi; return V(a.x + sin(q) * r, y, z0 - cos(q) * r) }
            return us.reversed().map { pt(y, $0, -1) } + nose + us.map { pt(y, $0, 1) }
        }
        sheet(&t, rows)
        t.cap(rows[0], toward: V(0, -1, 0)); t.cap(rows[30], toward: V(0, 1, 0))
        for i in 0..<30 { t.quad(rows[i][0], rows[i + 1][0], rows[i + 1][rows[0].count - 1], rows[i][rows[0].count - 1], toward: V(-1, 0, 0)) }
        let tp = V(pt(0, tabU + 0.018, 0).x, 0, z0)
        // The tab moves the same way as the tailplane, about 1.2 times as far, and the trim wheel shifts it.
        b.parts.append(MovingPart(name: "anti-servo tab", mesh: t.soup, joints: [
            RigJoint(.rotate, .elevator, pivot: tp, axis: V(0, 1, 0), gain: 0.8), RigJoint(.rotate, .trim, pivot: tp, axis: V(0, 1, 0), gain: 0.16), hinge]))
    }

    // MARK: Engines

    private static func nacelle(_ side: Double, _ b: inout Build) {
        // Built for the right engine and mirrored: the cowlings are alike.
        let cy = S.engineY
        var rows: [[V]] = []
        // The front face rolls over a 7 cm radius onto the nose bowl.
        for i in 0...6 { let r = Double(6 - i) / 6 * 0.20; rows.append(S.ring(S.nacelle(S.nacelleFront), x: S.nacelleFront + 0.002 * r, centreY: cy, count: 72, grow: -0.055 - r)) }
        for i in 1...9 { let a = Double(i) / 9 * .pi / 2; rows.append(S.ring(S.nacelle(S.nacelleFront - 0.055), x: S.nacelleFront - 0.055 * (1 - cos(a)), centreY: cy, count: 72, grow: -0.055 * (1 - sin(a)))) }
        var x = S.nacelleFront - 0.055
        while x > S.nacelleAft + 0.05 { x -= 0.05; rows.append(S.ring(S.nacelle(x), x: max(x, S.nacelleAft), centreY: cy, count: 72)) }
        var k = MeshKit(P.white, .skin)
        k.loft(rows)
        k.cap(rows[0], toward: V(1, 0, 0))
        // Two cooling inlets beside the spinner and the carburettor scoop below it.
        func inlet(_ p: V) -> Double {
            guard p.x > 1.33 else { return 1 }
            let q = P2(abs(p.y - cy), p.z)
            return min(S.box(q, P2(0.166, -0.052), P2(0.060, 0.054), round: 0.045), S.box(q, P2(0, 0.200), P2(0.062, 0.026), round: 0.025))
        }
        func stripe(_ p: V) -> Double { -0.055 - 0.035 * (p.x - 0.4) - p.z }
        // The stripe stops at the nose bowl.
        let bowl = k.soup.split { p, _ in 1.30 - p.x }
        var skin = band(band(bowl.outside, P.navy, { stripe($0) }, { -stripe($0) - 0.115 }), P.gold, { stripe($0) + 0.129 }, { -stripe($0) - 0.147 })
        skin.append(bowl.inside)
        let cut = opening(skin, depth: 0.11, wall: P.aluminium * 0.6, wallField: -0.35, inlet)
        skin = cut.skin
        var out = MeshKit(); out.add(skin); out.add(cut.walls)
        // Behind the inlets: the front cylinders' fins in the dark.
        out.add(sunk(cut.hole, 0.11).painted(P.black, .skin, field: -0.6))
        out.use(P.steel, .skin, -0.45)
        for s in [-1.0, 1.0] { for i in 0..<9 { out.box(V(S.nacelleFront - 0.085, cy + s * 0.166, -0.092 + Double(i) * 0.0105), V(0.020, 0.050, 0.0016), bevel: 0.0005) } }
        // Joints: nose bowl, upper cowl, cowl latches.
        func line(_ x: Double, _ a0: Double, _ a1: Double) -> [(p: V, n: V)] {
            (0...50).map { i in let a = S.mix(a0, a1, Double(i) / 50), p = S.point(S.nacelle(x), x: x, angle: a, centreY: cy); return (p, MeshKit.unit(V(0, p.y - cy, p.z))) }
        }
        seam(&out, line(1.30, 0, 2 * .pi)); seam(&out, line(0.62, .pi, 2 * .pi))
        for a in [0.0, Double.pi] {
            seam(&out, (0...30).map { i in let x = S.mix(1.30, 0.62, Double(i) / 30), p = S.point(S.nacelle(x), x: x, angle: a, centreY: cy); return (p, V(0, cos(a), 0)) })
            for x in [1.18, 0.96, 0.74] {
                let p = S.point(S.nacelle(x), x: x, angle: a, centreY: cy)
                out.use(P.aluminium, .metal); out.box(p + V(0, cos(a) * 0.002, 0), V(0.026, 0.003, 0.010), bevel: 0.0015)
            }
        }
        // Fuel filler on top of the tank bay, with its placard ring.
        let ft = V(-0.12, cy + 0.02, S.point(S.nacelle(-0.12), x: -0.12, angle: 1.5 * .pi).z)
        out.use(P.red, .skin, 0.4); out.cylinder(ft + V(0, 0, 0.004), ft + V(0, 0, -0.0015), 0.058, sides: 28)
        out.use(P.aluminium, .metal); out.cylinder(ft + V(0, 0, 0.004), ft + V(0, 0, -0.007), 0.042, sides: 28)
        out.use(P.steel, .metal); out.box(ft + V(0, 0, -0.008), V(0.030, 0.005, 0.003), bevel: 0.001)
        // Exhaust stub under the cowling.
        let ex = V(0.42, cy + 0.12, 0.335)
        out.use(P.soot * 2.2, .metal)
        out.sweep([ex + V(0.10, 0, -0.05), ex, ex + V(-0.07, 0, 0.055), ex + V(-0.18, 0, 0.082)], sides: 20, capped: false) { _ in 0.029 }
        out.use(P.soot * 0.5, .skin, -0.8); out.cylinder(ex + V(-0.165, 0, 0.078), ex + V(-0.172, 0, 0.080), 0.026, sides: 20)
        // Cowl flap opening, the flap itself is a part.
        func gap(_ p: V) -> Double { p.z < 0.2 ? 1 : S.box(P2(p.x, p.y - cy), P2(0.225, -0.055), P2(0.145, 0.105), round: 0.02) }
        let c2 = opening(out.soup, depth: 0.05, wall: P.black, wallField: -0.4, gap)
        var fixed = c2.skin; fixed.append(c2.walls); fixed.append(sunk(c2.hole, 0.05).painted(P.black, .skin, field: -0.8))
        var plate = c2.hole.split { p, _ in gap(p) + 0.004 }.inside
        let inner = sunk(plate, 0.006)
        var back = inner; for i in back.normals.indices { back.normals[i] = -back.normals[i] }
        for t in 0..<back.triangleCount { back.positions.swapAt(3 * t + 1, 3 * t + 2) }
        plate.append(back.painted(P.aluminium * 0.7, .skin, field: -0.2))
        let hz = S.point(S.nacelle(0.365), x: 0.365, angle: .pi / 2, centreY: cy).z

        let index = side > 0 ? 0 : 1, name = side > 0 ? "right" : "left"
        b.body.add(side > 0 ? fixed : fixed.mirroredY())
        // Hinged at its front edge; open is the trailing edge down 25 degrees.
        b.parts.append(MovingPart(name: "\(name) cowl flap", mesh: side > 0 ? plate : plate.mirroredY(),
                                  joints: [RigJoint(.rotate, .cowlFlap(index), pivot: V(0.365, side * cy, hz - 0.004), axis: V(0, 1, 0), keys: [P2(0, 0), P2(1, 25 * .pi / 180)])]))
    }

    private static func propeller(_ side: Double, _ b: inout Build) {
        let index = side > 0 ? 0 : 1, name = side > 0 ? "right" : "left"
        let hub = V(S.hubX, side * S.engineY, S.hubZ)
        // Seen from the cockpit the left propeller turns clockwise and the right one the other way.
        let spin = RigJoint(.rotate, .propeller(index), pivot: hub, axis: V(1, 0, 0), gain: -side)
        var s = MeshKit(P.white, .skin)
        s.lathe(V(hub.x - 0.055, 0, hub.z), V(1, 0, 0), [P2(0, 0.120), P2(0.004, 0.146), P2(0.012, 0.150)], sides: 40)
        // Pointed-round spinner in navy with a polished tip.
        let shell = (0...18).map { i -> P2 in let t = Double(i) / 18; return P2(0.012 + 0.30 * t, 0.150 * pow(max(0, 1 - pow(t, 1.75)), 0.80)) }
        s.use(P.navy, .skin, 0.12); s.lathe(V(hub.x - 0.055, 0, hub.z), V(1, 0, 0), Array(shell[0...13]), sides: 40)
        s.use(P.chrome, .metal); s.lathe(V(hub.x - 0.055, 0, hub.z), V(1, 0, 0), Array(shell[13...18]), sides: 40)
        s.use(P.black, .skin, 0.6)
        for d in [-1.0, 1.0] { s.cylinder(V(hub.x, d * 0.118, hub.z), V(hub.x, d * 0.1475, hub.z), 0.052, sides: 20) }
        var blade = MeshKit(P.blade, .skin, 0.38)
        // Twisted blade, outward along +y, turning toward +z (the left engine's way).
        let r0 = 0.115, r1 = S.propellerRadius, pitch = tan(12.4 * .pi / 180) * 0.75 * S.propellerRadius
        let chordKeys = [P2(1.0, 0.055), P2(0.97, 0.100), P2(0.90, 0.128), P2(0.70, 0.150), P2(0.45, 0.158), P2(0.28, 0.132), P2(0.17, 0.082), P2(0.12, 0.070)]
        let thickKeys = [P2(1.0, 0.055), P2(0.75, 0.080), P2(0.45, 0.125), P2(0.28, 0.24), P2(0.17, 0.72), P2(0.12, 1.0)]
        func ring(_ r: Double) -> [V] {
            let f = r / S.propellerRadius, c = S.curve(chordKeys, f), t = S.curve(thickKeys, f)
            let a = atan(pitch / max(r, 0.22)), cs = cos(a), sn = sin(a)
            return (0..<28).map { i in
                let q = Double(i) / 28 * 2 * .pi, u = 0.5 + 0.5 * cos(q)
                let bulge = t > 0.6 ? sin(q) : (sin(q) > 0 ? 1.45 : -0.55) * abs(S.symmetric(1 - u, 1) / 0.5)
                let along = (u - 0.62) * c, lift = bulge * c * t / 2
                return V(hub.x + along * sn + lift * cs, r, hub.z + along * cs - lift * sn)
            }
        }
        let radii = (0...30).map { S.mix(r0, r1, pow(Double($0) / 30, 0.92)) }
        blade.loft(radii.map(ring)); blade.cap(ring(r1), toward: V(0, 1, 0))
        let painted = blade.soup.painting(P.bladeTip, field: 0.38) { p, _ in 0.845 - p.y }
        /// Half a turn about the shaft for the second blade.
        let half = RigTransform.rotate(.pi, axis: V(1, 0, 0), pivot: V(0, 0, hub.z))
        for (n, second) in [("A", false), ("B", true)] {
            var m = second ? painted.transformed(half) : painted
            if side > 0 { m = m.mirroredY() }
            m = m.transformed(.slide(V(0, side * S.engineY, 0)))
            let out = V(0, (second ? -1 : 1) * (side > 0 ? -1.0 : 1.0), 0)
            // Coarser pitch turns the leading edge forward.
            let feather = RigJoint(.rotate, .bladePitch(index), pivot: hub, axis: out * (side > 0 ? -1 : 1), keys: [P2(0, 0), P2(1, 67.6 * .pi / 180)])
            b.parts.append(MovingPart(name: "\(name) propeller blade \(n)", mesh: m, joints: [feather, spin], visibility: RigVisibility(.propellerBlur(index), max: 0.97)))
        }
        b.parts.append(MovingPart(name: "\(name) spinner", mesh: s.soup.transformed(.slide(V(0, side * S.engineY, 0))), joints: [spin]))
    }

    // MARK: Landing gear

    private static func wheel(_ k: inout MeshKit, at c: V, radius r: Double, width w: Double) {
        // Tyre with shoulders and grooves, then the hub in two halves.
        k.use(P.rubber, .skin, 0.92)
        let h = w / 2, hr = r * 0.52
        var tread: [P2] = [P2(-h * 0.72, hr), P2(-h * 0.95, r * 0.66), P2(-h, r * 0.80), P2(-h * 0.88, r * 0.93), P2(-h * 0.66, r * 0.985)]
        for g in [-0.42, 0.0, 0.42] { tread += [P2(h * (g - 0.07), r), P2(h * (g - 0.045), r * 0.965), P2(h * (g + 0.045), r * 0.965), P2(h * (g + 0.07), r)] }
        tread += [P2(h * 0.66, r * 0.985), P2(h * 0.88, r * 0.93), P2(h, r * 0.80), P2(h * 0.95, r * 0.66), P2(h * 0.72, hr)]
        k.lathe(c, V(0, 1, 0), tread, sides: 44)
        k.use(P.white * 0.9, .skin, 0.35)
        for s in [-1.0, 1.0] {
            k.lathe(c, V(0, s, 0), [P2(h * 0.72, hr), P2(h * 0.80, hr * 0.97), P2(h * 0.74, hr * 0.86), P2(h * 0.42, hr * 0.70), P2(h * 0.42, hr * 0.42), P2(h * 0.78, hr * 0.34), P2(h * 0.84, 0)].reversed().reversed(), sides: 32)
            k.use(P.steel, .metal)
            for i in 0..<6 { let a = Double(i) / 6 * 2 * .pi, q = c + V(cos(a), 0, sin(a)) * hr * 0.56 + V(0, s * h * 0.42, 0); k.cylinder(q, q + V(0, s * 0.008, 0), 0.007, sides: 6) }
            k.use(P.white * 0.9, .skin, 0.35)
        }
    }

    private static func gear(_ b: inout Build) {
        // Nose leg: folds back into the nose. It steers and its strut compresses.
        let np = V(2.12, 0, 0.12), axle = V(2.12, 0, S.groundZ - 0.178)
        let retract = RigJoint(.rotate, .gear, pivot: np, axis: V(0, 1, 0), keys: [P2(0, -87 * .pi / 180), P2(1, 0)])
        let steer = RigJoint(.rotate, .noseSteer, pivot: axle, axis: V(0, 0, 1))
        var up = MeshKit(P.white, .skin, 0.3)
        up.cylinder(V(np.x, 0, np.z - 0.05), V(np.x, 0, 0.60), 0.034, sides: 24)
        up.cylinder(V(np.x, 0, 0.585), V(np.x, 0, 0.625), 0.041, sides: 24)
        up.cylinder(V(np.x, -0.13, np.z), V(np.x, 0.13, np.z), 0.022, sides: 16)
        up.tube(V(np.x + 0.02, 0.028, 0.50), V(np.x + 0.32, 0.028, 0.20), 0.011); up.tube(V(np.x + 0.02, -0.028, 0.50), V(np.x + 0.32, -0.028, 0.20), 0.011)
        // Two landing lights on the leg.
        for s in [-1.0, 1.0] {
            let c = V(np.x + 0.045, s * 0.060, 0.43)
            up.use(P.black, .skin, 0.6); up.lathe(c, V(1, 0, 0), [P2(-0.035, 0), P2(-0.030, 0.020), P2(0.006, 0.043), P2(0.016, 0.043), P2(0.016, 0.038)], sides: 28)
            up.use(P.clear, .metal); up.lathe(c, V(1, 0, 0), [P2(0.008, 0.038), P2(0.014, 0.022), P2(0.016, 0)], sides: 28)
        }
        var low = MeshKit(P.chrome, .metal)
        low.cylinder(V(np.x, 0, 0.50), V(np.x, 0, 0.735), 0.025, sides: 24)
        low.use(P.white, .skin, 0.3)
        low.box(V(np.x, 0, 0.748), V(0.034, 0.066, 0.020), bevel: 0.008)
        for s in [-1.0, 1.0] { low.sweep([V(np.x, s * 0.058, 0.748), V(np.x, s * 0.064, 0.84), V(axle.x, s * 0.064, axle.z + 0.018)], sides: 14, flatten: 0.42, up: V(1, 0, 0)) { t in 0.030 - 0.007 * t } }
        low.use(P.steel, .metal); low.cylinder(axle + V(0, -0.080, 0), axle + V(0, 0.080, 0), 0.013)
        // Torque link.
        low.use(P.white, .skin, 0.3)
        for s in [-1.0, 1.0] { low.sweep([V(np.x - 0.036, s * 0.020, 0.612), V(np.x - 0.115, s * 0.010, 0.675), V(np.x - 0.030, s * 0.022, 0.742)], sides: 8) { _ in 0.0075 } }
        var nw = MeshKit(); wheel(&nw, at: axle, radius: 0.178, width: 0.106)
        // Compression slides the wheel up its own strut.
        let nose = RigJoint(.slide, .strut(0), axis: V(0, 0, -1))
        b.parts.append(MovingPart(name: "nose leg", mesh: up.soup, joints: [retract]))
        b.parts.append(MovingPart(name: "nose fork", mesh: low.soup, joints: [steer, nose, retract]))
        b.parts.append(MovingPart(name: "nose wheel", mesh: nw.soup, joints: [RigJoint(.rotate, .wheelSpin, pivot: axle, axis: V(0, -1, 0)), steer, nose, retract]))

        // Main legs: fold inboard into the wing. The door travels with the leg.
        let pivot = V(-0.44, 1.605, 0.155), wheelAt = V(-0.44, 1.605, S.groundZ - 0.196)
        var leg = MeshKit(P.white, .skin, 0.3)
        leg.cylinder(pivot + V(0, 0, -0.03), V(pivot.x, pivot.y, 0.66), 0.038, sides: 24)
        leg.cylinder(V(pivot.x, pivot.y, 0.64), V(pivot.x, pivot.y, 0.68), 0.045, sides: 24)
        leg.cylinder(pivot + V(-0.12, 0, 0), pivot + V(0.12, 0, 0), 0.026, sides: 18)
        leg.sweep([V(pivot.x, pivot.y - 0.03, 0.50), V(pivot.x, pivot.y - 0.20, 0.33), V(pivot.x, pivot.y - 0.34, 0.225)], sides: 10) { _ in 0.013 }
        leg.use(P.black, .skin, 0.7)
        leg.sweep([V(pivot.x - 0.035, pivot.y, 0.24), V(pivot.x - 0.046, pivot.y + 0.01, 0.50), V(pivot.x - 0.060, pivot.y + 0.02, 0.72), V(pivot.x - 0.045, pivot.y - 0.01, 0.84)], sides: 8) { _ in 0.0055 }
        leg.use(P.white, .skin)
        // Door: shaped like the well, just outboard of the leg.
        leg.plate([P2(-0.108, 0.105), P2(0.108, 0.105), P2(0.108, 0.62), P2(0.075, 0.665), P2(-0.075, 0.665), P2(-0.108, 0.62)], origin: V(pivot.x, pivot.y + 0.062, pivot.z), right: V(1, 0, 0), up: V(0, 0, 1), normal: V(0, 1, 0), thickness: 0.008, bevel: 0.003)
        for z in [0.36, 0.58] { leg.cylinder(V(pivot.x, pivot.y + 0.02, z), V(pivot.x, pivot.y + 0.064, z), 0.010, sides: 10) }
        var slider = MeshKit(P.chrome, .metal)
        slider.cylinder(V(pivot.x, pivot.y, 0.58), V(pivot.x, pivot.y, wheelAt.z - 0.02), 0.028, sides: 24)
        slider.use(P.white, .skin, 0.3)
        slider.box(V(pivot.x, pivot.y, wheelAt.z), V(0.036, 0.034, 0.036), bevel: 0.010)
        for s in [-1.0, 1.0] { slider.sweep([V(pivot.x + 0.040, pivot.y + s * 0.022, 0.665), V(pivot.x + 0.130, pivot.y + s * 0.010, 0.765), V(pivot.x + 0.036, pivot.y + s * 0.022, 0.880)], sides: 8) { _ in 0.008 } }
        // Brake caliper and disc on the wheel's inner face. The wheel sits inboard of the leg.
        let hub = wheelAt + V(0, -0.108, 0)
        slider.use(P.steel, .metal); slider.cylinder(wheelAt, hub, 0.017); slider.box(hub + V(-0.075, 0.066, 0.045), V(0.030, 0.018, 0.040), bevel: 0.005)
        var mw = MeshKit(); wheel(&mw, at: hub, radius: 0.196, width: 0.148)
        mw.use(P.chrome, .metal); mw.cylinder(hub + V(0, 0.060, 0), hub + V(0, 0.066, 0), 0.088, sides: 36)
        for side in [1.0, -1.0] {
            func f(_ s: TriangleSoup) -> TriangleSoup { side > 0 ? s : s.mirroredY() }
            func p(_ v: V) -> V { V(v.x, v.y * side, v.z) }
            let n = side > 0 ? "right" : "left", i = side > 0 ? 2 : 1
            let fold = RigJoint(.rotate, .gear, pivot: p(pivot), axis: V(side, 0, 0), keys: [P2(0, 83 * .pi / 180), P2(1, 0)])
            let strut = RigJoint(.slide, .strut(i), axis: V(0, 0, -1))
            b.parts.append(MovingPart(name: "\(n) main leg", mesh: f(leg.soup), joints: [fold]))
            b.parts.append(MovingPart(name: "\(n) main axle", mesh: f(slider.soup), joints: [strut, fold]))
            b.parts.append(MovingPart(name: "\(n) main wheel", mesh: f(mw.soup), joints: [RigJoint(.rotate, .wheelSpin, pivot: p(hub), axis: V(0, -1, 0)), strut, fold]))
        }
    }

    // MARK: Small fittings

    private static func details(_ k: inout MeshKit) {
        // Pitot mast under the left wing.
        let pm = S.wingPoint(-3.05, 0.36, side: 1)
        k.use(P.white, .skin); k.sweep([pm + V(0, 0, -0.01), pm + V(0.01, 0, 0.13)], sides: 14, flatten: 0.35) { _ in 0.030 }
        k.use(P.black, .skin, 0.5); k.sweep([pm + V(-0.02, 0, 0.13), pm + V(0.13, 0, 0.13)], sides: 14) { _ in 0.012 }
        // Wing tip lights: red left, green right, a strobe behind each.
        for s in [-1.0, 1.0] {
            let c = S.wingPoint(s * 5.83, 0.16, side: 0)
            k.use(P.aluminium, .metal); k.sphere(c + V(-0.03, 0, 0), 0.018, sides: 12, scale: V(3.2, 1, 0.9))
            k.use(s > 0 ? P.green : P.red, .skin, 0.06); k.sphere(c + V(0.015, s * 0.010, 0), 0.021, sides: 16, scale: V(1.5, 1, 0.9))
            k.use(P.clear, .skin, 0.06); k.sphere(c + V(-0.065, s * 0.012, 0), 0.017, sides: 14, scale: V(1.6, 1, 0.9))
        }
        // Aerials: two on the roof, one transponder and one marker blade under the belly, whip pair on the fin.
        func blade(_ x: Double, _ up: Double, _ h: Double, _ c: Double) {
            let z = up < 0 ? S.body(x).top : S.body(x).bot
            k.use(P.white, .skin, 0.3)
            k.loft((0...6).map { i -> [V] in
                let t = Double(i) / 6
                return (0..<16).map { j in let a = Double(j) / 16 * 2 * .pi; return V(x - 0.5 * h * t + c * (1 - 0.45 * t) * cos(a), 0.0075 * (1 - 0.4 * t) * sin(a), z + up * (h * t - 0.004)) }
            })
        }
        blade(-0.45, -1, 0.24, 0.075); blade(-1.55, -1, 0.24, 0.075); blade(-0.75, 1, 0.09, 0.035); blade(-1.9, 1, 0.14, 0.05)
        k.use(P.black, .skin, 0.7)
        for s in [-1.0, 1.0] { k.tube(V(-5.02, s * 0.03, -1.22), V(-5.42, s * 0.36, -1.30), 0.0035, sides: 6) }
        // Entry step behind the right wing.
        k.use(P.steel, .metal); k.sweep([V(-1.62, 0.36, 0.26), V(-1.68, 0.44, 0.50), V(-1.68, 0.50, 0.55)], sides: 10) { _ in 0.011 }
        k.use(P.rubber, .skin, 0.95); k.box(V(-1.68, 0.535, 0.555), V(0.055, 0.050, 0.008), bevel: 0.004)
        // Tail skid.
        k.use(P.steel, .metal); k.sweep([V(-4.86, 0, -0.18), V(-5.02, 0, -0.02), V(-5.16, 0, -0.05)], sides: 10) { _ in 0.010 }
        // Outside air thermometer through the windscreen, heater inlet on the nose.
        k.use(P.chrome, .metal); let t = S.body(0.72).top; k.tube(V(0.735, 0.14, t + 0.018), V(0.77, 0.14, t - 0.028), 0.0032)
        k.use(P.black, .skin, -0.6); k.sphere(V(2.44, 0, -0.262), 0.045, sides: 16, scale: V(1.4, 1, 0.45))
    }
}
