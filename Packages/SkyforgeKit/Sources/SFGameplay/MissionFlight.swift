// SKYFORGE — Apache-2.0
// Sets up the quick-flight session, which has the aircraft's systems and instruments, for a mission: its loading, wind,
// start and failures. The app and the tests that fly the lessons share it.
import Foundation
import SFFlightModel
import SFQuickFlight

public enum MissionFlight {
    /// The aircraft at the mission's weight and with its payload aboard.
    public static func loaded(_ aircraft: PlaneSpec, for mission: MissionDefinition?) -> PlaneSpec {
        guard let mission else { return aircraft }
        var spec = aircraft
        if let mass = mission.allUpMass {
            spec.config.inertia *= mass / spec.config.mass
            spec.config.mass = mass
        }
        if !mission.payload.isEmpty {
            spec.config = WeightAndBalance(emptyMass: spec.config.mass, stations: mission.payload).applied(to: spec.config)
        }
        return spec
    }

    /// A session ready to fly. `aircraft` is the one from `loaded(_:for:)`.
    public static func makeSession(world: any FlightWorld, start: QuickFlightStart, aircraft: PlaneSpec, mission: MissionDefinition?,
                                   coldAndDark: Bool = false) -> QuickFlightSession {
        let frame = RunwayFrame(world: world)
        let wind = mission?.wind.windNED(runwayHeading: frame.heading) ?? .zero
        var s = QuickFlightSession(world: world, start: start, aircraft: aircraft.config, approachSpeed: aircraft.approachSpeed,
                                   approachFlaps: aircraft.approachFlaps, wind: wind, coldAndDark: coldAndDark || mission?.coldStart == true)
        if let m = mission {
            let (state, inputs) = GameplaySession.makeInitialState(spawn: m.spawn, aircraft: aircraft, frame: frame, wind: wind,
                                                                   terrain: FlightWorldTerrain(world))
            s.place(state: state, inputs: inputs)
        }
        return s
    }

    /// Stops the engine once the mission says it fails. Call every frame.
    public static func applyFailures(_ mission: MissionDefinition?, to session: inout QuickFlightSession) {
        if let at = mission?.engineFailureAt, session.time >= at { session.systems.failEngine(0) }
    }
}
