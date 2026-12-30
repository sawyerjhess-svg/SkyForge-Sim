// SKYFORGE — Apache-2.0
// The detailed SF.260: outside, cabin, moving parts, instrument screens and propeller in one value.
import Foundation
import SFFlightModel
import SFPreview

public enum SF260Model {
    public static let model = build()

    static func build() -> AircraftModel {
        let outside = SF260Exterior.build()
        let inside = SF260Cockpit.build()
        return AircraftModel(id: SF260.id, exterior: outside.body.soup, exteriorParts: outside.parts,
                             cabin: inside.body.soup, cabinParts: inside.parts, screens: inside.screens,
                             propellers: [PropellerDisc(engine: 0, centre: SF260Shape.hub, radius: SF260Shape.propellerRadius, blades: 2)],
                             eye: SF260Cockpit.eye, lookDown: SF260Cockpit.lookDown, verticalFOVDegrees: SF260Cockpit.verticalFOVDegrees)
    }
}
