// SKYFORGE — Apache-2.0
// The Cessna 172S cabin: panel with three live displays, every switch and lever as its own moving part, yokes, pedals,
// trim wheel, seats, doors and liner. The liner uses the same window cuts as the skin, so the openings line up.
import Foundation
import SFFlightModel
import SFInstruments
import SFPreview

extension Cessna172 {
    static let eye = V(0.15, -0.285, -0.70)
    static let panelX = 0.640, floorZ = 0.335
    static let trim = C(0.060, 0.060, 0.063), panelGrey = C(0.185, 0.185, 0.182), liner = C(0.50, 0.48, 0.44), doorTrim = C(0.235, 0.215, 0.190)
    static let leather = C(0.150, 0.120, 0.095), leatherDark = C(0.060, 0.052, 0.046), carpet = C(0.052, 0.054, 0.060), ink = C(0.80, 0.80, 0.78)
    static let red = C(0.45, 0.012, 0.012)

    /// Display rectangles: the picture area, a little larger than the real 10.4 inch units so they read well on a phone.
    static let pfd = (y: -0.285, z: -0.420, w: 0.2432, h: 0.1824), mfd = (y: 0.075, z: -0.420, w: 0.2432, h: 0.1824)
    static let standby = (y: -0.105, z: -0.245, r: 0.040)

    static var screens: [CockpitScreen] {
        func rect(_ y: Double, _ z: Double, _ w: Double, _ h: Double) -> [V] {
            let x = panelX - 0.0135
            return [V(x, y - w / 2, z - h / 2), V(x, y + w / 2, z - h / 2), V(x, y + w / 2, z + h / 2), V(x, y - w / 2, z + h / 2)]
        }
        return [CockpitScreen(id: "pfd", corners: rect(pfd.y, pfd.z, pfd.w, pfd.h), pixelWidth: 2_048, pixelHeight: 1_536),
                CockpitScreen(id: "mfd", corners: rect(mfd.y, mfd.z, mfd.w, mfd.h), pixelWidth: 2_048, pixelHeight: 1_536),
                CockpitScreen(id: "standby", corners: rect(standby.y, standby.z, standby.r * 2, standby.r * 2), pixelWidth: 768, pixelHeight: 768)]
    }

    static func cockpit() -> (body: TriangleSoup, parts: [MovingPart]) {
        var k = MeshKit(trim, .cabin)
        var parts: [MovingPart] = []
        shellAndTrim(&k)
        panel(&k, &parts)
        controls(&k, &parts)
        seats(&k)
        return (shaded(k.soup), parts)
    }

    /// Darkens the footwells and the space under the panel, where little daylight reaches.
    private static func shaded(_ s: TriangleSoup) -> TriangleSoup {
        var s = s
        if s.vertexField.isEmpty { s.vertexField = [Float](repeating: 0, count: 3 * s.triangleCount) }
        func step(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
        for i in s.positions.indices where s.vertexField[i] == 0 {
            let p = s.positions[i], x = Double(p.x), z = Double(p.z)
            let under = step(0.45, 0.85, x) * step(-0.25, 0.05, z) * 0.70
            let floor = step(-0.15, 0.36, z) * 0.45
            let aft = step(-0.7, -1.6, x) * 0.35
            s.vertexField[i] = -Float(max(under, max(floor, aft)))
        }
        return s
    }

    // MARK: Shell

    private static func shellAndTrim(_ k: inout MeshKit) {
        var skin = shell(inset: 0.026, from: 1.05, to: -1.78, step: 0.055, count: 80, flipped: true)
        skin = skin.refined(maxEdge: 0.022) { nearOpening($0) && min(abs(windscreen($0)), min(abs(sideWindows($0, V(0, 1, 0))), abs(backWindow($0)))) < 0.05 }
        let cut = skin.split(openings)
        // Headliner above the sill, trimmed door panels below, a dark band at the sill.
        var inner = cut.outside.painted(liner, .cabin)
        inner = inner.painting(doorTrim) { p, _ in -0.405 - p.z }
        inner = inner.painting(trim) { p, _ in max(-0.418 - p.z, p.z + 0.398) }
        inner = inner.painting(trim) { p, _ in 0.62 - p.x }
        inner = inner.seam(gap, width: 0.004) { p, _ in p.x < 0.62 && abs(p.y) > 0.2 ? doorEdge(p) : 1 }
        k.add(inner)
        k.use(trim, .cabin)
        // Reaches out to the skin: the skin's own reveal is not drawn from the cabin, so a shorter one lets the ground show at the sills.
        k.reveal(cut.edge, depth: { _, n in n * -0.0255 }, toward: { m in V(m.x, 0, m.z - 0.02) - m })
        // Rolled rubber round each window.
        // Floor, tunnel, firewall and rear bulkhead.
        k.use(carpet, .cabin, 0.95)
        for i in 0..<14 {
            let a = 1.05 - Double(i) * 0.2, b = a - 0.2, wa = halfWidth(a, floorZ, inset: 0.026), wb = halfWidth(b, floorZ, inset: 0.026)
            k.quad(V(a, -wa, floorZ), V(a, wa, floorZ), V(b, wb, floorZ), V(b, -wb, floorZ), toward: V(0, 0, -1))
        }
        k.use(C(0.07, 0.07, 0.072), .cabin, 0.9)
        k.cap(ring(1.045, count: 60, inset: 0.026), toward: V(-1, 0, 0))
        k.use(doorTrim, .cabin)
        k.cap(ring(-1.77, count: 60, inset: 0.026), toward: V(1, 0, 0))

        for s in [-1.0, 1.0] {
            // Door: arm rest, map pocket, latch, window winder plate and grab strap.
            func at(_ x: Double, _ z: Double, _ off: Double) -> V { V(x, s * (halfWidth(x, z, inset: 0.026) - off), z) }
            k.use(leatherDark, .cabin)
            k.sweep((0...16).map { let t = Double($0) / 16; return at(0.36 - 0.50 * t, -0.215 + 0.02 * sin(t * .pi), 0.030) }, sides: 18, flatten: 0.62, up: V(0, 0, 1)) { t in 0.036 * (0.55 + 0.45 * sin(.pi * t)) }
            k.use(C(0.17, 0.155, 0.137), .cabin)
            let pocket = (0...10).map { i -> V in let t = Double(i) / 10; return at(0.42 - 0.50 * t, 0.055 - 0.015 * sin(.pi * t), 0.004) }
            for i in 0..<10 {
                let a = pocket[i], b = pocket[i + 1], d = V(0, 0, 0.17)
                k.quad(a - V(0, s * 0.028, 0), b - V(0, s * 0.028, 0), b + d, a + d, toward: V(0, -s, -0.2))
            }
            k.use(steel, .metal)
            k.plate(MeshKit.roundedRect(0.055, 0.075, 0.012), origin: at(-0.13, -0.30, 0.002), right: V(1, 0, 0), up: V(0, 0, -1), normal: V(0, -s, 0), thickness: 0.004)
            k.sweep([at(-0.13, -0.30, 0.004), at(-0.13, -0.30, 0.024), at(-0.10, -0.298, 0.030), at(-0.02, -0.290, 0.028)], sides: 12, flatten: 0.6, up: V(0, 0, 1)) { _ in 0.008 }
            // Front post trim, assist strap, fresh-air vent at the wing root.
            k.use(black, .cabin)
            k.sweep([V(0.20, s * 0.455, -0.935), V(0.15, s * 0.440, -0.900), V(0.02, s * 0.440, -0.900), V(-0.03, s * 0.455, -0.935)], sides: 12, flatten: 0.35, up: V(0, 0, 1)) { _ in 0.013 }
            k.use(black, .cabin)
            k.lathe(V(0.385, s * 0.415, -0.915), V(-0.55, -s * 0.25, 0.8), [P2(0, 0.034), P2(0.018, 0.033), P2(0.022, 0.028), P2(0.022, 0.0)], sides: 28)
            k.use(steel, .metal)
            k.lathe(V(0.385, s * 0.415, -0.915) + MeshKit.unit(V(-0.55, -s * 0.25, 0.8)) * 0.022, V(-0.55, -s * 0.25, 0.8), [P2(0, 0.014), P2(0.004, 0.013), P2(0.005, 0)], sides: 20)
            // Sun visor, folded up, on its rod.
            k.use(C(0.050, 0.055, 0.050), .cabin, 0.4)
            k.box(V(0.315, s * 0.285, -0.945), V(0.075, 0.135, 0.003), bevel: 0.003, frame: (MeshKit.unit(V(1, 0, 0.26)), V(0, 1, 0), MeshKit.unit(V(-0.26, 0, 1))))
            k.use(steel, .metal)
            k.tube(V(0.395, s * 0.13, -0.925), V(0.395, s * 0.43, -0.925), 0.004)
        }
        // Overhead console: speaker, dome lights and the spar cover.
        k.use(C(0.42, 0.40, 0.37), .cabin)
        k.plate(MeshKit.roundedRect(0.34, 0.20, 0.03), origin: V(0.02, 0, -1.000), right: V(1, 0, 0), up: V(0, 1, 0), normal: V(0, 0, 1), thickness: 0.022, bevel: 0.008)
        k.use(black, .cabin)
        for i in 0..<9 { for j in 0..<5 { k.cylinder(V(-0.05 + Double(i) * 0.012, -0.024 + Double(j) * 0.012, -0.980), V(-0.05 + Double(i) * 0.012, -0.024 + Double(j) * 0.012, -0.9770), 0.0035, sides: 8) } }
        for y in [-0.065, 0.065] {
            k.use(C(0.75, 0.74, 0.70), .cabin, 0.2)
            k.sphere(V(0.12, y, -0.978), 0.017, sides: 18, scale: V(1, 1, 0.4))
        }
        // Compass on the windscreen centre line.
        k.use(black, .cabin)
        k.tube(V(0.47, 0, -0.955), V(0.505, 0, -0.875), 0.006)
        k.sphere(V(0.505, 0, -0.850), 0.036, sides: 28, scale: V(0.9, 1, 0.92))
        k.use(C(0.02, 0.02, 0.02), .cabin)
        k.lathe(V(0.480, 0, -0.850), V(-1, 0, 0), [P2(0, 0.030), P2(0.010, 0.030), P2(0.010, 0.026), P2(0.002, 0.024)], sides: 36)
    }

    // MARK: Panel

    static func face(_ y: Double, _ z: Double, _ lift: Double = 0) -> V { V(panelX - lift, y, z) }

    static func label(_ k: inout MeshKit, _ s: String, _ y: Double, _ z: Double, height h: Double = 0.0048, colour: C = ink, lift: Double = 0.0007) {
        let keep = (k.colour, k.material, k.field)
        k.use(colour, .cabin, 0.9)
        k.strokes(text(s, height: h), origin: face(y, z + h / 2, lift), right: V(0, 1, 0), up: V(0, 0, -1), normal: V(-1, 0, 0), width: h * 0.17)
        k.use(keep.0, keep.1, keep.2)
    }
    static func faceplate(_ k: inout MeshKit, _ y: Double, _ z: Double, _ w: Double, _ h: Double, radius: Double, thickness t: Double, bevel: Double = 0.0012, lift: Double = 0) {
        k.plate(MeshKit.roundedRect(w, h, radius), origin: face(y, z, lift), right: V(0, 1, 0), up: V(0, 0, -1), normal: V(-1, 0, 0), thickness: t, bevel: bevel)
    }
    /// Turned knob with grip flutes, standing on the panel.
    static func knob(_ k: inout MeshKit, _ y: Double, _ z: Double, r: Double, length l: Double, lift: Double = 0, colour: C = black, pointer: Bool = false) {
        let n = 36
        k.use(colour, .cabin, 0.45)
        func ring(_ d: Double, _ r: Double, flute: Double) -> [V] {
            let g = (0..<n).map { i -> V in let a = Double(i) / Double(n) * 2 * .pi, q = r * (1 - (i % 3 == 0 ? flute : 0)); return face(y + q * cos(a), z + q * sin(a), lift + d) }
            return g + [g[0]]
        }
        k.sheet([ring(0, r, flute: 0), ring(l * 0.12, r, flute: 0.02), ring(l * 0.2, r * 0.93, flute: 0.09), ring(l * 0.86, r * 0.90, flute: 0.09)])
        k.sheet([ring(l * 0.86, r * 0.90, flute: 0.05), ring(l, r * 0.80, flute: 0)])
        k.cap(Array(ring(l, r * 0.80, flute: 0).dropLast()), toward: V(-1, 0, 0))
        if pointer { k.use(ink, .cabin); k.box(face(y, z - r * 0.45, lift + l), V(0.0004, r * 0.07, r * 0.33), bevel: 0.0002) }
    }

    private static func panel(_ k: inout MeshKit, _ parts: inout [MovingPart]) {
        // Face with an arched top that follows the cowl.
        let left = -0.525, right = 0.525
        func top(_ y: Double) -> Double { -0.552 + 0.045 * pow(abs(y) / 0.525, 3) }
        k.use(panelGrey, .cabin, 0.6)
        let n = 36
        for i in 0..<n {
            let a = left + (right - left) * Double(i) / Double(n), b = left + (right - left) * Double(i + 1) / Double(n)
            k.quad(face(a, top(a)), face(b, top(b)), face(b, -0.155), face(a, -0.155), toward: V(-1, 0, 0))
        }
        // Lower lip: rolled edge and the sub-panel that carries the breakers.
        k.use(trim, .cabin, 0.7)
        k.sweep((0...20).map { face(left + (right - left) * Double($0) / 20, -0.152, -0.006) }, sides: 14, up: V(0, 0, 1)) { _ in 0.012 }
        k.quad(face(left, -0.150, -0.014), face(right, -0.150, -0.014), V(panelX + 0.075, right - 0.02, -0.075), V(panelX + 0.075, left + 0.02, -0.075), toward: V(-1, 0, 0.4))

        // Glare shield: a padded hood with a rolled front edge.
        k.use(C(0.030, 0.030, 0.032), .cabin, 0.85)
        func hood(_ x: Double, _ y: Double, _ d: Double) -> V {
            let t = (x - 0.60) / 0.32
            return V(x, y, top(y) + 0.004 + d + 0.095 * max(0, t) * max(0, t) + 0.012 * max(0, t))
        }
        let cols = 40
        var g: [[V]] = []
        let edge: [(x: Double, d: Double)] = [(0.640, 0.010), (0.612, 0.010), (0.600, 0.007), (0.594, 0.0), (0.598, -0.007), (0.608, -0.011)]
        for e in edge { g.append((0...cols).map { j in let y = -0.528 + 1.056 * Double(j) / Double(cols); return V(e.x, y, top(y) + e.d) }) }
        for i in 1...12 {
            let x = 0.608 + 0.31 * Double(i) / 12
            g.append((0...cols).map { j in
                let lid = section(x).top + 0.024                       // stays under the windscreen
                let z = max(hood(x, 0, -0.012).z, lid), w = max(0.02, halfWidth(x, z + 0.012, inset: 0.014))
                let y = -w + 2 * w * Double(j) / Double(cols)
                var p = hood(x, y, -0.012); p.z = max(p.z, lid)
                return p
            })
        }
        k.loft(g, closed: false, toward: V(-0.6, 0, -1))
        // Defroster slots.
        k.use(gap, .cabin, 0.9)
        for y in [-0.27, 0.27] { for i in 0..<5 { let x = 0.800 + Double(i) * 0.008, p = hood(x, y, -0.0128); k.box(p, V(0.0020, 0.085, 0.0006), bevel: 0.0003) } }

        display(&k, pfd.y, pfd.z); display(&k, mfd.y, mfd.z)
        audioPanel(&k)

        // Standby instrument: a round electronic unit.
        k.use(black, .cabin, 0.5)
        faceplate(&k, standby.y, standby.z, 0.094, 0.094, radius: 0.014, thickness: 0.0125)
        ring3(&k, standby.y, standby.z, inner: 0.0395, outer: 0.0445, lift: 0.0125, height: 0.004)
        knob(&k, standby.y + 0.037, standby.z + 0.037, r: 0.0065, length: 0.013, lift: 0.0125)
        for (dy, dz) in [(-0.038, -0.038), (0.038, -0.038), (-0.038, 0.038)] { screw(&k, standby.y + dy, standby.z + dz, lift: 0.0125) }

        switches(&k, &parts)
        rightSide(&k)
    }

    static func ring3(_ k: inout MeshKit, _ y: Double, _ z: Double, inner: Double, outer: Double, lift: Double, height: Double) {
        k.lathe(face(y, z, lift), V(-1, 0, 0), [P2(0, outer), P2(height * 0.7, outer), P2(height, outer - 0.0015), P2(height, inner + 0.001), P2(height * 0.4, inner)], sides: 48)
    }
    static func screw(_ k: inout MeshKit, _ y: Double, _ z: Double, lift: Double) {
        let keep = (k.colour, k.material, k.field)
        k.use(C(0.16, 0.16, 0.165), .metal)
        k.cylinder(face(y, z, lift - 0.001), face(y, z, lift + 0.0009), 0.0026, sides: 12, bevel: 0.0005)
        k.use(black, .cabin, 0.9)
        k.box(face(y, z, lift + 0.0010), V(0.0001, 0.0018, 0.0004), bevel: 0); k.box(face(y, z, lift + 0.0010), V(0.0001, 0.0004, 0.0018), bevel: 0)
        k.use(keep.0, keep.1, keep.2)
    }

    /// Bezel with soft keys along the bottom and knobs down both sides.
    private static func display(_ k: inout MeshKit, _ y: Double, _ z: Double) {
        k.use(C(0.022, 0.023, 0.025), .cabin, 0.5)
        faceplate(&k, y, z + 0.004, 0.302, 0.222, radius: 0.010, thickness: 0.0125, bevel: 0.0025)
        k.use(C(0.012, 0.012, 0.013), .cabin, 0.35)
        let w = pfd.w, h = pfd.h
        for (dy, dz, hy, hz) in [(0.0, -h / 2 - 0.0022, w / 2 + 0.0044, 0.0022), (0.0, h / 2 + 0.0022, w / 2 + 0.0044, 0.0022), (-w / 2 - 0.0022, 0.0, 0.0022, h / 2), (w / 2 + 0.0022, 0.0, 0.0022, h / 2)] {
            k.box(face(y + dy, z + dz, 0.0138), V(0.0022, hy, hz), bevel: 0.0012)
        }
        for i in 0..<12 {
            let q = y + (Double(i) - 5.5) * 0.0192
            k.use(C(0.050, 0.052, 0.056), .cabin, 0.5)
            faceplate(&k, q, z + 0.1035, 0.0140, 0.0070, radius: 0.002, thickness: 0.0035, bevel: 0.001, lift: 0.0125)
            k.use(C(0.35, 0.35, 0.36), .cabin)
            k.strokes([[P2(0, 0.0012), P2(0, -0.0012)]], origin: face(q, z + 0.1035, 0.0162), right: V(0, 1, 0), up: V(0, 0, -1), normal: V(-1, 0, 0), width: 0.0012)
        }
        let names: [(Double, [(Double, String, Double)])] = [(-1, [(-0.078, "NAV", 0.0075), (-0.036, "HDG", 0.0095), (0.040, "ALT", 0.0095)]),
                                                             (1, [(-0.078, "COM", 0.0075), (-0.036, "CRS", 0.0095), (0.004, "RNG", 0.0080), (0.066, "FMS", 0.0095)])]
        for (side, list) in names {
            let q = y + side * 0.1370
            for (dz, name, r) in list {
                knob(&k, q, z + dz, r: r, length: 0.009, lift: 0.0125)
                knob(&k, q, z + dz, r: r * 0.62, length: 0.016, lift: 0.0125)
                label(&k, name, q, z + dz - r - 0.0050, height: 0.0032, lift: 0.0131)
            }
            if side > 0 {
                for (j, name) in ["D", "MENU", "FPL", "PROC", "CLR", "ENT"].enumerated() {
                    let b = (q + (Double(j % 2) - 0.5) * 0.0115, z + 0.026 + Double(j / 2) * 0.0095)
                    k.use(C(0.050, 0.052, 0.056), .cabin, 0.5)
                    faceplate(&k, b.0, b.1, 0.0100, 0.0066, radius: 0.0018, thickness: 0.003, bevel: 0.0008, lift: 0.0125)
                    label(&k, name, b.0, b.1, height: name.count > 3 ? 0.0017 : 0.0021, lift: 0.0160)
                }
            }
        }
    }

    private static func audioPanel(_ k: inout MeshKit) {
        let y = -0.105, z = -0.416
        k.use(C(0.022, 0.023, 0.025), .cabin, 0.5)
        faceplate(&k, y, z, 0.052, 0.222, radius: 0.007, thickness: 0.0115, bevel: 0.002)
        let names = ["COM1", "COM2", "MIC1", "MIC2", "SPKR", "PA", "MKR", "HI", "DME", "NAV1", "ADF", "NAV2", "AUX", "MAN", "PLAY", "ICS"]
        for (i, s) in names.enumerated() {
            let b = (y + (Double(i % 2) - 0.5) * 0.0215, z - 0.096 + Double(i / 2) * 0.0172)
            k.use(C(0.050, 0.052, 0.056), .cabin, 0.5)
            faceplate(&k, b.0, b.1, 0.0185, 0.0120, radius: 0.0022, thickness: 0.003, bevel: 0.0008, lift: 0.0115)
            label(&k, s, b.0, b.1, height: 0.0030, lift: 0.0150)
            if i == 0 || i == 2 { k.use(C(0.10, 0.75, 0.25), .emissive); k.strokes([[P2(-0.0015, 0), P2(0.0015, 0)]], origin: face(b.0, b.1 - 0.0045, 0.0150), right: V(0, 1, 0), up: V(0, 0, -1), normal: V(-1, 0, 0), width: 0.0010) }
        }
        knob(&k, y - 0.008, z + 0.062, r: 0.0080, length: 0.014, lift: 0.0115)
        k.use(red, .cabin, 0.4)
        k.cylinder(face(y, z + 0.093, 0.0115), face(y, z + 0.093, 0.0160), 0.0070, sides: 24)
        label(&k, "DISPLAY BACKUP", y, z + 0.1035, height: 0.0024, lift: 0.0121)
    }

    /// Position 0 … 1 rockers, the split master, the key, breakers, knobs and levers.
    private static func switches(_ k: inout MeshKit, _ parts: inout [MovingPart]) {
        func rocker(_ id: String, _ name: String, _ y: Double, _ z: Double, w: Double = 0.0150, colour: C = C(0.030, 0.030, 0.032), mark: C = ink) {
            k.use(C(0.012, 0.012, 0.013), .cabin, 0.5)
            faceplate(&k, y, z, w + 0.004, 0.031, radius: 0.002, thickness: 0.003)
            label(&k, name, y, z - 0.0205, height: 0.0036)
            var r = MeshKit(colour, .cabin, 0.35)
            let c = face(y, z, 0.0035)
            // A shallow V: whichever end is pressed lies flush.
            r.box(c + V(0.0005, 0, -0.0065), V(0.0032, w / 2 - 0.0006, 0.0066), bevel: 0.0012, frame: (MeshKit.unit(V(1, 0, -0.10)), V(0, 1, 0), MeshKit.unit(V(0.10, 0, 1))))
            r.box(c + V(0.0005, 0, 0.0065), V(0.0032, w / 2 - 0.0006, 0.0066), bevel: 0.0012, frame: (MeshKit.unit(V(1, 0, 0.10)), V(0, 1, 0), MeshKit.unit(V(-0.10, 0, 1))))
            r.use(mark, .cabin)
            r.strokes([[P2(0, 0.0095), P2(0, 0.0060)]], origin: c - V(0.0036, 0, 0), right: V(0, 1, 0), up: V(0, 0, -1), normal: V(-1, 0, 0), width: 0.0013)
            parts.append(MovingPart(name: name, mesh: r.soup, joints: [RigJoint(.rotate, .switch(id), pivot: c + V(0.003, 0, 0), axis: V(0, 1, 0), keys: [P2(0, 0.17), P2(1, -0.17)])], control: id))
        }
        // Master (red, split), avionics, then lights and pumps, as on the type.
        rocker("generator.0", "ALT", -0.4920, -0.276, colour: red); rocker("battery", "BAT", -0.4755, -0.276, colour: red)
        label(&k, "MASTER", -0.4838, -0.3030, height: 0.0042)
        rocker("avionics", "AVIONICS", -0.4460, -0.276, w: 0.018)
        let row: [(String, String)] = [("beacon", "BEACON"), ("landingLight", "LAND"), ("taxiLight", "TAXI"), ("navLights", "NAV"), ("strobes", "STROBE"), ("pitotHeat", "PITOT"), ("fuelPump.0", "FUEL P")]
        for (i, s) in row.enumerated() { rocker(s.0, s.1, -0.4120 + Double(i) * 0.0270 + (i >= 3 ? 0 : 0), -0.276) }

        // Key switch: OFF, R, L, BOTH, START.
        let ky = -0.470, kz = -0.210
        k.use(C(0.012, 0.012, 0.013), .cabin, 0.5)
        k.cylinder(face(ky, kz), face(ky, kz, 0.004), 0.021, sides: 40, bevel: 0.001)
        k.use(steel, .metal)
        k.cylinder(face(ky, kz, 0.004), face(ky, kz, 0.010), 0.0115, sides: 32, bevel: 0.001)
        for (i, s) in ["OFF", "R", "L", "BOTH", "START"].enumerated() {
            let a = (-120 + Double(i) * 40) * Double.pi / 180
            label(&k, s, ky + 0.0275 * sin(a) + (i == 0 ? -0.002 : i == 4 ? 0.004 : 0), kz - 0.0275 * cos(a), height: 0.0038)
        }
        var key = MeshKit(C(0.70, 0.62, 0.40), .metal)
        key.box(face(ky, kz, 0.017), V(0.008, 0.0013, 0.0050), bevel: 0.0006)
        key.use(black, .cabin, 0.5)
        key.box(face(ky, kz, 0.034), V(0.011, 0.0035, 0.0125), bevel: 0.003)
        key.use(ink, .cabin); key.box(face(ky, kz - 0.0095, 0.0452), V(0.0003, 0.0008, 0.0022), bevel: 0.0001)
        parts.append(MovingPart(name: "Magnetos and starter", mesh: key.soup, joints: [
            RigJoint(.rotate, .switch("key.0"), pivot: face(ky, kz), axis: V(1, 0, 0), keys: [P2(0, -120 * .pi / 180), P2(4, 40 * .pi / 180)])], control: "key.0"))

        // Breakers in the lower strip.
        let names: [(String, String)] = [("avionics", "AVN"), ("flaps", "FLAP"), ("fuelPumps", "FUEL P"), ("starter", "START"), ("lights", "LIGHTS"), ("pitotHeat", "PITOT"), ("alternatorField", "ALT FLD")]
        for (i, s) in names.enumerated() {
            let y = -0.410 + Double(i) * 0.0270, z = -0.180
            k.use(steel, .metal); k.cylinder(face(y, z), face(y, z, 0.002), 0.0068, sides: 24, bevel: 0.0005)
            label(&k, s.1, y, z - 0.0118, height: 0.0032)
            var b = MeshKit(black, .cabin, 0.5)
            b.cylinder(face(y, z, -0.004), face(y, z, 0.0055), 0.0048, sides: 24, bevel: 0.0010)
            b.use(C(0.75, 0.75, 0.72), .cabin); b.cylinder(face(y, z, -0.012), face(y, z, -0.003), 0.0042, sides: 20)
            label(&b, "5", y, z, height: 0.0042, lift: 0.0059)
            parts.append(MovingPart(name: "\(s.1) breaker", mesh: b.soup, joints: [RigJoint(.slide, .switch("breaker.\(s.0)"), axis: V(-1, 0, 0), keys: [P2(0, 0.0075), P2(1, 0)])], control: "breaker.\(s.0)"))
        }

        // Throttle and mixture: push rods with their collars.
        func plunger(_ name: String, _ channel: RigChannel, _ y: Double, _ z: Double, colour: C, control: String?, round: Bool) {
            k.use(steel, .metal)
            k.cylinder(face(y, z), face(y, z, 0.012), 0.0130, sides: 32, bevel: 0.001); k.cylinder(face(y, z, 0.012), face(y, z, 0.020), 0.0085, sides: 24, bevel: 0.001)
            label(&k, name, y, z - 0.0265, height: 0.0046)
            var p = MeshKit(C(0.72, 0.73, 0.74), .metal)
            p.cylinder(face(y, z, -0.02), face(y, z, 0.090), 0.0042, sides: 20)
            p.use(colour, .cabin, 0.35)
            if round { p.lathe(face(y, z, 0.086), V(-1, 0, 0), [P2(0, 0.006), P2(0.003, 0.0150), P2(0.012, 0.0190), P2(0.026, 0.0195), P2(0.034, 0.0165), P2(0.037, 0.010), P2(0.038, 0)], sides: 40) }
            else {
                var g: [[V]] = []
                for (d, r) in [(0.086, 0.006), (0.088, 0.0155), (0.092, 0.0170), (0.112, 0.0170), (0.116, 0.0150)] {
                    let q = (0..<48).map { i -> V in let a = Double(i) / 48 * 2 * .pi, e = r * (1 - 0.07 * (0.5 + 0.5 * cos(a * 8))); return face(y + e * cos(a), z + e * sin(a), d) }
                    g.append(q + [q[0]])
                }
                p.sheet(g); p.cap(Array(g[4].dropLast()), toward: V(-1, 0, 0))
                p.use(steel, .metal); p.cylinder(face(y, z, 0.114), face(y, z, 0.121), 0.0060, sides: 20)
            }
            parts.append(MovingPart(name: name, mesh: p.soup, joints: [RigJoint(.slide, channel, axis: V(1, 0, 0), keys: [P2(0, 0), P2(1, 0.064)])], control: control))
        }
        plunger("THROTTLE", .throttle(0), -0.010, -0.200, colour: black, control: "throttle.0", round: true)
        plunger("MIXTURE", .mixture(0), 0.058, -0.200, colour: red, control: "mixture.0", round: false)

        // Flap lever in its slot, with 10°, 20° and full stops and the pointer beside it.
        let fy = 0.128, z0 = -0.268, travel = 0.078
        k.use(C(0.012, 0.012, 0.013), .cabin, 0.5)
        faceplate(&k, fy, z0 + travel / 2, 0.044, travel + 0.036, radius: 0.004, thickness: 0.003)
        k.use(gap, .cabin, 1)
        faceplate(&k, fy + 0.006, z0 + travel / 2, 0.006, travel + 0.012, radius: 0.003, thickness: 0.0033)
        label(&k, "WING FLAPS", fy, z0 - 0.025, height: 0.0042)
        for (t, s) in [(0.0, "UP"), (1.0 / 3, "10"), (2.0 / 3, "20"), (1.0, "FULL")] { label(&k, s, fy - 0.0105, z0 + travel * t, height: 0.0040, lift: 0.0037) }
        var lever = MeshKit(steel, .metal)
        lever.box(face(fy + 0.006, z0, 0.014), V(0.014, 0.0022, 0.0040), bevel: 0.001)
        lever.use(C(0.75, 0.75, 0.73), .cabin, 0.4)
        // The knob is shaped like a small flap, so it can be found by feel.
        lever.plate([P2(-0.0155, 0.0045), P2(-0.013, 0.0065), P2(0.013, 0.0065), P2(0.0155, 0.0045), P2(0.0155, -0.0025), P2(0.013, -0.0050), P2(-0.013, -0.0050), P2(-0.0155, -0.0025)],
                    origin: face(fy + 0.006, z0, 0.026), right: V(0, 1, 0), up: V(0, 0, -1), normal: V(-1, 0, 0), thickness: 0.018, bevel: 0.003)
        parts.append(MovingPart(name: "Flap lever", mesh: lever.soup, joints: [RigJoint(.slide, .flapLever, axis: V(0, 0, 1), keys: [P2(0, 0), P2(1, travel)])], control: "flaps"))

        // Alternate static, cabin heat and cabin air.
        func pull(_ id: String?, _ name: String, _ y: Double, _ z: Double, _ c: C, at rest: Double = 0) {
            k.use(steel, .metal); k.cylinder(face(y, z), face(y, z, 0.006), 0.0080, sides: 24, bevel: 0.0008)
            label(&k, name, y, z - 0.0180, height: 0.0034)
            var p = MeshKit(steel, .metal); p.cylinder(face(y, z, -0.03), face(y, z, 0.016), 0.0028, sides: 14)
            p.use(c, .cabin, 0.4); p.lathe(face(y, z, 0.014), V(-1, 0, 0), [P2(0, 0.004), P2(0.003, 0.0105), P2(0.014, 0.0110), P2(0.018, 0.008), P2(0.018, 0)], sides: 32)
            if let id { parts.append(MovingPart(name: name, mesh: p.soup, joints: [RigJoint(.slide, .switch(id), axis: V(-1, 0, 0), keys: [P2(0, 0), P2(1, 0.030)])], control: id)) }
            else { k.add(p.soup) }
        }
        pull("alternateStatic", "ALT STATIC", -0.0480 - 0.004, -0.180, C(0.55, 0.55, 0.53))
        pull("cabinHeater", "CABIN HT", 0.196, -0.200, black); pull(nil, "CABIN AIR", 0.238, -0.200, black)
    }

    private static func rightSide(_ k: inout MeshKit) {
        // Glove box, air vents, hour meter and placards.
        k.use(gap, .cabin); faceplate(&k, 0.390, -0.235, 0.232, 0.112, radius: 0.010, thickness: 0.0010)
        k.use(C(0.090, 0.092, 0.097), .cabin, 0.6); faceplate(&k, 0.390, -0.235, 0.228, 0.108, radius: 0.009, thickness: 0.0045, bevel: 0.002)
        k.use(steel, .metal); k.cylinder(face(0.390, -0.272, 0.0045), face(0.390, -0.272, 0.011), 0.009, sides: 28)
        for (y, z) in [(-0.490, -0.455), (0.480, -0.455)] {
            k.use(black, .cabin, 0.5)
            k.lathe(face(y, z), V(-1, 0, 0), [P2(0, 0.030), P2(0.008, 0.029), P2(0.010, 0.025), P2(0.002, 0.023), P2(0.002, 0)], sides: 40)
            for i in -2...2 { k.box(face(y, z + Double(i) * 0.0085, 0.006), V(0.004, 0.0225 * (1 - 0.09 * Double(i * i)), 0.0007), bevel: 0.0003, frame: (MeshKit.unit(V(1, 0, 0.35)), V(0, 1, 0), MeshKit.unit(V(-0.35, 0, 1)))) }
        }
        k.use(black, .cabin, 0.4); faceplate(&k, 0.330, -0.360, 0.060, 0.034, radius: 0.004, thickness: 0.004)
        label(&k, "HOURS", 0.330, -0.369, height: 0.0032, lift: 0.0047); label(&k, "0172.5", 0.330, -0.357, height: 0.0085, lift: 0.0047)
        k.use(C(0.012, 0.03, 0.06), .cabin, 0.8); faceplate(&k, 0.330, -0.450, 0.128, 0.060, radius: 0.003, thickness: 0.0008)
        for (i, s) in ["MANEUVERING SPEED 105 KIAS", "FLAPS 10  110 KIAS", "FLAPS FULL  85 KIAS", "SPINS: FLAPS UP ONLY"].enumerated() { label(&k, s, 0.330, -0.4685 + Double(i) * 0.0125, height: 0.0042, lift: 0.0013) }
        label(&k, registration, -0.375, -0.5400 + 0.004, height: 0.0046)
        for y in [-0.512, 0.512] { for z in [-0.485, -0.330, -0.170] { screw(&k, y, z, lift: 0) } }
    }

    // MARK: Yokes, pedals, pedestal

    private static func controls(_ k: inout MeshKit, _ parts: inout [MovingPart]) {
        let d = Double.pi / 180
        for s in [-1.0, 1.0] {
            let y = s * 0.285, z = -0.222, hub = V(0.500, y, z)
            k.use(black, .cabin, 0.6)
            k.cylinder(face(y, z), face(y, z, 0.014), 0.026, sides: 36)
            var m = MeshKit(C(0.66, 0.67, 0.68), .metal)
            m.cylinder(V(0.76, y, z), hub, 0.0135, sides: 28)
            m.use(C(0.026, 0.026, 0.028), .cabin, 0.55)
            m.box(hub - V(0.004, 0, 0), V(0.019, 0.046, 0.026), bevel: 0.010)
            for q in [-1.0, 1.0] {
                let path = [V(0.496, y + q * 0.030, z + 0.004), V(0.494, y + q * 0.066, z + 0.012), V(0.492, y + q * 0.098, z + 0.008), V(0.490, y + q * 0.122, z - 0.014), V(0.488, y + q * 0.134, z - 0.046), V(0.487, y + q * 0.136, z - 0.082), V(0.488, y + q * 0.130, z - 0.112), V(0.490, y + q * 0.121, z - 0.130)]
                m.sweep(smooth(path, 5), sides: 24, flatten: 0.86, up: V(1, 0, 0)) { t in 0.0140 + 0.0045 * sin(.pi * min(1, max(0, (t - 0.35) / 0.65))) }
                m.sphere(path[7], 0.0142, sides: 18)
                // Finger ridges on the grip.
                for i in 0..<3 { let p = V(0.476, y + q * (0.1345 + 0.001 * Double(i)), z - 0.045 - Double(i) * 0.020); m.sphere(p, 0.011, sides: 14, scale: V(0.9, 0.9, 0.75)) }
            }
            // Pilot's thumb controls: push-to-talk, electric trim and autopilot disconnect. Chart clip on both.
            let thumb = V(0.474, y - 0.118, z - 0.126)
            m.use(red, .cabin, 0.4); m.cylinder(thumb + V(0.006, 0.001, -0.004), thumb + V(-0.005, 0.001, -0.004), 0.0045, sides: 18)
            m.use(C(0.55, 0.55, 0.54), .cabin, 0.4); m.box(thumb + V(0.001, -0.010, 0.014), V(0.006, 0.0035, 0.0065), bevel: 0.002)
            m.use(steel, .metal); m.box(hub + V(-0.024, 0, -0.012), V(0.0015, 0.030, 0.006), bevel: 0.0008)
            m.use(ink, .cabin)
            m.strokes(text("172", height: 0.010), origin: hub + V(-0.0232, 0, 0.013), right: V(0, 1, 0), up: V(0, 0, -1), normal: V(-1, 0, 0), width: 0.0014)
            parts.append(MovingPart(name: s < 0 ? "Pilot's yoke" : "Right yoke", mesh: m.soup, joints: [
                RigJoint(.rotate, .yokeRoll, pivot: hub, axis: V(1, 0, 0), keys: [P2(-1, -80 * d), P2(1, 80 * d)]),
                RigJoint(.slide, .yokePitch, axis: V(-1, 0, 0), keys: [P2(-1, -0.075), P2(0, 0), P2(1, 0.090)])]))

            // Rudder pedals with toe brakes.
            for q in [-1.0, 1.0] {
                let py = y + q * 0.080, foot = V(0.93, py, 0.285)
                let slide = RigJoint(.slide, .pedals, axis: V(1, 0, 0), keys: [P2(-1, -q * 0.065), P2(1, q * 0.065)])
                var a = MeshKit(C(0.20, 0.20, 0.205), .metal)
                a.sweep([V(0.985, py, 0.330), foot, V(0.925, py, 0.215)], sides: 14) { _ in 0.0095 }
                parts.append(MovingPart(name: "Pedal arm", mesh: a.soup, joints: [slide]))
                var b = MeshKit(C(0.10, 0.10, 0.105), .metal)
                let f = (MeshKit.unit(V(1, 0, 0.36)), V(0, 1, 0), MeshKit.unit(V(-0.36, 0, 1)))
                b.box(V(0.915, py, 0.185), V(0.005, 0.044, 0.062), bevel: 0.004, frame: f)
                b.use(rubber, .cabin, 0.95)
                for i in -4...4 { b.box(V(0.909, py, 0.185) + f.2 * (Double(i) * 0.012), V(0.003, 0.038, 0.0030), bevel: 0.0012, frame: f) }
                parts.append(MovingPart(name: "Pedal", mesh: b.soup, joints: [RigJoint(.rotate, .brakes, pivot: foot + V(-0.005, 0, -0.045), axis: V(0, -1, 0), gain: 0.30), slide]))
            }
        }
        // Pedestal under the panel: trim wheel, trim scale, fuel selector and shut-off.
        k.use(C(0.080, 0.081, 0.085), .cabin, 0.7)
        let ped: [(x: Double, z: Double)] = [(0.655, -0.150), (0.585, -0.110), (0.560, 0.020), (0.480, 0.200), (0.330, 0.268), (0.120, 0.285), (0.090, floorZ)]
        for i in 0..<(ped.count - 1) {
            let a = ped[i], b = ped[i + 1], w = 0.080
            k.quad(V(a.x, -w, a.z), V(a.x, w, a.z), V(b.x, w, b.z), V(b.x, -w, b.z), toward: V(-1, 0, -1))
            for s in [-1.0, 1.0] { k.quad(V(a.x, s * w, a.z), V(b.x, s * w, b.z), V(b.x, s * w, floorZ), V(a.x, s * w, floorZ), toward: V(0, s, 0)) }
        }
        k.quad(V(0.655, -0.08, -0.150), V(0.655, 0.08, -0.150), V(0.98, 0.08, floorZ), V(0.98, -0.08, floorZ), toward: V(0, 0, 1))
        for s in [-1.0, 1.0] { k.quad(V(0.655, s * 0.08, -0.15), V(0.655, s * 0.08, floorZ), V(1.0, s * 0.08, floorZ), V(1.0, s * 0.08, 0.10), toward: V(0, s, 0)) }

        // Trim wheel: a third of it stands out of the pedestal.
        let tc = V(0.592, -0.028, -0.030), tr = 0.062
        k.use(gap, .cabin, 1); k.box(V(0.572, -0.028, -0.045), V(0.004, 0.017, 0.062), bevel: 0.002, frame: (MeshKit.unit(V(1, 0, 0.2)), V(0, 1, 0), MeshKit.unit(V(-0.2, 0, 1))))
        var wheel = MeshKit(black, .cabin, 0.6)
        var rim: [[V]] = []
        for (dy, r) in [(-0.0125, 0.052), (-0.0125, 0.060), (-0.010, 0.062), (0.010, 0.062), (0.0125, 0.060), (0.0125, 0.052)] {
            let g = (0..<90).map { i -> V in let a = Double(i) / 90 * 2 * .pi, e = r * (r > 0.055 && i % 3 == 0 ? 0.965 : 1); return tc + V(e * cos(a), dy, e * sin(a)) }
            rim.append(g + [g[0]])
        }
        wheel.sheet(rim)
        for dy in [-0.0125, 0.0125] { wheel.cap((0..<48).map { let a = Double($0) / 48 * 2 * .pi; return tc + V(0.052 * cos(a), dy, 0.052 * sin(a)) }, toward: V(0, dy, 0)) }
        wheel.use(ink, .cabin); wheel.box(tc + V(-tr - 0.0002, 0, 0), V(0.0012, 0.008, 0.0016), bevel: 0.0004)
        parts.append(MovingPart(name: "Trim wheel", mesh: wheel.soup, joints: [RigJoint(.rotate, .trim, pivot: tc, axis: V(0, -1, 0), gain: 7.5)], control: "trim"))
        // Indicator beside it: up is nose down.
        func pedFace(_ y: Double, _ z: Double, _ lift: Double) -> V { let t = (z + 0.110) / 0.130; return V(0.585 - 0.025 * t - lift, y, z) }
        k.use(C(0.012, 0.012, 0.013), .cabin); k.box(pedFace(0.012, -0.045, 0.0008), V(0.0008, 0.010, 0.048), bevel: 0.0004, frame: (MeshKit.unit(V(1, 0, 0.19)), V(0, 1, 0), MeshKit.unit(V(-0.19, 0, 1))))
        func tag(_ s: String, _ y: Double, _ z: Double, _ h: Double, _ c: C = ink) {
            k.use(c, .cabin); k.strokes(text(s, height: h), origin: pedFace(y, z + h / 2, 0.0020), right: V(0, 1, 0), up: MeshKit.unit(V(0.19, 0, -1)), normal: MeshKit.unit(V(-1, 0, -0.19)), width: h * 0.17)
        }
        tag("NOSE DN", 0.047, -0.088, 0.0044); tag("TAKEOFF", 0.047, -0.045, 0.0044, C(0.35, 0.60, 0.80)); tag("NOSE UP", 0.047, -0.002, 0.0044); tag("ELEVATOR TRIM", 0.018, -0.1035, 0.0036)
        var arrow = MeshKit(C(0.85, 0.85, 0.80), .cabin, 0.5)
        arrow.box(pedFace(0.012, -0.045, 0.003), V(0.0012, 0.0085, 0.0013), bevel: 0.0005)
        parts.append(MovingPart(name: "Trim indicator", mesh: arrow.soup, joints: [RigJoint(.slide, .trim, axis: MeshKit.unit(V(-0.19, 0, 1)), keys: [P2(-1, -0.043), P2(1, 0.043)])]))

        // Fuel selector on the pedestal foot.
        let fc = V(0.225, 0, 0.2765), up = MeshKit.unit(V(-0.08, 0, -1)), fwd = MeshKit.unit(V(1, 0, -0.08))
        k.use(red, .cabin, 0.6); k.cylinder(fc, fc + up * 0.004, 0.060, sides: 48, bevel: 0.001)
        for (name, x, y) in [("BOTH", 0.046, 0.0), ("LEFT", 0.0, -0.044), ("RIGHT", 0.0, 0.043), ("OFF", -0.044, 0.0)] {
            k.use(ink, .cabin)
            k.strokes(text(name, height: 0.0085), origin: fc + up * 0.0046 + fwd * (x - 0.004) + V(0, y, 0), right: V(0, 1, 0), up: fwd, normal: up, width: 0.0015)
        }
        var sel = MeshKit(C(0.62, 0.62, 0.60), .cabin, 0.35)
        sel.cylinder(fc + up * 0.004, fc + up * 0.018, 0.013, sides: 28)
        sel.plate([P2(-0.008, -0.020), P2(0.008, -0.020), P2(0.0095, 0.010), P2(0, 0.034), P2(-0.0095, 0.010)], origin: fc + up * 0.014, right: V(0, 1, 0), up: fwd, normal: up, thickness: 0.012, bevel: 0.003)
        // Positions in the order of `AircraftSystemsLayout.fuelPositions`: off, left, right, both.
        parts.append(MovingPart(name: "Fuel selector", mesh: sel.soup, joints: [RigJoint(.rotate, .switch("fuelSelector.0"), pivot: fc, axis: -up,
            keys: [P2(0, -.pi), P2(1, -.pi / 2), P2(2, .pi / 2), P2(3, 0)])], control: "fuelSelector.0"))

        // Parking brake under the panel, left of the pilot's knees.
        k.use(steel, .metal); k.cylinder(V(0.70, -0.405, -0.105), V(0.655, -0.405, -0.105), 0.010, sides: 20)
        var pb = MeshKit(steel, .metal)
        pb.cylinder(V(0.70, -0.405, -0.105), V(0.630, -0.405, -0.105), 0.0045, sides: 14)
        pb.use(black, .cabin, 0.5); pb.box(V(0.625, -0.405, -0.105), V(0.008, 0.032, 0.0075), bevel: 0.004)
        parts.append(MovingPart(name: "Parking brake", mesh: pb.soup, joints: [RigJoint(.slide, .parkingBrake, axis: V(-1, 0, 0), keys: [P2(0, 0), P2(1, 0.045)])], control: "parkingBrake"))

        // Compass card.
        let cc = V(0.500, 0, -0.850)
        var card = MeshKit(C(0.02, 0.02, 0.021), .cabin)
        card.cylinder(cc + V(0, 0, -0.012), cc + V(0, 0, 0.012), 0.0225, sides: 48, bevel: 0.001)
        card.use(C(0.9, 0.9, 0.86), .cabin)
        for i in 0..<36 {
            // The side facing the pilot shows the heading, so the card is numbered the other way round.
            let a = Double(i) * 10 * d, n = V(-cos(a), -sin(a), 0), t = V(sin(a) * -1, cos(a), 0) * 1.0
            let s = i % 9 == 0 ? ["N", "E", "S", "W"][i / 9] : (i % 3 == 0 ? String(i) : "")
            card.strokes([[P2(0, 0.0075), P2(0, i % 3 == 0 ? 0.0030 : 0.0050)]], origin: cc + n * 0.0228, right: t, up: V(0, 0, -1), normal: n, width: 0.0006)
            if !s.isEmpty { card.strokes(text(s, height: 0.0075), origin: cc + n * 0.0228 + V(0, 0, 0.0075), right: t, up: V(0, 0, -1), normal: n, width: 0.0012) }
        }
        parts.append(MovingPart(name: "Compass card", mesh: card.soup, joints: [RigJoint(.rotate, .needle("compass"), pivot: cc, axis: V(0, 0, -1))]))
        k.use(red, .cabin); k.box(V(0.4745, 0, -0.850), V(0.0004, 0.0005, 0.013), bevel: 0.0001)
    }

    /// Catmull-Rom points through a path.
    static func smooth(_ p: [V], _ n: Int) -> [V] {
        var out: [V] = []
        for i in 0..<(p.count - 1) {
            let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], e = p[min(p.count - 1, i + 2)]
            for j in 0..<n {
                let t = Double(j) / Double(n), t2 = t * t, t3 = t2 * t
                let linear = (c - a) * t, square = (a * 2 - b * 5 + c * 4 - e) * t2, cube = (b * 3 - a - c * 3 + e) * t3
                out.append((b * 2 + linear + square + cube) * 0.5)
            }
        }
        return out + [p[p.count - 1]]
    }

    // MARK: Seats

    private static func seats(_ k: inout MeshKit) {
        /// A cushion: a rounded slab along `along`, `across` wide, with a softer centre panel and piping.
        func cushion(_ c: V, _ along: V, _ up: V, length: Double, width: Double, thick: Double, bolster: Double) {
            let a = MeshKit.unit(along), u = MeshKit.unit(up), w = V(0, 1, 0), rows = 18, cols = 40
            var g: [[V]] = []
            for i in 0...rows {
                let t = sin((Double(i) / Double(rows) - 0.5) * .pi), e = pow(max(0, 1 - pow(abs(t), 5)), 0.28)
                let ring = (0..<cols).map { j -> V in
                    let b = Double(j) / Double(cols) * 2 * .pi, cy = cos(b), cz = sin(b)
                    let y = (cy < 0 ? -1 : 1) * pow(abs(cy), 0.36) * width / 2 * (0.94 + 0.06 * e)
                    var h = (cz < 0 ? -1 : 1) * pow(abs(cz), 0.52) * thick / 2 * e
                    if cz > 0 { h += bolster * pow(abs(y) / (width / 2), 3) * e - 0.004 * (0.5 + 0.5 * cos(y / width * 5 * 2 * .pi)) * e * (abs(y) < width * 0.36 ? 1 : 0) }
                    return c + a * (t * length / 2) + w * y + u * h
                }
                g.append(ring + [ring[0]])
            }
            k.sheet(g)
        }
        for s in [-1.0, 1.0] {
            let y = s * 0.285
            k.use(leather, .cabin, 0.55)
            cushion(V(0.085, y, 0.090), V(1, 0, -0.14), V(0.14, 0, 1) * -1, length: 0.50, width: 0.455, thick: 0.130, bolster: 0.030)
            cushion(V(-0.225, y, -0.245), V(-0.23, 0, -1), V(1, 0, -0.23), length: 0.640, width: 0.440, thick: 0.120, bolster: 0.032)
            cushion(V(-0.325, y, -0.655), V(-0.20, 0, -1), V(1, 0, -0.20), length: 0.170, width: 0.260, thick: 0.085, bolster: 0.010)
            k.use(steel, .metal)
            for q in [-0.05, 0.05] { k.tube(V(-0.300, y + q, -0.50), V(-0.318, y + q, -0.60), 0.006) }
            k.use(C(0.10, 0.10, 0.105), .cabin)
            k.box(V(0.08, y, 0.180), V(0.215, 0.195, 0.022), bevel: 0.008)
            for q in [-0.17, 0.17] {
                k.use(C(0.45, 0.46, 0.47), .metal)
                k.box(V(0.05, y + q, floorZ - 0.008), V(0.46, 0.011, 0.008), bevel: 0.002)
                for x in [-0.09, 0.25] { k.box(V(x, y + q, 0.255), V(0.012, 0.010, 0.068), bevel: 0.003) }
            }
            // Lap and shoulder belt.
            k.use(C(0.045, 0.045, 0.050), .cabin, 0.9)
            let strap = smooth([V(-0.16, y - s * -0.225, 0.13), V(-0.02, y + s * 0.15, 0.028), V(0.03, y, 0.018), V(-0.02, y - s * 0.15, 0.028), V(-0.16, y - s * 0.225, 0.13)], 8)
            k.sweep(strap, sides: 10, flatten: 0.08, up: V(1, 0, 0)) { _ in 0.024 }
            k.use(steel, .metal); k.box(V(0.032, y, 0.014), V(0.028, 0.036, 0.007), bevel: 0.003)
        }
        // Rear bench.
        k.use(leather, .cabin, 0.55)
        for s in [-1.0, 1.0] {
            cushion(V(-0.72, s * 0.235, 0.110), V(1, 0, -0.10), V(0.10, 0, 1) * -1, length: 0.46, width: 0.470, thick: 0.130, bolster: 0.018)
            cushion(V(-1.015, s * 0.225, -0.200), V(-0.22, 0, -1), V(1, 0, -0.22), length: 0.600, width: 0.450, thick: 0.110, bolster: 0.018)
        }
        k.use(leatherDark, .cabin); k.box(V(-0.72, 0, 0.245), V(0.22, 0.46, 0.09), bevel: 0.01)
        // Baggage shelf and fire extinguisher between the front seats.
        k.use(carpet, .cabin, 0.95); k.box(V(-1.45, 0, 0.02), V(0.30, 0.38, 0.01), bevel: 0.004)
        k.use(red, .cabin, 0.35); k.cylinder(V(0.02, 0, 0.275), V(-0.24, 0, 0.275), 0.038, sides: 32, bevel: 0.012)
        k.use(steel, .metal); k.cylinder(V(0.02, 0, 0.275), V(0.055, 0, 0.275), 0.016, sides: 20)
    }
}
