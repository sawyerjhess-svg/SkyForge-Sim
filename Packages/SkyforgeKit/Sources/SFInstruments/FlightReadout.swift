// SKYFORGE — Apache-2.0
// The key flight numbers as short text, for the info strip across the top of the flight screen.
import Foundation

public struct FlightReadout: Sendable, Equatable, Identifiable {
    public let label: String
    public let value: String
    public let unit: String
    public var id: String { label }

    /// Speed, heading, altitude, vertical speed and ground speed, most important first, so a narrow screen can
    /// drop from the end. Rounding matches the primary flight display.
    public static func strip(_ data: InstrumentData) -> [FlightReadout] {
        let d = PFD.sanitized(data)
        let heading = (Int(d.headingDeg.rounded()) % 360 + 360) % 360
        let climb = Int((d.verticalSpeedFpm / 50).rounded()) * 50
        return [
            FlightReadout(label: "SPEED", value: String(Int(d.indicatedAirspeedKt.rounded())), unit: "kt"),
            FlightReadout(label: "HEADING", value: String(format: "%03d", heading == 0 ? 360 : heading), unit: "°"),
            FlightReadout(label: "ALTITUDE", value: String(Int((d.indicatedAltitudeFt / 10).rounded()) * 10), unit: "ft"),
            FlightReadout(label: "CLIMB", value: (climb > 0 ? "+" : "") + String(climb), unit: "fpm"),
            FlightReadout(label: "GROUND", value: String(Int(d.groundSpeedKt.rounded())), unit: "kt"),
        ]
    }
}
