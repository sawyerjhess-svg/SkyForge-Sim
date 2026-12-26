// SKYFORGE — Apache-2.0
// The live instrument face of the 3D cockpit: the SF-1000 flight display, the six round flight instruments and the
// engine display, drawn as one list. Each instrument can also be drawn alone for the close-up.
import Foundation

public enum PanelInstrument: String, Sendable, CaseIterable {
    case flightDisplay, airspeed, attitude, altimeter, turnCoordinator, heading, verticalSpeed, engine

    /// Round instruments in reading order, three to a row.
    public static let sixPack: [PanelInstrument] = [.airspeed, .attitude, .altimeter, .turnCoordinator, .heading, .verticalSpeed]

    public var title: String {
        switch self {
        case .flightDisplay: "Flight display"
        case .airspeed: "Airspeed indicator"
        case .attitude: "Attitude indicator"
        case .altimeter: "Altimeter"
        case .turnCoordinator: "Turn coordinator"
        case .heading: "Heading indicator"
        case .verticalSpeed: "Vertical speed indicator"
        case .engine: "Engine display"
        }
    }
}

public enum CockpitPanel {
    /// List units. 3,200 units are one metre on the panel, so the flight display keeps its native 1280 × 800.
    public static let width = 3_168.0, height = 838.0
    public static let unitsPerMetre = 3_200.0
    static let inset = 19.0
    static let sixPackX = 1_347.0, sixPackWidth = 1_200.0
    static let engineX = 2_595.0, engineWidth = 554.0

    /// Where an instrument sits, x to the right and y down from the top-left corner.
    public static func frame(_ i: PanelInstrument) -> (x: Double, y: Double, width: Double, height: Double) {
        switch i {
        case .flightDisplay: return (inset, inset, 1_280, 800)
        case .engine: return (engineX, inset, engineWidth, 800)
        default:
            let k = PanelInstrument.sixPack.firstIndex(of: i) ?? 0
            return (sixPackX + Double(k % 3) * 400, inset + Double(k / 3) * 400, 400, 400)
        }
    }

    /// The instrument under a point given as fractions of the panel from its top-left corner.
    public static func instrument(atU u: Double, v: Double) -> PanelInstrument? {
        let x = u * width, y = v * height
        return PanelInstrument.allCases.first { i in
            let f = frame(i)
            return x >= f.x && x < f.x + f.width && y >= f.y && y < f.y + f.height
        }
    }

    public static func draw(_ d: InstrumentData) -> DrawList {
        var out = DrawList(width: width, height: height)
        out.commands.append(.fill([Point2(0, 0), Point2(width, 0), Point2(width, height), Point2(0, height)], RGBA(hex: 0x0A0B0C)))
        out.append(draw(.flightDisplay, d), x: inset, y: inset)
        out.append(SteamGauges.sixPack(d, width: sixPackWidth, height: 800), x: sixPackX, y: inset)
        out.append(draw(.engine, d), x: engineX, y: inset)
        return out
    }

    /// One instrument filling its own list.
    public static func draw(_ i: PanelInstrument, _ d: InstrumentData) -> DrawList {
        switch i {
        case .flightDisplay where !d.displayPowered, .engine where !d.displayPowered:      // no power: a dark screen
            var b = DrawBuilder(width: frame(i).width, height: 800)
            b.rect(0, 0, frame(i).width, 800, RGBA(hex: 0x050607))
            return b.list
        case .flightDisplay: return PFD.draw(d)
        case .engine: return EngineDisplay.draw(d, width: engineWidth, height: 800)
        default:
            var b = DrawBuilder(width: 800, height: 800)
            b.rect(0, 0, 800, 800, GaugePalette.panel)
            SteamGauges.draw(i, &b, d, center: Point2(400, 400), radius: 336)
            return b.list
        }
    }
}

/// Engine speed (or power for a jet) with flaps, trim and landing gear.
public enum EngineDisplay {
    typealias P = GaugePalette

    public static func draw(_ input: InstrumentData, width: Double, height: Double) -> DrawList {
        let d = PFD.sanitized(input)
        var b = DrawBuilder(width: width, height: height)
        let cx = width / 2
        b.rect(0, 0, width, height, RGBA(hex: 0x0C0E11))

        // Dial: propeller speed to 3,500 rpm, or power to 100%.
        let c = Point2(cx, height - 245), r = 205.0
        let angle: (Double) -> Double, value: Double, text: String, name: String
        if let red = d.maxRPM {
            angle = GaugeMath.tachAngle; value = d.rpm; name = "RPM"
            text = String(Int((d.rpm / 10).rounded()) * 10)
            band(&b, c, r, angle(red), angle(red + 70), P.red)
            band(&b, c, r, angle(red * 0.75), angle(red), P.green)
            for k in 0...7 { mark(&b, c, r, angle(Double(k) * 500), String(k * 5)) }
        } else {
            angle = { -125 + max(0, min(100, $0)) * 2.5 }; value = d.power * 100; name = "POWER"
            text = String(Int(value.rounded())) + "%"
            band(&b, c, r, angle(0), angle(100), P.green)
            for k in 0...5 { mark(&b, c, r, angle(Double(k) * 20), String(k * 20)) }
        }
        b.save(); b.translate(c.x, c.y); b.scale(r)
        SteamGauges.needle(&b, cw: angle(value), length: 0.86)
        SteamGauges.hub(&b)
        b.restore()
        b.text(text, at: Point2(cx, c.y - 125), size: 44, weight: 0.14, P.marking)
        b.text(name, at: Point2(cx, c.y - 170), size: 24, P.marking.withAlpha(0.8))
        if d.maxRPM != nil { b.text("X100", at: Point2(cx, c.y + 60), size: 18, P.marking.withAlpha(0.7)) }

        row(&b, y: 285, width: width, "FLAPS", String(format: "%.0f°", d.flapsDegrees), fraction: d.flapsFraction, from: 0)
        let percent = Int((d.trim * 100).rounded())
        row(&b, y: 180, width: width, "TRIM", percent == 0 ? "NEUTRAL" : (percent > 0 ? "UP \(percent)%" : "DOWN \(-percent)%"),
            fraction: (d.trim + 1) / 2, from: 0.5)
        if let gear = d.gear {
            let state = gear > 0.99 ? "DOWN" : (gear < 0.01 ? "UP" : "MOVING")
            b.text("GEAR", at: Point2(36, 62), size: 28, align: .left, P.marking.withAlpha(0.8))
            b.text(state, at: Point2(width - 36, 62), size: 28, align: .right, gear > 0.99 ? P.green : (gear < 0.01 ? P.marking : P.yellow))
        }
        return b.list
    }

    private static func band(_ b: inout DrawBuilder, _ c: Point2, _ r: Double, _ a0: Double, _ a1: Double, _ colour: RGBA) {
        b.ring(c, inner: r - 14, outer: r, from: GaugeMath.dial(a1), to: GaugeMath.dial(a0), colour)
    }

    private static func mark(_ b: inout DrawBuilder, _ c: Point2, _ r: Double, _ cw: Double, _ s: String) {
        let a = GaugeMath.dial(cw)
        b.line(Point2(c.x + (r - 30) * cos(a), c.y + (r - 30) * sin(a)), Point2(c.x + r * cos(a), c.y + r * sin(a)), width: 5, P.marking)
        b.text(s, at: Point2(c.x + (r - 58) * cos(a), c.y + (r - 58) * sin(a) - 13), size: 26, P.marking)
    }

    /// A name, its value and a bar that fills from `from` to `fraction`.
    private static func row(_ b: inout DrawBuilder, y: Double, width: Double, _ name: String, _ value: String, fraction: Double, from: Double) {
        b.text(name, at: Point2(36, y), size: 28, align: .left, P.marking.withAlpha(0.8))
        b.text(value, at: Point2(width - 36, y), size: 28, align: .right, P.marking)
        let x0 = 36.0, w = width - 72
        b.rect(x0, y - 34, x0 + w, y - 20, RGBA(hex: 0x33383F))
        let f = max(0, min(1, fraction))
        b.rect(x0 + w * min(f, from), y - 34, x0 + w * max(f, from), y - 20, PFD.cyan)
        b.rect(x0 + w * f - 4, y - 40, x0 + w * f + 4, y - 14, P.marking)
    }
}
