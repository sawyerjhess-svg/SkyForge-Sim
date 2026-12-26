// SKYFORGE — Apache-2.0
// The systems tab as data: groups of controls and readouts for the aircraft's own systems, the next step of a start,
// and cautions. The views only draw what this describes, so the same panel works for every aircraft.
import Foundation

public enum SystemControlID: Hashable, Sendable {
    case battery, avionics, generator(Int)
    case throttleShare(Int), fuelSelector(Int), fuelPump(Int), mixture(Int), fuelLever(Int)
    case magnetos(Int), starter(Int), propeller(Int), intakeHeat(Int), cowlFlaps(Int)
    case beacon, navLights, strobes, taxiLight, landingLight
    case pitotHeat, alternateStatic, wingAntiIce
    case parkingBrake, gear, emergencyGear, speedbrake
    case apu, hydraulicPump, bleedAir, cabinPressure
    case cabinHeater, breaker(Circuit)
}

public struct SystemControl: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        case toggle
        /// One of several positions; the value is the index.
        case choice([String])
        /// A lever from 0 to 1, with its end names.
        case lever(low: String, high: String)
        /// Works while held.
        case hold
    }
    public let id: SystemControlID
    public let title: String
    public let kind: Kind
}

public struct SystemReadout: Sendable, Equatable, Identifiable {
    public let title: String
    public let value: String
    public var caution = false
    public var id: String { title }
}

public struct SystemGroup: Sendable, Equatable, Identifiable {
    public let title: String
    public var readouts: [SystemReadout]
    public var controls: [SystemControl]
    public var id: String { title }
}

extension AircraftSystems {
    // MARK: Controls

    public func value(_ id: SystemControlID) -> Double {
        func b(_ x: Bool) -> Double { x ? 1 : 0 }
        func engine(_ i: Int) -> EngineSystems { engines.indices.contains(i) ? engines[i] : EngineSystems() }
        switch id {
        case .battery: return b(battery)
        case .avionics: return b(avionics)
        case .generator(let i): return b(engine(i).generator)
        case .fuelSelector(let i): return Double(layout.fuelPositions.firstIndex(of: engine(i).fuel) ?? 0)
        case .fuelPump(let i): return b(engine(i).fuelPump)
        case .throttleShare(let i): return engine(i).throttleShare
        case .mixture(let i): return engine(i).mixture
        case .fuelLever(let i): return b(engine(i).fuelLever)
        case .magnetos(let i): return Double(engine(i).magnetos.rawValue)
        case .starter(let i): return b(engine(i).starter)
        case .propeller(let i): return engine(i).propeller
        case .intakeHeat(let i): return b(engine(i).intakeHeat)
        case .cowlFlaps(let i): return engine(i).cowlFlaps
        case .beacon: return b(beacon)
        case .navLights: return b(navLights)
        case .strobes: return b(strobes)
        case .taxiLight: return b(taxiLight)
        case .landingLight: return b(landingLight)
        case .pitotHeat: return b(pitotHeat)
        case .alternateStatic: return b(alternateStatic)
        case .wingAntiIce: return b(wingAntiIce)
        case .parkingBrake: return b(parkingBrake)
        case .gear: return Double(gearLever.rawValue)
        case .emergencyGear: return b(emergencyGear)
        case .speedbrake: return speedbrake
        case .apu: return b(apuSwitch)
        case .hydraulicPump: return b(hydraulicPump)
        case .bleedAir: return b(bleedAir)
        case .cabinPressure: return b(cabinPressure)
        case .cabinHeater: return b(cabinHeater)
        case .breaker(let c): return b(!pulledBreakers.contains(c))
        }
    }

    /// Moves a control. Values are clamped, and controls of engines the aircraft does not have are ignored.
    public mutating func set(_ id: SystemControlID, to raw: Double) {
        guard raw.isFinite else { return }
        let on = raw >= 0.5, unit = min(1, max(0, raw))
        func index(_ count: Int) -> Int { min(count - 1, max(0, Int(min(100, max(0, raw)).rounded()))) }
        func has(_ i: Int) -> Bool { engines.indices.contains(i) }
        switch id {
        case .battery: battery = on
        case .avionics: avionics = on
        case .generator(let i) where has(i):
            engines[i].generator = on && (battery || layout.engineKind == .turbine)
        case .fuelSelector(let i) where has(i) && !layout.fuelPositions.isEmpty:
            engines[i].fuel = layout.fuelPositions[index(layout.fuelPositions.count)]
        case .fuelPump(let i) where has(i): engines[i].fuelPump = on
        case .throttleShare(let i) where has(i): engines[i].throttleShare = unit
        case .mixture(let i) where has(i): engines[i].mixture = unit
        case .fuelLever(let i) where has(i): engines[i].fuelLever = on
        case .magnetos(let i) where has(i): engines[i].magnetos = MagnetoSwitch(rawValue: index(4)) ?? .off
        case .starter(let i) where has(i): engines[i].starter = on && !engines[i].running
        case .propeller(let i) where has(i): engines[i].propeller = unit
        case .intakeHeat(let i) where has(i): engines[i].intakeHeat = on
        case .cowlFlaps(let i) where has(i): engines[i].cowlFlaps = unit
        case .throttleShare, .generator, .fuelSelector, .fuelPump, .mixture, .fuelLever, .magnetos, .starter, .propeller, .intakeHeat, .cowlFlaps: break
        case .beacon: beacon = on
        case .navLights: navLights = on
        case .strobes: strobes = on
        case .taxiLight: taxiLight = on
        case .landingLight: landingLight = on
        case .pitotHeat: pitotHeat = on
        case .alternateStatic: alternateStatic = on
        case .wingAntiIce: wingAntiIce = on
        case .parkingBrake: parkingBrake = on
        case .gear: gearLever = GearLever(rawValue: index(3)) ?? .automatic
        case .emergencyGear: emergencyGear = on
        case .speedbrake: speedbrake = unit
        case .apu: apuSwitch = on
        case .hydraulicPump: hydraulicPump = on
        case .bleedAir: bleedAir = on
        case .cabinPressure: cabinPressure = on
        case .cabinHeater: cabinHeater = on
        case .breaker(let c): if on { pulledBreakers.remove(c) } else { pulledBreakers.insert(c) }
        }
    }

    // MARK: Panel

    /// The panel for this aircraft, in the order a start uses it. Only fitted systems appear.
    public var panel: [SystemGroup] {
        let turbine = layout.engineKind == .turbine
        func whole(_ x: Double) -> String { String(Int(x.rounded())) }
        func tenth(_ x: Double) -> String {
            let t = Int((abs(x) * 10).rounded())
            return "\(x < 0 && t > 0 ? "-" : "")\(t / 10).\(t % 10)"
        }
        func named(_ s: String, _ i: Int) -> String { layout.engineName(i).map { "\($0) \(s.lowercased())" } ?? s }
        let order = layout.enginesLeftToRight
        var out: [SystemGroup] = []

        var electrical = SystemGroup(title: "Electrical", readouts: [
            SystemReadout(title: "Volts", value: tenth(volts), caution: isPowered && volts < 0.91 * layout.systemVolts),
            SystemReadout(title: "Amps", value: whole(amps), caution: amps < -1),
            SystemReadout(title: "Battery", value: "\(whole(batteryCharge * 100))%", caution: batteryCharge < 0.3),
        ], controls: [SystemControl(id: .battery, title: "Battery", kind: .toggle)])
        for i in order {
            electrical.controls.append(SystemControl(id: .generator(i), title: named(turbine ? "Generator" : "Alternator", i), kind: .toggle))
        }
        if layout.apu {
            electrical.readouts.append(SystemReadout(title: "APU", value: "\(whole(apuSpeed * 100))%"))
            electrical.controls.append(SystemControl(id: .apu, title: "APU", kind: .toggle))
        }
        electrical.controls.append(SystemControl(id: .avionics, title: "Avionics", kind: .toggle))
        out.append(electrical)

        var fuel = SystemGroup(title: "Fuel", readouts: [], controls: [])
        if turbine {
            fuel.readouts.append(SystemReadout(title: "Fuel", value: "\(whole(tanks[0]))%", caution: fuelIsLow))
        } else {
            fuel.readouts += [SystemReadout(title: "Left gal", value: tenth(tanks[0]), caution: tanks[0] < 0.12 * layout.tankCapacity),
                              SystemReadout(title: "Right gal", value: tenth(tanks[1]), caution: tanks[1] < 0.12 * layout.tankCapacity),
                              SystemReadout(title: "Gal/hour", value: tenth(fuelFlow))]
        }
        for i in order {
            if !layout.fuelPositions.isEmpty {
                fuel.controls.append(SystemControl(id: .fuelSelector(i), title: named("Fuel selector", i), kind: .choice(layout.fuelPositions.map(\.label))))
            }
            fuel.controls.append(SystemControl(id: .fuelPump(i), title: named("Fuel pump", i), kind: .toggle))
        }
        out.append(fuel)

        for i in order {
            let e = engines[i]
            var g = SystemGroup(title: layout.engineName(i).map { "\($0) engine" } ?? "Engine", readouts: [
                turbine ? SystemReadout(title: "Core", value: "\(whole(e.rpm))%") : SystemReadout(title: "RPM", value: whole(e.rpm / 10) + (e.rpm < 5 ? "" : "0")),
                SystemReadout(title: "Oil psi", value: whole(e.oilPressure), caution: e.running && e.oilPressure < 25),
                SystemReadout(title: "Oil °F", value: whole(e.oilTemperature)),
                SystemReadout(title: turbine ? "Exhaust °F" : "Cylinder °F", value: whole(e.headTemperature), caution: isHot(e)),
            ], controls: [])
            if let m = e.manifoldPressure { g.readouts.insert(SystemReadout(title: "Manifold inHg", value: tenth(m)), at: 1) }
            if let x = e.exhaustTemperature { g.readouts.append(SystemReadout(title: "Exhaust °F", value: whole(x / 10) + (x < 5 ? "" : "0"))) }
            if turbine {
                g.controls = [SystemControl(id: .starter(i), title: "Starter", kind: .toggle),
                              SystemControl(id: .fuelLever(i), title: "Fuel lever", kind: .choice(["Cut-off", "Run"]))]
            } else {
                g.controls = [SystemControl(id: .mixture(i), title: "Mixture", kind: .lever(low: "Cut-off", high: "Rich"))]
                if layout.propellerLever {
                    g.controls.append(SystemControl(id: .propeller(i), title: "Propeller", kind: .lever(low: layout.feathering ? "Feather" : "Low rpm", high: "High rpm")))
                }
                g.controls += [SystemControl(id: .magnetos(i), title: "Magnetos", kind: .choice(["Off", "Right", "Left", "Both"])),
                               SystemControl(id: .starter(i), title: "Starter", kind: .hold)]
                if layout.carburettor { g.controls.append(SystemControl(id: .intakeHeat(i), title: "Carb heat", kind: .toggle)) }
                if layout.cowlFlaps {
                    g.controls.append(SystemControl(id: .cowlFlaps(i), title: "Cowl flaps", kind: .lever(low: "Closed", high: "Open")))
                }
            }
            if layout.engineCount > 1 {
                g.controls.append(SystemControl(id: .throttleShare(i), title: "Throttle share", kind: .lever(low: "Idle", high: "Full")))
            }
            out.append(g)
        }

        if turbine {
            var air = SystemGroup(title: "Hydraulics and cabin", readouts: [
                SystemReadout(title: "Hydraulic psi", value: whole(hydraulicPressure), caution: isPowered && hydraulicPressure < 1_500),
                SystemReadout(title: "Cabin ft", value: whole(cabinAltitudeFt / 100) + (cabinAltitudeFt < 50 ? "" : "00"), caution: cabinIsHigh),
            ], controls: [SystemControl(id: .hydraulicPump, title: "Electric hydraulic pump", kind: .toggle),
                          SystemControl(id: .bleedAir, title: "Bleed air", kind: .toggle)])
            if layout.pressurized { air.controls.append(SystemControl(id: .cabinPressure, title: "Cabin pressure", kind: .toggle)) }
            out.append(air)
        }

        out.append(SystemGroup(title: "Lights", readouts: [], controls: [
            SystemControl(id: .beacon, title: "Beacon", kind: .toggle),
            SystemControl(id: .navLights, title: "Navigation", kind: .toggle),
            SystemControl(id: .strobes, title: "Strobes", kind: .toggle),
            SystemControl(id: .taxiLight, title: "Taxi", kind: .toggle),
            SystemControl(id: .landingLight, title: "Landing", kind: .toggle)]))

        var ice = SystemGroup(title: "Instruments and ice", readouts: [], controls: [
            SystemControl(id: .pitotHeat, title: "Pitot heat", kind: .toggle),
            SystemControl(id: .alternateStatic, title: "Alternate static", kind: .toggle)])
        if layout.vacuumPumps { ice.readouts.append(SystemReadout(title: "Suction", value: tenth(suction), caution: suction < 3.5)) }
        if turbine {
            for i in order { ice.controls.append(SystemControl(id: .intakeHeat(i), title: named("Engine anti-ice", i), kind: .toggle)) }
        }
        if layout.wingAntiIce { ice.controls.append(SystemControl(id: .wingAntiIce, title: "Wing anti-ice", kind: .toggle)) }
        out.append(ice)

        var brakes = SystemGroup(title: layout.retractableGear ? "Gear and brakes" : "Brakes", readouts: [],
                                 controls: [SystemControl(id: .parkingBrake, title: "Parking brake", kind: .toggle)])
        if layout.retractableGear {
            brakes.controls += [SystemControl(id: .gear, title: "Landing gear", kind: .choice(["Auto", "Up", "Down"])),
                                SystemControl(id: .emergencyGear, title: "Emergency gear release", kind: .toggle)]
        }
        if layout.speedbrake {
            brakes.controls.append(SystemControl(id: .speedbrake, title: "Speed brake", kind: .lever(low: "In", high: "Out")))
        }
        out.append(brakes)

        if layout.combustionHeater {
            out.append(SystemGroup(title: "Cabin", readouts: [], controls: [SystemControl(id: .cabinHeater, title: "Cabin heater", kind: .toggle)]))
        }
        out.append(SystemGroup(title: "Circuit breakers", readouts: [],
                               controls: layout.circuits.map { SystemControl(id: .breaker($0), title: $0.label, kind: .toggle) }))
        return out
    }

    // MARK: Guidance

    private var fuelIsLow: Bool { fuelTotal < 0.12 * layout.tankCapacity * Double(layout.tankCount) }
    private func isHot(_ e: EngineSystems) -> Bool { layout.engineKind == .piston && e.headTemperature > 450 }
    private var cabinIsHigh: Bool { layout.pressurized && cabinAltitudeFt > 10_000 }

    /// Things a pilot should notice, most urgent first. Empty in normal flight.
    public var cautions: [String] {
        var out: [String] = []
        for i in layout.enginesLeftToRight where !engines[i].running {
            out.append(layout.engineName(i).map { "\($0) engine stopped" } ?? "Engine stopped")
        }
        if !isPowered { out.append("No electrical power") } else if !generatorOnline { out.append("Running on battery") }
        for i in layout.enginesLeftToRight where !layout.fuelPositions.isEmpty && engines[i].running && feedingTanks(i).isEmpty {
            out.append("No fuel supply")
        }
        if fuelIsLow { out.append("Fuel low") }
        if engines.contains(where: isHot) { out.append("Engine hot") }
        if engines.contains(where: { $0.intakeIce > 0.3 }) { out.append(layout.carburettor ? "Carburettor ice" : "Engine ice") }
        if !pulledBreakers.isEmpty { out.append("Circuit breaker out") }
        if layout.vacuumPumps && suction < 3.5 && engines.contains(where: \.running) { out.append("Low suction") }
        if pitotBlocked { out.append("Airspeed blocked by ice") }
        if staticBlocked { out.append("Static port blocked by ice") }
        if cabinIsHigh { out.append("Cabin altitude high") }
        if layout.retractableGear && !gearCanMove { out.append("Landing gear has no power") }
        if parkingBrake { out.append("Parking brake set") }
        return out
    }

    /// The next thing to do to get the aircraft running, or nil when it is ready to go.
    public var nextStep: (text: String, control: SystemControlID)? {
        let turbine = layout.engineKind == .turbine
        if !battery { return ("Turn on the battery", .battery) }
        if engines.contains(where: { !$0.running }) && !beacon { return ("Turn on the beacon, so people nearby stay clear", .beacon) }
        if turbine && layout.apu && engines.allSatisfy({ !$0.running }) {
            if !apuSwitch { return ("Start the APU for power and air", .apu) }
            if apuSpeed < 0.95 { return ("Wait for the APU to reach 100%", .apu) }
            if !bleedAir { return ("Turn on bleed air for the starters", .bleedAir) }
        }
        for i in layout.enginesLeftToRight {
            let e = engines[i], which = layout.engineName(i).map { "\($0.lowercased()) " } ?? ""
            if e.running {
                if !e.upToSpeed { return ("Let the \(which)engine reach idle", .starter(i)) }
                if !e.generator { return ("Turn on the \(which)\(turbine ? "generator" : "alternator")", .generator(i)) }
                continue
            }
            if turbine {
                if !e.fuelPump && e.lineFuel < 0.9 { return ("Turn on the \(which)fuel pump", .fuelPump(i)) }
                if !e.starter { return ("Turn on the \(which)starter", .starter(i)) }
                if e.rpm < 16 { return ("Wait for the core to pass 16%", .starter(i)) }
                if !e.fuelLever { return ("Move the \(which)fuel lever to Run", .fuelLever(i)) }
                return ("Wait for the \(which)engine to light", .fuelLever(i))
            }
            if e.fuel == .off {
                let best: FuelSelector = layout.fuelPositions.contains(.both) ? .both : (layout.fuelPositions.contains(.on) ? .on : .left)
                return ("Set the \(which)fuel selector to \(best.label)", .fuelSelector(i))
            }
            if !e.fuelPump && e.lineFuel < 0.9 { return ("Turn on the \(which)fuel pump", .fuelPump(i)) }
            if e.mixture < 0.7 { return ("Push the \(which)mixture to Rich", .mixture(i)) }
            if e.magnetos != .both { return ("Set the \(which)magnetos to Both", .magnetos(i)) }
            return ("Hold the \(which)starter until the engine catches", .starter(i))
        }
        if !avionics { return ("Turn on the avionics", .avionics) }
        if turbine && !bleedAir { return ("Turn on bleed air", .bleedAir) }
        if layout.pressurized && !cabinPressure { return ("Turn on cabin pressure", .cabinPressure) }
        if parkingBrake { return ("Release the parking brake when you are ready to move", .parkingBrake) }
        return nil
    }
}
