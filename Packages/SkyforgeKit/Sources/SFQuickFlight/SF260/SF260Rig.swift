// SKYFORGE — Apache-2.0
// The SF.260's flight and systems state as channel values for its moving parts.
import Foundation
import SFFlightModel
import SFSystems

extension SF260Model {
    /// Blade angle (deg) as the share of the travel from fine to coarse pitch.
    public static func pitchTravel(_ bladePitch: Double) -> Double { min(1, max(0, (bladePitch - 15.5) / 16.5)) }

    /// Positions of the switches, knobs and selectors in the cabin. Same names as the Seminole's, for one engine; only the
    /// fuel selector differs: 0 off, 1 left, 2 right, 3 both.
    public static func targets(_ session: QuickFlightSession) -> [RigChannel: Double] {
        var t = SeminoleModel.targets(session)
        t[.switch("fuel.0")] = session.systems.value(.fuelSelector(0))
        return t
    }
}
