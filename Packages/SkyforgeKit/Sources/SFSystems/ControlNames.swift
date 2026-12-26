// SKYFORGE — Apache-2.0
// Names that tie a control in a cockpit model to its place in the systems model: "battery", "generator.0", "breaker.flaps".
import Foundation

extension SystemControlID {
    public var name: String {
        switch self {
        case .battery: "battery"
        case .avionics: "avionics"
        case .generator(let i): "generator.\(i)"
        case .throttleShare(let i): "throttleShare.\(i)"
        case .fuelSelector(let i): "fuelSelector.\(i)"
        case .fuelPump(let i): "fuelPump.\(i)"
        case .mixture(let i): "mixture.\(i)"
        case .fuelLever(let i): "fuelLever.\(i)"
        case .magnetos(let i): "magnetos.\(i)"
        case .starter(let i): "starter.\(i)"
        case .propeller(let i): "propeller.\(i)"
        case .intakeHeat(let i): "intakeHeat.\(i)"
        case .cowlFlaps(let i): "cowlFlaps.\(i)"
        case .beacon: "beacon"
        case .navLights: "navLights"
        case .strobes: "strobes"
        case .taxiLight: "taxiLight"
        case .landingLight: "landingLight"
        case .pitotHeat: "pitotHeat"
        case .alternateStatic: "alternateStatic"
        case .wingAntiIce: "wingAntiIce"
        case .parkingBrake: "parkingBrake"
        case .gear: "gear"
        case .emergencyGear: "emergencyGear"
        case .speedbrake: "speedbrake"
        case .apu: "apu"
        case .hydraulicPump: "hydraulicPump"
        case .bleedAir: "bleedAir"
        case .cabinPressure: "cabinPressure"
        case .cabinHeater: "cabinHeater"
        case .breaker(let c): "breaker.\(c.rawValue)"
        }
    }

    public init?(name: String) {
        let parts = name.split(separator: ".", maxSplits: 1).map(String.init)
        guard let head = parts.first else { return nil }
        if parts.count == 2 {
            if head == "breaker" { guard let c = Circuit(rawValue: parts[1]) else { return nil }; self = .breaker(c); return }
            guard let i = Int(parts[1]), i >= 0 else { return nil }
            let all: [SystemControlID] = [.generator(i), .throttleShare(i), .fuelSelector(i), .fuelPump(i), .mixture(i), .fuelLever(i), .magnetos(i),
                                          .starter(i), .propeller(i), .intakeHeat(i), .cowlFlaps(i)]
            guard let id = all.first(where: { $0.name == name }) else { return nil }
            self = id
        } else {
            let all: [SystemControlID] = [.battery, .avionics, .beacon, .navLights, .strobes, .taxiLight, .landingLight, .pitotHeat, .alternateStatic, .wingAntiIce,
                                          .parkingBrake, .gear, .emergencyGear, .speedbrake, .apu, .hydraulicPump, .bleedAir, .cabinPressure, .cabinHeater]
            guard let id = all.first(where: { $0.name == name }) else { return nil }
            self = id
        }
    }
}

extension AircraftSystems {
    /// What a tap on a cockpit control does: a switch flips, a selector goes to its next position, and an ignition key
    /// (`key.0`) turns one step, then cranks. A running engine's key only goes around the magneto checks: stopping the
    /// engine that way takes the systems tab. Nil when the control is not one that a tap can work.
    public func tapped(_ control: String) -> (id: SystemControlID, value: Double)? {
        if control.hasPrefix("key."), let i = Int(control.dropFirst(4)), engines.indices.contains(i) {
            let e = engines[i]
            if e.running { return (.magnetos(i), [.both: 1.0, .right: 2.0][e.magnetos] ?? 3) }
            return e.magnetos == .both ? (.starter(i), 1) : (.magnetos(i), Double(e.magnetos.rawValue + 1))
        }
        guard let id = SystemControlID(name: control) else { return nil }
        switch id {
        case .mixture, .propeller, .cowlFlaps, .throttleShare, .speedbrake: return nil
        case .fuelSelector(let i):
            guard engines.indices.contains(i), layout.fuelPositions.count > 1 else { return nil }
            return (id, Double((Int(value(id)) + 1) % layout.fuelPositions.count))
        case .gear: return (id, value(id) == 1 ? 2 : 1)
        default: return (id, value(id) >= 0.5 ? 0 : 1)
        }
    }

    /// Position of an ignition key: the magneto switch, or 4 while it is held at start.
    public func keyPosition(_ i: Int) -> Double {
        guard engines.indices.contains(i) else { return 0 }
        return engines[i].starter ? 4 : Double(engines[i].magnetos.rawValue)
    }
}
