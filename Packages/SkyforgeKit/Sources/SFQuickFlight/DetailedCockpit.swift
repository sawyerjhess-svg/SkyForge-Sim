// SKYFORGE — Apache-2.0
// Joins a detailed aircraft model to the flight: the pilot's view, what a tap hits, the pose of the moving parts and the
// contents of the live displays. Pure Swift, so the app, the web preview and the tests share it.
import Foundation
import SFFlightModel
import SFInput
import SFInstruments
import SFPreview
import SFSystems

/// Where the pilot's eye is and how it looks out.
public struct CockpitView: Sendable, Equatable {
    public var eye: SIMD3<Double>
    public var lookDown: Double
    public var verticalFOVDegrees: Double
    public init(eye: SIMD3<Double>, lookDown: Double, verticalFOVDegrees: Double) {
        self.eye = eye; self.lookDown = lookDown; self.verticalFOVDegrees = verticalFOVDegrees
    }
    /// The simple cockpit that aircraft without a detailed model share.
    public static let standard = CockpitView(eye: Cockpit.eye, lookDown: Cockpit.lookDown, verticalFOVDegrees: Cockpit.verticalFOVDegrees)
    public init(_ m: AircraftModel) { self.init(eye: m.eye, lookDown: m.lookDown, verticalFOVDegrees: m.verticalFOVDegrees) }

    /// Ray in body axes through a point of the view; x and y run from -1 to 1, right and up from the centre.
    public func ray(x: Double, y: Double, aspect: Double, look: HeadLook) -> SIMD3<Double> {
        let t = tan(verticalFOVDegrees * .pi / 360), a = Cockpit.axes(look, lookDown: lookDown)
        let r = a.forward + a.right * (x * t * aspect) + a.up * (y * t)
        return r / (r * r).sum().squareRoot()
    }
}

/// What the pilot touches in a detailed cockpit.
public struct CockpitTouchMap: Sendable {
    public enum Hit: Sendable, Equatable { case control(String), screen(String) }
    struct Target: Sendable { var id: String, centre: SIMD3<Double>, radius: Double }
    var targets: [Target] = []
    var screens: [CockpitScreen] = []

    public init(_ m: AircraftModel) {
        screens = m.screens
        for p in m.cabinParts {
            guard let id = p.control, let f = p.mesh.positions.first else { continue }
            var lo = f, hi = f
            for v in p.mesh.positions {
                lo = SIMD3(min(lo.x, v.x), min(lo.y, v.y), min(lo.z, v.z)); hi = SIMD3(max(hi.x, v.x), max(hi.y, v.y), max(hi.z, v.z))
            }
            let c = (lo + hi) / 2, half = (hi - lo) / 2
            targets.append(Target(id: id, centre: SIMD3(Double(c.x), Double(c.y), Double(c.z)), radius: Double(max(half.y, half.z))))
        }
    }

    /// The control or display along `ray` from `eye`. A control wins within `slack` (rad) of its edge, so that small
    /// switches can be hit with a finger.
    public func hit(eye: SIMD3<Double>, ray: SIMD3<Double>, slack: Double = 0.012) -> Hit? {
        var best: (String, Double)?
        for t in targets {
            let d = t.centre - eye, l = (d * d).sum().squareRoot(), along = (d * ray).sum()
            guard along > 0.05, l > 0.05 else { continue }
            let off = acos(min(1, along / l)) - atan(t.radius / l)
            // Measured from the middle once inside, so the nearest of two neighbours wins.
            if off < slack, off + atan(t.radius / l) < best?.1 ?? .infinity { best = (t.id, off + atan(t.radius / l)) }
        }
        if let best { return .control(best.0) }
        for s in screens where s.corners.count == 4 {
            let c = s.corners, u = c[1] - c[0], v = c[3] - c[0]
            let n = SIMD3(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x)
            let closing = (ray * n).sum()
            guard abs(closing) > 1e-9 else { continue }
            let distance = ((c[0] - eye) * n).sum() / closing
            guard distance > 0 else { continue }
            let p = eye + ray * distance - c[0]
            let a = (p * u).sum() / (u * u).sum(), b = (p * v).sum() / (v * v).sum()
            if (0...1).contains(a), (0...1).contains(b) { return .screen(s.id) }
        }
        return nil
    }
}

/// Contents of the displays named in a detailed cockpit.
public enum CockpitDisplays {
    /// The display `id` as vectors. Ids are "pfd", "mfd" and "standby", or a round instrument by its name in
    /// `PanelInstrument`; an unknown id is a dark screen.
    public static func draw(_ id: String, data: InstrumentData, readings: DisplayReadings, title: String = "") -> DrawList {
        switch id {
        case "pfd":
            guard data.displayPowered else { return dark(1_000, 750) }
            return PFD.draw(data, options: PFDOptions(title: title), width: 1_000, height: 750)
        case "mfd": return MultiFunctionDisplay.draw(data, readings, rangeNM: range(readings))
        case "standby": return StandbyInstrument.draw(data)
        default:
            if let i = PanelInstrument(rawValue: id) { return CockpitPanel.draw(i, data) }
            return dark(400, 400)
        }
    }
    static func dark(_ w: Double, _ h: Double) -> DrawList {
        var b = DrawBuilder(width: w, height: h)
        b.rect(0, 0, w, h, RGBA(hex: 0x050607))
        return b.list
    }
    /// The smallest map range that keeps the departure runway on the map.
    static func range(_ r: DisplayReadings) -> Double {
        guard let (a, b) = r.runway else { return 5 }
        let e = (a.x + b.x) / 2 - r.position.x, n = (a.y + b.y) / 2 - r.position.y, nm = (e * e + n * n).squareRoot() / 1_852
        return [2.5, 5, 10, 20, 40].first { nm < $0 * 0.92 } ?? 40
    }
    public static func title(_ id: String) -> String {
        switch id {
        case "pfd": "Flight display"
        case "mfd": "Engine and map display"
        case "standby": "Standby instrument"
        default: PanelInstrument(rawValue: id)?.title ?? "Instrument"
        }
    }
}

extension QuickFlightSession {
    /// What a tap on a control of the detailed cockpit does (`AircraftSystems.tapped`).
    public func cockpitTap(_ control: String) -> (id: SystemControlID, value: Double)? {
        if aircraft.id == Seminole.id || aircraft.id == SF260.id, let t = SeminoleModel.tapped(control, self) { return t }
        return systems.tapped(control)
    }

    /// Engine, fuel, electrical and map values for the multi-function display.
    public var displayReadings: DisplayReadings {
        var r = DisplayReadings()
        r.engines = systems.engines.map { e in
            var x = EngineReadings()
            x.rpm = e.rpm; x.oilPressurePSI = e.oilPressure; x.oilTemperatureF = e.oilTemperature; x.headTemperatureF = e.headTemperature
            x.fuelFlowGPH = systems.fuelFlow / Double(max(1, systems.engines.filter(\.running).count)) * (e.running ? 1 : 0)
            return x
        }
        r.fuel = systems.tanks; r.fuelCapacity = systems.layout.tankCapacity
        r.volts = systems.volts; r.amps = systems.amps
        r.suction = systems.layout.vacuumPumps ? systems.suction : nil
        r.time = time
        let v = state.velocityNED, p = positionENU
        r.position = Point2(p.x, p.y)
        r.trackDeg = atan2(v.y, v.x) * 180 / .pi
        if r.trackDeg < 0 { r.trackDeg += 360 }
        let a = world.runwayThreshold, b = a + world.runwayDirection * world.runwayLengthMetres
        r.runway = (Point2(a.x, a.y), Point2(b.x, b.y))
        let w = environment.windNED
        r.windKt = (w.x * w.x + w.y * w.y).squareRoot() / 0.514444
        r.windFromDeg = atan2(-w.y, -w.x) * 180 / .pi
        if r.windFromDeg < 0 { r.windFromDeg += 360 }
        r.alerts = systems.cautions
        return r
    }

    /// The live contents of a display of this aircraft's detailed cockpit.
    public func cockpitDisplay(_ id: String, title: String = "") -> DrawList {
        if aircraft.id == Seminole.id, let screen = SeminolePanel.Screen(rawValue: id) { return SeminolePanel.draw(screen, data) }
        if aircraft.id == SF260.id, let screen = SF260Panel.Screen(rawValue: id) { return SF260Panel.draw(screen, data) }
        return CockpitDisplays.draw(id, data: data, readings: displayReadings, title: title)
    }

    /// The landing gear is on its way up or down.
    public var gearMoving: Bool { aircraft.retractableGear && inputs.gear > 0.001 && inputs.gear < 0.999 }

    /// Compression of each gear leg (m), from its unloaded wheel position and the ground below it.
    public var gearCompression: [Double] {
        let c = bodyToENUColumns, p = positionENU
        return aircraft.gear.map { leg in
            let q = p + c.0 * leg.position.x + c.1 * leg.position.y + c.2 * leg.position.z
            return min(0.35, max(0, world.height(q.x, q.y) - q.z))
        }
    }

    /// Moves the parts of a detailed model with the flight: control surfaces, yokes, levers, switches, wheels, propellers.
    public func animate(_ rig: inout RigAnimator, dt: Double) {
        let s = systems
        for i in s.engines.indices {
            rig.targets[.switch("key.\(i)")] = s.keyPosition(i)
            for id in [SystemControlID.generator(i), .fuelSelector(i), .fuelPump(i), .magnetos(i), .starter(i), .intakeHeat(i)] { rig.targets[.switch(id.name)] = s.value(id) }
            rig.targets[.cowlFlap(i)] = s.engines[i].cowlFlaps
        }
        for id in [SystemControlID.battery, .avionics, .beacon, .navLights, .strobes, .taxiLight, .landingLight, .pitotHeat, .alternateStatic, .cabinHeater] {
            rig.targets[.switch(id.name)] = s.value(id)
        }
        for c in Circuit.allCases { rig.targets[.switch("breaker.\(c.rawValue)")] = s.value(.breaker(c)) }
        rig.targets[.parkingBrake] = s.parkingBrake ? 1 : 0
        rig.targets[.gearLever] = inputs.gear >= 0.5 ? 1 : 0
        if aircraft.id == Seminole.id { rig.targets.merge(SeminoleModel.targets(self)) { _, own in own } }
        if aircraft.id == SF260.id { rig.targets.merge(SF260Model.targets(self)) { _, own in own } }
        let engines = !rigEngines.isEmpty ? rigEngines : s.engines.map { e in
            RigAnimator.Engine(rpm: e.rpm, bladePitch: s.layout.feathering ? max(0, 1 - e.propeller * 8) : 0,
                               throttle: inputs.throttle * e.throttleShare, mixture: e.mixture, propLever: e.propeller)
        }
        let v = state.velocityNED
        rig.update(dt: dt, inputs: inputs, config: aircraft, engines: engines, flapTravel: flapPosition, groundSpeed: (v.x * v.x + v.y * v.y).squareRoot(),
                   onGround: lastOutputs?.weightOnWheels ?? false, compression: gearCompression, trim: elevatorTrim)
        // The magnetic compass is a wet one: it follows late.
        let h = data.headingDeg * .pi / 180, from = rig.pose[.needle("compass")]
        let d = (h - from).remainder(dividingBy: 2 * .pi)
        rig.targets[.needle("compass")] = nil
        rig.setNeedle("compass", from + d * (dt > 0 ? 1 - exp(-min(dt, 0.25) / 0.5) : 1))
    }
}
