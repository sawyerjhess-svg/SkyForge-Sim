// SKYFORGE — Apache-2.0
// The Seminole's flight and systems state as channel values for its moving parts.
import Foundation
import SFFlightModel
import SFSystems

extension QuickFlightSession {
    /// Each engine as `RigAnimator` takes it, right engine first. Empty for aircraft without the engine model.
    public var rigEngines: [RigAnimator.Engine] {
        guard let plant = powerplant else { return [] }
        let share = aircraft.id == SF260.id ? SF260Model.pitchTravel : SeminoleModel.featherTravel
        return zip(plant.engines, systems.engines).map { e, s in
            RigAnimator.Engine(rpm: e.rpm, bladePitch: share(e.bladePitch), throttle: inputs.throttle * s.throttleShare,
                               mixture: s.mixture, propLever: s.propeller)
        }
    }
}

extension SeminoleModel {
    /// Blade angle (deg) as the share of the travel from fine pitch to feather.
    public static func featherTravel(_ bladePitch: Double) -> Double { min(1, max(0, (bladePitch - 12.4) / 67.6)) }

    /// What a tap does where it differs from the shared rules: one switch per magneto, a gear handle that leaves automatic
    /// by going the other way, and cowl flaps with three positions. Nil leaves the control to `AircraftSystems.tapped`.
    static func tapped(_ control: String, _ session: QuickFlightSession) -> (id: SystemControlID, value: Double)? {
        let s = session.systems, parts = control.split(separator: ".")
        if parts.count == 3, parts[0] == "mag", let i = Int(parts[1]), s.engines.indices.contains(i) {
            let now = s.engines[i].magnetos
            var left = now == .left || now == .both, right = now == .right || now == .both
            if parts[2] == "left" { left.toggle() } else { right.toggle() }
            let next: MagnetoSwitch = left ? (right ? .both : .left) : (right ? .right : .off)
            return (.magnetos(i), Double(next.rawValue))
        }
        if control == SystemControlID.gear.name, s.gearLever == .automatic {
            return (.gear, Double((session.inputs.gear > 0.5 ? GearLever.up : .down).rawValue))
        }
        if parts.count == 2, parts[0] == "cowlFlaps", let i = Int(parts[1]), s.engines.indices.contains(i) {
            let now = s.engines[i].cowlFlaps
            return (.cowlFlaps(i), now < 0.25 ? 0.5 : (now < 0.75 ? 1 : 0))
        }
        return nil
    }

    /// Positions of the switches, knobs and selectors in the cabin.
    public static func targets(_ session: QuickFlightSession) -> [RigChannel: Double] {
        let s = session.systems
        func on(_ b: Bool) -> Double { b ? 1 : 0 }
        var t: [RigChannel: Double] = [
            .switch("battery"): on(s.battery), .switch("avionics"): on(s.avionics), .switch("pitot"): on(s.pitotHeat),
            .switch("beacon"): on(s.beacon), .switch("nav"): on(s.navLights), .switch("strobes"): on(s.strobes),
            .switch("landing"): on(s.landingLight), .switch("taxi"): on(s.taxiLight), .switch("heater"): on(s.cabinHeater),
            .switch("altstatic"): on(s.alternateStatic), .parkingBrake: on(s.parkingBrake),
            // On automatic the handle follows what the gear has been told to do.
            .gearLever: s.gearLever == .automatic ? on(session.inputs.gear > 0.5) : on(s.gearLever == .down),
        ]
        for (i, e) in s.engines.enumerated() {
            t[.switch("alternator.\(i)")] = on(e.generator)
            t[.switch("mag.\(i).left")] = on(e.magnetos == .left || e.magnetos == .both)
            t[.switch("mag.\(i).right")] = on(e.magnetos == .right || e.magnetos == .both)
            t[.switch("starter.\(i)")] = on(e.starter)
            t[.switch("pump.\(i)")] = on(e.fuelPump)
            t[.switch("carbheat.\(i)")] = on(e.intakeHeat)
            t[.switch("cowlflap.\(i)")] = e.cowlFlaps
            t[.cowlFlap(i)] = e.cowlFlaps
            t[.switch("fuel.\(i)")] = e.fuel == .off ? 0 : (e.fuel == .crossfeed ? 2 : 1)
        }
        for c in Circuit.allCases { t[.switch("breaker.\(c.rawValue)")] = on(s.pulledBreakers.contains(c)) }
        return t
    }
}
