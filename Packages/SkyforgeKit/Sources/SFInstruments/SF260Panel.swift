// SKYFORGE — Apache-2.0
// The SF.260's instrument faces: the pilot's six round instruments, manifold pressure and RPM dials, engine strips,
// warning lights, gear lights, and the electrical and G gauges. One list per screen of the cockpit model, 3,200 units
// to the metre. The red line and the manifold range follow `SF260`; the other colour bands are estimates.
import Foundation
import SFFlightModel

public enum SF260Panel {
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
                let centre = Point2(c.x + o.x * k, c.y + o.y * k)
                if i == .airspeed {
                    SteamGauges.airspeed(&b, center: centre, radius: dialRadius * k, kt: d.indicatedAirspeedKt, v: d.speeds, full: 280)
                } else { SteamGauges.draw(i, &b, d, center: centre, radius: dialRadius * k) }
            }
        case .engine: engine(&b, d, c)
        case .status: status(&b, d, c)
        case .annunciators: annunciators(&b, d, size.width, size.height)
        case .gear: gear(&b, d, size.width, size.height)
        case .display: break
        }
        return b.list
    }

    // MARK: Engine

    private static func finite(_ v: Double) -> Double { v.isFinite ? v : 0 }
    static func angle(_ v: Double, _ lo: Double, _ hi: Double) -> Double { -140 + 280 * max(-0.03, min(1.03, (finite(v) - lo) / (hi - lo))) }

    private static func dial(_ b: inout DrawBuilder, _ centre: Point2, radius: Double, range: (Double, Double), numbers: [Double], scale: Double,
                             minor: Double, bands: [(Double, Double, RGBA)], red: Double?, title: String, unit: String, value: Double, readout: (Double) -> String) {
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
        b.text(title, at: Point2(0, 0.30), size: 0.085, P.marking)
        b.text(unit, at: Point2(0, 0.19), size: 0.055, P.marking.withAlpha(0.8))
        b.rect(-0.30, -0.90, 0.30, -0.68, RGBA(hex: 0x050607))
        b.rectOutline(-0.30, -0.90, 0.30, -0.68, width: 0.012, P.bezel)
        b.text(readout(finite(value)), at: Point2(0, -0.855), size: 0.15, P.marking)
        SteamGauges.needle(&b, cw: angle(value, range.0, range.1), length: 0.88, width: 0.055)
        SteamGauges.hub(&b)
        SteamGauges.end(&b)
    }

    private static func engine(_ b: inout DrawBuilder, _ d: InstrumentData, _ c: Point2) {
        let k = unitsPerMetre, r = dialRadius * k, e = d.engines.first ?? EngineReading()
        dial(&b, Point2(c.x + engineDials[0].x * k, c.y + engineDials[0].y * k), radius: r, range: (10, 35), numbers: [10, 15, 20, 25, 30, 35], scale: 1, minor: 1,
             bands: [(15, 29.5, P.green)], red: 29.5, title: "MANIFOLD", unit: "IN HG", value: e.manifoldInHg) { String(format: "%.1f", $0) }
        dial(&b, Point2(c.x + engineDials[1].x * k, c.y + engineDials[1].y * k), radius: r, range: (0, 3_500), numbers: [0, 500, 1_000, 1_500, 2_000, 2_500, 3_000, 3_500], scale: 100, minor: 100,
             bands: [(1_800, 2_700, P.green)], red: 2_700, title: "RPM", unit: "X100", value: e.rpm) { String(Int(($0 / 10).rounded()) * 10) }

        // Eight strips with one pointer each; the first two are the fuel in each side.
        let fuel = d.tanks.count > 1 ? (finite(d.tanks[0]), finite(d.tanks[1])) : (0, 0)
        let strips: [(name: String, unit: String, range: (Double, Double), step: Double, bands: [(Double, Double, RGBA)], red: [Double], value: Double)] = [
            ("LEFT", "GAL", (0, 30), 10, [(0, 5, P.yellow)], [0], fuel.0),
            ("RIGHT", "GAL", (0, 30), 10, [(0, 5, P.yellow)], [0], fuel.1),
            ("FUEL", "PSI", (0, 40), 10, [(14, 35, P.green)], [14, 35], finite(e.fuelPSI)),
            ("FLOW", "GPH", (0, 30), 10, [], [], finite(e.fuelFlowGPH)),
            ("OIL", "PSI", (0, 100), 25, [(25, 60, P.yellow), (60, 90, P.green)], [25, 100], finite(e.oilPSI)),
            ("OIL", "F", (50, 250), 50, [(140, 245, P.green)], [245], finite(e.oilF)),
            ("CHT", "F", (100, 500), 100, [(200, 435, P.green)], [500], finite(e.cylinderF)),
            ("EGT", "F", (800, 1_600), 200, [], [], finite(e.exhaustF))]
        let w = b.list.width / Double(strips.count), top = 330.0, bottom = 84.0
        for (i, s) in strips.enumerated() {
            let x = w * (Double(i) + 0.5)
            b.rect(x - w / 2 + 4, 14, x + w / 2 - 4, 408, P.face)
            b.rectOutline(x - w / 2 + 4, 14, x + w / 2 - 4, 408, width: 3, P.bezel)
            b.text(s.name, at: Point2(x, 378), size: 19, P.marking)
            b.text(s.unit, at: Point2(x, 351), size: 13, P.marking.withAlpha(0.75))
            func y(_ v: Double) -> Double { bottom + (top - bottom) * max(0, min(1, (v - s.range.0) / (s.range.1 - s.range.0))) }
            let bar = x + 14.0
            for (lo, hi, colour) in s.bands { b.rect(bar - 6, y(lo), bar + 6, y(hi), colour) }
            b.rect(bar - 1.5, bottom, bar + 1.5, top, P.marking.withAlpha(0.6))
            for r in s.red { b.rect(bar - 13, y(r) - 3.5, bar + 13, y(r) + 3.5, P.red) }
            var v = s.range.0
            while v <= s.range.1 + 1e-6 {
                b.line(Point2(bar - 9, y(v)), Point2(bar + 9, y(v)), width: 2.5, P.marking)
                v += s.step
            }
            let p = y(s.value)
            b.fill([Point2(bar - 10, p), Point2(bar - 38, p + 14), Point2(bar - 38, p - 14)], P.marking)
            b.text(String(Int(s.value.rounded())), at: Point2(x, 34), size: s.value >= 1_000 ? 21 : 25, weight: 0.15, P.marking)
        }
    }

    private static func status(_ b: inout DrawBuilder, _ d: InstrumentData, _ c: Point2) {
        let k = unitsPerMetre
        let dials: [(String, String, (Double, Double), [Double], Double, [(Double, Double, RGBA)], Double, String)] = [
            ("VOLTS", "DC", (20, 32), [20, 24, 28, 32], 1, [(25, 29.5, P.green)], d.volts, "%.1f"),
            ("AMPS", "LOAD", (-60, 60), [-60, -30, 0, 30, 60], 10, [], d.amps, "%.0f"),
            ("G", "LOAD", (-4, 8), [-4, -2, 0, 2, 4, 6, 8], 1, [(-3, 6, P.green)], d.loadFactor, "%.1f")]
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
            b.text(g.0, at: Point2(0, 0.17), size: 0.10, P.marking)
            b.text(String(format: g.7, finite(g.6)), at: Point2(0, -0.76), size: 0.165, P.marking)
            SteamGauges.needle(&b, cw: angle(g.6, g.2.0, g.2.1), length: 0.86, width: 0.07)
            SteamGauges.hub(&b)
            SteamGauges.end(&b)
        }
    }

    /// Warning lights in a fixed order; an unlit one still shows its name faintly.
    static let lamps: [(id: String, colour: RGBA)] = [("GEAR WARN", P.red), ("OIL PRESS", P.red), ("LOW BUS", P.yellow), ("ALT", P.yellow), ("LOW FUEL", P.yellow)]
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
