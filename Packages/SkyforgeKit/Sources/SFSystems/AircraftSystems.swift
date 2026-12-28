// SKYFORGE — Apache-2.0
// Aircraft systems: electrical, fuel, engines, ice protection, hydraulics and cabin pressure, with the switches
// that work them. Pure value type stepped with the flight model. It decides which engines make thrust, how much,
// and what has power; the flight session applies that to the controls and the displays.
// Rates and limits are typical training values for each class of aircraft, not data from a real type.
import Foundation

public enum MagnetoSwitch: Int, Sendable, Codable, CaseIterable {
    case off, right, left, both
}

/// Circuits with a breaker of their own. Pulling one takes the power from that circuit only.
public enum Circuit: String, Sendable, Codable, CaseIterable {
    case avionics, flaps, gear, fuelPumps, starter, lights, pitotHeat, alternatorField, hydraulicPump

    public var label: String {
        switch self {
        case .avionics: "Avionics"
        case .flaps: "Flaps"
        case .gear: "Landing gear"
        case .fuelPumps: "Fuel pump"
        case .starter: "Starter"
        case .lights: "Lights"
        case .pitotHeat: "Pitot heat"
        case .alternatorField: "Alternator field"
        case .hydraulicPump: "Hydraulic pump"
        }
    }
}

public enum GearLever: Int, Sendable, Codable, CaseIterable {
    /// The simulator raises and lowers the gear by airspeed, as it always has.
    case automatic, up, down
}

/// What the systems need to know about the flight, once per step.
public struct SystemsConditions: Sendable, Equatable {
    public var throttle = 0.0
    /// Propeller speed this throttle and airspeed give an engine in good order (piston types).
    public var steadyRPM = 0.0
    public var trueAirspeed = 0.0            // m/s
    public var densityRatio = 1.0            // to sea level
    public var temperatureC = 15.0
    public var altitudeFt = 0.0
    /// Liquid water in the air (g/m^3): cloud and rain. Zero in clear air.
    public var liquidWater = 0.0
    public init(throttle: Double = 0, steadyRPM: Double = 0, trueAirspeed: Double = 0, densityRatio: Double = 1,
                temperatureC: Double = 15, altitudeFt: Double = 0, liquidWater: Double = 0) {
        func f(_ x: Double, _ fallback: Double) -> Double { x.isFinite ? x : fallback }
        self.throttle = min(1, max(0, f(throttle, 0)))
        self.steadyRPM = max(0, f(steadyRPM, 0))
        self.trueAirspeed = max(0, f(trueAirspeed, 0))
        self.densityRatio = max(0.05, f(densityRatio, 1))
        self.temperatureC = f(temperatureC, 15)
        self.altitudeFt = f(altitudeFt, 0)
        self.liquidWater = max(0, f(liquidWater, 0))
    }
}

public struct EngineSystems: Sendable, Equatable {
    // Controls
    public var magnetos = MagnetoSwitch.off
    public var starter = false
    public var mixture = 0.0                 // 0 cut-off … 1 full rich
    /// Share of the main throttle, for twins flown with uneven power.
    public var throttleShare = 1.0
    public var propeller = 1.0               // 0 low rpm (or feather) … 1 high rpm
    public var fuel = FuelSelector.off
    public var fuelPump = false
    public var generator = false             // alternator on piston types
    public var intakeHeat = false            // carburettor heat, or engine anti-ice on jets
    public var cowlFlaps = 0.0               // 0 closed … 1 open
    public var fuelLever = false             // jets: false = cut-off, true = run

    // State
    public internal(set) var running = false
    /// Broken for good: it stops and does not start again. Set by `AircraftSystems.failEngine`.
    public internal(set) var failed = false
    /// A running engine that has reached idle; jets make usable thrust only from here.
    public internal(set) var upToSpeed = false
    /// Propeller rpm, or percent of core speed for jets.
    public internal(set) var rpm = 0.0
    var lineFuel = 0.0                       // fuel between the selector and the engine, 0 … 1
    var fireTimer = 0.0
    /// Manifold pressure (inHg) and exhaust temperature (°F) from an outside engine model; nil without one.
    public internal(set) var manifoldPressure: Double?
    public internal(set) var exhaustTemperature: Double?
    var reportedFlow = 0.0                   // US gallons an hour, from an outside engine model
    public internal(set) var oilPressure = 0.0     // psi
    public internal(set) var oilTemperature = 59.0 // °F
    public internal(set) var headTemperature = 59.0 // °F, cylinder heads (piston) or exhaust (jet)
    public internal(set) var intakeIce = 0.0        // 0 … 1
}

public struct AircraftSystems: Sendable, Equatable {
    public let layout: AircraftSystemsLayout

    // Electrical
    public var battery = false {
        // The alternator needs the battery for its field, so its switch goes off with the battery's.
        didSet { if !battery && layout.engineKind == .piston { for i in engines.indices { engines[i].generator = false } } }
    }
    public var avionics = false
    public internal(set) var batteryCharge = 1.0
    public internal(set) var volts = 0.0
    /// Battery current: positive while charging.
    public internal(set) var amps = 0.0

    /// Breakers pulled out.
    public var pulledBreakers: Set<Circuit> = []

    // Lights
    public var beacon = false, navLights = false, strobes = false, taxiLight = false, landingLight = false

    // Flight instruments and ice protection
    public var pitotHeat = false
    public var alternateStatic = false
    public var wingAntiIce = false
    public internal(set) var pitotIce = 0.0, staticIce = 0.0

    // Brakes, gear and speed brake
    public var parkingBrake = false
    public var gearLever = GearLever.automatic
    public var emergencyGear = false
    public var speedbrake = 0.0

    /// Suction for the gyros (inches of mercury), on aircraft with vacuum pumps.
    public internal(set) var suction = 0.0
    public var cabinHeater = false

    // Jet systems
    public var apuSwitch = false
    public internal(set) var apuSpeed = 0.0            // 0 … 1
    public var hydraulicPump = false                   // electric standby pump
    public internal(set) var hydraulicPressure = 0.0   // psi
    public var bleedAir = false
    public var cabinPressure = false
    public internal(set) var cabinAltitudeFt = 0.0

    public internal(set) var engines: [EngineSystems]
    /// Fuel left per tank: left then right (gallons), or one tank in percent for jets.
    public internal(set) var tanks: [Double]
    /// Fuel flow of all engines (US gallons an hour, or percent an hour for jets).
    public internal(set) var fuelFlow = 0.0

    /// Everything off, tanks full, parking brake set.
    public init(coldAndDark layout: AircraftSystemsLayout) {
        self.layout = layout
        engines = Array(repeating: EngineSystems(), count: layout.engineCount)
        tanks = Array(repeating: layout.tankCapacity, count: layout.tankCount)
        parkingBrake = true
    }

    /// Engines running and switches set for flight.
    public init(ready layout: AircraftSystemsLayout) {
        self.init(coldAndDark: layout)
        parkingBrake = false
        battery = true; avionics = true
        beacon = true; navLights = true; strobes = true
        bleedAir = layout.engineKind == .turbine
        cabinPressure = layout.pressurized
        volts = layout.systemVolts
        suction = layout.vacuumPumps ? 5 : 0
        hydraulicPressure = layout.hydraulics ? Self.fullHydraulicPressure : 0
        for i in engines.indices {
            var e = EngineSystems()
            e.magnetos = .both; e.mixture = 1; e.generator = true; e.fuelLever = true
            e.fuel = layout.fuelPositions.contains(.both) ? .both : (layout.fuelPositions.contains(.on) ? .on : .left)
            e.running = true; e.upToSpeed = true; e.lineFuel = 1
            e.rpm = layout.engineKind == .turbine ? Self.idleN2 : 900
            e.oilPressure = 60; e.oilTemperature = 180; e.headTemperature = layout.engineKind == .turbine ? 900 : 330
            engines[i] = e
        }
    }

    static let fullHydraulicPressure = 3_000.0
    static let idleN2 = 60.0

    // MARK: What works right now

    /// Generators turning fast enough with their switch on, including the APU's.
    public var generatorOnline: Bool {
        if apuSpeed > 0.95 { return true }
        let turbine = layout.engineKind == .turbine
        if pulledBreakers.contains(.alternatorField) { return false }
        return engines.contains { $0.generator && $0.running && (turbine ? $0.rpm > 50 : battery && $0.rpm > 700) }
    }
    public var isPowered: Bool { generatorOnline || (battery && batteryCharge > 0) }
    /// Whether a circuit has power: the bus is live and its breaker is in.
    public func isPowered(_ circuit: Circuit) -> Bool { isPowered && !pulledBreakers.contains(circuit) }
    /// The flight display and radios.
    public var avionicsPowered: Bool { avionics && isPowered(.avionics) }
    public var flapsAvailable: Bool { layout.manualFlaps || isPowered(.flaps) && (!layout.hydraulics || hydraulicPressure > 1_500) }
    private var gearMotorAvailable: Bool { isPowered(.gear) && (!layout.hydraulics || hydraulicPressure > 1_500) }
    /// Gyro instruments have what they need to spin.
    public var gyrosAvailable: Bool { layout.vacuumPumps ? suction > 3.5 : avionicsPowered }
    public func lightIsLit(_ switchOn: Bool) -> Bool { switchOn && isPowered(.lights) }
    /// Bleed air for jet starts, wing anti-ice and the cabin.
    public var bleedAvailable: Bool { bleedAir && (apuSpeed > 0.95 || engines.contains { $0.running && $0.upToSpeed }) }
    public var wingAntiIceWorking: Bool { wingAntiIce && bleedAvailable }
    public var pitotBlocked: Bool { pitotIce >= 1 }
    public var staticBlocked: Bool { staticIce >= 1 && !alternateStatic }
    public var fuelTotal: Double { tanks.reduce(0, +) }

    /// Bit i set = engine i makes no thrust.
    public var failureMask: Int { mask { !($0.running && $0.upToSpeed) } }
    /// Bit i set = engine i is stopped with its propeller feathered, so it adds almost no drag.
    public var featherMask: Int { layout.feathering ? mask { !$0.running && $0.propeller < 0.05 } : 0 }
    private func mask(_ test: (EngineSystems) -> Bool) -> Int {
        engines.enumerated().reduce(0) { $0 | (test($1.element) ? 1 << $1.offset : 0) }
    }

    /// Share of the throttle's power each engine makes, from its settings. All 1 with everything set for flight.
    public internal(set) var enginePower = SIMD8<Double>(repeating: 1)

    /// Where the landing gear should go, or nil to leave it to the automatic gear.
    public func gearCommandDown(onGround: Bool) -> Bool? {
        guard layout.retractableGear else { return nil }
        if emergencyGear { return true }
        switch gearLever {
        case .automatic: return nil
        case .down: return true
        case .up: return onGround          // the squat switch holds it down on the ground
        }
    }
    /// Gear motors or hydraulics have what they need. The emergency release drops the gear without them.
    public var gearCanMove: Bool { emergencyGear || gearMotorAvailable }

    /// Engine speed for the sound and the propeller while an engine is starting or stopped; nil when all run normally.
    public var transientEngineSpeed: Double? {
        guard engines.allSatisfy({ !($0.running && $0.upToSpeed) }) else { return nil }
        return engines.map(\.rpm).max()
    }
    /// The same speed as a share of idle, 0 … 1.
    public var engineStartShare: Double? {
        transientEngineSpeed.map { min(1, $0 / (layout.engineKind == .turbine ? Self.idleN2 : 700)) }
    }

    // MARK: Outside engine model

    /// Fuel, spark and mixture are there for engine `i` to burn, once it turns.
    public func canFire(_ i: Int, _ c: SystemsConditions) -> Bool {
        guard engines.indices.contains(i) else { return false }
        let e = engines[i]
        if e.failed { return false }
        if layout.engineKind == .turbine { return e.fuelLever && e.lineFuel > 0 }
        return e.magnetos != .off && Self.mixtureStrength(e, c) > Self.leanestMixture && e.intakeIce < 0.95 && e.lineFuel > 0
    }

    /// Stops engine `i` for the rest of the flight. The propeller keeps windmilling in the air.
    public mutating func failEngine(_ i: Int) {
        if engines.indices.contains(i) { engines[i].failed = true }
    }

    /// The starter of engine `i` is held and has the power (or air) to turn it.
    public func starterTurning(_ i: Int) -> Bool {
        guard engines.indices.contains(i), engines[i].starter, !engines[i].running, isPowered(.starter) else { return false }
        return layout.apu ? bleedAvailable : batteryCharge > 0.05
    }

    /// Numbers from an outside engine model, once per step. Tanks, alternators, suction and the panel follow them.
    public mutating func report(engine i: Int, rpm: Double, running: Bool, oilPressurePSI: Double, oilTemperatureF: Double,
                                headTemperatureF: Double, fuelFlowGPH: Double, manifoldInHg: Double? = nil, exhaustF: Double? = nil) {
        guard layout.externalPowerplant, engines.indices.contains(i),
              [rpm, oilPressurePSI, oilTemperatureF, headTemperatureF, fuelFlowGPH].allSatisfy(\.isFinite) else { return }
        engines[i].rpm = max(0, rpm)
        engines[i].running = running
        engines[i].upToSpeed = running
        if running { engines[i].starter = false }
        engines[i].oilPressure = max(0, oilPressurePSI)
        engines[i].oilTemperature = oilTemperatureF
        engines[i].headTemperature = headTemperatureF
        engines[i].reportedFlow = max(0, fuelFlowGPH)
        engines[i].manifoldPressure = manifoldInHg.flatMap { $0.isFinite ? $0 : nil }
        engines[i].exhaustTemperature = exhaustF.flatMap { $0.isFinite ? $0 : nil }
    }

    // MARK: Step

    public mutating func update(_ c: SystemsConditions, dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        let dt = min(dt, 0.5)
        fuelFlow = 0
        for i in engines.indices { stepEngine(i, c, dt) }
        if layout.combustionHeater && cabinHeater && isPowered && tanks[0] > 0 {
            tanks[0] = max(0, tanks[0] - 0.5 * dt / 3_600)
        }
        if layout.vacuumPumps {
            let fastest = engines.map(\.rpm).max() ?? 0
            suction = Self.approach(suction, 5 * min(1, fastest / 1_000), tau: 1, dt: dt)
        }
        stepElectrical(dt)
        stepIce(c, dt)
        if layout.engineKind == .turbine { stepJetSystems(c, dt) }
    }

    static func approach(_ x: Double, _ target: Double, tau: Double, dt: Double) -> Double {
        x + (target - x) * dt / (tau + dt)
    }

    /// Mixture strength for the air the engine breathes: 1 is full rich at sea level, and thin air makes it richer.
    static func mixtureStrength(_ e: EngineSystems, _ c: SystemsConditions) -> Double {
        e.mixture / c.densityRatio * (e.intakeHeat ? 1.05 : 1)
    }
    static let leanestMixture = 0.45

    func enginePower(_ e: EngineSystems, _ c: SystemsConditions) -> Double {
        if layout.engineKind == .turbine {
            return (1 - 0.3 * e.intakeIce) * (e.intakeHeat ? 0.97 : 1)
        }
        let strength = Self.mixtureStrength(e, c)
        var p = min(1, max(0, (strength - Self.leanestMixture) / 0.25))      // best power from 0.7
        if e.magnetos == .left || e.magnetos == .right { p *= 0.86 }         // one plug a cylinder: the magneto check drop
        if e.intakeHeat { p *= 0.88 }                                        // hot air is thinner
        p *= 1 - 0.7 * e.intakeIce
        if layout.propellerLever { p *= 0.82 + 0.18 * min(1, max(0, e.propeller)) }
        return p
    }

    /// Fuel source of engine `i`: the tanks it draws from that still hold fuel.
    func feedingTanks(_ i: Int) -> [Int] {
        if layout.engineKind == .turbine { return engines[i].fuelLever && tanks[0] > 0 ? [0] : [] }
        let own = i % 2 == 1 ? 0 : 1             // odd engines are on the left
        let wanted: [Int]
        switch engines[i].fuel {
        case .off: wanted = []
        case .left: wanted = [0]
        case .right: wanted = [1]
        case .both: wanted = [0, 1]
        case .on: wanted = [own]
        case .crossfeed: wanted = [1 - own]
        }
        return wanted.filter { tanks[$0] > 0 }
    }

    private mutating func stepEngine(_ i: Int, _ c: SystemsConditions, _ dt: Double) {
        let turbine = layout.engineKind == .turbine
        var e = engines[i]
        var c = c
        c.throttle *= e.throttleShare
        let sources = feedingTanks(i)

        // Fuel reaches the engine from the electric pump, its own pump once it turns, or gravity.
        if !sources.isEmpty {
            let pump = e.fuelPump && isPowered(.fuelPumps) ? 0.6 : 0
            let ownPump = e.rpm > (turbine ? 10 : 100) ? 0.35 : 0
            e.lineFuel += max(pump, ownPump, layout.gravityFeed ? 0.08 : 0) * dt
        }
        if e.running { e.lineFuel -= 0.125 * dt }        // what is left in the lines lasts about 8 seconds
        e.lineFuel = min(1, max(0, e.lineFuel))

        let external = layout.externalPowerplant
        if turbine {
            stepTurbine(&e, i, c, dt)
        } else if !external {
            stepPiston(&e, i, c, dt)
        }

        // Fuel burned.
        if e.running {
            let flow: Double
            if external {
                flow = e.reportedFlow
            } else if turbine {
                let reheat = c.throttle > 0.8 ? 1 + 5 * (c.throttle - 0.8) : 1
                flow = (0.15 + 0.85 * c.throttle) * reheat * 40 / Double(layout.engineCount)     // percent an hour
            } else {
                flow = layout.ratedPowerKW / Double(layout.engineCount) * 0.1 * max(0.08, c.throttle) * max(0.4, e.mixture)
            }
            fuelFlow += flow
            for t in sources { tanks[t] = max(0, tanks[t] - flow * dt / 3_600 / Double(sources.count)) }
        }

        if external {
            engines[i] = e
            return
        }
        // Oil and temperatures.
        let turning = turbine ? e.rpm / 50 : e.rpm / 900
        e.oilPressure = Self.approach(e.oilPressure, 60 * min(1, turning), tau: 1.5, dt: dt)
        let airF = c.temperatureC * 9 / 5 + 32
        e.oilTemperature = Self.approach(e.oilTemperature, e.running ? 180 : airF, tau: e.running ? 150 : 900, dt: dt)
        let hot: Double
        if turbine {
            hot = e.running ? 850 + 650 * c.throttle : airF
        } else {
            // Leaning and slow climbs run hotter; open cowl flaps and airspeed cool.
            let lean = max(0, 1 - Self.mixtureStrength(e, c)) * 60
            let cooling = min(60, c.trueAirspeed) * 1.2 + (layout.cowlFlaps ? 70 * e.cowlFlaps : 35)
            hot = e.running ? 270 + airF * 0.4 + 230 * c.throttle + lean - cooling : airF
        }
        e.headTemperature = Self.approach(e.headTemperature, hot, tau: turbine ? 3 : (e.running ? 60 : 400), dt: dt)
        engines[i] = e
        enginePower[i] = enginePower(e, c) * e.throttleShare
    }

    private func stepPiston(_ e: inout EngineSystems, _ i: Int, _ c: SystemsConditions, _ dt: Double) {
        let canBurn = canFire(i, c)
        if e.running && !(canBurn && e.lineFuel > 0) { e.running = false; e.upToSpeed = false }

        if e.running {
            var target = c.steadyRPM * pow(max(0.05, enginePower(e, c) * e.throttleShare), 1.0 / 3)
            if layout.propellerLever { target = min(target, layout.maxRPM * (0.7 + 0.3 * e.propeller)) }
            if e.upToSpeed {
                // Settled: the propeller's mass makes it gain speed quickly and lose it a little more slowly.
                e.rpm = Self.approach(e.rpm, target, tau: target > e.rpm ? 0.25 : 0.45, dt: dt)
            } else {
                e.rpm = Self.approach(e.rpm, target, tau: 0.5, dt: dt)
                if abs(e.rpm - target) < 40 || e.rpm > 600 { e.upToSpeed = true }
            }
            e.starter = false
            return
        }
        let cranking = starterTurning(i)
        let feathered = layout.feathering && e.propeller < 0.05
        let windmill = c.trueAirspeed > 25 && !feathered ? c.trueAirspeed / (1.1 * layout.propDiameter) * 60 : 0
        let target = max(cranking ? 220 : 0, windmill)
        e.rpm = Self.approach(e.rpm, target, tau: target > e.rpm ? 0.25 : 0.9, dt: dt)
        if e.rpm < 1 && target == 0 { e.rpm = 0 }
        // It fires after a few blades with fuel and a spark.
        if canBurn && e.lineFuel > 0.3 && e.rpm > 120 { e.fireTimer += dt } else { e.fireTimer = 0 }
        if e.fireTimer > 0.7 { e.running = true; e.fireTimer = 0; e.starter = false }
    }

    private func stepTurbine(_ e: inout EngineSystems, _ i: Int, _ c: SystemsConditions, _ dt: Double) {
        if e.running && !(canFire(i, c) && e.lineFuel > 0) { e.running = false; e.upToSpeed = false }
        if e.running {
            if e.upToSpeed {
                e.rpm = Self.approach(e.rpm, Self.idleN2 + (100 - Self.idleN2) * c.throttle, tau: 0.6, dt: dt)
            } else {
                e.rpm = Self.approach(e.rpm, Self.idleN2 + 2, tau: 6, dt: dt)
                if e.rpm > 45 { e.starter = false }                      // starter cut-out
                if e.rpm > Self.idleN2 - 3 { e.upToSpeed = true }
            }
            return
        }
        // The airliner's starters run on bleed air; the others are electric.
        let cranking = starterTurning(i)
        let windmill = min(30, c.trueAirspeed / 200 * 30)
        e.rpm = Self.approach(e.rpm, max(cranking ? 26 : 0, windmill), tau: cranking ? 5 : 4, dt: dt)
        if e.rpm < 0.1 && !cranking { e.rpm = 0 }
        if e.fuelLever && e.lineFuel > 0.2 && e.rpm > 15 { e.fireTimer += dt } else { e.fireTimer = 0 }
        if e.fireTimer > 1 { e.running = true; e.fireTimer = 0 }
    }

    /// Amps drawn by everything that is on, without the starters.
    var electricalLoad: Double {
        var a = 1.0
        func draw(_ on: Bool, _ amps: Double, _ circuit: Circuit) { if on && !pulledBreakers.contains(circuit) { a += amps } }
        draw(avionics, 12, .avionics)
        draw(beacon, 1.5, .lights); draw(navLights, 2, .lights); draw(strobes, 3, .lights)
        draw(taxiLight, 4, .lights); draw(landingLight, 6, .lights)
        draw(pitotHeat, 9, .pitotHeat)
        draw(hydraulicPump, 40, .hydraulicPump)
        for e in engines { draw(e.fuelPump, 4, .fuelPumps) }
        if layout.systemVolts < 20 { a *= 2 }          // the same power takes twice the current at half the volts
        return a
    }

    private mutating func stepElectrical(_ dt: Double) {
        guard isPowered else { volts = 0; amps = 0; return }
        if generatorOnline {
            volts = layout.systemVolts
            amps = battery ? min(20, (1 - batteryCharge) * 60) : 0
        } else {
            let cranking = layout.apu ? 0 : engines.indices.filter { starterTurning($0) }.count
            let load = electricalLoad + 180 * Double(cranking) + (apuSwitch && apuSpeed < 0.95 ? 60 : 0)
            amps = -load
            volts = (23 + 2.2 * batteryCharge - 0.02 * load) * layout.systemVolts / 28
        }
        batteryCharge = min(1, max(0, batteryCharge + amps * dt / 3_600 / layout.batteryAmpHours))
        if batteryCharge == 0 && !generatorOnline { volts = 0; amps = 0 }
    }

    private mutating func stepIce(_ c: SystemsConditions, _ dt: Double) {
        let wet = min(1, c.liquidWater / 0.2)
        let freezing = c.temperatureC < 0 && wet > 0
        let heated = pitotHeat && isPowered(.pitotHeat)
        func step(_ x: Double, growing: Bool, seconds: Double, clearing: Bool) -> Double {
            min(1, max(0, x + (growing ? wet * dt / seconds : (clearing ? -dt / 20 : 0))))
        }
        pitotIce = step(pitotIce, growing: freezing && !heated, seconds: 60, clearing: heated || c.temperatureC > 2)
        staticIce = step(staticIce, growing: freezing && !heated, seconds: 180, clearing: heated || c.temperatureC > 2)
        for i in engines.indices {
            let e = engines[i]
            // Carburettors ice well above freezing, worst at low power; jet inlets only below it.
            let canIce = layout.engineKind == .turbine ? freezing : (layout.carburettor && wet > 0 && (-10...21).contains(c.temperatureC))
            let seconds = layout.engineKind == .turbine ? 240 : 120 + 240 * c.throttle
            engines[i].intakeIce = step(e.intakeIce, growing: canIce && e.running && !e.intakeHeat, seconds: seconds,
                                        clearing: e.intakeHeat || !canIce)
        }
    }

    private mutating func stepJetSystems(_ c: SystemsConditions, _ dt: Double) {
        let apuRuns = layout.apu && apuSwitch && tanks[0] > 0 && (apuSpeed > 0.95 || isPowered)
        apuSpeed = min(1, max(0, apuSpeed + (apuRuns ? dt / 20 : -dt / 15)))
        let pump = engines.contains { $0.running && $0.upToSpeed } || (hydraulicPump && isPowered(.hydraulicPump))
        hydraulicPressure = Self.approach(hydraulicPressure, pump ? Self.fullHydraulicPressure : 0, tau: pump ? 1 : 12, dt: dt)
        // Cabin: 8,000 ft at 41,000 ft while pressurised, leaking toward the outside air when not.
        let holding = cabinPressure && bleedAvailable
        let target = holding ? c.altitudeFt * 8.0 / 41 : c.altitudeFt
        let rate = (holding ? 1_000.0 : 4_000.0) / 60 * dt
        cabinAltitudeFt += min(rate, max(-rate, target - cabinAltitudeFt))
    }

    /// Sets the cabin to the starting altitude, so a flight does not begin with the cabin climbing from sea level.
    public mutating func settle(altitudeFt: Double) {
        cabinAltitudeFt = cabinPressure && bleedAvailable ? altitudeFt * 8 / 41 : altitudeFt
    }
}
