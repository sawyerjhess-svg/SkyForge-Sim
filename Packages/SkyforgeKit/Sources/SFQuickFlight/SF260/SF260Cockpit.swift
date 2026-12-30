// SKYFORGE — Apache-2.0
// The SF.260's cabin: two seats side by side under a sliding canopy, a control stick for each pilot, one throttle,
// propeller and mixture lever between them, gear and flap levers, fuel selector, trim wheel, switches, breakers and
// harnesses. Everything the pilot can move is a part with a joint. The layout is SkyForge's own arrangement of the
// controls the real aircraft has; positions are estimates.
import Foundation
import SFFlightModel
import SFInstruments
import SFPreview
import SFSystems

enum SF260Cockpit {
    typealias V = SIMD3<Double>
    typealias P2 = SIMD2<Double>
    typealias C = SIMD3<Float>
    typealias S = SF260Shape
    typealias T = SeminoleShape
    typealias P = SF260Paint
    typealias K = SeminoleCockpit                     // shared lettering

    /// Left seat. The default view puts the horizon in the upper third and the whole panel below it.
    static let eye = V(-0.300, -0.262, -0.530)
    static let lookDown = 17.0 * Double.pi / 180, verticalFOVDegrees = 62.0

    // MARK: Panel plane

    static let panelX = 0.380, tilt = 9.0 * Double.pi / 180, panelTop = -0.392, panelBottom = 0.135
    static let up = V(sin(tilt), 0, -cos(tilt)), toPilot = V(-cos(tilt), 0, -sin(tilt)), right = V(0, 1, 0)
    /// Point of the panel at a height and a distance right of the middle; `off` comes out toward the pilot.
    static func at(_ y: Double, _ z: Double, _ off: Double = 0) -> V { V(panelX - (z + 0.16) * tan(tilt), y, z) + toPilot * off }

    /// Middle of each screen: right, height.
    static func centre(_ s: SF260Panel.Screen) -> P2 {
        switch s {
        case .pilot: P2(-0.262, -0.215)
        case .annunciators: P2(0.080, -0.364)
        case .engine: P2(0.080, -0.215)
        case .display: P2(0.346, -0.272)
        case .status: P2(0.346, -0.147)
        case .gear: P2(-0.040, -0.026)
        }
    }
    static let screens: [CockpitScreen] = SF260Panel.Screen.allCases.map { s in
        let c = centre(s), h = s.size, u = up * (h.height / 2), r = right * (h.width / 2), o = at(c.x, c.y, 0.0052)
        // About 6 pixels a millimetre: text stays crisp at the close-up.
        let k = s == .display ? 1.5 : 2.0
        return CockpitScreen(id: s.rawValue, corners: [o + u - r, o + u + r, o - u + r, o - u - r], pixelWidth: Int(s.units.width * k), pixelHeight: Int(s.units.height * k))
    }

    static let panelGrey = C(0.150, 0.156, 0.160), dark = C(0.020, 0.020, 0.022), black = C(0.040, 0.040, 0.041), leather = C(0.068, 0.063, 0.059), olive = C(0.135, 0.140, 0.085)
    static let liner = C(0.300, 0.302, 0.285), wallGrey = C(0.240, 0.250, 0.240), carpet = C(0.070, 0.071, 0.076), ink = C(0.80, 0.80, 0.76), knob = C(0.016, 0.016, 0.017)
    static let strap = C(0.016, 0.052, 0.225), piping = C(0.21, 0.21, 0.20), zinc = P.zinc

    struct Build { var body = MeshKit(); var parts: [MovingPart] = [] }

    static func build() -> (body: MeshKit, parts: [MovingPart], screens: [CockpitScreen]) {
        var b = Build()
        shell(&b)
        panel(&b)
        switches(&b)
        quadrant(&b)
        gearAndFlaps(&b)
        pedestal(&b)
        for s in [-1.0, 1.0] { stick(s, &b); pedals(s, &b); seat(s, &b.body) }
        bench(&b.body)
        fittings(&b)
        return (b.body, b.parts, screens)
    }

    static func label(_ k: inout MeshKit, _ text: String, _ y: Double, _ z: Double, size: Double = 0.0046, colour: C? = nil, off: Double = 0.0004) {
        K.text3(&k, text, origin: at(y, z, off), right: right, up: up, normal: toPilot, size: size, colour: colour ?? ink)
    }
    /// A slotted or cross-head screw set into a surface.
    static func screw(_ k: inout MeshKit, _ p: V, _ n: V, _ r: Double = 0.0026, turn: Double = 0.6) {
        let (a, c) = MeshKit.perpendicular(n), d = a * cos(turn) + c * sin(turn), e = c * cos(turn) - a * sin(turn)
        k.use(P.steel, .metal); k.lathe(p, n, [P2(-0.0002, r), P2(r * 0.22, r * 0.92), P2(r * 0.32, r * 0.5), P2(r * 0.32, 0)], sides: 14)
        k.use(C(0.003, 0.003, 0.003), .cabin, 0.9)
        k.box(p + n * (r * 0.32), V(r * 0.66, r * 0.13, 0.00005), bevel: 0.00002, frame: (d, e, n)); k.box(p + n * (r * 0.32), V(r * 0.13, r * 0.66, 0.00005), bevel: 0.00002, frame: (d, e, n))
    }

    // MARK: Cabin shell

    static let cabinFront = 0.80, cabinAft = -1.47, floorZ = 0.470, wall = 0.020
    /// Half width of the lining.
    static func half(_ x: Double, _ z: Double) -> Double { S.halfWidth(x, z: z, grow: -wall + 0.002) }

    /// The point of the window's outline on the outer skin that faces a point of its outline on the lining.
    private static func reveal(_ p: V, _ n: V) -> V {
        var q = p - n * (wall + 0.002)
        for _ in 0..<4 {
            let f = S.windows(q), h = 1e-4
            let g = V(S.windows(q + V(h, 0, 0)) - f, S.windows(q + V(0, h, 0)) - f, S.windows(q + V(0, 0, h)) - f) / h
            let along = g - n * MeshKit.dot(g, n), l = MeshKit.dot(along, g)
            if l > 0.05 { q -= along * (f / l) }
        }
        return q
    }

    /// The arch where the canopy meets the windscreen: points of the lining from the left sill over the top to the right.
    static func arch(_ dx: Double, inset: Double) -> [V] {
        (0...64).map { i in
            let a = .pi * (1.06 + 0.88 * Double(i) / 64)          // left, over the top, right
            var x = 0.0, p = V.zero
            for _ in 0..<8 {
                p = T.point(S.body(x), x: x, angle: a, grow: -wall - inset)
                x = dx + (p.z < -0.66 ? 0.010 + (p.z + 0.66) * 0.191 : 0.168 - (-0.162 - p.z) * 0.317)
            }
            return V(x, p.y, p.z)
        }
    }

    private static func shell(_ b: inout Build) {
        // Lining: the fuselage's own sections, set in, with the same window outlines cut out.
        var rows: [[V]] = []
        var x = cabinFront
        while x > cabinAft { rows.append(T.ring(S.body(x), x: x, count: 128, grow: -wall)); x -= 0.040 }
        var l = MeshKit(liner, .fabric, 0.85)
        l.loft(rows, inward: true)
        var s = l.soup.split { p, _ in p.z - floorZ }.inside
        // Painted metal below the sill, trim cloth above it.
        let low = s.refined(maxEdge: 0.03) { abs($0.z + 0.150) < 0.04 }.split { p, _ in -0.150 - p.z }
        s = low.outside
        s.append(low.inside.painted(wallGrey, .crackle, field: 0.55))
        let near = s.refined(maxEdge: 0.05) { abs(S.windows($0)) < 0.10 }.refined(maxEdge: 0.016) { abs(S.windows($0, grow: 0.004)) < 0.03 }
        let cut = near.split { p, _ in S.windows(p, grow: 0.004) }
        let lining = cut.outside.refined(maxEdge: 0.02) { abs(S.slides($0)) < 0.03 }.split { p, _ in S.slides(p) }
        b.body.add(lining.outside)
        var top = MeshKit(); top.add(lining.inside)

        // Window surrounds: metal reveals with a rubber lip, on the windscreen and on the canopy.
        var fixed = MeshKit(), slides = MeshKit()
        for e in cut.edge {
            let a = reveal(e.a, e.na), d = reveal(e.b, e.nb)
            var n = MeshKit.cross(e.b - e.a, e.na)
            guard MeshKit.length(n) > 1e-9 else { continue }
            n = MeshKit.unit(n)
            if S.windows((e.a + e.b) / 2 + n * 0.004, grow: 0.004) > 0 { n = -n }
            func put(_ k: inout MeshKit) {
                k.use(black, .crackle, 0.5); k.quad(e.a, e.b, d, a, toward: n)
                let i0 = e.a + e.na * 0.0045, i1 = e.b + e.nb * 0.0045
                k.quad(e.a - n * 0.016, e.b - n * 0.016, i1 - n * 0.0125, i0 - n * 0.0125, toward: e.na)
                k.quad(i0 - n * 0.0125, i1 - n * 0.0125, i1 - n * 0.004, i0 - n * 0.004, toward: e.na)
                k.use(P.rubber, .cabin, 0.55)
                k.quad(i0 - n * 0.004, i1 - n * 0.004, i1 + n * 0.001, i0 + n * 0.001, toward: e.na); k.quad(i0 + n * 0.001, i1 + n * 0.001, e.b, e.a, toward: n)
            }
            if S.slides((e.a + e.b) / 2) < 0 { put(&slides) } else { put(&fixed) }
        }
        b.body.add(fixed.soup); top.add(slides.soup)

        // Floor, bulkheads.
        b.body.use(carpet, .carpet, 1)
        for i in 0..<30 {
            let x0 = T.mix(cabinFront, cabinAft, Double(i) / 30), x1 = T.mix(cabinFront, cabinAft, Double(i + 1) / 30), a = half(x0, floorZ), d = half(x1, floorZ)
            for j in 0..<16 { let u = Double(j) / 8 - 1, v = Double(j + 1) / 8 - 1; b.body.quad(V(x0, a * u, floorZ), V(x0, a * v, floorZ), V(x1, d * v, floorZ), V(x1, d * u, floorZ), toward: V(0, 0, -1)) }
        }
        b.body.use(zinc * 0.7, .crackle, 0.7); b.body.cap(T.ring(S.body(cabinFront), x: cabinFront, count: 64, grow: -wall + 0.002), toward: V(-1, 0, 0))
        b.body.use(liner * 0.6, .fabric, 0.9); b.body.cap(T.ring(S.body(cabinAft), x: cabinAft + 0.03, count: 64, grow: -wall + 0.002), toward: V(1, 0, 0))

        // Windscreen arch, fixed: a black tube frame with bolts. The canopy's own front bow sits right behind it.
        b.body.use(black, .crackle, 0.5); b.body.sweep(arch(0.016, inset: 0.010), sides: 14, flatten: 0.75) { _ in 0.0115 }
        top.use(black, .crackle, 0.5); top.sweep(arch(-0.012, inset: 0.008), sides: 14, flatten: 0.75) { _ in 0.0100 }
        let bow = arch(-0.012, inset: 0.0160)
        for i in stride(from: 3, to: 62, by: 6) { screw(&top, bow[i], MeshKit.unit(V(0, -bow[i].y, 0.10 - bow[i].z)), 0.0030, turn: Double(i)) }
        // Handle and lock lever at the top of the canopy bow.
        let h = bow[32] + V(-0.022, 0, 0.010)
        top.use(P.aluminium, .metal); top.box(h + V(0, 0, -0.004), V(0.020, 0.040, 0.004), bevel: 0.002)
        top.use(P.red * 0.8, .cabin, 0.35); top.sweep([h + V(0, -0.03, 0.002), h + V(-0.012, -0.02, 0.018), h + V(-0.016, 0.03, 0.020), h + V(-0.016, 0.060, 0.018)], sides: 12) { _ in 0.0062 }
        // Side handles to pull it along.
        for s in [-1.0, 1.0] {
            let y = s * (half(-0.08, -0.225) - 0.004)
            top.use(P.aluminium, .metal); top.sweep([V(-0.035, y, -0.225), V(-0.040, y - s * 0.030, -0.225), V(-0.120, y - s * 0.030, -0.222), V(-0.125, y, -0.222)], sides: 12) { _ in 0.0058 }
            // Rail along the sill with its slot, and the bolts that hold it.
            b.body.use(P.aluminium, .metal)
            func rail(_ off: Double, _ z: Double) -> [V] { (0...40).map { let x = T.mix(0.14, -1.42, Double($0) / 40), zz = z - max(0, -0.70 - x) * 0.15; return V(x, s * (half(x, zz) - off), zz) } }
            b.body.sweep(rail(0.006, -0.146), sides: 10, flatten: 0.6, up: V(0, 0, 1)) { _ in 0.0095 }
            b.body.use(C(0.005, 0.005, 0.005), .cabin, 0.8); b.body.sweep(rail(0.0120, -0.146), sides: 6) { _ in 0.0042 }
            for i in 0..<15 { let x = 0.10 - Double(i) * 0.100, z = -0.128 - max(0, -0.70 - x) * 0.15; screw(&b.body, V(x, s * (half(x, z) - 0.0012), z), V(0, -s, 0), 0.0030, turn: Double(i) * 1.7) }
            side(s, &b.body)
        }
        // Roof stiffener with two reading lights.
        let spine = (0...26).map { i -> V in let x = T.mix(-0.075, -1.36, Double(i) / 26); return V(x, 0, S.body(x).top + wall + 0.004) }
        top.use(black, .crackle, 0.55); top.sweep(spine, sides: 14, flatten: 0.45, up: V(0, 1, 0)) { _ in 0.024 }
        for x in [-0.42, -0.86] {
            let z = S.body(x).top + wall + 0.012
            top.use(dark, .cabin, 0.4); top.lathe(V(x, 0, z), V(0, 0, 1), [P2(0, 0.020), P2(0.010, 0.018), P2(0.013, 0.013), P2(0.006, 0.011), P2(0.005, 0)], sides: 24)
        }
        b.parts.append(MovingPart(name: "canopy frame", mesh: top.soup, joints: [SF260Exterior.canopyJoint]))
    }

    /// Side wall: padded panel, arm rest, map pocket, ribs with rivets, air outlet.
    private static func side(_ s: Double, _ k: inout MeshKit) {
        func y(_ x: Double, _ z: Double, _ off: Double = 0) -> V { V(x, s * (half(x, z) - off), z) }
        // Padded leather panel between the ribs, stitched round its edge.
        for (x0, x1) in [(0.02, -0.62), (-0.70, -1.22)] {
            let z0 = -0.095, z1 = 0.185
            k.use(leather * 1.25, .leather, 0.55)
            let g = (0...28).map { i -> [V] in (0...16).map { j in
                let u = Double(i) / 28 * 2 - 1, v = Double(j) / 16 * 2 - 1, x = T.mix(x0, x1, Double(i) / 28), z = T.mix(z0, z1, Double(j) / 16)
                let puff = 0.0155 * pow(max(0, 1 - pow(abs(u), 12)), 0.4) * pow(max(0, 1 - pow(abs(v), 7)), 0.4), quilt = 0.0035 * pow(abs(sin(Double(i) / 28 * .pi * (x0 > 0 ? 7 : 6))), 0.45)
                return y(x, z, puff + (puff > 0.01 ? quilt : 0)) } }
            k.loft(g, closed: false, toward: V(0, -s, 0))
        }
        // Arm rest.
        k.use(leather, .leather, 0.5)
        k.sweep((0...16).map { let x = T.mix(-0.08, -0.56, Double($0) / 16); return y(x, -0.030, 0.030) }, sides: 18, flatten: 0.85, up: V(0, 1, 0)) { t in 0.031 * min(1, 0.55 + 7 * min(t, 1 - t)) }
        k.use(piping, .cabin, 0.8)
        for i in 0..<40 { let p = y(T.mix(-0.10, -0.54, Double(i) / 39), -0.052, 0.040); k.box(p, V(0.0035, 0.0007, 0.0007), bevel: 0.0003) }
        // Map pocket with papers in it.
        let g = (0...12).map { i -> [V] in let x = T.mix(0.26, 0.05, Double(i) / 12), e = pow(sin(Double(i) / 12 * .pi), 0.5); return (0...8).map { j in y(x, T.mix(0.05, 0.27, Double(j) / 8), 0.004 + 0.032 * e * (1 - Double(j) / 8 * 0.6)) } }
        k.use(olive, .fabric, 0.9); k.loft(g, closed: false, toward: V(0, -s, 0))
        k.use(C(0.55, 0.54, 0.47), .cabin, 0.85); k.box(y(0.155, 0.035, 0.016), V(0.075, 0.0025, 0.055), bevel: 0.0005); k.use(C(0.08, 0.16, 0.30), .cabin, 0.6); k.box(y(0.150, 0.045, 0.022), V(0.070, 0.0018, 0.050), bevel: 0.0005)
        // Structural ribs with rivets.
        for x in [0.33, -0.66, -1.26] {
            k.use(wallGrey * 0.9, .crackle, 0.55)
            k.sweep((0...20).map { y(x, T.mix(-0.12, 0.44, Double($0) / 20), 0.003) }, sides: 8, flatten: 0.45, up: V(0, 1, 0)) { _ in 0.018 }
            k.use(P.aluminium * 0.8, .metal); for i in 0..<14 { let p = y(x, -0.10 + Double(i) * 0.040, 0.0105); k.sphere(p, 0.0028, sides: 10, scale: V(1, 0.5, 1)) }
        }
        // Eyeball air outlet ahead, and the intercom box with its jacks and leads.
        let v = y(0.27, -0.075, 0.004)
        k.use(dark, .cabin, 0.4); k.lathe(v, MeshKit.unit(V(-0.5, -s, -0.15)), [P2(-0.02, 0.030), P2(0.010, 0.030), P2(0.0135, 0.026), P2(0.008, 0.0215), P2(0.010, 0.017), P2(0.013, 0.010), P2(0.006, 0.0085), P2(0.004, 0)], sides: 32)
        let q = y(-0.10, 0.235, 0.012)
        k.use(panelGrey, .crackle, 0.5); k.box(q, V(0.048, 0.013, 0.030), bevel: 0.003)
        k.use(P.chrome, .metal); for d in [-0.024, 0.0] { k.lathe(q + V(d, -s * 0.013, 0), V(0, -s, 0), [P2(0, 0.0062), P2(0.003, 0.0058), P2(0.003, 0.0032), P2(0.0005, 0.003)], sides: 18) }
        k.use(knob, .cabin, 0.4); k.lathe(q + V(0.026, -s * 0.013, 0), V(0, -s, 0), [P2(0, 0.0085), P2(0.009, 0.0078), P2(0.0105, 0.006), P2(0.0105, 0)], sides: 20)
        let lead = (0...40).map { i -> V in let t = Double(i) / 40; return V(-0.124 - 0.36 * t, q.y - s * (0.020 + 0.018 * sin(t * .pi)), 0.235 + 0.145 * sin(t * .pi) - 0.12 * t) }
        k.use(P.rubber, .cabin, 0.55); k.sweep(lead, sides: 10) { _ in 0.0030 }
        k.use(P.gold, .metal); k.cylinder(lead[0] + V(0, s * 0.008, 0), lead[0] + V(0, -s * 0.001, 0), 0.0038, sides: 14)
    }

    // MARK: Panel

    static func edge(_ z: Double) -> Double { S.halfWidth(at(0, z).x, z: z, grow: -wall + 0.004) }
    private static func panel(_ b: inout Build) {
        var k = MeshKit(panelGrey, .crackle, 0.55)
        // Face from side wall to side wall.
        let rows = 40
        let grid = (0...rows).map { i -> [V] in let z = T.mix(panelTop, panelBottom, Double(i) / Double(rows)), e = edge(z); return (0...56).map { at(T.mix(-e, e, Double($0) / 56), z) } }
        k.loft(grid, closed: false, toward: toPilot)
        // Rolled lower lip, and sub-panels joined by dark gaps and screws.
        k.use(leather, .leather, 0.6)
        let e = edge(panelBottom) - 0.004
        k.sweep((0...30).map { at(T.mix(-e, e, Double($0) / 30), panelBottom) }, sides: 14) { _ in 0.012 }
        func gap(_ y0: Double, _ z0: Double, _ y1: Double, _ z1: Double) {
            k.use(C(0.004, 0.004, 0.004), .cabin, 1)
            k.box(at((y0 + y1) / 2, (z0 + z1) / 2, 0.0001), V(0.0002, max(0.0006, abs(y1 - y0) / 2), max(0.0006, abs(z1 - z0) / 2)), bevel: 0.0001, frame: (toPilot, right, up))
        }
        gap(-0.500, -0.064, -0.080, -0.064); gap(-0.0585, -0.385, -0.0585, 0.125); gap(0.2215, -0.385, 0.2215, 0.125); gap(0.2215, -0.095, 0.500, -0.095)
        for (y, z) in [(-0.485, -0.076), (-0.485, -0.052), (-0.072, -0.076), (-0.072, -0.052), (-0.470, -0.200), (-0.072, 0.105), (-0.490, 0.105), (0.236, -0.083), (0.236, -0.107), (0.490, -0.083), (0.490, -0.107), (0.236, 0.110), (0.485, 0.110), (-0.045, 0.050), (0.208, -0.050)] { screw(&k, at(y, z, 0.0002), toPilot, 0.0034, turn: y * 40) }

        // Glare shield: leather over foam, arched, out to the windscreen. It turns down along both sides.
        let depth = 14
        let gs = (0...depth).map { i -> [V] in
            let t = Double(i) / Double(depth), x = T.mix(at(0, panelTop).x - 0.060, 0.655, t), e = max(0.05, S.halfWidth(x, z: -0.400, grow: -wall + 0.004))
            return (0...48).map { j in
                let u = Double(j) / 48 * 2 - 1, round = 1 - pow(abs(u), 6)
                return V(x, u * e, -0.398 - 0.018 * round * sin(min(1, t * 2.2) * .pi / 2) + 0.03 * pow(abs(u), 8) + 0.004 * t)
            }
        }
        k.use(leather * 0.8, .leather, 0.75); k.loft(gs, closed: false, toward: V(0, 0, -1))
        k.sweep(gs[0].map { $0 + V(0.005, 0, 0.009) }, sides: 18) { _ in 0.0150 }
        k.quad(gs[0][0] + V(0.005, 0, 0.022), gs[0][48] + V(0.005, 0, 0.022), at(gs[0][48].y, panelTop + 0.004), at(gs[0][0].y, panelTop + 0.004), toward: V(0, 0, 1))
        for s in [-1.0, 1.0] {
            k.loft((0...16).map { i -> [V] in let x = T.mix(at(0, panelTop).x - 0.052, 0.68, Double(i) / 16); return (0...12).map { j in let z = T.mix(-0.385, -0.130, Double(j) / 12); return V(x + (x < 0.4 ? -(z + 0.385) * 0.16 : 0), s * max(0.04, S.halfWidth(x, z: z, grow: -wall - 0.003)), z) } }, closed: false, toward: V(0, -s, 0))
        }
        // Stitching along the padded edge.
        k.use(piping, .cabin, 0.9)
        for i in 0..<110 { let u = (Double(i) + 0.5) / 110 * 1.86 - 0.93, j = (u + 1) * 24, a = gs[1][Int(j)], c = gs[1][min(48, Int(j) + 1)], p = a + (c - a) * (j - j.rounded(.down)); k.box(p + V(0, 0, -0.0004), V(0.0006, 0.0030, 0.0006), bevel: 0.0003) }

        // A raised plate behind every screen, screws in its corners.
        for s in SF260Panel.Screen.allCases {
            let c = centre(s), h = s.size, m = s == .display ? 0.013 : 0.0065
            k.use(s == .display ? dark : panelGrey * 0.60, s == .display ? .cabin : .crackle, s == .display ? 0.35 : 0.5)
            k.plate(MeshKit.roundedRect(h.width + 2 * m, h.height + 2 * m, 0.006), origin: at(c.x, c.y), right: right, up: up, normal: toPilot, thickness: 0.005, bevel: 0.0014)
            guard s != .annunciators && s != .gear else { continue }
            for (i, j) in [(-1.0, -1.0), (1, -1), (-1, 1), (1, 1)] { screw(&k, at(c.x + i * (h.width / 2 + m - 0.0045), c.y + j * (h.height / 2 + m - 0.0045), 0.0050), toPilot, 0.0026, turn: i + j * 2) }
        }
        // Metal bezels standing proud round every dial, four screws each, with an adjusting knob where the real one has one.
        func bezel(_ y: Double, _ z: Double, _ r: Double, screws: Bool = true) {
            k.use(C(0.030, 0.030, 0.032), .cabin, 0.30)
            k.lathe(at(y, z, 0.0050), toPilot, [P2(0, r * 1.125), P2(0.0040, r * 1.118), P2(0.0062, r * 1.085), P2(0.0066, r * 1.050), P2(0.0062, r * 1.030), P2(0.0006, r * 1.004)], sides: 72)
            if screws { for i in 0..<4 { let a = (Double(i) + 0.5) * .pi / 2; screw(&k, at(y + r * 1.225 * cos(a), z + r * 1.225 * sin(a), 0.0050), toPilot, 0.0023, turn: Double(i) + y * 30) } }
        }
        let pilot = centre(.pilot)
        for i in PanelInstrument.sixPack {
            guard let o = SF260Panel.offset(i) else { continue }
            bezel(pilot.x + o.x, pilot.y - o.y, SF260Panel.dialRadius)
            guard i == .altimeter || i == .heading || i == .attitude else { continue }
            let q = at(pilot.x + o.x + (i == .attitude ? 0 : -0.047), pilot.y - o.y + (i == .attitude ? 0.0575 : 0.047), 0.008)
            k.use(knob, .cabin, 0.35); k.lathe(q, toPilot, [P2(0, 0.0075), P2(0.009, 0.0068), P2(0.0105, 0.0055), P2(0.0105, 0)], sides: 24)
        }
        let engine = centre(.engine), status = centre(.status)
        for d in SF260Panel.engineDials { bezel(engine.x + d.x, engine.y - d.y, SF260Panel.dialRadius) }
        for d in SF260Panel.statusDials { bezel(status.x + d.x, status.y - d.y, SF260Panel.statusRadius, screws: false) }
        // Knobs beside the flight display.
        let disp = centre(.display)
        for dy in [-0.09, -0.03, 0.03, 0.09] { k.use(knob, .cabin, 0.35); k.lathe(at(disp.x + dy, disp.y + 0.0835, 0.0045), toPilot, [P2(0, 0.0052), P2(0.007, 0.0047), P2(0.0078, 0.0040), P2(0.0078, 0)], sides: 20) }
        // Placards.
        k.use(C(0.012, 0.012, 0.012), .cabin, 0.4); k.plate(MeshKit.roundedRect(0.345, 0.0105, 0.002), origin: at(-0.262, -0.0655), right: right, up: up, normal: toPilot, thickness: 0.0008, bevel: 0.0002)
        label(&k, "VNE 236   VA 182   GEAR AND FLAPS 110   GEAR DOWN 125 KIAS", -0.262, -0.0655, size: 0.0044, off: 0.0010)
        k.use(P.aluminium, .metal); k.plate(MeshKit.roundedRect(0.074, 0.013, 0.002), origin: at(0.345, 0.112), right: right, up: up, normal: toPilot, thickness: 0.0008, bevel: 0.0002)
        label(&k, "SF.260 EA  M.M. 55121", 0.345, 0.112, size: 0.0044, colour: C(0.01, 0.01, 0.01), off: 0.0010)
        b.body.add(k.soup)
    }

    // MARK: Switches

    /// Panel switches in order: channel, name, control it works.
    static let toggles: [(id: String, name: String, control: SystemControlID)] = [
        ("battery", "BATT", .battery), ("alternator.0", "ALT", .generator(0)), ("mag.0.left", "L MAG", .magnetos(0)), ("mag.0.right", "R MAG", .magnetos(0)),
        ("starter.0", "START", .starter(0)), ("pump.0", "FUEL P", .fuelPump(0)), ("avionics", "AVION", .avionics),
        ("pitot", "PITOT", .pitotHeat), ("beacon", "BCN", .beacon), ("nav", "NAV", .navLights),
        ("strobes", "STROBE", .strobes), ("landing", "LAND", .landingLight), ("taxi", "TAXI", .taxiLight)]

    private static func switches(_ b: inout Build) {
        // Metal toggles in two rows left of the quadrant, under the flight instruments. Guard posts between the first ones.
        for (i, r) in toggles.enumerated() {
            let row = i / 7, y = -0.452 + Double(i % 7) * 0.0580, z = row == 0 ? -0.018 : 0.064, o = at(y, z)
            b.body.use(P.steel, .metal)
            b.body.lathe(o, toPilot, [P2(0, 0.0092), P2(0.0008, 0.0092), P2(0.0012, 0.0080)], sides: 28)
            b.body.lathe(o + toPilot * 0.0008, toPilot, [P2(0, 0.0078), P2(0.0030, 0.0074), P2(0.0036, 0.0060)], sides: 6)
            b.body.lathe(o + toPilot * 0.0040, toPilot, [P2(-0.002, 0.0056), P2(0.0040, 0.0056), P2(0.0046, 0.0044), P2(0.0030, 0.0036)], sides: 24)
            label(&b.body, r.name, y, z + 0.0300, size: 0.0056); label(&b.body, "ON", y, z - 0.0190, size: 0.0038, colour: ink * 0.8)
            var k = MeshKit(P.chrome, .metal)
            let hinge = o + toPilot * 0.0055
            k.lathe(hinge, toPilot, [P2(-0.002, 0.0026), P2(0.008, 0.0026), P2(0.018, 0.0039), P2(0.0205, 0.0036), P2(0.0218, 0.0020), P2(0.0220, 0)], sides: 20)
            if r.id == "battery" || r.id.hasPrefix("starter") {
                k.use(r.id == "battery" ? P.red * 0.7 : C(0.55, 0.30, 0.02), .cabin, 0.35); k.lathe(hinge, toPilot, [P2(0.0085, 0.0030), P2(0.0100, 0.0046), P2(0.0205, 0.0056), P2(0.0232, 0.0045), P2(0.0238, 0)], sides: 24)
            }
            b.parts.append(MovingPart(name: "\(r.name) switch", mesh: k.soup,
                                      joints: [RigJoint(.rotate, .switch(r.id), pivot: hinge, axis: right, keys: [P2(0, 0.40), P2(1, -0.40)])], control: r.id.hasPrefix("mag.") ? r.id : r.control.name))
        }
        for y in [-0.481, -0.423] { b.body.use(P.red * 0.7, .cabin, 0.4); b.body.sweep([at(y, -0.036), at(y, -0.034, 0.018), at(y, -0.002, 0.018), at(y, 0.000)], sides: 10) { _ in 0.0020 } }
        // Circuit breakers on the right side of the lower panel: pop out when pulled.
        let breakers: [Circuit] = [.avionics, .gear, .flaps, .fuelPumps, .starter, .lights, .pitotHeat, .alternatorField]
        let names = ["AVION", "GEAR", "FLAPS", "PUMP", "START", "LIGHTS", "PITOT", "ALT FLD"], amps = ["15", "20", "10", "5", "10", "10", "7", "5"]
        for (i, c) in breakers.enumerated() {
            let y = 0.250 + Double(i) * 0.0325, z = -0.052
            b.body.use(P.steel, .metal); b.body.lathe(at(y, z), toPilot, [P2(0, 0.0088), P2(0.0030, 0.0084), P2(0.0030, 0.0062)], sides: 6)
            label(&b.body, names[i], y, z + 0.0180, size: 0.0037)
            var k = MeshKit(knob, .cabin, 0.4); k.lathe(at(y, z), toPilot, [P2(-0.004, 0.0058), P2(0.0062, 0.0058), P2(0.0074, 0.0048), P2(0.0074, 0)], sides: 24)
            k.use(ink, .cabin, 0.5); k.lathe(at(y, z, 0.0008), toPilot, [P2(0, 0.00595), P2(0.0016, 0.00595)], sides: 24)
            K.text3(&k, amps[i], origin: at(y, z, 0.0077), right: right, up: up, normal: toPilot, size: 0.0040, colour: ink)
            b.parts.append(MovingPart(name: "\(names[i]) breaker", mesh: k.soup, joints: [RigJoint(.slide, .switch("breaker.\(c.rawValue)"), axis: toPilot, keys: [P2(0, 0), P2(1, 0.007)])], control: SystemControlID.breaker(c).name))
        }
        // Pull knobs below them.
        for (i, item) in [("heater", "HEATER", SystemControlID.cabinHeater), ("carbheat.0", "ALT AIR", .intakeHeat(0)), ("altstatic", "ALT STATIC", .alternateStatic)].enumerated() {
            let y = 0.280 + Double(i) * 0.075, z = 0.038
            b.body.use(P.chrome, .metal); b.body.lathe(at(y, z), toPilot, [P2(0, 0.0095), P2(0.003, 0.0085), P2(0.003, 0.004)], sides: 6)
            label(&b.body, item.1, y, z - 0.0225, size: 0.0046)
            var k = MeshKit(P.steel, .metal); k.cylinder(at(y, z, -0.03), at(y, z, 0.014), 0.0032, sides: 14)
            k.use(knob, .cabin, 0.35); k.lathe(at(y, z, 0.012), toPilot, [P2(0, 0.006), P2(0.003, 0.0125), P2(0.010, 0.0130), P2(0.013, 0.0105), P2(0.012, 0.0070), P2(0.012, 0)], sides: 30)
            b.parts.append(MovingPart(name: "\(item.1) knob", mesh: k.soup, joints: [RigJoint(.slide, .switch(item.0), axis: toPilot, keys: [P2(0, 0), P2(1, 0.028)])], control: item.2.name))
        }
        // Parking brake: a T handle at the left end.
        let y = -0.047, z = 0.103
        b.body.use(P.chrome, .metal); b.body.lathe(at(y, z), toPilot, [P2(0, 0.0085), P2(0.003, 0.0075), P2(0.003, 0.004)], sides: 6)
        label(&b.body, "PARK", y, z - 0.021, size: 0.0044)
        var k = MeshKit(P.steel, .metal); k.cylinder(at(y, z, -0.04), at(y, z, 0.012), 0.0030, sides: 14)
        k.use(knob, .cabin, 0.4); k.sweep([at(y - 0.016, z, 0.016), at(y + 0.016, z, 0.016)], sides: 14) { _ in 0.0058 }
        b.parts.append(MovingPart(name: "parking brake handle", mesh: k.soup, joints: [RigJoint(.slide, .parkingBrake, axis: toPilot, keys: [P2(0, 0), P2(1, 0.034)])], control: SystemControlID.parkingBrake.name))
    }

    // MARK: Engine levers

    static let quadrantHub = V(0.345, 0.080, 0.085)
    private static func quadrant(_ b: inout Build) {
        let h = quadrantHub, r = 0.088, w = 0.082
        var k = MeshKit(dark, .crackle, 0.45)
        k.lathe(h + V(0, -w, 0), V(0, 1, 0), [P2(0, 0), P2(0, r - 0.004), P2(0.004, r), P2(2 * w - 0.004, r), P2(2 * w, r - 0.004), P2(2 * w, 0)], sides: 96)
        /// Lever position 0 … 1 as a direction from the hub: aft and low to forward and high.
        func direction(_ t: Double) -> V { let a = (16 + 62 * t) * .pi / 180; return V(-cos(a), 0, -sin(a)) }
        let across = V(0, 1, 0)
        let levers: [(name: String, y: Double, colour: C, channel: RigChannel, control: SystemControlID)] = [
            ("THROTTLE", -0.050, knob, .throttle(0), .throttleShare(0)), ("PROP", 0.0, C(0.012, 0.055, 0.30), .propLever(0), .propeller(0)), ("MIXTURE", 0.050, C(0.42, 0.012, 0.010), .mixture(0), .mixture(0))]
        for g in levers {
            let o = h + V(0, g.y, 0)
            k.use(C(0.004, 0.004, 0.004), .cabin, 0.9)
            k.loft((0...24).map { let d = direction(-0.06 + 1.12 * Double($0) / 24); return [o + d * (r + 0.0006) + V(0, -0.0035, 0), o + d * (r + 0.0006) + V(0, 0.0035, 0)] }, closed: false, toward: V(-0.7, 0, -0.7))
            // Marks along the slot.
            for i in 0...10 { let d = direction(Double(i) / 10); k.use(ink, .cabin, 0.6); k.box(o + V(0, 0.0095, 0) + d * (r + 0.0003), V(0.0003, i % 5 == 0 ? 0.0035 : 0.0020, 0.0004), bevel: 0.0001, frame: (d, across, MeshKit.unit(MeshKit.cross(across, d)))) }
            for (t, name) in [(1.0, g.name == "MIXTURE" ? "RICH" : (g.name == "PROP" ? "FINE" : "OPEN")), (0.0, g.name == "MIXTURE" ? "CUT" : (g.name == "PROP" ? "COARSE" : "IDLE"))] {
                let d = direction(t); K.text3(&k, name, origin: o + V(0, 0.0235, 0) + d * (r + 0.0005), right: across, up: MeshKit.unit(MeshKit.cross(across, d)) * -1, normal: d, size: 0.0034, colour: ink * 0.9)
            }
            let d = direction(0), n = MeshKit.unit(MeshKit.cross(across, d))
            var m = MeshKit(P.steel, .metal)
            m.box(o + d * 0.108, V(0.034, 0.0022, 0.0046), bevel: 0.0008, frame: (d, across, n))
            m.use(g.colour, .cabin, 0.32)
            let tip = o + d * 0.152
            switch g.name {
            case "THROTTLE":           // a round-ended grip with a button for the radio
                m.sweep([tip - across * 0.019, tip + across * 0.019], sides: 28) { t in 0.0148 * pow(max(0.05, 1 - pow(abs(2 * t - 1), 8)), 0.25) }
                m.use(P.red * 0.55, .cabin, 0.4); m.lathe(tip - across * 0.0185, -across, [P2(0, 0.0055), P2(0.003, 0.0052), P2(0.004, 0)], sides: 18)
                m.use(C(0.05, 0.05, 0.05), .cabin, 0.7); for i in -3...3 { m.lathe(tip + across * (Double(i) * 0.0045 - 0.0006), across, [P2(0, 0.01475), P2(0.0006, 0.01515), P2(0.0012, 0.01475)], sides: 28) }
            case "PROP":               // round, with a rim
                m.lathe(tip - across * 0.0110, across, [P2(0, 0), P2(0, 0.0125), P2(0.0025, 0.0155), P2(0.0085, 0.0145), P2(0.0135, 0.0145), P2(0.0195, 0.0155), P2(0.0220, 0.0125), P2(0.0220, 0)], sides: 36)
            default:                   // lobed star
                m.loft([-0.0110, -0.0085, 0.0085, 0.0110].map { z in (0..<60).map { j in let a = Double(j) / 60 * 2 * .pi, q = (0.0138 + 0.0022 * cos(6 * a)) * (abs(z) > 0.009 ? 0.86 : 1); return tip + across * z + (d * cos(a) + n * sin(a)) * q } })
                for z in [-0.0110, 0.0110] { m.cap((0..<60).map { j in let a = Double(j) / 60 * 2 * .pi, q = (0.0138 + 0.0022 * cos(6 * a)) * 0.86; return tip + across * z + (d * cos(a) + n * sin(a)) * q }, toward: across * z) }
            }
            K.text3(&m, String(g.name.prefix(1)), origin: tip - n * 0.0156, right: across, up: d, normal: -n, size: 0.0085, colour: ink)
            b.parts.append(MovingPart(name: g.name.lowercased(), mesh: m.soup, joints: [RigJoint(.rotate, g.channel, pivot: o, axis: V(0, -1, 0), keys: [P2(0, 0), P2(1, 62 * .pi / 180)])], control: g.control.name))
            label(&k, g.name, o.y, -0.0685, size: 0.0056)
        }
        // Friction knob.
        k.use(knob, .cabin, 0.4); k.lathe(h + V(-0.030, w, -0.030), across, [P2(0, 0.012), P2(0.004, 0.016), P2(0.012, 0.016), P2(0.014, 0.013), P2(0.014, 0)], sides: 28)
        b.body.add(k.soup)
    }

    // MARK: Gear and flaps

    private static func gearAndFlaps(_ b: inout Build) {
        func gate(_ y: Double, _ z: Double, _ h: Double) {
            let o = at(y, z)
            b.body.use(dark, .crackle, 0.5); b.body.plate(MeshKit.roundedRect(0.030, h, 0.004), origin: o, right: right, up: up, normal: toPilot, thickness: 0.003, bevel: 0.0008)
            b.body.use(C(0.004, 0.004, 0.004), .cabin); b.body.box(at(y, z, 0.0031), V(0.0002, 0.0032, h / 2 - 0.010), bevel: 0.0001, frame: (toPilot, right, up))
        }
        // Gear selector with a small wheel for its knob, left of the quadrant under its lights.
        do {
            let y = -0.0405, z = 0.040
            gate(y, z, 0.070)
            label(&b.body, "UP", y + 0.0095, z - 0.029, size: 0.0042, off: 0.0034); label(&b.body, "DN", y + 0.0095, z + 0.029, size: 0.0042, off: 0.0034)
            var k = MeshKit(P.steel, .metal); k.cylinder(at(y, z, -0.012), at(y, z, 0.036), 0.0036, sides: 16)
            let c = at(y, z, 0.050)
            k.use(P.rubber, .cabin, 0.7); k.lathe(c - right * 0.0085, right, [P2(0, 0.011), P2(0.0012, 0.0165), P2(0.0050, 0.0190), P2(0.0120, 0.0190), P2(0.0158, 0.0165), P2(0.0170, 0.011)], sides: 40)
            k.use(P.white, .cabin, 0.4); for s in [-1.0, 1.0] { k.lathe(c, right * s, [P2(0.0080, 0.0112), P2(0.0092, 0.0100), P2(0.0070, 0.0050), P2(0.0084, 0)], sides: 28) }
            b.parts.append(MovingPart(name: "gear lever", mesh: k.soup, joints: [RigJoint(.rotate, .gearLever, pivot: at(y, z, -0.012), axis: right, keys: [P2(0, -0.38), P2(1, 0.38)])], control: SystemControlID.gear.name))
        }
        // Electric flap selector right of the quadrant: a small aerofoil for its knob.
        do {
            let y = 0.193, z = 0.030
            gate(y, z, 0.084)
            for (t, n) in [(-0.034, "UP"), (0.0, "TO"), (0.034, "LD")] { label(&b.body, n, y + 0.0092, z + t, size: 0.0040, off: 0.0034) }
            label(&b.body, "FLAPS", y, z + 0.0500, size: 0.0050)
            var k = MeshKit(P.steel, .metal); k.cylinder(at(y, z, -0.012), at(y, z, 0.034), 0.0032, sides: 16)
            let c = at(y, z, 0.046)
            k.use(P.white * 0.9, .cabin, 0.4)
            let foil = (0..<40).map { i -> P2 in let a = Double(i) / 40 * 2 * .pi, u = 0.5 + 0.5 * cos(a); return P2((0.35 - (1 - u)) * -0.034, (sin(a) >= 0 ? 1 : -1) * T.symmetric(1 - u, 0.30) * 0.034) }
            let g = [-0.013, 0.013].map { s in foil.map { c + right * s + toPilot * $0.x + up * $0.y } }
            k.loft(g); k.cap(g[0], toward: -right); k.cap(g[1], toward: right)
            b.parts.append(MovingPart(name: "flap lever", mesh: k.soup, joints: [RigJoint(.rotate, .flapLever, pivot: at(y, z, -0.012), axis: right, keys: [P2(0, -0.46), P2(1, 0.46)])]))
        }
    }

    // MARK: Pedestal

    private static func pedestal(_ b: inout Build) {
        let w = 0.080
        var k = MeshKit(panelGrey, .crackle, 0.55)
        let front = V(0.300, 0.080, 0.165), foot = V(0.020, 0, 0.395)
        let n = MeshKit.unit(V(-(foot.z - front.z), 0, foot.x - front.x)), t = MeshKit.unit(V(front.x - foot.x, 0, front.z - foot.z)), long = MeshKit.length(V(front.x - foot.x, 0, front.z - foot.z))
        let wb = 0.058
        func top(_ u: Double, _ v: Double) -> V { foot + t * (u * long) + V(0, front.y * u + v * T.mix(wb, w, u), 0) }
        k.loft((0...14).map { i in (0...10).map { top(Double(i) / 14, Double($0) / 5 - 1) } }, closed: false, toward: n)
        for s in [-1.0, 1.0] { k.loft((0...14).map { i -> [V] in let a = top(Double(i) / 14, s); return (0...8).map { V(a.x, a.y, T.mix(a.z, floorZ, Double($0) / 8)) } }, closed: false, toward: V(0, s, 0)) }
        k.quad(top(0, -1), top(0, 1), V(foot.x, wb, floorZ), V(foot.x, -wb, floorZ), toward: V(-1, 0, 0))
        k.quad(at(0.08 - w, 0.120), at(0.08 + w, 0.120), top(1, 1), top(1, -1), toward: V(-1, 0, -0.2))
        for s in [-1.0, 1.0] { k.use(dark, .cabin, 0.5); k.sweep((0...10).map { top(Double($0) / 10, s) }, sides: 8) { _ in 0.0030 }; for i in 0..<5 { screw(&k, top(0.08 + Double(i) * 0.21, s * 0.90) + n * 0.0002, n, 0.0028, turn: Double(i)) } }
        func on(_ u: Double, _ y: Double) -> V { top(u, 0) + V(0, y, 0) }

        // Fuel selector: OFF, LEFT, RIGHT, BOTH round a red pointer.
        do {
            let o = on(0.60, 0)
            k.use(dark, .cabin, 0.45); k.lathe(o, n, [P2(0, 0.0560), P2(0.0025, 0.0545), P2(0.0030, 0.0530), P2(0.0030, 0)], sides: 56)
            for (name, a) in [("OFF", Double.pi), ("LEFT", -.pi / 2), ("BOTH", 0.0), ("RIGHT", .pi / 2)] {
                let dir = t * cos(a) + V(0, 1, 0) * sin(a)
                K.text3(&k, name, origin: o + dir * 0.0425 + n * 0.0034, right: V(0, 1, 0), up: t, normal: n, size: 0.0056, colour: name == "OFF" ? P.red * 1.3 : ink)
                k.box(o + dir * 0.0325 + n * 0.0032, V(0.0035, 0.0006, 0.0002), bevel: 0.0001, frame: (dir, MeshKit.cross(n, dir), n))
            }
            K.text3(&k, "FUEL", origin: o + t * 0.063 + n * 0.0005, right: V(0, 1, 0), up: t, normal: n, size: 0.0064, colour: ink)
            var m = MeshKit(C(0.42, 0.012, 0.010), .cabin, 0.35)
            m.lathe(o + n * 0.003, n, [P2(0, 0.0165), P2(0.010, 0.0150), P2(0.012, 0.0125), P2(0.012, 0)], sides: 32)
            m.box(o + t * 0.008 + n * 0.016, V(0.0230, 0.0048, 0.0070), bevel: 0.0022, frame: (t, V(0, 1, 0), n))
            m.use(ink, .cabin); m.box(o + t * 0.022 + n * 0.0232, V(0.006, 0.0010, 0.0003), bevel: 0.0001, frame: (t, V(0, 1, 0), n))
            // Value: 0 off, 1 left, 2 right, 3 both. `n × t` points left, so a positive turn goes left.
            let q = MeshKit.cross(n, t).y > 0 ? 1.0 : -1.0
            b.parts.append(MovingPart(name: "fuel selector", mesh: m.soup, joints: [RigJoint(.rotate, .switch("fuel.0"), pivot: o, axis: n, keys: [P2(0, -q * .pi), P2(1, -q * .pi / 2), P2(2, q * .pi / 2), P2(3, 0)])], control: SystemControlID.fuelSelector(0).name))
        }
        // Cowl flap lever and a map light dimmer beside it.
        do {
            let o = on(0.20, 0.020)
            k.use(C(0.004, 0.004, 0.004), .cabin); k.box(o + n * 0.0004, V(0.036, 0.0035, 0.0006), bevel: 0.0002, frame: (t, V(0, 1, 0), n))
            K.text3(&k, "COWL FLAP", origin: o + t * 0.045 + n * 0.0005, right: V(0, 1, 0), up: t, normal: n, size: 0.0050, colour: ink)
            K.text3(&k, "SHUT", origin: o + t * 0.028 + V(0, 0.014, 0) + n * 0.0005, right: V(0, 1, 0), up: t, normal: n, size: 0.0040, colour: ink)
            K.text3(&k, "OPEN", origin: o - t * 0.028 + V(0, 0.014, 0) + n * 0.0005, right: V(0, 1, 0), up: t, normal: n, size: 0.0040, colour: ink)
            var m = MeshKit(P.steel, .metal); m.cylinder(o - n * 0.01, o + n * 0.040, 0.0030, sides: 14)
            m.use(C(0.03, 0.10, 0.05), .cabin, 0.4); m.sphere(o + n * 0.046, 0.0110, sides: 24)
            b.parts.append(MovingPart(name: "cowl flap lever", mesh: m.soup, joints: [RigJoint(.rotate, .switch("cowlflap.0"), pivot: o - n * 0.02, axis: V(0, 1, 0), keys: [P2(0, 0.45), P2(1, -0.45)])], control: SystemControlID.cowlFlaps(0).name))
            let d = on(0.20, -0.034)
            k.use(knob, .cabin, 0.4); k.lathe(d, n, [P2(0, 0.0110), P2(0.004, 0.0100), P2(0.012, 0.0092), P2(0.0135, 0.0075), P2(0.0135, 0)], sides: 28); k.use(ink, .cabin); k.box(d + n * 0.0136 + t * 0.005, V(0.0035, 0.0006, 0.0002), bevel: 0.0001, frame: (t, V(0, 1, 0), n))
            K.text3(&k, "LIGHTS", origin: d + t * 0.018 + n * 0.0005, right: V(0, 1, 0), up: t, normal: n, size: 0.0042, colour: ink)
        }
        // Console between the seats: trim wheel in a slot, its scale, and a tray.
        let z = 0.395, c = V(-0.10, 0, 0.420)
        k.use(panelGrey, .crackle, 0.55)
        for (x, hx) in [(-0.105, 0.125), (-0.435, 0.205)] { k.box(V(x, 0, (z + floorZ) / 2), V(hx, wb, (floorZ - z) / 2), bevel: 0.005) }
        k.use(C(0.004, 0.004, 0.004), .cabin); k.box(V(c.x, 0, z - 0.0002), V(0.068, 0.0150, 0.0004), bevel: 0.0001)
        for (d, name) in [(0.092, "NOSE DN"), (-0.092, "NOSE UP")] { K.text3(&k, name, origin: V(c.x + d, 0, z - 0.0006), right: V(0, 1, 0), up: V(1, 0, 0), normal: V(0, 0, -1), size: 0.0062, colour: ink) }
        K.text3(&k, "TRIM", origin: V(c.x, 0.036, z - 0.0006), right: V(0, 1, 0), up: V(1, 0, 0), normal: V(0, 0, -1), size: 0.0060, colour: ink)
        var tw = MeshKit(knob, .cabin, 0.5)
        tw.loft([-0.0125, -0.0105, 0.0105, 0.0125].map { y in (0..<96).map { j in let a = Double(j) / 96 * 2 * .pi, q = (abs(y) > 0.011 ? 0.061 : 0.064) + 0.0016 * cos(24 * a); return c + V(q * cos(a), y, q * sin(a)) } })
        for y in [-1.0, 1.0] { tw.cap((0..<96).map { j in let a = Double(j) / 96 * 2 * .pi; return c + V(0.061 * cos(a), y * 0.0125, 0.061 * sin(a)) }, toward: V(0, y, 0)) }
        tw.use(ink, .cabin); tw.box(c + V(0, 0, -0.0656), V(0.0010, 0.0100, 0.0003), bevel: 0.0001)
        b.parts.append(MovingPart(name: "trim wheel", mesh: tw.soup, joints: [RigJoint(.rotate, .trim, pivot: c, axis: V(0, 1, 0), gain: 4)]))
        // Tray lined with rubber, a pencil and a checklist in it.
        k.use(P.rubber, .cabin, 0.9); k.box(V(-0.42, 0, z - 0.0005), V(0.150, 0.046, 0.001), bevel: 0.0005)
        k.use(panelGrey, .crackle, 0.5); for s in [-1.0, 1.0] { k.box(V(-0.42, s * 0.049, z - 0.006), V(0.156, 0.003, 0.007), bevel: 0.0015); k.box(V(-0.42 + s * 0.154, 0, z - 0.006), V(0.003, 0.050, 0.007), bevel: 0.0015) }
        k.use(C(0.72, 0.71, 0.64), .cabin, 0.8); k.box(V(-0.43, 0.004, z - 0.0035), V(0.095, 0.036, 0.0022), bevel: 0.0004, frame: (MeshKit.unit(V(1, 0.05, 0)), MeshKit.unit(V(-0.05, 1, 0)), V(0, 0, 1)))
        K.text3(&k, "CHECKLIST", origin: V(-0.365, 0.006, z - 0.0060), right: V(0, 1, 0), up: V(1, 0, 0), normal: V(0, 0, -1), size: 0.0085, colour: C(0.02, 0.02, 0.02))
        for i in 0..<9 { k.use(C(0.03, 0.03, 0.03), .cabin); k.box(V(-0.385 - Double(i) * 0.014, 0.003 - Double(i % 3) * 0.003, z - 0.0059), V(0.0012, 0.026 - Double(i % 3) * 0.004, 0.0001), bevel: 0.00004) }
        k.use(C(0.50, 0.33, 0.03), .cabin, 0.4); k.tube(V(-0.31, -0.034, z - 0.007), V(-0.44, -0.040, z - 0.007), 0.0036, sides: 6)
        b.body.add(k.soup)
    }

    // MARK: Sticks and pedals

    private static func stick(_ s: Double, _ b: inout Build) {
        let y = s * 0.262, foot = V(0.095, y, 0.455)
        // Folded leather boot on a ring of screws. The stick comes through its top.
        b.body.use(P.steel, .metal); b.body.lathe(V(0.095, y, floorZ), V(0, 0, -1), [P2(0, 0.080), P2(0.003, 0.080), P2(0.004, 0.072)], sides: 48)
        for i in 0..<8 { let a = Double(i) / 8 * 2 * .pi; screw(&b.body, V(0.095 + 0.076 * cos(a), y + 0.076 * sin(a), floorZ - 0.0035), V(0, 0, -1), 0.0026, turn: a) }
        var k = MeshKit(leather, .leather, 0.6)
        let folds = (0...48).map { i -> P2 in let t = Double(i) / 48; return P2(-0.018 + 0.118 * t, 0.071 * pow(1 - t, 0.75) + 0.0160 + 0.0055 * sin(t * 2 * .pi * 5) * (1 - 0.6 * t)) }
        k.lathe(foot, V(0, 0, -1), folds, sides: 48)
        // Bent tube, painted black, up to a moulded grip.
        let path = [V(0.095, y, 0.45), V(0.095, y, 0.33), V(0.105, y, 0.22), V(0.118, y, 0.12), V(0.112, y, 0.045)]
        k.use(black, .cabin, 0.35); k.sweep((0...40).map { i in bezier(path, Double(i) / 40) }, sides: 24) { _ in 0.0125 }
        k.use(P.chrome, .metal); k.lathe(bezier(path, 0.965), MeshKit.unit(path[4] - path[3]), [P2(-0.006, 0.0140), P2(0.006, 0.0140)], sides: 28)
        // Grip: swells for the palm, leans forward, finger grooves in front.
        let base = path[4], lean = MeshKit.unit(V(0.16, 0, -1)), ahead = MeshKit.unit(V(1, 0, 0.16)), out = V(0, 1, 0), tall = 0.128
        k.use(P.rubber, .cabin, 0.62)
        func ring(_ t: Double) -> [V] {
            let a = 0.0150 + 0.0065 * sin(.pi * min(1, t * 1.05)) + 0.0050 * T.smooth(0.72, 0.98, t), d = a * 1.22
            let c = base + lean * (t * tall) + ahead * (0.004 * sin(t * .pi * 2) + 0.007 * t)
            return (0..<48).map { j in
                let g = Double(j) / 48 * 2 * .pi, front = max(0, cos(g)), groove = 0.0022 * front * (0.5 + 0.5 * cos((t - 0.12) * 2 * .pi / 0.185)) * T.smooth(0.05, 0.15, t) * (1 - T.smooth(0.68, 0.76, t))
                return c + ahead * ((d - groove) * cos(g)) + out * (a * sin(g))
            }
        }
        let rows = (0...44).map { ring(Double($0) / 44) }
        k.loft(rows); k.cap(rows[0], toward: -lean)
        let crown = ring(1).reduce(V.zero, +) / 48
        k.loft((0...8).map { i in let a = Double(i) / 8 * .pi / 2; return ring(1).map { crown + ($0 - crown) * max(0.001, cos(a)) + lean * (0.010 * sin(a)) } })
        // Red button, four-way trim hat, trigger and press to talk.
        let tp = crown + lean * 0.0098
        k.use(P.red * 0.8, .cabin, 0.35); k.lathe(tp + out * (s * 0.0095) - ahead * 0.006, lean, [P2(-0.004, 0.0052), P2(0.0032, 0.0050), P2(0.0045, 0.0036), P2(0.0045, 0)], sides: 22)
        k.use(C(0.10, 0.10, 0.105), .cabin, 0.5); k.lathe(tp - out * (s * 0.0085) - ahead * 0.002, lean, [P2(-0.004, 0.0066), P2(0.0020, 0.0066), P2(0.0040, 0.0042), P2(0.0060, 0.0048), P2(0.0066, 0.0030), P2(0.0060, 0)], sides: 22)
        for i in 0..<4 { let a = Double(i) * .pi / 2; k.use(ink, .cabin); k.sphere(tp - out * (s * 0.0085) - ahead * 0.002 + lean * 0.0024 + (ahead * cos(a) + out * sin(a)) * 0.0054, 0.0006, sides: 8) }
        let tr = base + lean * (tall * 0.80) + ahead * 0.034
        k.use(P.red * 0.5, .cabin, 0.4); k.sweep([tr + lean * 0.012 - ahead * 0.006, tr + ahead * 0.001, tr - lean * 0.012 + ahead * 0.003], sides: 14, flatten: 0.6) { _ in 0.0052 }
        k.use(C(0.12, 0.12, 0.125), .cabin, 0.45); k.lathe(base + lean * (tall * 0.82) - ahead * 0.019, -ahead, [P2(-0.004, 0.0058), P2(0.0030, 0.0055), P2(0.0040, 0.0040), P2(0.0040, 0)], sides: 20)
        // Coiled lead down the tube.
        k.use(P.rubber, .cabin, 0.5); k.sweep((0...110).map { i in let t = Double(i) / 110, p = bezier(path, 0.96 - 0.70 * t), a = t * 2 * .pi * 16; return p + V(cos(a), sin(a), 0) * (0.0150 + 0.0010 * sin(a)) }, sides: 6) { _ in 0.0017 }
        // Back is +1: the grip comes toward the pilot. Right is +1.
        b.parts.append(MovingPart(name: s < 0 ? "left stick" : "right stick", mesh: k.soup, joints: [
            RigJoint(.rotate, .yokeRoll, pivot: foot, axis: V(1, 0, 0), keys: [P2(-1, -0.27), P2(1, 0.27)]),
            RigJoint(.rotate, .yokePitch, pivot: foot, axis: V(0, 1, 0), keys: [P2(-1, -0.17), P2(0, 0), P2(1, 0.27)])]))
    }
    /// A smooth curve through the points.
    private static func spline(_ p: [V], _ t: Double) -> V {
        let s = min(max(t, 0), 1) * Double(p.count - 1), i = min(p.count - 2, Int(s)), u = s - Double(i)
        let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)], m = (c - a) * 0.5, n = (d - b) * 0.5, u2 = u * u, u3 = u2 * u
        return b * (2 * u3 - 3 * u2 + 1) + m * (u3 - 2 * u2 + u) + c * (3 * u2 - 2 * u3) + n * (u3 - u2)
    }
    private static func bezier(_ p: [V], _ t: Double) -> V { var q = p; while q.count > 1 { q = (1..<q.count).map { q[$0 - 1] * (1 - t) + q[$0] * t } }; return q[0] }

    private static func pedals(_ s: Double, _ b: inout Build) {
        for f in [-1.0, 1.0] {
            let c = V(0.625, s * 0.262 + f * 0.085, 0.300)
            var k = MeshKit(zinc, .crackle, 0.5); k.sweep([c + V(0.012, 0, 0.030), c + V(0.030, 0, 0.10), c + V(0.020, 0, 0.165)], sides: 14) { _ in 0.0095 }
            k.use(P.steel, .metal); k.cylinder(c + V(0.020, -0.03, 0.160), c + V(0.020, 0.03, 0.160), 0.008, sides: 16)
            var pad = MeshKit(P.aluminium * 0.8, .metal)
            let u = MeshKit.unit(V(0.35, 0, -1)), n = V(-u.z, 0, u.x) * -1
            pad.box(c, V(0.004, 0.042, 0.054), bevel: 0.003, frame: (n, V(0, 1, 0), u))
            pad.use(P.rubber, .cabin, 0.85)
            for i in 0..<7 { pad.box(c + n * 0.006 + u * (Double(i - 3) * 0.0145), V(0.0024, 0.036, 0.0032), bevel: 0.0011, frame: (n, V(0, 1, 0), u)) }
            for e in [-1.0, 1.0] { pad.use(P.aluminium * 0.8, .metal); pad.box(c + V(0, e * 0.041, 0) + n * 0.008, V(0.010, 0.0014, 0.050), bevel: 0.001, frame: (n, V(0, 1, 0), u)) }
            let move = RigJoint(.slide, .pedals, axis: V(1, 0, 0), gain: 0.070 * f)
            let name = "\(s < 0 ? "left seat" : "right seat") \(f < 0 ? "left" : "right") pedal"
            b.parts.append(MovingPart(name: name + " arm", mesh: k.soup, joints: [move]))
            b.parts.append(MovingPart(name: name, mesh: pad.soup, joints: [RigJoint(.rotate, .brakes, pivot: c - u * 0.05, axis: V(0, -1, 0), gain: 0.35), move]))
        }
        // Heel plate.
        b.body.use(P.aluminium * 0.75, .metal); b.body.box(V(0.47, s * 0.262, floorZ - 0.001), V(0.115, 0.150, 0.0016), bevel: 0.0008)
        b.body.use(P.rubber, .cabin, 0.9); for i in 0..<9 { b.body.box(V(0.38 + Double(i) * 0.0225, s * 0.262, floorZ - 0.0032), V(0.0040, 0.140, 0.0010), bevel: 0.0005) }
    }

    // MARK: Seats

    /// A stuffed cushion with rolled sides, sewn channels across it, and piping round its edge.
    private static func cushion(_ k: inout MeshKit, _ c: V, ahead: V, normal: V, length: Double, width: (Double, Double), thick: Double, channels: Int, bolster: Double = 0.026, colour: C) {
        let a = MeshKit.unit(ahead), n = MeshKit.unit(normal), out = V(0, 1, 0)
        func shape(_ u: Double, _ v: Double) -> Double { pow(max(0, 1 - pow(abs(u), 9)), 1 / 3.0) * pow(max(0, 1 - pow(abs(v), 9)), 1 / 3.0) }
        func wide(_ u: Double) -> Double { T.mix(width.0, width.1, (u + 1) / 2) }
        func seam(_ u: Double) -> Double { channels < 1 ? 0 : pow(abs(sin((u * 0.5 + 0.5) * Double(channels) * .pi)), 0.55) }
        func surface(_ sign: Double) {
            k.use(colour, .leather, 0.60)
            k.loft((0...110).map { i -> [V] in
                let u = Double(i) / 110 * 2 - 1
                return (0...44).map { j in
                    let v = Double(j) / 44 * 2 - 1, e = shape(u, v)
                    var h = thick / 2 * e
                    if sign > 0 {
                        let roll = bolster * T.smooth(0.60, 0.80, abs(v)) * (1 - 0.4 * T.smooth(0.90, 1, abs(v))), valley = -0.007 * (1 - T.smooth(0.0, 0.035, abs(abs(v) - 0.62)))
                        let body = abs(v) < 0.62 ? 0.0085 * seam(u) * (1 - T.smooth(0.52, 0.62, abs(v))) : 0
                        h += (roll + valley + body) * e
                    }
                    return c + a * (u * length / 2) + out * (v * wide(u) / 2) + n * (sign * h)
                }
            }, closed: false, toward: n * sign)
        }
        surface(1); surface(-1)
        k.use(piping, .fabric, 0.8)
        let round = (0...120).map { i -> V in let q = Double(i) / 120 * 2 * .pi, u = cos(q), v = sin(q), m = pow(pow(abs(u), 9) + pow(abs(v), 9), -1 / 9.0) * 0.996; return c + a * (u * m * length / 2) + out * (v * m * wide(u * m) / 2) + n * (thick * 0.16) }
        k.sweep(round, sides: 8, capped: false) { _ in 0.0032 }
    }

    private static func seat(_ s: Double, _ k: inout MeshKit) {
        let x = -0.44, y = s * 0.262
        cushion(&k, V(x + 0.055, y, 0.190), ahead: V(1, 0, -0.10), normal: V(-0.10, 0, -1), length: 0.49, width: (0.40, 0.425), thick: 0.105, channels: 7, colour: leather)
        let back = MeshKit.unit(V(-0.27, 0, -1)), face = MeshKit.unit(V(1, 0, -0.27))
        cushion(&k, V(x - 0.232, y, -0.095), ahead: back, normal: face, length: 0.60, width: (0.42, 0.36), thick: 0.090, channels: 8, colour: leather)
        cushion(&k, V(x - 0.328, y, -0.470), ahead: back, normal: face, length: 0.140, width: (0.24, 0.21), thick: 0.070, channels: 0, bolster: 0.004, colour: leather)
        k.use(P.chrome, .metal); for q in [-0.055, 0.055] { k.cylinder(V(x - 0.306, y + q, -0.36), V(x - 0.324, y + q, -0.44), 0.0055, sides: 14) }
        // Pan, shell and rails.
        k.use(olive * 0.75, .crackle, 0.5)
        k.box(V(x + 0.045, y, 0.300), V(0.215, 0.190, 0.050), bevel: 0.012)
        k.sweep([V(x - 0.215, y, 0.30), V(x - 0.268, y, 0.08), V(x - 0.330, y, -0.36)], sides: 20, flatten: 0.12, up: V(0, 1, 0)) { _ in 0.185 }
        k.use(P.aluminium, .metal); for q in [-0.15, 0.15] { k.box(V(x + 0.03, y + q, floorZ - 0.008), V(0.36, 0.011, 0.008), bevel: 0.002); k.box(V(x + 0.045, y + q, 0.405), V(0.20, 0.008, 0.058), bevel: 0.003) }
        for q in [-0.15, 0.15] { for i in 0..<12 { k.use(C(0.004, 0.004, 0.004), .cabin); k.cylinder(V(x - 0.27 + Double(i) * 0.052, y + q, floorZ - 0.0150), V(x - 0.27 + Double(i) * 0.052, y + q, floorZ - 0.0165), 0.0045, sides: 12) } }
        // Harness: two shoulder straps over the top of the back, a lap strap and one between the legs, to a round buckle.
        func strapRun(_ pts: [V], _ width: Double, _ up: V) {
            let path = (0...44).map { spline(pts, Double($0) / 44) }
            k.use(strap, .fabric, 0.75); k.sweep(path, sides: 12, flatten: 0.085, up: up) { _ in width }
            k.use(strap * 2.4, .cabin, 0.9)
            for i in 1..<44 { let p = path[i], d = MeshKit.unit(path[i + 1] - path[i - 1]), a = MeshKit.unit(up - d * MeshKit.dot(up, d)), n = MeshKit.cross(d, a); for e in [-0.76, 0.76] { k.box(p + a * (e * width), V(0.0026, 0.0005, width * 0.072), bevel: 0.0002, frame: (d, a, n)) } }
        }
        let buckle = V(x + 0.075, y, 0.100), side = V(0, 1, 0), mid = V(x - 0.232, y, -0.095)
        func onBack(_ d: Double, _ off: Double, _ q: Double) -> V { mid + back * d + face * off + side * q }
        for q in [-1.0, 1.0] {
            let run = [onBack(0.20, -0.075, q * 0.060), onBack(0.315, -0.050, q * 0.066), onBack(0.328, 0.010, q * 0.070), onBack(0.270, 0.066, q * 0.075), onBack(0.10, 0.068, q * 0.092), onBack(-0.08, 0.070, q * 0.100), onBack(-0.205, 0.095, q * 0.090), V(x - 0.020, y + q * 0.050, 0.106), buckle + V(-0.015, q * 0.010, 0)]
            strapRun(run, 0.0215, side)
            strapRun([V(x - 0.150, y + q * 0.208, 0.255), V(x - 0.110, y + q * 0.205, 0.125), V(x - 0.030, y + q * 0.150, 0.096), buckle + V(0, q * 0.022, 0.001)], 0.0215, MeshKit.unit(V(1, 0, -0.2)))
            let a = spline(run, 0.60), d = MeshKit.unit(spline(run, 0.61) - spline(run, 0.59)), n = MeshKit.unit(MeshKit.cross(d, side))
            k.use(P.chrome, .metal); for e in [-0.014, 0.0, 0.014] { k.box(a + d * e + n * (n.x > 0 ? 0.002 : -0.002), V(0.0028, 0.0270, 0.0032), bevel: 0.0012, frame: (d, side, n)) }
            for e in [-0.0255, 0.0255] { k.box(a + side * e, V(0.0168, 0.0020, 0.0028), bevel: 0.0010, frame: (d, side, n)) }
        }
        strapRun([V(x + 0.285, y, 0.260), V(x + 0.290, y, 0.140), V(x + 0.180, y, 0.106), buckle + V(0.02, 0, 0.002)], 0.0190, side)
        k.use(P.steel, .metal); k.lathe(buckle + V(0, 0, 0.006), V(0, 0, -1), [P2(0, 0.034), P2(0.010, 0.034), P2(0.014, 0.030), P2(0.016, 0.022), P2(0.020, 0.021), P2(0.022, 0.018), P2(0.022, 0)], sides: 40)
        k.use(P.red * 0.8, .cabin, 0.4); k.box(buckle + V(0, 0, -0.0165), V(0.0125, 0.0028, 0.0010), bevel: 0.0004)
    }

    private static func bench(_ k: inout MeshKit) {
        // Third seat behind, or the baggage: a bench with its back, a net and a soft bag with the canopy cover in it.
        cushion(&k, V(-1.090, 0, 0.250), ahead: V(1, 0, -0.06), normal: V(-0.06, 0, -1), length: 0.34, width: (0.80, 0.86), thick: 0.09, channels: 4, bolster: 0.010, colour: leather)
        cushion(&k, V(-1.300, 0, 0.010), ahead: V(-0.32, 0, -1), normal: V(1, 0, -0.32), length: 0.42, width: (0.80, 0.72), thick: 0.07, channels: 5, bolster: 0.008, colour: leather)
        k.use(olive * 0.8, .crackle, 0.6); k.box(V(-1.090, 0, 0.385), V(0.165, 0.390, 0.085), bevel: 0.012)
        k.use(olive * 0.9, .fabric, 0.95); k.sweep((0...20).map { V(-1.06, T.mix(-0.02, 0.34, Double($0) / 20), 0.115) }, sides: 28, flatten: 0.8, up: V(0, 0, 1)) { t in 0.098 * pow(max(0.02, 1 - pow(abs(2 * t - 1), 6)), 0.3) }
        k.use(strap * 0.4, .fabric, 0.9); for y in [0.07, 0.25] { k.lathe(V(-1.06, y - 0.012, 0.115), V(0, 1, 0), [P2(0, 0.0992), P2(0.001, 0.1005), P2(0.023, 0.1005), P2(0.024, 0.0992)], sides: 36) }
        // Roll-over bar behind the front seats with its bolts.
        let bar = (0...40).map { i -> V in let a = .pi * (1.02 + 0.96 * Double(i) / 40), p = T.point(S.body(-0.86), x: -0.86, angle: a, grow: -0.085); return p }
        k.use(P.white * 0.75, .crackle, 0.4); k.sweep(bar, sides: 20) { _ in 0.0175 }
        for s in [-1.0, 1.0] { let p = s < 0 ? bar[0] : bar[40]; k.sweep([p, V(p.x, p.y + s * 0.03, p.z + 0.12), V(p.x - 0.02, s * (half(-0.88, 0.20) - 0.02), 0.20)], sides: 18) { _ in 0.0175 } }
    }

    // MARK: Compass, extinguisher and the rest

    private static func fittings(_ b: inout Build) {
        var k = MeshKit()
        // Compass on the glare shield, on a short post.
        let c = V(0.440, 0, -0.482)
        k.use(dark, .cabin, 0.45); k.lathe(V(0.445, 0, -0.400), V(0, 0, -1), [P2(0, 0.024), P2(0.012, 0.022), P2(0.020, 0.010), P2(0.060, 0.009)], sides: 28)
        k.use(dark, .cabin, 0.35); k.box(c + V(0.006, 0, 0), V(0.024, 0.032, 0.026), bevel: 0.009)
        for e in [-1.0, 1.0] { k.box(c + V(-0.018, 0, e * 0.0165), V(0.014, 0.030, 0.0050), bevel: 0.002); k.box(c + V(-0.018, e * 0.0275, 0), V(0.014, 0.0035, 0.0150), bevel: 0.002); screw(&k, c + V(-0.0322, e * 0.022, -0.0165), V(-1, 0, 0), 0.0020) }
        // Its card turns with the heading; the window shows the part facing the pilot.
        var card = MeshKit(C(0.02, 0.02, 0.022), .cabin, 0.6)
        let m = c + V(-0.008, 0, 0)
        card.cylinder(m + V(0, 0, 0.010), m + V(0, 0, -0.010), 0.0232, sides: 48)
        for i in 0..<36 {
            let a = Double(i) * 10 * .pi / 180, d = V(-cos(a), -sin(a), 0), t = V(-sin(a), cos(a), 0)
            card.use(ink, .cabin); card.box(m + V(0, 0, 0.0062) + d * 0.0234, V(0.0002, 0.00045, i % 3 == 0 ? 0.0032 : 0.0020), bevel: 0.0001, frame: (d, t, V(0, 0, 1)))
            if i % 3 == 0 { K.text3(&card, ["N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"][i / 3], origin: m + V(0, 0, -0.0028) + d * 0.0235, right: t, up: V(0, 0, -1), normal: d, size: 0.0074, colour: ink) }
        }
        b.parts.append(MovingPart(name: "compass card", mesh: card.soup, joints: [RigJoint(.rotate, .needle("compass"), pivot: m, axis: V(0, 0, 1), gain: -1)]))
        k.use(P.gold * 1.4, .cabin); k.box(c + V(-0.0292, 0, 0), V(0.0003, 0.0004, 0.012), bevel: 0.0001)
        // Demister outlets along the foot of the windscreen.
        for s in [-1.0, 1.0] { k.use(C(0.004, 0.004, 0.004), .cabin, 0.9); k.box(V(0.565, s * 0.200, -0.4165), V(0.007, 0.085, 0.0008), bevel: 0.0003); k.use(dark, .cabin, 0.5); for i in 0..<9 { k.box(V(0.565, s * (0.125 + Double(i) * 0.0188), -0.4178), V(0.007, 0.0012, 0.0008), bevel: 0.0003) } }
        // Fire extinguisher behind the console, gauge and pin on top.
        let f = V(-0.735, 0, 0.440)
        k.use(P.red * 0.9, .cabin, 0.22); k.lathe(f, V(0, 0, -1), [P2(0, 0.028), P2(0.004, 0.0345), P2(0.215, 0.0345), P2(0.240, 0.026), P2(0.250, 0.013), P2(0.262, 0.012)], sides: 40)
        k.use(C(0.75, 0.74, 0.70), .cabin, 0.5); k.lathe(f, V(0, 0, -1), [P2(0.080, 0.0347), P2(0.160, 0.0347)], sides: 40)
        k.use(dark, .cabin, 0.4); k.box(f + V(0.010, 0, -0.272), V(0.030, 0.008, 0.007), bevel: 0.003); k.box(f + V(0.022, 0, -0.290), V(0.036, 0.007, 0.004), bevel: 0.002, frame: (MeshKit.unit(V(1, 0, -0.2)), V(0, 1, 0), MeshKit.unit(V(0.2, 0, 1))))
        k.use(P.steel, .metal); for z in [-0.060, -0.190] { k.lathe(f + V(0, 0, z), V(0, 0, -1), [P2(0, 0.0350), P2(0.0005, 0.0358), P2(0.0125, 0.0358), P2(0.013, 0.0350)], sides: 40) }
        b.body.add(k.soup)
    }
}
