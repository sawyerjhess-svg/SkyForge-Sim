// SKYFORGE — Apache-2.0
// Which systems an aircraft has. The aircraft are original designs, so tank sizes and equipment are SKYFORGE
// design choices typical of each class, not data from a real type.
import Foundation

public enum FuelSelector: String, Sendable, Codable, CaseIterable {
    case off, left, right, both, on, crossfeed

    public var label: String {
        switch self {
        case .off: "Off"
        case .left: "Left"
        case .right: "Right"
        case .both: "Both"
        case .on: "On"
        case .crossfeed: "Cross"
        }
    }
}

public struct AircraftSystemsLayout: Sendable, Equatable {
    public enum EngineKind: Sendable, Equatable { case piston, turbine }

    public var engineKind: EngineKind = .piston
    /// Engine 0 is the right-most, as in the flight model.
    public var engineCount = 1
    /// Rated power of all engines (kW); sets the fuel flow of piston types.
    public var ratedPowerKW = 120.0
    public var maxRPM = 2_700.0
    public var propDiameter = 1.9
    /// Fuel selector positions. Empty for jets, which feed from one collector tank.
    public var fuelPositions: [FuelSelector] = [.off, .left, .right, .both]
    /// Wing tanks above the engine feed it by gravity, so it starts without the fuel pump.
    public var gravityFeed = true
    /// A carburettor can ice up, and has carburettor heat. False = fuel injection.
    public var carburettor = false
    public var propellerLever = false
    public var feathering = false
    public var cowlFlaps = false
    public var retractableGear = false
    public var speedbrake = false
    public var apu = false
    public var pressurized = false
    public var wingAntiIce = false
    /// Usable fuel per tank (US gallons). Jets have one tank measured in percent.
    public var tankCapacity = 26.5
    public var batteryAmpHours = 24.0
    /// 28 V or 14 V system.
    public var systemVolts = 28.0
    /// Engine-driven vacuum pumps for gyro instruments. False = electric gyros.
    public var vacuumPumps = false
    /// Combustion cabin heater that burns fuel from the left tank.
    public var combustionHeater = false
    /// An engine model outside the systems turns the engines: it asks `canFire` and `starterTurning`, and hands its
    /// numbers back through `report`.
    public var externalPowerplant = false

    public init() {}

    public var tankCount: Int { engineKind == .turbine ? 1 : 2 }
    /// Flaps and landing gear run on engine-driven hydraulics on jets and on electric motors on the others.
    public var hydraulics: Bool { engineKind == .turbine }

    /// Flaps moved by a hand lever, which need no power.
    public var manualFlaps = false

    /// Breakers fitted.
    public var circuits: [Circuit] {
        var out: [Circuit] = manualFlaps ? [.avionics] : [.avionics, .flaps]
        if retractableGear { out.append(.gear) }
        out += [.fuelPumps, .starter, .lights, .pitotHeat, .alternatorField]
        if hydraulics { out.append(.hydraulicPump) }
        return out
    }

    /// Name of engine `i`, or nil when there is only one.
    public func engineName(_ i: Int) -> String? {
        guard engineCount > 1 else { return nil }
        let side = i % 2 == 0 ? "Right" : "Left"
        return engineCount > 2 ? "\(side) \(i / 2 + 1)" : side
    }
    /// Engines in the order a pilot reads them, left to right.
    public var enginesLeftToRight: [Int] {
        let all = 0..<engineCount
        return all.filter { $0 % 2 == 1 }.reversed() + all.filter { $0 % 2 == 0 }
    }
}
