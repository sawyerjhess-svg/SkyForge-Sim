// SKYFORGE — Apache-2.0
// Detailed aircraft by fleet id. Aircraft without one keep the simple mesh from `QuickFlightWorld.aircraftMesh(for:)`.
import Foundation
import SFFlightModel
import SFPreview

extension QuickFlightWorld {
    /// The detailed model of an aircraft, or nil when the fleet has only a simple mesh for it. Building takes a moment,
    /// so call it off the main thread.
    public static func aircraftModel(for id: String) -> AircraftModel? {
        switch id {
        case AircraftConfig.c172s.id: Cessna172.model
        case Seminole.id: SeminoleModel.model
        case SF260.id: SF260Model.model
        default: nil
        }
    }
}

extension Cessna172 {
    static let model: AircraftModel = {
        let ext = exterior(), cab = cockpit()
        var m = AircraftModel(id: AircraftConfig.c172s.id, exterior: ext.body, exteriorParts: ext.parts, cabin: cab.body, cabinParts: cab.parts, screens: screens,
                             propellers: [PropellerDisc(engine: 0, centre: propCentre, radius: propRadius, blades: 2)],
                             eye: eye, lookDown: 17 * .pi / 180, verticalFOVDegrees: 57, landingLight: SIMD3(0.43, -3.19, -1.06))
        m.move(V(0, 0, drop))
        m.registration = registration
        m.stallReed = true
        return m
    }()
}
