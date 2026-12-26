// SKYFORGE — Apache-2.0
// The detailed Seminole: outside, cabin, moving parts, instrument screens and propellers in one value.
import Foundation
import SFFlightModel
import SFPreview

public enum SeminoleModel {
    public static let model = build()

    static func build() -> AircraftModel {
        let outside = SeminoleExterior.build()
        let inside = SeminoleCockpit.build()
        return AircraftModel(id: Seminole.id, exterior: outside.body.soup, exteriorParts: outside.parts,
                             cabin: inside.body.soup, cabinParts: inside.parts, screens: inside.screens,
                             propellers: [1.0, -1.0].enumerated().map { i, side in
                                 PropellerDisc(engine: i, centre: SIMD3(SeminoleShape.hubX, side * SeminoleShape.engineY, SeminoleShape.hubZ), radius: SeminoleShape.propellerRadius, blades: 2)
                             },
                             eye: SeminoleCockpit.eye, lookDown: SeminoleCockpit.lookDown, verticalFOVDegrees: SeminoleCockpit.verticalFOVDegrees)
    }
}
