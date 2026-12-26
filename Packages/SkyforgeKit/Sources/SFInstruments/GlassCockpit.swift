// SKYFORGE — Apache-2.0
// Displays for aircraft with a two-screen glass panel: the multi-function display (engine strip and a moving map) and
// a round electronic standby instrument. Our own layout, colours and names; no third-party trade dress.
import Foundation

/// One engine as its gauges show it.
public struct EngineReadings: Sendable, Equatable {
    public var rpm = 0.0, fuelFlowGPH = 0.0, oilPressurePSI = 0.0, oilTemperatureF = 59.0, headTemperatureF = 59.0
    /// Manifold pressure (inHg), for engines with a constant-speed propeller.
    public var manifoldInHg: Double?
    public init() {}
}

/// Aircraft systems and position behind the multi-function display.
public struct DisplayReadings: Sendable, Equatable {
    /// Engine 0 is the right-most, as in the flight model.
    public var engines: [EngineReadings] = []
    /// Fuel per tank (US gallons), left tank first, and the capacity of one tank.
    public var fuel: [Double] = []
    public var fuelCapacity = 26.5
    public var volts = 0.0, amps = 0.0
    /// Suction (inHg), or nil without vacuum gyros.
    public var suction: Double?
    /// Elapsed flight time (s).
    public var time = 0.0
    /// Position and ground track: metres east and north, degrees true.
    public var position = Point2(0, 0), trackDeg = 0.0
    /// The departure runway: both ends (metres east and north).
    public var runway: (Point2, Point2)?
    /// Wind direction it blows from (degrees true) and speed (kt).
    public var windFromDeg = 0.0, windKt = 0.0
    /// Short warnings, most urgent first.
    public var alerts: [String] = []
    public init() {}

    public static func == (a: DisplayReadings, b: DisplayReadings) -> Bool {
        a.engines == b.engines && a.fuel == b.fuel && a.fuelCapacity == b.fuelCapacity && a.volts == b.volts && a.amps == b.amps && a.suction == b.suction
            && a.time == b.time && a.position == b.position && a.trackDeg == b.trackDeg && a.windFromDeg == b.windFromDeg && a.windKt == b.windKt && a.alerts == b.alerts
            && a.runway?.0 == b.runway?.0 && a.runway?.1 == b.runway?.1
    }
}

public enum MultiFunctionDisplay {
    typealias P = GaugePalette
    static let cyan = PFD.cyan, magenta = PFD.magenta
    static let back = RGBA(hex: 0x07090C), strip = RGBA(hex: 0x0E1116), rule = RGBA(hex: 0x3A4048)

    /// 1000 × 750 units, y up. `rangeNM` is the radius of the outer map ring.
    public static func draw(_ input: InstrumentData, _ r: DisplayReadings, rangeNM: Double = 5) -> DrawList {
        let d = PFD.sanitized(input), w = 1_000.0, h = 750.0
        var b = DrawBuilder(width: w, height: h)
        b.rect(0, 0, w, h, back)
        guard input.displayPowered else { return dark(w, h) }
        map(&b, d, r, x0: 262, y0: 34, x1: w, y1: h - 44, rangeNM: max(0.5, rangeNM))
        engineStrip(&b, d, r, width: 260, height: h)
        // Data bar.
        b.rect(262, h - 44, w, h, RGBA(hex: 0x111317))
        b.line(Point2(262, h - 44), Point2(w, h - 44), width: 2, rule)
        let field = homeField(r)
        let cells: [(String, String)] = [("GS", number(d.groundSpeedKt, 0) + "KT"), ("TRK", heading(r.trackDeg)),
                                         ("FIELD", field.map { number($0.nm, 1) + "NM" } ?? "---"), ("BRG", field.map { heading($0.bearing) } ?? "---"),
                                         ("TIME", clock(r.time))]
        for (i, c) in cells.enumerated() {
            let x = [272.0, 398, 530, 700, 832][i]
            b.text(c.0, at: Point2(x, h - 30), size: 14, align: .left, P.marking.withAlpha(0.75))
            b.text(c.1, at: Point2(x + StrokeFont.width(of: c.0) * 14 / 6 + 8, h - 32), size: 19, align: .left, weight: 0.14, magenta)
        }
        return b.list
    }

    static func dark(_ w: Double, _ h: Double) -> DrawList {
        var b = DrawBuilder(width: w, height: h)
        b.rect(0, 0, w, h, RGBA(hex: 0x050607))
        return b.list
    }
    static func number(_ x: Double, _ digits: Int) -> String {
        guard x.isFinite, abs(x) < 1e7 else { return "---" }
        return String(format: "%.\(digits)f", x)
    }
    static func heading(_ deg: Double) -> String {
        guard deg.isFinite else { return "---" }
        var h = Int(deg.rounded()) % 360
        if h <= 0 { h += 360 }
        return String(format: "%03d°", h)
    }
    static func clock(_ s: Double) -> String {
        let t = s.isFinite ? Int(max(0, min(359_999, s))) : 0
        return String(format: "%d:%02d:%02d", t / 3_600, t / 60 % 60, t % 60)
    }
    static func homeField(_ r: DisplayReadings) -> (nm: Double, bearing: Double)? {
        guard let (a, z) = r.runway else { return nil }
        let e = (a.x + z.x) / 2 - r.position.x, n = (a.y + z.y) / 2 - r.position.y
        let b = atan2(e, n) * 180 / .pi
        return ((e * e + n * n).squareRoot() / 1_852, b < 0 ? b + 360 : b)
    }

    // MARK: Engine strip

    static func engineStrip(_ b: inout DrawBuilder, _ d: InstrumentData, _ r: DisplayReadings, width w: Double, height h: Double) {
        b.rect(0, 0, w, h, strip)
        b.line(Point2(w, 0), Point2(w, h), width: 2, rule)
        let e = r.engines.first ?? EngineReadings()
        let red = d.maxRPM ?? 2_700
        // Tachometer arc, 0 … 3000 RPM.
        let c = Point2(w / 2, h - 128), rad = 98.0
        func a(_ rpm: Double) -> Double { GaugeMath.dial(-110 + 220 * max(0, min(1, rpm / 3_000))) }
        b.ring(c, inner: rad - 11, outer: rad, from: a(3_000), to: a(0), RGBA(hex: 0x2B3038))
        b.ring(c, inner: rad - 11, outer: rad, from: a(red), to: a(red * 0.78), P.green)
        b.ring(c, inner: rad - 16, outer: rad + 3, from: a(red + 45), to: a(red), P.red)
        for k in 0...6 {
            let t = a(Double(k) * 500)
            b.line(Point2(c.x + (rad - 16) * cos(t), c.y + (rad - 16) * sin(t)), Point2(c.x + rad * cos(t), c.y + rad * sin(t)), width: 2, P.marking)
        }
        let over = e.rpm > red + 15, t = a(e.rpm)
        b.save(); b.translate(c.x, c.y); b.rotate(t - .pi / 2)
        b.fill([Point2(-5, 20), Point2(5, 20), Point2(2, rad - 5), Point2(-2, rad - 5)], over ? P.red : P.marking)
        b.restore()
        b.rect(c.x - 58, c.y - 42, c.x + 58, c.y + 2, .black)
        b.rectOutline(c.x - 58, c.y - 42, c.x + 58, c.y + 2, width: 1.5, rule)
        b.text(String(Int((min(9_999, max(0, e.rpm)) / 10).rounded()) * 10), at: Point2(c.x, c.y - 35), size: 30, weight: 0.14, over ? P.red : P.marking)
        b.text("RPM", at: Point2(c.x, c.y - 66), size: 18, P.marking.withAlpha(0.8))

        var y = h - 238
        func bar(_ name: String, _ value: Double, _ text: String, _ lo: Double, _ hi: Double, green: ClosedRange<Double>, redLow: Double? = nil, redHigh: Double? = nil) {
            let bad = (redLow.map { value < $0 } ?? false) || (redHigh.map { value > $0 } ?? false)
            b.text(name, at: Point2(16, y), size: 18, align: .left, P.marking.withAlpha(0.8))
            b.text(text, at: Point2(w - 16, y - 2), size: 26, align: .right, weight: 0.13, bad ? P.red : P.marking)
            func x(_ v: Double) -> Double { 18 + (w - 36) * max(0, min(1, (v - lo) / (hi - lo))) }
            b.rect(x(lo), y - 19, x(hi), y - 12, RGBA(hex: 0x2B3038))
            b.rect(x(green.lowerBound), y - 19, x(green.upperBound), y - 12, P.green)
            if let q = redLow { b.rect(x(lo), y - 19, x(q), y - 12, P.red) }
            if let q = redHigh { b.rect(x(q), y - 19, x(hi), y - 12, P.red) }
            let p = x(value)
            b.fill([Point2(p, y - 15), Point2(p - 7, y - 5), Point2(p + 7, y - 5)], bad ? P.red : P.marking)
            y -= 54
        }
        bar("FUEL GPH", e.fuelFlowGPH, number(e.fuelFlowGPH, 1), 0, 20, green: 0...12)
        bar("OIL PSI", e.oilPressurePSI, number(e.oilPressurePSI, 0), 0, 120, green: 50...90, redLow: 20, redHigh: 115)
        bar("OIL °F", e.oilTemperatureF, number(e.oilTemperatureF, 0), 75, 250, green: 100...245, redHigh: 245)
        bar("CYL °F", e.headTemperatureF, number(e.headTemperatureF, 0), 100, 520, green: 200...500, redHigh: 500)
        if let v = r.suction { bar("VAC INHG", v, number(v, 1), 3, 7, green: 4.5...5.5) }

        // Fuel quantity: two bars side by side.
        b.text("FUEL QTY GAL", at: Point2(w / 2, y - 4), size: 17, P.marking.withAlpha(0.8))
        y -= 38
        for (i, q) in r.fuel.prefix(2).enumerated() {
            let x0 = i == 0 ? 44.0 : w / 2 + 14, x1 = i == 0 ? w / 2 - 14 : w - 44
            let low = q < 5
            b.text(i == 0 ? "L" : "R", at: Point2(i == 0 ? 24 : w - 24, y - 2), size: 20, weight: 0.14, P.marking)
            b.rect(x0, y - 2, x1, y + 14, RGBA(hex: 0x2B3038))
            b.rect(x0, y - 2, x0 + (x1 - x0) * max(0, min(1, q / max(1, r.fuelCapacity))), y + 14, q <= 0.5 ? P.red : (low ? P.yellow : P.green))
            b.text(number(q, 1), at: Point2((x0 + x1) / 2, y - 32), size: 24, weight: 0.13, low ? P.yellow : P.marking)
        }
        y -= 68
        b.text("ELECTRICAL", at: Point2(w / 2, y), size: 17, P.marking.withAlpha(0.8))
        b.text(number(r.volts, 1) + " V", at: Point2(20, y - 34), size: 23, align: .left, weight: 0.13, r.volts < 24.5 ? P.yellow : P.marking)
        b.text((r.amps >= 0 ? "+" : "-") + number(abs(r.amps), 0) + " A", at: Point2(w - 20, y - 34), size: 23, align: .right, weight: 0.13, r.amps < -0.5 ? P.yellow : P.marking)
    }

    // MARK: Map

    static func map(_ b: inout DrawBuilder, _ d: InstrumentData, _ r: DisplayReadings, x0: Double, y0: Double, x1: Double, y1: Double, rangeNM: Double) {
        let c = Point2((x0 + x1) / 2, y0 + (y1 - y0) * 0.44), outer = 262.0, perMetre = outer / (rangeNM * 1_852)
        b.rect(x0, 0, x1, y1, RGBA(hex: 0x0A0F12))
        b.pushClipRect(x0 + 2, y0, x1, y1)
        let hdg = d.headingDeg * .pi / 180
        /// World metres to the heading-up map.
        func at(_ p: Point2) -> Point2 {
            let e = (p.x - r.position.x) * perMetre, n = (p.y - r.position.y) * perMetre
            return Point2(c.x + e * cos(hdg) - n * sin(hdg), c.y + e * sin(hdg) + n * cos(hdg))
        }
        // One-mile grid, faint, so movement shows.
        let step = rangeNM > 6 ? 5.0 * 1_852 : 1_852.0, reach = rangeNM * 1_852 * 1.8
        let gx = (r.position.x / step).rounded() * step, gy = (r.position.y / step).rounded() * step
        let n = Int(reach / step)
        for i in -n...n {
            let o = Double(i) * step
            b.line(at(Point2(gx + o, gy - reach)), at(Point2(gx + o, gy + reach)), width: 1, RGBA(hex: 0x1B262B))
            b.line(at(Point2(gx - reach, gy + o)), at(Point2(gx + reach, gy + o)), width: 1, RGBA(hex: 0x1B262B))
        }
        // Runway with its extended centre line.
        if let (p, q) = r.runway {
            let dx = q.x - p.x, dy = q.y - p.y, l = max(1, (dx * dx + dy * dy).squareRoot()), ux = dx / l, uy = dy / l
            for s in [-1.0, 1.0] {
                let e = s < 0 ? p : q
                for k in 0..<10 {
                    let m0 = 300 + Double(k) * 926, m1 = m0 + 560
                    b.line(at(Point2(e.x + s * ux * m0, e.y + s * uy * m0)), at(Point2(e.x + s * ux * m1, e.y + s * uy * m1)), width: 2, magenta.withAlpha(0.8))
                }
            }
            b.line(at(p), at(q), width: max(7, 30 * perMetre), P.marking)
            b.line(at(p), at(q), width: max(3, 18 * perMetre), RGBA(hex: 0x4A5058))
            let mid = at(Point2((p.x + q.x) / 2, (p.y + q.y) / 2))
            b.circle(Point2(mid.x, mid.y), 4, cyan)
            var name = Int((atan2(dx, dy) * 18 / .pi).rounded()); if name <= 0 { name += 36 }
            let other = name > 18 ? name - 18 : name + 18
            b.text(String(format: "RWY %02d-%02d", min(name, other), max(name, other)), at: Point2(mid.x, mid.y + 16), size: 18, cyan)
        }
        // Compass rose and range ring.
        b.ring(c, inner: outer - 1.2, outer: outer + 1.2, P.marking.withAlpha(0.8))
        b.ring(c, inner: outer / 2 - 0.8, outer: outer / 2 + 0.8, P.marking.withAlpha(0.35))
        b.save(); b.translate(c.x, c.y); b.rotate(hdg)
        for i in 0..<72 {
            let t = GaugeMath.dial(Double(i) * 5), r0 = outer - (i % 2 == 0 ? 14 : 8)
            b.line(Point2(r0 * cos(t), r0 * sin(t)), Point2(outer * cos(t), outer * sin(t)), width: 2, P.marking)
        }
        for (i, s) in ["N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"].enumerated() {
            b.save(); b.rotate(-Double(i) * .pi / 6)
            b.text(s, at: Point2(0, outer - 42), size: 21, weight: 0.15, P.marking)
            b.restore()
        }
        // Ground track.
        if d.groundSpeedKt > 5 {
            b.rotate(-r.trackDeg * .pi / 180)
            b.line(Point2(0, 34), Point2(0, outer), width: 2, magenta)
            b.fill([Point2(0, outer + 2), Point2(-7, outer - 12), Point2(7, outer - 12)], magenta)
        }
        b.restore()
        b.text(number(rangeNM / 2, rangeNM < 10 ? 1 : 0) + "NM", at: Point2(c.x - 98, c.y - 108), size: 15, align: .right, P.marking.withAlpha(0.7))
        // Own aircraft: a high wing seen from above.
        b.fill([Point2(-3, 26), Point2(3, 26), Point2(5, 12), Point2(38, 11), Point2(38, 3), Point2(5, 2), Point2(2, -20), Point2(13, -22), Point2(13, -28),
                Point2(-13, -28), Point2(-13, -22), Point2(-2, -20), Point2(-5, 2), Point2(-38, 3), Point2(-38, 11), Point2(-5, 12)].map { Point2(c.x + $0.x, c.y + $0.y) }, P.marking)
        // Wind.
        b.rect(x0 + 12, y1 - 70, x0 + 158, y1 - 12, RGBA(0, 0, 0, 0.75)); b.rectOutline(x0 + 12, y1 - 70, x0 + 158, y1 - 12, width: 1.5, rule)
        if r.windKt >= 1 {
            b.save(); b.translate(x0 + 40, y1 - 41); b.rotate(hdg - (r.windFromDeg + 180) * .pi / 180)
            b.line(Point2(0, -18), Point2(0, 10), width: 3, P.marking); b.fill([Point2(0, 20), Point2(-7, 6), Point2(7, 6)], P.marking)
            b.restore()
            b.text(heading(r.windFromDeg), at: Point2(x0 + 72, y1 - 38), size: 17, align: .left, P.marking)
            b.text(number(r.windKt, 0) + " KT", at: Point2(x0 + 72, y1 - 62), size: 17, align: .left, P.marking)
        } else { b.text("WIND CALM", at: Point2(x0 + 85, y1 - 49), size: 17, P.marking) }
        // Alerts.
        for (i, s) in r.alerts.prefix(4).enumerated() {
            let y = y1 - 40 - Double(i) * 32, wide = StrokeFont.width(of: s) * 18 / 6 + 24
            b.rect(x1 - 12 - wide, y, x1 - 12, y + 28, RGBA(0, 0, 0, 0.85)); b.rectOutline(x1 - 12 - wide, y, x1 - 12, y + 28, width: 1.5, P.yellow)
            b.text(s, at: Point2(x1 - 24, y + 5), size: 18, align: .right, weight: 0.14, P.yellow)
        }
        b.popClip()
        // Page line.
        b.rect(x0 + 2, 0, x1, y0, RGBA(hex: 0x111317)); b.line(Point2(x0, y0), Point2(x1, y0), width: 2, rule)
        b.text("MAP - HEADING UP", at: Point2(x0 + 16, 9), size: 17, align: .left, P.marking.withAlpha(0.8))
        b.text("TRIM " + (abs(d.trim) < 0.005 ? "TAKEOFF" : (d.trim > 0 ? "UP " : "DN ") + number(abs(d.trim) * 100, 0)), at: Point2(x1 - 170, 9), size: 17, align: .right, P.marking.withAlpha(0.8))
        b.text("FLAPS " + number(d.flapsDegrees, 0) + "°", at: Point2(x1 - 16, 9), size: 17, align: .right, P.marking.withAlpha(0.8))
    }
}

/// Round electronic standby: attitude with airspeed and altitude windows. It has its own battery, so it stays lit.
public enum StandbyInstrument {
    typealias P = GaugePalette
    public static func draw(_ input: InstrumentData) -> DrawList {
        let d = PFD.sanitized(input)
        var b = DrawBuilder(width: 400, height: 400)
        b.rect(0, 0, 400, 400, RGBA(hex: 0x050607))
        let c = Point2(200, 200)
        b.pushClipCircle(c, 192)
        b.save(); b.translate(c.x, c.y); b.rotate(d.rollDeg * .pi / 180)
        let ppd = 4.6, y = -max(-35, min(35, d.pitchDeg)) * ppd
        b.translate(0, y)
        b.rect(-420, 0, 420, 420, RGBA(hex: 0x1F6FC4)); b.rect(-420, -420, 420, 0, RGBA(hex: 0x6B4320))
        b.line(Point2(-420, 0), Point2(420, 0), width: 3, P.marking)
        for deg in [-20.0, -15, -10, -5, 5, 10, 15, 20] {
            let half = deg.truncatingRemainder(dividingBy: 10) == 0 ? 40.0 : 20
            b.line(Point2(-half, deg * ppd), Point2(half, deg * ppd), width: 2.5, P.marking)
        }
        b.restore()
        // Roll marks and pointer.
        for a in [-60.0, -30, -20, -10, 0, 10, 20, 30, 60] {
            let t = GaugeMath.dial(a), l = a.truncatingRemainder(dividingBy: 30) == 0 ? 18.0 : 10
            b.line(Point2(200 + 172 * cos(t), 200 + 172 * sin(t)), Point2(200 + (172 + l) * cos(t), 200 + (172 + l) * sin(t)), width: 3, P.marking)
        }
        b.save(); b.translate(200, 200); b.rotate(d.rollDeg * .pi / 180)
        b.fill([Point2(0, 170), Point2(-9, 152), Point2(9, 152)], P.marking); b.restore()
        b.fill([Point2(130, 204), Point2(180, 204), Point2(180, 196), Point2(130, 196)], P.yellow)
        b.fill([Point2(220, 204), Point2(270, 204), Point2(270, 196), Point2(220, 196)], P.yellow)
        b.circle(c, 5, P.yellow)
        for (x0, x1, s, name) in [(12.0, 116.0, String(Int(d.indicatedAirspeedKt.rounded())), "KT"), (268.0, 388.0, String(Int((d.indicatedAltitudeFt / 10).rounded()) * 10), "FT")] {
            b.rect(x0, 176, x1, 224, RGBA(0, 0, 0, 0.88)); b.rectOutline(x0, 176, x1, 224, width: 2, P.marking)
            b.text(s, at: Point2((x0 + x1) / 2, 185), size: s.count > 4 ? 23 : 28, weight: 0.14, P.marking)
            b.text(name, at: Point2((x0 + x1) / 2, 152), size: 17, P.marking)
        }
        b.rect(150, 26, 250, 62, RGBA(0, 0, 0, 0.88))
        b.text(MultiFunctionDisplay.heading(d.headingDeg), at: Point2(200, 32), size: 25, weight: 0.14, P.marking)
        b.popClip()
        b.ring(c, inner: 190, outer: 290, .black)
        return b.list
    }
}
