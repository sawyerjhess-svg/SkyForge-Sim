// SKYFORGE — Apache-2.0
// The Seminole's cabin: panel with instrument screens, twin yokes and pedals, the six-lever engine quadrant, gear and
// flap levers, cowl flap levers, fuel selectors, trim wheel, switches, seats, lining and window frames. Everything the
// pilot can move is a part with a joint. The layout is SkyForge's own arrangement of the controls the real aircraft
// has; positions are estimates.
import Foundation
import SFFlightModel
import SFInstruments
import SFPreview
import SFSystems

enum SeminoleCockpit {
    typealias V = SIMD3<Double>
    typealias P2 = SIMD2<Double>
    typealias C = SIMD3<Float>
    typealias S = SeminoleShape
    typealias P = SeminolePaint

    /// Left seat. The default view puts the horizon in the upper third and the whole panel below it.
    static let eye = V(0.200, -0.262, -0.565)
    static let lookDown = 17.0 * Double.pi / 180, verticalFOVDegrees = 62.0

    // MARK: Panel plane

    static let panelX = 0.885, tilt = 9.0 * Double.pi / 180, panelTop = -0.432, panelBottom = 0.095
    static let up = V(sin(tilt), 0, -cos(tilt)), toPilot = V(-cos(tilt), 0, -sin(tilt)), right = V(0, 1, 0)
    /// Point of the panel at a height and a distance right of the middle; `off` comes out toward the pilot.
    static func at(_ y: Double, _ z: Double, _ off: Double = 0) -> V { V(panelX - (z + 0.2) * tan(tilt), y, z) + toPilot * off }

    /// Middle of each screen: right, height.
    static func centre(_ s: SeminolePanel.Screen) -> P2 {
        switch s {
        case .pilot: P2(-0.262, -0.255)
        case .annunciators: P2(0.080, -0.404)
        case .engine: P2(0.080, -0.255)
        case .display: P2(0.346, -0.312)
        case .status: P2(0.346, -0.187)
        case .gear: P2(-0.040, -0.066)
        }
    }
    static let screens: [CockpitScreen] = SeminolePanel.Screen.allCases.map { s in
        let c = centre(s), h = s.size, u = up * (h.height / 2), r = right * (h.width / 2), o = at(c.x, c.y, 0.0052)
        // About 6 pixels a millimetre: text stays crisp at the close-up.
        let k = s == .display ? 1.0 : 1.75
        return CockpitScreen(id: s.rawValue, corners: [o + u - r, o + u + r, o - u + r, o - u - r], pixelWidth: Int(s.units.width * k), pixelHeight: Int(s.units.height * k))
    }

    static let panelGrey = C(0.105, 0.110, 0.118), dark = C(0.022, 0.022, 0.024), vinyl = C(0.048, 0.047, 0.048), leather = C(0.20, 0.165, 0.125)
    static let liner = C(0.42, 0.40, 0.355), side = C(0.26, 0.235, 0.20), carpet = C(0.060, 0.055, 0.052), ink = C(0.78, 0.78, 0.74), knob = C(0.018, 0.018, 0.019)

    struct Build { var body = MeshKit(); var parts: [MovingPart] = [] }

    static func build() -> (body: MeshKit, parts: [MovingPart], screens: [CockpitScreen]) {
        var b = Build()
        shell(&b.body)
        panel(&b)
        switches(&b)
        quadrant(&b)
        gearAndFlaps(&b)
        pedestal(&b)
        for s in [-1.0, 1.0] { yoke(s, &b); pedals(s, &b) }
        seats(&b.body)
        overhead(&b)
        return (b.body, b.parts, screens)
    }

    /// Engraved lettering, centred on a point of the panel.
    static func label(_ k: inout MeshKit, _ text: String, _ y: Double, _ z: Double, size: Double = 0.0046, colour: C? = nil, off: Double = 0.0004) {
        text3(&k, text, origin: at(y, z, off), right: right, up: up, normal: toPilot, size: size, colour: colour ?? ink)
    }
    static func text3(_ k: inout MeshKit, _ text: String, origin: V, right: V, up: V, normal: V, size: Double, colour: C) {
        let s = size / 6
        var x = -StrokeFont.width(of: text) * s / 2
        k.use(colour, .cabin, 0.6)
        for c in text.uppercased() {
            k.strokes(StrokeFont.glyph(c).map { $0.map { P2(x + $0.x * s, ($0.y - 3) * s) } }, origin: origin, right: right, up: up, normal: normal, width: size * 0.15)
            x += StrokeFont.advance(for: c) * s
        }
    }

    // MARK: Cabin shell

    static let cabinFront = 1.16, cabinAft = -1.62, floorZ = 0.335, wall = 0.024

    /// The point of the window's outline on the outer skin that faces a point of its outline on the lining.
    private static func reveal(_ p: V, _ n: V) -> V {
        // Lining normals point inward, so outward is against them. Then slide back onto the outline.
        var q = p - n * (wall + 0.002)
        for _ in 0..<4 {
            let f = S.windows(q), h = 1e-4
            let g = V(S.windows(q + V(h, 0, 0)) - f, S.windows(q + V(0, h, 0)) - f, S.windows(q + V(0, 0, h)) - f) / h
            let along = g - n * MeshKit.dot(g, n), l = MeshKit.dot(along, g)
            if l > 0.05 { q -= along * (f / l) }
        }
        return q
    }

    private static func shell(_ k: inout MeshKit) {
        // Lining: the fuselage's own sections, set in, with the same window outlines cut out.
        var rows: [[V]] = []
        var x = cabinFront
        while x > cabinAft { rows.append(S.ring(S.body(x), x: x, count: 96, grow: -wall)); x -= 0.055 }
        var l = MeshKit(liner, .cabin, 0.85)
        l.loft(rows, inward: true)
        var s = l.soup.split { p, _ in p.z - floorZ }.inside
        s = s.painting(side, field: 0.75) { p, _ in -0.375 - p.z }
        // Opening a touch larger than the glass, then a frame out to the skin.
        let near = s.refined(maxEdge: 0.05) { abs(S.windows($0)) < 0.10 }.refined(maxEdge: 0.018) { abs(S.windows($0, grow: 0.004)) < 0.03 }
        let cut = near.split { p, _ in S.windows(p, grow: 0.004) }
        k.add(cut.outside)
        k.use(C(0.09, 0.088, 0.083), .cabin, 0.6)
        for e in cut.edge {
            let a = reveal(e.a, e.na), b = reveal(e.b, e.nb)
            var n = MeshKit.cross(e.b - e.a, e.na)
            guard MeshKit.length(n) > 1e-9 else { continue }
            n = MeshKit.unit(n)
            if S.windows((e.a + e.b) / 2 + n * 0.004, grow: 0.004) > 0 { n = -n }
            k.quad(e.a, e.b, b, a, toward: n)
            // Moulded lip round the opening.
            let i0 = e.a + e.na * 0.004, i1 = e.b + e.nb * 0.004
            k.quad(e.a - n * 0.012, e.b - n * 0.012, i1 - n * 0.005, i0 - n * 0.005, toward: e.na)
            k.quad(i0 - n * 0.005, i1 - n * 0.005, i1, i0, toward: e.na)
            k.quad(i0, i1, e.b, e.a, toward: n)
        }
        // Floor, front bulkhead, and the wall behind the baggage shelf.
        func half(_ x: Double, _ z: Double) -> Double { S.halfWidth(x, z: z, grow: -wall + 0.002) }
        k.use(carpet, .cabin, 1)
        for i in 0..<24 {
            let x0 = S.mix(cabinFront, cabinAft, Double(i) / 24), x1 = S.mix(cabinFront, cabinAft, Double(i + 1) / 24), a = half(x0, floorZ), b = half(x1, floorZ)
            k.quad(V(x0, -a, floorZ), V(x0, a, floorZ), V(x1, b, floorZ), V(x1, -b, floorZ), toward: V(0, 0, -1))
        }
        k.use(vinyl, .cabin, 0.9); k.cap(S.ring(S.body(cabinFront), x: cabinFront, count: 64, grow: -wall + 0.002), toward: V(-1, 0, 0))
        k.use(side * 0.8, .cabin, 0.9); k.cap(S.ring(S.body(cabinAft), x: cabinAft + 0.03, count: 64, grow: -wall + 0.002), toward: V(1, 0, 0))

        for s in [-1.0, 1.0] {
            // Armrest, sill line, map pocket and door hardware on each side.
            func y(_ x: Double, _ z: Double) -> Double { s * half(x, z) }
            k.use(C(0.085, 0.080, 0.074), .cabin, 0.7)
            for (x0, x1) in [(0.42, -0.20), (-0.42, -1.02)] {
                k.sweep((0...8).map { let x = S.mix(x0, x1, Double($0) / 8); return V(x, y(x, -0.10) - s * 0.022, -0.10) }, sides: 16, flatten: 0.9, up: V(0, 1, 0)) { t in 0.032 * min(1, 0.55 + 6 * min(t, 1 - t)) }
            }
            k.use(C(0.13, 0.12, 0.108), .cabin, 0.7)
            k.sweep((0...30).map { let x = S.mix(0.86, -1.50, Double($0) / 30); return V(x, y(x, -0.372) - s * 0.003, -0.372) }, sides: 10) { _ in 0.0085 }
            k.use(C(0.16, 0.145, 0.125), .cabin, 0.9)
            for (x0, x1) in [(0.40, -0.05)] {
                let g = (0...10).map { i -> [V] in let x = S.mix(x0, x1, Double(i) / 10), e = sin(Double(i) / 10 * .pi)
                    return (0...4).map { j in let z = S.mix(0.03, 0.22, Double(j) / 4); return V(x, y(x, z) - s * (0.006 + 0.022 * e * (1 - Double(j) / 4 * 0.6)), z) } }
                k.loft(g, closed: false, toward: V(0, -s, 0))
            }
            for x in [0.10, -0.62] {
                k.use(P.chrome, .metal); k.sweep([V(x, y(x, -0.22) - s * 0.006, -0.22), V(x - 0.02, y(x, -0.22) - s * 0.030, -0.22), V(x - 0.10, y(x, -0.22) - s * 0.030, -0.215)], sides: 12) { _ in 0.007 }
                k.use(dark, .cabin, 0.4); k.cylinder(V(x, y(x, -0.22), -0.22), V(x, y(x, -0.22) - s * 0.008, -0.22), 0.026, sides: 24)
            }
            // Round fresh-air outlets at the panel's ends.
            let v = V(0.80, y(0.80, -0.32) - s * 0.012, -0.300)
            k.use(dark, .cabin, 0.45); k.lathe(v, V(-0.25, -s, 0), [P2(-0.02, 0.030), P2(0.010, 0.030), P2(0.014, 0.026), P2(0.008, 0.021), P2(0.004, 0)], sides: 28)
        }
        // Windscreen centre post, inside.
        k.use(C(0.09, 0.088, 0.083), .cabin, 0.6)
        k.sweep((0...12).map { let x = S.mix(1.13, 0.52, Double($0) / 12); return V(x, 0, S.body(x).top + 0.018) }, sides: 12, flatten: 0.7, up: V(0, 1, 0)) { _ in 0.018 }
    }

    // MARK: Panel

    private static func panel(_ b: inout Build) {
        var k = MeshKit(panelGrey, .cabin, 0.72)
        // Face from side wall to side wall.
        let rows = 24
        func edge(_ z: Double) -> Double { S.halfWidth(at(0, z).x, z: z, grow: -wall + 0.004) }
        let grid = (0...rows).map { i -> [V] in let z = S.mix(panelTop, panelBottom, Double(i) / Double(rows)), e = edge(z); return (0...20).map { at(S.mix(-e, e, Double($0) / 20), z) } }
        k.loft(grid, closed: false, toward: toPilot)
        // Rolled lower lip.
        k.use(vinyl, .cabin, 0.8)
        let e = edge(panelBottom) - 0.004
        k.sweep((0...20).map { at(S.mix(-e, e, Double($0) / 20), panelBottom) }, sides: 12) { _ in 0.011 }
        // Glare shield: padded, arched a little, out to the windscreen.
        let depth = 14
        let gs = (0...depth).map { i -> [V] in
            let t = Double(i) / Double(depth), x = S.mix(at(0, panelTop).x - 0.055, 1.15, t), e = max(0.05, S.halfWidth(x, z: -0.445, grow: -wall + 0.006))
            return (0...32).map { j in
                let u = Double(j) / 32 * 2 - 1, round = 1 - pow(abs(u), 6)
                return V(x, u * e, -0.440 - 0.016 * round * sin(min(1, t * 2.2) * .pi / 2) + 0.02 * pow(abs(u), 6))
            }
        }
        k.use(vinyl, .cabin, 0.95); k.loft(gs, closed: false, toward: V(0, 0, -1))
        k.sweep(gs[0].map { $0 + V(0.004, 0, 0.007) }, sides: 14) { _ in 0.0125 }
        k.quad(gs[0][0] + V(0.004, 0, 0.018), gs[0][32] + V(0.004, 0, 0.018), at(gs[0][32].y, panelTop + 0.004), at(gs[0][0].y, panelTop + 0.004), toward: V(0, 0, 1))
        // Stitching along the padded edge.
        k.use(C(0.17, 0.165, 0.155), .cabin, 0.9)
        for i in 0..<64 where i % 2 == 0 { let u = Double(i) / 64 * 2 - 1, a = gs[1][min(32, Int((u + 1) * 16))]; k.box(V(a.x, u * 0.50, a.z - 0.0008), V(0.0008, 0.0045, 0.0006), bevel: 0.0002) }

        // A raised plate behind every screen, screws in its corners.
        for s in SeminolePanel.Screen.allCases {
            let c = centre(s), h = s.size, m = s == .display ? 0.013 : 0.0065
            k.use(s == .display ? dark : panelGrey * 0.62, .cabin, s == .display ? 0.35 : 0.6)
            k.plate(MeshKit.roundedRect(h.width + 2 * m, h.height + 2 * m, 0.006), origin: at(c.x, c.y), right: right, up: up, normal: toPilot, thickness: 0.005, bevel: 0.0014)
            guard s != .annunciators && s != .gear else { continue }
            for (i, j) in [(-1.0, -1.0), (1, -1), (-1, 1), (1, 1)] { screw(&k, c.x + i * (h.width / 2 + m - 0.0045), c.y + j * (h.height / 2 + m - 0.0045), 0.0058) }
        }
        // Metal bezels standing proud round every dial, with an adjusting knob where the real one has one.
        func bezel(_ y: Double, _ z: Double, _ r: Double) {
            k.use(C(0.045, 0.046, 0.050), .cabin, 0.32)
            k.lathe(at(y, z, 0.0050), toPilot, [P2(0, r * 1.115), P2(0.0045, r * 1.105), P2(0.0062, r * 1.075), P2(0.0062, r * 1.035), P2(0.0006, r * 1.005)], sides: 56)
        }
        let pilot = centre(.pilot)
        for i in PanelInstrument.sixPack {
            guard let o = SeminolePanel.offset(i) else { continue }
            bezel(pilot.x + o.x, pilot.y - o.y, SeminolePanel.dialRadius)
            guard i == .altimeter || i == .heading || i == .attitude else { continue }
            let q = at(pilot.x + o.x + (i == .attitude ? 0 : -0.047), pilot.y - o.y + (i == .attitude ? 0.0575 : 0.047), 0.008)
            k.use(knob, .cabin, 0.35); k.lathe(q, toPilot, [P2(0, 0.0075), P2(0.009, 0.0068), P2(0.0105, 0.0055), P2(0.0105, 0)], sides: 20)
        }
        let engine = centre(.engine), status = centre(.status)
        for d in SeminolePanel.engineDials { bezel(engine.x + d.x, engine.y - d.y, SeminolePanel.dialRadius) }
        for d in SeminolePanel.statusDials { bezel(status.x + d.x, status.y - d.y, SeminolePanel.statusRadius) }
        // Knobs beside the flight display.
        let disp = centre(.display)
        for (dy, dz) in [(-0.09, 0.0835), (-0.03, 0.0835), (0.03, 0.0835), (0.09, 0.0835)] {
            k.use(knob, .cabin, 0.35); k.lathe(at(disp.x + dy, disp.y + dz, 0.0045), toPilot, [P2(0, 0.0052), P2(0.007, 0.0047), P2(0.0078, 0.0040), P2(0.0078, 0)], sides: 18)
        }
        // Placards.
        label(&k, "VMC 56   VYSE 88   GEAR UP 109   GEAR DOWN 140   FLAPS 111 KIAS", -0.262, 0.0845, size: 0.0046)
        b.body.add(k.soup)
    }

    static func screw(_ k: inout MeshKit, _ y: Double, _ z: Double, _ off: Double) {
        k.use(P.steel, .metal); k.lathe(at(y, z, off - 0.0004), toPilot, [P2(0, 0.0024), P2(0.0006, 0.0022), P2(0.0008, 0)], sides: 12)
        k.use(dark, .cabin); k.box(at(y, z, off + 0.0005), V(0.0002, 0.0018, 0.0003), bevel: 0.0001, frame: (toPilot, right, up))
    }

    // MARK: Switches

    /// Panel switches in order: channel, name, control it works.
    static let rockers: [(id: String, name: String, control: SystemControlID)] = [
        ("battery", "BATT", .battery), ("alternator.1", "L ALT", .generator(1)), ("alternator.0", "R ALT", .generator(0)),
        ("mag.1.left", "L MAG 1", .magnetos(1)), ("mag.1.right", "L MAG 2", .magnetos(1)), ("mag.0.left", "R MAG 1", .magnetos(0)), ("mag.0.right", "R MAG 2", .magnetos(0)),
        ("starter.1", "START L", .starter(1)), ("starter.0", "START R", .starter(0)),
        ("pump.1", "L PUMP", .fuelPump(1)), ("pump.0", "R PUMP", .fuelPump(0)),
        ("avionics", "AVION", .avionics), ("pitot", "PITOT", .pitotHeat), ("beacon", "BCN", .beacon), ("nav", "NAV", .navLights),
        ("strobes", "STROBE", .strobes), ("landing", "LAND", .landingLight), ("taxi", "TAXI", .taxiLight)]

    private static func switches(_ b: inout Build) {
        // Two rows left of the quadrant, under the flight instruments.
        for (i, r) in rockers.enumerated() {
            let row = i / 9, y = -0.452 + Double(i % 9) * 0.0412, z = row == 0 ? -0.076 : 0.040
            b.body.use(dark, .cabin, 0.45)
            b.body.plate(MeshKit.roundedRect(0.0225, 0.0370, 0.003), origin: at(y, z), right: right, up: up, normal: toPilot, thickness: 0.003, bevel: 0.0008)
            label(&b.body, r.name, y, z - 0.0262, size: 0.0056)
            var k = MeshKit(r.id == "battery" ? P.red * 0.55 : (r.id.hasPrefix("starter") ? C(0.50, 0.30, 0.03) : C(0.12, 0.12, 0.125)), .cabin, 0.4)
            // A rocker with a shallow V face; it tips 9 degrees each way.
            let o = at(y, z, 0.0030), w = 0.0082, h = 0.0155
            func q(_ s: Double, _ t: Double, _ d: Double) -> V { o + right * (s * w) + up * (t * h) + toPilot * d }
            for s in [1.0, -1.0] {
                k.quad(q(-1, 0, 0.0035), q(1, 0, 0.0035), q(1, s, 0.0070), q(-1, s, 0.0070), toward: toPilot)
                k.quad(q(-1, s, 0.0070), q(1, s, 0.0070), q(1, s, -0.002), q(-1, s, -0.002), toward: up * s)
                for e in [1.0, -1.0] { k.quad(q(e, 0, 0.0035), q(e, s, 0.0070), q(e, s, -0.002), q(e, 0, -0.002), toward: right * e) }
            }
            k.use(ink, .cabin); k.box(q(0, 0.60, 0.0058), V(0.0003, 0.0010, 0.0034), bevel: 0.0001, frame: (MeshKit.unit(toPilot - up * 0.226), right, MeshKit.unit(up + toPilot * 0.226)))
            b.parts.append(MovingPart(name: "\(r.name) switch", mesh: k.soup,
                                      joints: [RigJoint(.rotate, .switch(r.id), pivot: o, axis: right, keys: [P2(0, -0.16), P2(1, 0.16)])], control: String(describing: r.control)))
        }
        // Circuit breakers on the right side of the lower panel: pop out when pulled.
        let breakers: [Circuit] = [.avionics, .gear, .fuelPumps, .starter, .lights, .pitotHeat, .alternatorField]
        let names = ["AVION", "GEAR", "PUMPS", "START", "LIGHTS", "PITOT", "ALT FLD"]
        for (i, c) in breakers.enumerated() {
            let y = 0.245 + Double(i) * 0.0345, z = -0.062
            b.body.use(P.steel, .metal); b.body.lathe(at(y, z), toPilot, [P2(0, 0.0088), P2(0.0030, 0.0084), P2(0.0030, 0.0062)], sides: 20)
            label(&b.body, names[i], y, z - 0.0175, size: 0.0037)
            var k = MeshKit(knob, .cabin, 0.4); k.lathe(at(y, z), toPilot, [P2(-0.004, 0.0058), P2(0.0062, 0.0058), P2(0.0074, 0.0048), P2(0.0074, 0)], sides: 18)
            text3(&k, "10", origin: at(y, z, 0.0077), right: right, up: up, normal: toPilot, size: 0.0036, colour: ink)
            b.parts.append(MovingPart(name: "\(names[i]) breaker", mesh: k.soup, joints: [RigJoint(.slide, .switch("breaker.\(c.rawValue)"), axis: toPilot, keys: [P2(0, 0), P2(1, 0.007)])], control: String(describing: SystemControlID.breaker(c))))
        }
        // Heater, alternate air and alternate static knobs below them.
        for (i, item) in [("heater", "HEATER", SystemControlID.cabinHeater), ("carbheat.1", "L CARB HT", .intakeHeat(1)), ("carbheat.0", "R CARB HT", .intakeHeat(0)), ("altstatic", "ALT STATIC", .alternateStatic)].enumerated() {
            let y = 0.262 + Double(i) * 0.058, z = 0.046
            b.body.use(P.chrome, .metal); b.body.lathe(at(y, z), toPilot, [P2(0, 0.0095), P2(0.003, 0.0085), P2(0.003, 0.004)], sides: 20)
            label(&b.body, item.1, y, z - 0.026, size: 0.0040)
            var k = MeshKit(P.steel, .metal); k.cylinder(at(y, z, -0.03), at(y, z, 0.014), 0.0032, sides: 12)
            k.use(knob, .cabin, 0.35); k.lathe(at(y, z, 0.012), toPilot, [P2(0, 0.006), P2(0.003, 0.0125), P2(0.010, 0.0130), P2(0.013, 0.0105), P2(0.013, 0)], sides: 24)
            b.parts.append(MovingPart(name: "\(item.1) knob", mesh: k.soup, joints: [RigJoint(.slide, .switch(item.0), axis: toPilot, keys: [P2(0, 0), P2(1, 0.028)])], control: String(describing: item.2)))
        }
    }

    // MARK: Engine levers

    static let quadrantHub = V(0.850, 0.080, 0.045)
    private static func quadrant(_ b: inout Build) {
        let h = quadrantHub, r = 0.088, w = 0.103
        var k = MeshKit(dark, .cabin, 0.45)
        // Drum with slots, set in the panel.
        k.lathe(h + V(0, -w, 0), V(0, 1, 0), [P2(0, 0), P2(0, r - 0.004), P2(0.004, r), P2(2 * w - 0.004, r), P2(2 * w, r - 0.004), P2(2 * w, 0)], sides: 72)
        /// Lever position 0 … 1 as a direction from the hub: aft and low to forward and high.
        func direction(_ t: Double) -> V { let a = (16 + 62 * t) * .pi / 180; return V(-cos(a), 0, -sin(a)) }
        let groups: [(name: String, y: [Double], colour: C, channel: (Int) -> RigChannel, control: (Int) -> SystemControlID)] = [
            ("THROTTLE", [-0.081, -0.053], knob, RigChannel.throttle, SystemControlID.throttleShare),
            ("PROP", [-0.014, 0.014], C(0.012, 0.055, 0.30), RigChannel.propLever, SystemControlID.propeller),
            ("MIXTURE", [0.053, 0.081], C(0.42, 0.012, 0.010), RigChannel.mixture, SystemControlID.mixture)]
        for g in groups {
            for (i, y) in g.y.enumerated() {
                let engine = 1 - i, o = h + V(0, y, 0)
                k.use(C(0.004, 0.004, 0.004), .cabin, 0.9)
                k.loft((0...20).map { let d = direction(-0.06 + 1.12 * Double($0) / 20); return [o + d * (r + 0.0006) + V(0, -0.0035, 0), o + d * (r + 0.0006) + V(0, 0.0035, 0)] }, closed: false, toward: V(-0.7, 0, -0.7))
                let d = direction(0), across = V(0, 1, 0), n = MeshKit.unit(MeshKit.cross(across, d))
                var m = MeshKit(P.steel, .metal)
                m.box(o + d * 0.108, V(0.034, 0.0022, 0.0046), bevel: 0.0008, frame: (d, across, n))
                m.use(g.colour, .cabin, 0.32)
                let tip = o + d * 0.150
                switch g.name {
                case "THROTTLE":       // flat-sided paddle
                    m.box(tip, V(0.0165, 0.0115, 0.0105), bevel: 0.0042, frame: (d, across, n))
                case "PROP":           // round, with a rim
                    m.lathe(tip - across * 0.0110, across, [P2(0, 0), P2(0, 0.0125), P2(0.0025, 0.0155), P2(0.0085, 0.0145), P2(0.0135, 0.0145), P2(0.0195, 0.0155), P2(0.0220, 0.0125), P2(0.0220, 0)], sides: 28)
                default:               // lobed star
                    m.loft([-0.0110, -0.0085, 0.0085, 0.0110].map { z in (0..<48).map { j in let a = Double(j) / 48 * 2 * .pi, q = (0.0138 + 0.0022 * cos(6 * a)) * (abs(z) > 0.009 ? 0.86 : 1); return tip + across * z + (d * cos(a) + n * sin(a)) * q } })
                    for z in [-0.0110, 0.0110] { m.cap((0..<48).map { j in let a = Double(j) / 48 * 2 * .pi, q = (0.0138 + 0.0022 * cos(6 * a)) * 0.86; return tip + across * z + (d * cos(a) + n * sin(a)) * q }, toward: across * z) }
                }
                text3(&m, i == 0 ? "L" : "R", origin: tip - n * (g.name == "THROTTLE" ? 0.0108 : 0.0158), right: across, up: d, normal: -n, size: 0.0085, colour: ink)
                b.parts.append(MovingPart(name: "\(i == 0 ? "left" : "right") \(g.name.lowercased())", mesh: m.soup,
                                          joints: [RigJoint(.rotate, g.channel(engine), pivot: o, axis: V(0, -1, 0), keys: [P2(0, 0), P2(1, 62 * .pi / 180)])], control: String(describing: g.control(engine))))
            }
            // Names on the panel above.
            label(&k, g.name, h.y + (g.y[0] + g.y[1]) / 2, -0.1085, size: 0.0056)
        }
        // Feather mark beside the propeller slots.
        let f = direction(0.03); text3(&k, "FEATHER", origin: h + V(0, 0.0335, 0) + f * (r + 0.0008), right: V(0, 1, 0), up: MeshKit.unit(MeshKit.cross(V(0, 1, 0), f)) * -1, normal: f, size: 0.0040, colour: P.red)
        // Friction knob.
        k.use(knob, .cabin, 0.4); k.lathe(h + V(-0.030, w, -0.030), V(0, 1, 0), [P2(0, 0.012), P2(0.004, 0.016), P2(0.012, 0.016), P2(0.014, 0.013), P2(0.014, 0)], sides: 28)
        b.body.add(k.soup)
    }

    // MARK: Gear and flaps

    private static func gearAndFlaps(_ b: inout Build) {
        // Gear selector with a small wheel for its knob, left of the quadrant under its lights.
        let y = -0.0405, z = 0.008, o = at(y, z)
        b.body.use(dark, .cabin, 0.5); b.body.plate(MeshKit.roundedRect(0.036, 0.074, 0.004), origin: o, right: right, up: up, normal: toPilot, thickness: 0.003, bevel: 0.0008)
        b.body.use(C(0.004, 0.004, 0.004), .cabin); b.body.box(at(y, z, 0.0031), V(0.0002, 0.0035, 0.030), bevel: 0.0001, frame: (toPilot, right, up))
        label(&b.body, "UP", y + 0.012, z - 0.030, size: 0.0046, off: 0.0034); label(&b.body, "DN", y + 0.012, z + 0.030, size: 0.0046, off: 0.0034)
        label(&b.body, "GEAR", y, z + 0.0440, size: 0.0052)
        var k = MeshKit(P.steel, .metal); k.cylinder(at(y, z, -0.012), at(y, z, 0.036), 0.0036, sides: 14)
        let c = at(y, z, 0.050)
        k.use(P.rubber, .cabin, 0.7); k.lathe(c - right * 0.0085, right, [P2(0, 0.011), P2(0.0012, 0.0165), P2(0.0050, 0.0190), P2(0.0120, 0.0190), P2(0.0158, 0.0165), P2(0.0170, 0.011)], sides: 32)
        k.use(P.white, .cabin, 0.4); for s in [-1.0, 1.0] { k.lathe(c, right * s, [P2(0.0080, 0.0112), P2(0.0092, 0.0100), P2(0.0070, 0.0050), P2(0.0084, 0)], sides: 24) }
        b.parts.append(MovingPart(name: "gear lever", mesh: k.soup, joints: [RigJoint(.rotate, .gearLever, pivot: at(y, z, -0.012), axis: right, keys: [P2(0, 0.38), P2(1, -0.38)])], control: String(describing: SystemControlID.gear)))

        // Manual flap handle between the front seats: a bar that comes up a notch at a time.
        let p = V(0.02, 0, 0.255)
        b.body.use(dark, .cabin, 0.6); b.body.box(p + V(0.06, 0, 0.045), V(0.125, 0.026, 0.035), bevel: 0.008)
        var f = MeshKit(P.white * 0.8, .cabin, 0.35)
        let d = MeshKit.unit(V(1, 0, -0.16))
        f.sweep([p, p + d * 0.30], sides: 18) { _ in 0.0105 }
        f.use(knob, .cabin, 0.55); f.lathe(p + d * 0.27, d, [P2(0, 0.0105), P2(0.004, 0.0145), P2(0.020, 0.0160), P2(0.040, 0.0140), P2(0.060, 0.0162), P2(0.080, 0.0142), P2(0.102, 0.0160), P2(0.112, 0.0135), P2(0.116, 0.0065)], sides: 24)
        f.use(P.chrome, .metal); f.cylinder(p + d * 0.384, p + d * 0.397, 0.0062, sides: 16)
        b.parts.append(MovingPart(name: "flap handle", mesh: f.soup, joints: [RigJoint(.rotate, .flapLever, pivot: p, axis: V(0, 1, 0), keys: [P2(0, 0), P2(0.25, 14 * .pi / 180), P2(0.625, 32 * .pi / 180), P2(1, 50 * .pi / 180)])]))
    }

    // MARK: Pedestal

    private static func pedestal(_ b: inout Build) {
        // Runs from the quadrant down to the floor between the pilots.
        let y0 = 0.0, w = 0.098
        var k = MeshKit(panelGrey, .cabin, 0.7)
        let front = V(0.80, y0 + 0.08, 0.125), foot = V(0.52, y0, 0.300)
        let n = MeshKit.unit(V(-(foot.z - front.z), 0, foot.x - front.x)) // up and aft
        let t = MeshKit.unit(V(front.x - foot.x, 0, front.z - foot.z))
        let top = [V(front.x, 0.08 - w, front.z), V(front.x, 0.08 + w, front.z), V(foot.x, w, foot.z), V(foot.x, -w, foot.z)]
        k.quad(top[0], top[1], top[2], top[3], toward: n)
        for s in [-1.0, 1.0] { let a = s < 0 ? top[0] : top[1], c = s < 0 ? top[3] : top[2]; k.quad(a, c, V(c.x, c.y, floorZ), V(a.x, a.y, floorZ), toward: V(0, s, 0)) }
        k.quad(top[2], top[3], V(foot.x, -w, floorZ), V(foot.x, w, floorZ), toward: V(-1, 0, 0))
        k.quad(at(0.08 - w, 0.085), at(0.08 + w, 0.085), top[1], top[0], toward: V(-1, 0, -0.2))
        func on(_ u: Double, _ y: Double, _ off: Double = 0) -> V { foot + t * u + V(0, y + 0.08 * u / MeshKit.length(front - foot), 0) + n * off }

        // Cowl flap levers.
        for (i, y) in [-0.045, 0.045].enumerated() {
            let e = 1 - i, o = on(0.235, y)
            k.use(C(0.004, 0.004, 0.004), .cabin); k.box(o + n * 0.0004, V(0.040, 0.0035, 0.0006), bevel: 0.0002, frame: (t, V(0, 1, 0), n))
            text3(&k, i == 0 ? "L COWL" : "R COWL", origin: o + V(0, 0, 0) - t * 0.052 + n * 0.0005, right: V(0, 1, 0), up: t, normal: n, size: 0.0058, colour: ink)
            var m = MeshKit(P.steel, .metal); m.cylinder(o - n * 0.01, o + n * 0.040, 0.0030, sides: 12)
            m.use(C(0.03, 0.10, 0.05), .cabin, 0.4); m.sphere(o + n * 0.046, 0.0105, sides: 20)
            b.parts.append(MovingPart(name: "\(i == 0 ? "left" : "right") cowl flap lever", mesh: m.soup, joints: [RigJoint(.rotate, .switch("cowlflap.\(e)"), pivot: o - n * 0.02, axis: V(0, 1, 0), keys: [P2(0, 0.45), P2(1, -0.45)])], control: String(describing: SystemControlID.cowlFlaps(e))))
        }
        // Fuel selectors: ON forward, OFF in the middle, X-FEED aft.
        for (i, y) in [-0.045, 0.045].enumerated() {
            let e = 1 - i, o = on(0.105, y)
            k.use(dark, .cabin, 0.5); k.lathe(o, n, [P2(0, 0.036), P2(0.003, 0.034), P2(0.003, 0)], sides: 36)
            for (name, a) in [("ON", 0.0), ("OFF", 0.90), ("X-F", 1.80)] {
                let q = (a - 0.9) * (i == 0 ? 1.0 : 1), dir = t * cos(q) + V(0, 1, 0) * sin(q)
                text3(&k, name, origin: o + dir * 0.0275 + n * 0.0034, right: V(0, 1, 0), up: t, normal: n, size: 0.0056, colour: name == "OFF" ? P.red * 1.2 : ink)
            }
            text3(&k, i == 0 ? "LEFT FUEL" : "RIGHT FUEL", origin: o - t * 0.046 + n * 0.0005, right: V(0, 1, 0), up: t, normal: n, size: 0.0056, colour: ink)
            var m = MeshKit(C(0.42, 0.012, 0.010), .cabin, 0.35)
            m.lathe(o + n * 0.003, n, [P2(0, 0.012), P2(0.010, 0.011), P2(0.011, 0)], sides: 24)
            m.box(o + t * 0.008 + n * 0.014, V(0.021, 0.0042, 0.006), bevel: 0.002, frame: (t, V(0, 1, 0), n))
            m.use(ink, .cabin); m.box(o + t * 0.020 + n * 0.0202, V(0.006, 0.0010, 0.0003), bevel: 0.0001, frame: (t, V(0, 1, 0), n))
            // Value: 0 off, 1 on, 2 crossfeed.
            b.parts.append(MovingPart(name: "\(i == 0 ? "left" : "right") fuel selector", mesh: m.soup, joints: [RigJoint(.rotate, .switch("fuel.\(e)"), pivot: o, axis: n, keys: [P2(0, 0), P2(1, 0.9), P2(2, -0.9)])], control: String(describing: SystemControlID.fuelSelector(e))))
        }
        // Trim wheel and its pointer.
        let c = V(0.40, 0, 0.300)
        k.use(panelGrey, .cabin, 0.7); k.box(V(0.40, 0, 0.312), V(0.13, 0.060, 0.030), bevel: 0.008)
        text3(&k, "NOSE UP", origin: V(0.335, -0.036, 0.2816), right: V(0, 1, 0), up: V(1, 0, 0), normal: V(0, 0, -1), size: 0.0060, colour: ink)
        text3(&k, "NOSE DN", origin: V(0.465, -0.036, 0.2816), right: V(0, 1, 0), up: V(1, 0, 0), normal: V(0, 0, -1), size: 0.0060, colour: ink)
        var w1 = MeshKit(knob, .cabin, 0.6)
        w1.loft([-0.0125, -0.0105, 0.0105, 0.0125].map { z in (0..<72).map { j in let a = Double(j) / 72 * 2 * .pi, q = (abs(z) > 0.011 ? 0.066 : 0.069) + 0.0016 * cos(24 * a); return c + V(q * cos(a), z, q * sin(a)) } })
        for z in [-1.0, 1.0] { w1.cap((0..<72).map { j in let a = Double(j) / 72 * 2 * .pi; return c + V(0.066 * cos(a), z * 0.0125, 0.066 * sin(a)) }, toward: V(0, z, 0)) }
        b.parts.append(MovingPart(name: "trim wheel", mesh: w1.soup, joints: [RigJoint(.rotate, .trim, pivot: c, axis: V(0, 1, 0), gain: 5)]))
        b.body.add(k.soup)
    }

    // MARK: Yokes and pedals

    private static func yoke(_ s: Double, _ b: inout Build) {
        let y = s * 0.262, z = -0.014, c = V(0.625, y, z), shaftEnd = at(y, z)
        b.body.use(dark, .cabin, 0.4); b.body.lathe(shaftEnd, V(-1, 0, 0), [P2(-0.004, 0.030), P2(0.004, 0.030), P2(0.010, 0.022), P2(0.012, 0.017)], sides: 32)
        var k = MeshKit(P.steel, .metal); k.cylinder(c + V(0.012, 0, 0), shaftEnd + V(0.20, 0, 0), 0.0140, sides: 24)
        // Hub, then a ram's-horn wheel swept in one piece with thicker grips.
        k.use(knob, .cabin, 0.5)
        k.sweep([c + V(0.030, 0, 0), c + V(-0.012, 0, 0)], sides: 28) { _ in 0.024 }
        k.box(c + V(-0.008, 0, 0.004), V(0.014, 0.055, 0.030), bevel: 0.011)
        for h in [-1.0, 1.0] {
            let pts = [P2(0.040, 0.012), P2(0.085, 0.022), P2(0.122, 0.016), P2(0.142, -0.012), P2(0.146, -0.052), P2(0.138, -0.090), P2(0.120, -0.114)]
            // Smooth the corners of the path.
            var path = pts
            for _ in 0..<2 { var n = [path[0]]; for i in 1..<path.count { n.append(path[i - 1] * 0.75 + path[i] * 0.25); n.append(path[i - 1] * 0.25 + path[i] * 0.75) }; n.append(path[path.count - 1]); path = n }
            k.sweep(path.map { c + V(-0.004 - 0.05 * max(0, -$0.y - 0.02), h * $0.x, $0.y) }, sides: 18, flatten: 0.80, up: V(1, 0, 0)) { t in t < 0.45 ? 0.0135 : 0.0135 + 0.0035 * S.smooth(0.45, 0.6, t) - 0.006 * S.smooth(0.94, 1, t) }
        }
        // Push to talk on the left horn, trim rocker beside it, checklist clip on the hub.
        let horn = c + V(-0.0215, -0.139, -0.080)
        k.use(P.red * 0.30, .cabin, 0.45); k.cylinder(c + V(0.004, -0.120, -0.116), c + V(0.002, -0.119, -0.126), 0.0062, sides: 16)
        k.use(C(0.15, 0.15, 0.155), .cabin, 0.4); k.box(horn, V(0.0045, 0.0065, 0.012), bevel: 0.002)
        k.use(P.chrome, .metal); k.box(c + V(-0.0195, 0, -0.016), V(0.0016, 0.026, 0.006), bevel: 0.001)
        // Pulled back it slides 15 cm toward the pilot; it turns 80 degrees each way.
        b.parts.append(MovingPart(name: s < 0 ? "left yoke" : "right yoke", mesh: k.soup, joints: [
            RigJoint(.rotate, .yokeRoll, pivot: c, axis: V(1, 0, 0), keys: [P2(-1, -80 * .pi / 180), P2(1, 80 * .pi / 180)]),
            RigJoint(.slide, .yokePitch, axis: V(-1, 0, 0), keys: [P2(-1, -0.065), P2(1, 0.13)])]))
    }

    private static func pedals(_ s: Double, _ b: inout Build) {
        for f in [-1.0, 1.0] {
            let c = V(1.06, s * 0.262 + f * 0.078, 0.155)
            var k = MeshKit(P.steel, .metal); k.cylinder(c + V(0.012, 0, 0.030), c + V(0.045, 0, 0.165), 0.009, sides: 12)
            var pad = MeshKit(P.rubber, .cabin, 0.9)
            let u = MeshKit.unit(V(0.35, 0, -1)), n = V(-u.z, 0, u.x) * -1
            pad.box(c, V(0.006, 0.040, 0.050), bevel: 0.004, frame: (n, V(0, 1, 0), u))
            pad.use(C(0.045, 0.045, 0.047), .cabin, 0.8)
            for i in 0..<5 { pad.box(c + n * 0.007 + u * (Double(i - 2) * 0.018), V(0.0018, 0.034, 0.003), bevel: 0.0008, frame: (n, V(0, 1, 0), u)) }
            let move = RigJoint(.slide, .pedals, axis: V(1, 0, 0), gain: 0.075 * f)
            let name = "\(s < 0 ? "left seat" : "right seat") \(f < 0 ? "left" : "right") pedal"
            b.parts.append(MovingPart(name: name + " arm", mesh: k.soup, joints: [move]))
            b.parts.append(MovingPart(name: name, mesh: pad.soup, joints: [RigJoint(.rotate, .brakes, pivot: c - u * 0.05, axis: V(0, -1, 0), gain: 0.35), move]))
        }
    }

    // MARK: Seats and overhead

    private static func seats(_ k: inout MeshKit) {
        /// A stuffed cushion: rounded box with pleats across it.
        func cushion(_ c: V, _ ahead: V, _ upward: V, length: Double, width: Double, thick: Double, pleats: Int) {
            let a = MeshKit.unit(ahead), n = MeshKit.unit(upward)
            func surface(_ sign: Double) {
                k.loft((0...40).map { i -> [V] in
                    let u = Double(i) / 40 * 2 - 1
                    return (0...20).map { j in
                        let v = Double(j) / 20 * 2 - 1
                        let edge = pow(max(0, 1 - pow(abs(u), 7)), 1 / 3.0) * pow(max(0, 1 - pow(abs(v), 7)), 1 / 3.0)
                        let bolster = 0.018 * S.smooth(0.55, 0.82, abs(v)), pleat = abs(v) < 0.66 ? 0.0055 * pow(abs(sin(u * Double(pleats) * .pi / 2)), 0.5) : 0.003
                        return c + a * (u * length / 2) + V(0, v * width / 2, 0) + n * (sign * thick / 2 * edge + (sign > 0 ? (bolster + pleat) * edge : 0))
                    }
                }, closed: false, toward: n * sign)
            }
            surface(1); surface(-1)
        }
        for (x, y) in [(0.06, -0.262), (0.06, 0.262), (-0.80, -0.25), (-0.80, 0.25)] {
            k.use(leather, .cabin, 0.55)
            cushion(V(x + 0.05, y, 0.165), V(1, 0, -0.10), V(0.10, 0, 1) * -1, length: 0.50, width: 0.45, thick: 0.115, pleats: 9)
            let back = MeshKit.unit(V(-0.26, 0, -1))
            cushion(V(x - 0.235, y, -0.130), back, MeshKit.unit(V(1, 0, -0.26)), length: 0.62, width: 0.44, thick: 0.10, pleats: 11)
            k.use(leather * 0.85, .cabin, 0.6)
            cushion(V(x - 0.335, y, -0.520), back, MeshKit.unit(V(1, 0, -0.26)), length: 0.16, width: 0.27, thick: 0.075, pleats: 1)
            k.use(P.chrome, .metal)
            for s in [-0.07, 0.07] { k.cylinder(V(x - 0.318, y + s, -0.42), V(x - 0.336, y + s, -0.50), 0.006, sides: 10) }
            // Frame, rails and the belt with its buckle.
            k.use(dark, .cabin, 0.5); k.box(V(x + 0.03, y, 0.262), V(0.20, 0.185, 0.035), bevel: 0.01)
            k.use(P.aluminium, .metal); for s in [-0.15, 0.15] { k.box(V(x + 0.03, y + s, floorZ - 0.006), V(0.36, 0.010, 0.006), bevel: 0.002) }
            k.use(C(0.03, 0.03, 0.033), .cabin, 0.8)
            for s in [-1.0, 1.0] { k.sweep([V(x - 0.17, y + s * 0.21, 0.20), V(x - 0.13, y + s * 0.18, 0.105), V(x - 0.05, y + s * 0.07, 0.082)], sides: 8, flatten: 0.12, up: V(1, 0, 0)) { _ in 0.022 } }
            k.use(P.chrome, .metal); k.box(V(x - 0.05, y + 0.02, 0.078), V(0.024, 0.030, 0.007), bevel: 0.003)
        }
    }

    private static func overhead(_ b: inout Build) {
        var k = MeshKit()
        // Compass on the centre post.
        let c = V(0.80, 0, S.body(0.80).top + 0.058)
        k.use(dark, .cabin, 0.35); k.box(c + V(0.006, 0, 0), V(0.024, 0.032, 0.026), bevel: 0.009)
        k.use(P.chrome, .metal); k.cylinder(c + V(0.02, 0, -0.015), c + V(0.045, 0, -0.045), 0.005)
        k.use(dark, .cabin, 0.35); for e in [-1.0, 1.0] { k.box(c + V(-0.018, 0, e * 0.0165), V(0.014, 0.030, 0.0050), bevel: 0.002); k.box(c + V(-0.018, e * 0.0275, 0), V(0.014, 0.0035, 0.0150), bevel: 0.002) }
        // Its card turns with the heading; the window shows the part facing the pilot.
        var card = MeshKit(C(0.02, 0.02, 0.022), .cabin, 0.6)
        card.cylinder(c + V(-0.008, 0, 0.010), c + V(-0.008, 0, -0.010), 0.0232, sides: 48)
        for i in 0..<36 {
            let a = Double(i) * 10 * .pi / 180
            // Seen from behind the card reads opposite: north faces the pilot when flying north.
            let d = V(-cos(a), sin(a) * -1, 0), t = V(-sin(a), cos(a), 0) * 1.0, r = t
            card.use(ink, .cabin); card.box(c + V(-0.008, 0, 0.0062) + d * 0.0234, V(0.0002, 0.00045, i % 3 == 0 ? 0.0032 : 0.0020), bevel: 0.0001, frame: (d, t, V(0, 0, 1)))
            if i % 3 == 0 { text3(&card, ["N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"][i / 3], origin: c + V(-0.008, 0, -0.0028) + d * 0.0235, right: r, up: V(0, 0, -1), normal: d, size: 0.0074, colour: ink) }
        }
        // The housing front is open to the card.
        b.parts.append(MovingPart(name: "compass card", mesh: card.soup, joints: [RigJoint(.rotate, .needle("compass"), pivot: c + V(-0.008, 0, 0), axis: V(0, 0, 1), gain: -1)]))
        k.use(P.gold * 1.4, .cabin); k.box(c + V(-0.0292, 0, 0), V(0.0003, 0.0004, 0.012), bevel: 0.0001)
        // Sun visors folded up, map lights, speaker grille and the ventilation row down the ceiling.
        for s in [-1.0, 1.0] {
            let t = S.body(0.40).top + wall
            k.use(liner * 0.72, .cabin, 0.8); k.box(V(0.375, s * 0.225, t + 0.066), V(0.075, 0.098, 0.0065), bevel: 0.005, frame: (MeshKit.unit(V(1, 0, 0.16)), V(0, 1, 0), MeshKit.unit(V(-0.16, 0, 1))))
            k.use(P.chrome, .metal); k.cylinder(V(0.452, s * 0.12, t + 0.080), V(0.452, s * 0.33, t + 0.080), 0.0042, sides: 12)
        }
        for x in [0.02, -0.30, -0.62, -0.94] {
            let t = S.body(x).top + wall
            k.use(dark, .cabin, 0.4); k.lathe(V(x, 0, t - 0.002), V(0, 0, 1), [P2(0, 0.036), P2(0.008, 0.034), P2(0.010, 0.026), P2(0.004, 0.021), P2(0.003, 0)], sides: 32)
        }
        b.body.add(k.soup)
    }
}
