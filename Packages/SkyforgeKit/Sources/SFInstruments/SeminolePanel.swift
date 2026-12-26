// SKYFORGE — Apache-2.0
// The Seminole's instrument faces: the pilot's six round instruments, twin-needle engine dials and strips, warning
// lights, gear lights and the electrical and suction gauges. One list per screen of the cockpit model, 3,200 units to
// the metre. Colour bands follow the published markings listed in `Seminole`.
import Foundation
import SFFlightModel

public enum SeminolePanel {
    typealias P = GaugePalette

    public enum Screen: String, Sendable, CaseIterable {
        case pilot, engine, display, status, annunciators, gear

        /// Size on the panel in metres.
        public var size: (width: Double, height: Double) {
            switch self {
            case .pilot: (0.396, 0.268)
            case .engine: (0.270, 0.268)
            case .display: (0.240, 0.150)
            case .status: (0.240, 0.082)
            case .annunciators: (0.270, 0.024)
            case .gear: (0.074, 0.050)
            }
        }
        /// Drawing units (the flight display keeps its native 1280 × 800).
        public var units: (width: Double, height: Double) {
            self == .display ? (1_280, 800) : (size.width * unitsPerMetre, size.height * unitsPerMetre)
        }
    }

    public static let unitsPerMetre = 3_200.0
    static let plate = RGBA(hex: 0x1B1D20)
    /// Spacing and radius of the round flight instruments.
    public static let pitch = 0.130, dialRadius = 0.0535

    /// Centre of a round flight instrument on the pilot's screen, metres from its middle, right and up.
    public static func offset(_ i: PanelInstrument) -> (x: Double, y: Double)? {
        guard let k = PanelInstrument.sixPack.firstIndex(of: i) else { return nil }
        return (Double(k % 3 - 1) * pitch, (0.5 - Double(k / 3)) * pitch)
    }
    /// Centres of the two big engine dials on the engine screen, the same way.
    public static let engineDials: [(x: Double, y: Double)] = [(-0.066, 0.068), (0.066, 0.068)]
    public static let statusDials: [(x: Double, y: Double)] = [(-0.078, 0), (0, 0), (0.078, 0)]
    public static let statusRadius = 0.0335

    public static func draw(_ s: Screen, _ input: InstrumentData) -> DrawList {
        let d = PFD.sanitized(input), size = s.units
        if s == .display { return CockpitPanel.draw(.flightDisplay, input) }
        var b = DrawBuilder(width: size.width, height: size.height)
        b.rect(0, 0, size.width, size.height, plate)
        let c = Point2(size.width / 2, size.height / 2), k = unitsPerMetre
        switch s {
        case .pilot:
            for i in PanelInstrument.sixPack {
                guard let o = offset(i) else { continue }
                SteamGauges.draw(i, &b, d, center: Point2(c.x + o.x * k, c.y + o.y * k), radius: dialRadius * k)
            }
        case .engine: engine(&b, d, c)
        case .status: status(&b, d, c)
        case .annunciators: annunciators(&b, d, size.width, size.height)
        case .gear: gear(&b, d, size.width, size.height)
        case .display: break
        }
        return b.list
    }

    // MARK: Twin dials

    /// Readings left engine first, as they sit on the panel.
    private static func pair(_ d: InstrumentData, _ f: (EngineReading) -> Double) -> (left: Double, right: Double) {
        guard d.engines.count > 1 else { return (0, 0) }
        func ok(_ v: Double) -> Double { v.isFinite ? v : 0 }
        return (ok(f(d.engines[1])), ok(f(d.engines[0])))
    }

    static func angle(_ v: Double, _ lo: Double, _ hi: Double) -> Double { -140 + 280 * max(-0.03, min(1.03, (v - lo) / (hi - lo))) }

    private static func dial(_ b: inout DrawBuilder, _ centre: Point2, radius: Double, range: (Double, Double), numbers: [Double], scale: Double,
                             minor: Double, bands: [(Double, Double, RGBA)], red: Double?, title: String, unit: String, left: Double, right: Double, readout: (Double) -> String) {
        SteamGauges.begin(&b, centre, radius)
        for (lo, hi, colour) in bands { SteamGauges.arcBand(&b, from: angle(lo, range.0, range.1), to: angle(hi, range.0, range.1), inner: 0.87, outer: 0.95, colour) }
        var v = range.0
        while v <= range.1 + 1e-6 {
            let major = numbers.contains { abs($0 - v) < 1e-6 }
            SteamGauges.tick(&b, angle(v, range.0, range.1), major ? 0.76 : 0.86, 0.96, major ? 0.028 : 0.015)
            v += minor
        }
        if let r = red { SteamGauges.tick(&b, angle(r, range.0, range.1), 0.74, 0.97, 0.04, P.red) }
        for n in numbers { SteamGauges.label(&b, String(Int((n / scale).rounded())), cw: angle(n, range.0, range.1), r: 0.60, size: 0.145) }
        b.text(title, at: Point2(0, -0.36), size: 0.085, P.marking)
        b.text(unit, at: Point2(0, -0.47), size: 0.055, P.marking.withAlpha(0.8))
        // One readout per engine in the open part of the scale.
        for (x, name, value) in [(-0.27, "L", left), (0.27, "R", right)] {
            b.rect(x - 0.235, -0.90, x + 0.235, -0.70, RGBA(hex: 0x050607))
            b.text(readout(value), at: Point2(x, -0.86), size: 0.125, P.marking)
            b.text(name, at: Point2(x, -0.655), size: 0.075, P.marking.withAlpha(0.8))
        }
        needle(&b, angle(right, range.0, range.1), "R", 0.88)
        needle(&b, angle(left, range.0, range.1), "L", 0.88)
        SteamGauges.hub(&b)
        SteamGauges.end(&b)
    }

    /// A needle with its engine's letter on a tab.
    private static func needle(_ b: inout DrawBuilder, _ cw: Double, _ letter: String, _ length: Double) {
        SteamGauges.needle(&b, cw: cw, length: length, width: 0.05)
        let a = GaugeMath.dial(cw), r = letter == "L" ? 0.40 : 0.24
        let c = Point2(r * cos(a), r * sin(a))
        b.circle(c, 0.075, P.marking)
        b.text(letter, at: Point2(c.x, c.y - 0.042), size: 0.084, weight: 0.19, P.face)
    }

    private static func engine(_ b: inout DrawBuilder, _ d: InstrumentData, _ c: Point2) {
        let k = unitsPerMetre, r = dialRadius * k
        let mp = pair(d) { $0.manifoldInHg }, rpm = pair(d) { $0.rpm }
        dial(&b, Point2(c.x + engineDials[0].x * k, c.y + engineDials[0].y * k), radius: r, range: (10, 35), numbers: [10, 15, 20, 25, 30, 35], scale: 1, minor: 1,
             bands: [], red: nil, title: "MANIFOLD", unit: "IN HG", left: mp.left, right: mp.right) { String(format: "%.1f", $0) }
        dial(&b, Point2(c.x + engineDials[1].x * k, c.y + engineDials[1].y * k), radius: r, range: (0, 3_500), numbers: [0, 500, 1_000, 1_500, 2_000, 2_500, 3_000, 3_500], scale: 100, minor: 100,
             bands: [(500, 2_700, P.green)], red: 2_700, title: "RPM", unit: "X100", left: rpm.left, right: rpm.right) { String(Int(($0 / 10).rounded()) * 10) }

        // Seven strips, a pointer each side: left engine on the left.
        let fuel = d.tanks.count > 1 ? (d.tanks[0], d.tanks[1]) : (0, 0)
        let strips: [(name: String, unit: String, range: (Double, Double), step: Double, bands: [(Double, Double, RGBA)], red: [Double], value: (Double, Double))] = [
            ("FUEL", "GAL", (0, 54), 18, [], [0], fuel),
            ("FUEL P", "PSI", (0, 10), 2, [(0.5, 8, P.green)], [0.5, 8], pair(d) { $0.fuelPSI }),
            ("FLOW", "GPH", (0, 20), 5, [], [], pair(d) { $0.fuelFlowGPH }),
            ("OIL P", "PSI", (0, 100), 25, [(25, 60, P.yellow), (60, 90, P.green)], [25, 100], pair(d) { $0.oilPSI }),
            ("OIL T", "F", (50, 250), 50, [(75, 245, P.green)], [245], pair(d) { $0.oilF }),
            ("CYL T", "F", (100, 500), 100, [(200, 435, P.green)], [500], pair(d) { $0.cylinderF }),
            ("EGT", "F", (800, 1_600), 200, [], [], pair(d) { $0.exhaustF })]
        let w = b.list.width / Double(strips.count), top = 330.0, bottom = 78.0
        for (i, s) in strips.enumerated() {
            let x = w * (Double(i) + 0.5)
            b.rect(x - w / 2 + 5, 14, x + w / 2 - 5, 408, P.face)
            b.rectOutline(x - w / 2 + 5, 14, x + w / 2 - 5, 408, width: 3, P.bezel)
            b.text(s.name, at: Point2(x, 378), size: 20, P.marking)
            b.text(s.unit, at: Point2(x, 351), size: 13, P.marking.withAlpha(0.75))
            func y(_ v: Double) -> Double { bottom + (top - bottom) * max(0, min(1, (v - s.range.0) / (s.range.1 - s.range.0))) }
            for (lo, hi, colour) in s.bands { b.rect(x - 7, y(lo), x + 7, y(hi), colour) }
            if s.bands.isEmpty { b.rect(x - 1.5, bottom, x + 1.5, top, P.marking.withAlpha(0.6)) }
            for r in s.red { b.rect(x - 15, y(r) - 3.5, x + 15, y(r) + 3.5, P.red) }
            var v = s.range.0
            while v <= s.range.1 + 1e-6 {
                b.line(Point2(x - 11, y(v)), Point2(x + 11, y(v)), width: 2.5, P.marking)
                v += s.step
            }
            for (side, value) in [(-1.0, s.value.0), (1.0, s.value.1)] {
                let p = y(value)
                b.fill([Point2(x + side * 12, p), Point2(x + side * 34, p + 13), Point2(x + side * 34, p - 13)], P.marking)
                b.text(String(Int(value.rounded())), at: Point2(x + side * 27, 36), size: value >= 1_000 ? 11.5 : 15, weight: 0.16, P.marking)
            }
            b.line(Point2(x, 28), Point2(x, 58), width: 1.5, P.bezelHi)
        }
    }

    private static func status(_ b: inout DrawBuilder, _ d: InstrumentData, _ c: Point2) {
        let k = unitsPerMetre
        let dials: [(String, String, (Double, Double), [Double], Double, [(Double, Double, RGBA)], Double, String)] = [
            ("VOLTS", "DC", (8, 16), [8, 10, 12, 14, 16], 1, [(12.6, 14.8, P.green)], d.volts, "%.1f"),
            ("AMPS", "LOAD", (-60, 60), [-60, -30, 0, 30, 60], 10, [], d.amps, "%.0f"),
            ("SUCTION", "IN HG", (2, 7), [2, 3, 4, 5, 6, 7], 0.5, [(4.5, 5.2, P.green)], d.suction, "%.1f")]
        for (i, g) in dials.enumerated() {
            SteamGauges.begin(&b, Point2(c.x + statusDials[i].x * k, c.y), statusRadius * k)
            for (lo, hi, colour) in g.5 { SteamGauges.arcBand(&b, from: angle(lo, g.2.0, g.2.1), to: angle(hi, g.2.0, g.2.1), inner: 0.86, outer: 0.95, colour) }
            var v = g.2.0
            while v <= g.2.1 + 1e-6 {
                let major = g.3.contains { abs($0 - v) < 1e-6 }
                SteamGauges.tick(&b, angle(v, g.2.0, g.2.1), major ? 0.74 : 0.85, 0.96, major ? 0.035 : 0.02)
                v += g.4
            }
            for n in g.3 { SteamGauges.label(&b, String(Int(n)), cw: angle(n, g.2.0, g.2.1), r: 0.58, size: 0.155) }
            b.text(g.0, at: Point2(0, 0.24), size: 0.125, P.marking)
            b.text(String(format: g.7, g.6), at: Point2(0, -0.62), size: 0.19, P.marking)
            SteamGauges.needle(&b, cw: angle(g.6, g.2.0, g.2.1), length: 0.86, width: 0.07)
            SteamGauges.hub(&b)
            SteamGauges.end(&b)
        }
    }

    /// Warning lights in a fixed order; an unlit one still shows its name faintly.
    static let lamps: [(id: String, colour: RGBA)] = [("GEAR WARN", P.red), ("OIL PRESS", P.red), ("LOW BUS", P.yellow), ("ALT", P.yellow), ("VAC", P.yellow)]
    private static func annunciators(_ b: inout DrawBuilder, _ d: InstrumentData, _ w: Double, _ h: Double) {
        let each = w / Double(lamps.count)
        for (i, l) in lamps.enumerated() {
            let on = d.annunciators.contains(l.id), x = each * Double(i)
            b.rect(x + 5, 6, x + each - 5, h - 6, on ? l.colour : RGBA(hex: 0x101214))
            b.rectOutline(x + 5, 6, x + each - 5, h - 6, width: 3, P.bezel)
            b.text(l.id, at: Point2(x + each / 2, h / 2 - 9), size: 18, weight: 0.16, on ? P.face : P.marking.withAlpha(0.28))
        }
    }

    /// Three greens for down and locked, red while the gear moves.
    private static func gear(_ b: inout DrawBuilder, _ d: InstrumentData, _ w: Double, _ h: Double) {
        let g = d.gear ?? 1, powered = d.volts > 1, down = powered && g > 0.995, moving = powered && g > 0.005 && g < 0.995
        func lamp(_ x: Double, _ y: Double, _ on: Bool, _ colour: RGBA, _ name: String) {
            b.circle(Point2(x, y), 23, P.bezel)
            b.circle(Point2(x, y), 18, on ? colour : SteamGauges.mix(P.face, colour, 0.18))
            if on { b.circle(Point2(x - 5, y + 6), 6, RGBA(1, 1, 1, 0.5)) }
            b.text(name, at: Point2(x, y - 41), size: 12, P.marking)
        }
        lamp(w / 2, h - 32, down, P.green, "NOSE"); lamp(48, 62, down, P.green, "LEFT"); lamp(w - 48, 62, down, P.green, "RIGHT")
        lamp(w / 2, 47, moving, P.red, "UNSAFE")
    }
}
