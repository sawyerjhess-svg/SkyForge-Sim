// SKYFORGE — Apache-2.0
// Moving parts of an aircraft model: a part hinges or slides on one or more joints, each driven by a named
// channel (an aileron angle, a propeller's spin, a switch position). Pure maths shared by the Metal renderer,
// the web preview exporter and the tests. Body axes: x forward, y right, z down, metres and radians.
import Foundation

/// A named value that drives moving parts. Aircraft can add their own with `RigChannel("…")`.
public struct RigChannel: Hashable, Sendable, Codable, ExpressibleByStringLiteral {
    public var name: String
    public init(_ name: String) { self.name = name }
    public init(stringLiteral value: String) { name = value }
    public init(from decoder: Decoder) throws { name = try decoder.singleValueContainer().decode(String.self) }
    public func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(name) }

    // Control surfaces: radians, positive = trailing edge down (ailerons, elevator, flaps, tab) or right (rudder).
    public static let leftAileron: RigChannel = "surface.aileron.left"
    public static let rightAileron: RigChannel = "surface.aileron.right"
    public static let elevator: RigChannel = "surface.elevator"
    public static let rudder: RigChannel = "surface.rudder"
    public static let flap: RigChannel = "surface.flap"
    /// Elevator trim, −1 (nose down) … +1 (nose up).
    public static let trim: RigChannel = "surface.trim"

    // Pilot controls, −1 … 1.
    /// Yoke fore and aft (+1 = pulled back) and rotation (+1 = right).
    public static let yokePitch: RigChannel = "control.yoke.pitch"
    public static let yokeRoll: RigChannel = "control.yoke.roll"
    /// Rudder pedals: +1 = right pedal forward. Toe brakes: 0 … 1.
    public static let pedals: RigChannel = "control.pedals"
    public static let brakes: RigChannel = "control.brakes"
    /// Flap lever position, 0 … 1 of full travel.
    public static let flapLever: RigChannel = "control.flaps"
    public static let parkingBrake: RigChannel = "control.parkingBrake"
    public static let gearLever: RigChannel = "control.gear"
    public static let stick: RigChannel = "control.stick"

    /// Steering of the nose wheel (radians, + right) and gear travel (0 up … 1 down).
    public static let noseSteer: RigChannel = "gear.steer"
    public static let gear: RigChannel = "gear.position"
    /// Oleo or spring compression of leg `i` (metres, + = compressed), in the order of `AircraftConfig.gear`.
    public static func strut(_ i: Int) -> RigChannel { RigChannel("gear.strut.\(i)") }
    /// Rolling angle of the wheels (radians).
    public static let wheelSpin: RigChannel = "gear.wheels"

    // Per engine; engine 0 is the right-most, as in `PropulsionConfig`.
    /// Propeller angle (radians), blade pitch (0 fine … 1 feathered) and blur (0 = blades visible … 1 = a disc).
    public static func propeller(_ i: Int) -> RigChannel { RigChannel("engine.\(i).propeller") }
    public static func bladePitch(_ i: Int) -> RigChannel { RigChannel("engine.\(i).bladePitch") }
    public static func propellerBlur(_ i: Int) -> RigChannel { RigChannel("engine.\(i).blur") }
    /// Propeller speed as a share of the engine's top speed, and the angle at which the blurred blades are drawn.
    /// A real propeller turns too far between two frames for the eye to follow, so the blurred ones go round at a
    /// slower speed that still rises and falls with the engine.
    public static func propellerSpeed(_ i: Int) -> RigChannel { RigChannel("engine.\(i).speed") }
    public static func propellerFan(_ i: Int) -> RigChannel { RigChannel("engine.\(i).fan") }
    /// Engine levers, 0 … 1 (forward or pushed in = 1).
    public static func throttle(_ i: Int) -> RigChannel { RigChannel("engine.\(i).throttle") }
    public static func mixture(_ i: Int) -> RigChannel { RigChannel("engine.\(i).mixture") }
    public static func propLever(_ i: Int) -> RigChannel { RigChannel("engine.\(i).propLever") }
    public static func cowlFlap(_ i: Int) -> RigChannel { RigChannel("engine.\(i).cowlFlap") }

    /// A cockpit switch, knob or selector by its id, 0 (off) … 1 (on) or a position number.
    public static func `switch`(_ id: String) -> RigChannel { RigChannel("switch.\(id)") }
    /// An instrument needle or drum by its id.
    public static func needle(_ id: String) -> RigChannel { RigChannel("needle.\(id)") }
}

/// Channel values for one frame. A channel that is not set reads 0, the modelled rest position.
public struct RigPose: Sendable, Equatable {
    public var values: [RigChannel: Double] = [:]
    public init(_ values: [RigChannel: Double] = [:]) { self.values = values }
    public subscript(_ c: RigChannel) -> Double {
        get { let v = values[c] ?? 0; return v.isFinite ? v : 0 }
        set { values[c] = newValue }
    }
}

/// Rigid transform: p' = columns · p + translation.
public struct RigTransform: Sendable, Equatable {
    public var x = SIMD3<Double>(1, 0, 0), y = SIMD3<Double>(0, 1, 0), z = SIMD3<Double>(0, 0, 1)
    public var translation = SIMD3<Double>.zero
    public init() {}
    public static let identity = RigTransform()

    public func direction(_ d: SIMD3<Double>) -> SIMD3<Double> { x * d.x + y * d.y + z * d.z }
    public func apply(_ p: SIMD3<Double>) -> SIMD3<Double> { direction(p) + translation }

    /// self ∘ first (`first` is applied to the point first).
    public func after(_ first: RigTransform) -> RigTransform {
        var r = RigTransform()
        r.x = direction(first.x); r.y = direction(first.y); r.z = direction(first.z)
        r.translation = apply(first.translation)
        return r
    }

    public static func slide(_ d: SIMD3<Double>) -> RigTransform { var r = RigTransform(); r.translation = d; return r }

    /// Right-handed rotation by `angle` about the unit `axis` through `pivot`.
    public static func rotate(_ angle: Double, axis a: SIMD3<Double>, pivot: SIMD3<Double>) -> RigTransform {
        let c = cos(angle), s = sin(angle), k = 1 - c
        var r = RigTransform()
        r.x = SIMD3(c + a.x * a.x * k, a.y * a.x * k + a.z * s, a.z * a.x * k - a.y * s)
        r.y = SIMD3(a.x * a.y * k - a.z * s, c + a.y * a.y * k, a.z * a.y * k + a.x * s)
        r.z = SIMD3(a.x * a.z * k + a.y * s, a.y * a.z * k - a.x * s, c + a.z * a.z * k)
        r.translation = pivot - r.direction(pivot)
        return r
    }
}

/// One degree of freedom of a part.
public struct RigJoint: Sendable, Equatable {
    public enum Motion: String, Sendable, Codable { case rotate, slide }
    public var channel: RigChannel
    public var motion: Motion
    /// A point on the hinge line at rest (unused by slides).
    public var pivot: SIMD3<Double>
    /// Unit hinge line (right-handed) or slide direction.
    public var axis: SIMD3<Double>
    /// Channel value → angle (radians) or distance (metres), piecewise linear.
    public var keys: [SIMD2<Double>]
    /// False continues the first and last segments past the end keys (propeller and wheel spin).
    public var clamped: Bool

    public init(_ motion: Motion, _ channel: RigChannel, pivot: SIMD3<Double> = .zero, axis: SIMD3<Double>,
                keys: [SIMD2<Double>], clamped: Bool = true) {
        self.motion = motion; self.channel = channel; self.pivot = pivot
        let l = (axis * axis).sum().squareRoot()
        self.axis = l > 1e-12 ? axis / l : SIMD3(1, 0, 0)
        self.keys = keys; self.clamped = clamped
    }
    /// Angle or distance = value × gain, unbounded.
    public init(_ motion: Motion, _ channel: RigChannel, pivot: SIMD3<Double> = .zero, axis: SIMD3<Double>, gain: Double = 1) {
        self.init(motion, channel, pivot: pivot, axis: axis, keys: [SIMD2(0, 0), SIMD2(1, gain)], clamped: false)
    }

    public func amount(_ v: Double) -> Double {
        guard v.isFinite, let first = keys.first, let last = keys.last else { return 0 }
        if keys.count == 1 { return first.y }
        if clamped { if v <= first.x { return first.y }; if v >= last.x { return last.y } }
        var i = 0
        while i < keys.count - 2 && v > keys[i + 1].x { i += 1 }
        let a = keys[i], b = keys[i + 1], w = b.x - a.x
        return abs(w) < 1e-12 ? b.y : a.y + (b.y - a.y) * (v - a.x) / w
    }

    public func transform(_ pose: RigPose) -> RigTransform {
        let a = amount(pose[channel])
        switch motion {
        case .rotate: return .rotate(a, axis: axis, pivot: pivot)
        case .slide: return .slide(axis * a)
        }
    }
}

/// Draws a part only while a channel is inside a range (propeller blades below blur speed).
public struct RigVisibility: Sendable, Equatable {
    public var channel: RigChannel, min: Double, max: Double
    public init(_ channel: RigChannel, min: Double = -.infinity, max: Double = .infinity) { self.channel = channel; self.min = min; self.max = max }
    public func isVisible(_ pose: RigPose) -> Bool { let v = pose[channel]; return v >= min && v <= max }
}

extension Array where Element == RigJoint {
    /// Joints apply in order, the one nearest the part first: a wheel spins, then steers, then retracts with its leg.
    public func transform(_ pose: RigPose) -> RigTransform {
        reduce(.identity) { t, j in j.transform(pose).after(t) }
    }
}

/// Turns the flight state into a pose each frame: control surfaces, yoke, pedals, levers, wheels and propellers.
/// Controls start and stop gently, as a hand moves them. Everything else (switches, levers set by the systems) is a
/// target that the part travels to at a set rate, slowing as it arrives.
public struct RigAnimator: Sendable {
    public struct Engine: Sendable, Equatable {
        public var rpm: Double
        /// 0 fine … 1 feathered.
        public var bladePitch: Double
        public var throttle: Double, mixture: Double, propLever: Double
        public init(rpm: Double, bladePitch: Double = 0, throttle: Double = 0, mixture: Double = 1, propLever: Double = 1) {
            self.rpm = rpm; self.bladePitch = bladePitch; self.throttle = throttle; self.mixture = mixture; self.propLever = propLever
        }
    }
    public private(set) var pose = RigPose()
    /// Where switches and levers should be. They get there at `switchRate` per second.
    public var targets: [RigChannel: Double] = [:]
    public var switchRate = 9.0
    /// Pilot-control lag (s) and the tyre radius that turns ground speed into wheel spin.
    public var controlLag = 0.045
    public var wheelRadius = 0.2
    /// Speed of each eased channel (1/s) and of the wheels (m/s at the tread).
    private var rates: [RigChannel: Double] = [:]
    private var treadSpeed = 0.0
    /// Propeller blades blur into a disc between these speeds.
    public var blurRPM: ClosedRange<Double> = 220...520

    public init(targets: [RigChannel: Double] = [:]) { self.targets = targets; pose.values = targets }

    /// Places an instrument needle directly.
    public mutating func setNeedle(_ id: String, _ value: Double) { pose[.needle(id)] = value }

    /// - Parameters:
    ///   - flapTravel: actual flap position 0 … 1 (the lever can lead it); nil follows `inputs.flaps`.
    ///   - compression: gear compression (m) per leg, from the flight model.
    public mutating func update(dt rawDt: Double, inputs: ControlInputs, config: AircraftConfig, engines: [Engine],
                                flapTravel: Double? = nil, groundSpeed: Double = 0, onGround: Bool = false,
                                compression: [Double] = [], trim: Double = 0) {
        let dt = rawDt.isFinite ? min(max(rawDt, 0), 0.25) : 0
        // Critically damped: the speed is continuous too, so nothing starts or stops with a jerk.
        let w = 1 / max(controlLag, 1e-3), decay = exp(-w * dt)
        func ease(_ c: RigChannel, _ target: Double) {
            let t = target.isFinite ? target : 0
            guard dt > 0 else { pose[c] = t; rates[c] = 0; return }
            let d = pose[c] - t, v = rates[c] ?? 0, q = (v + w * d) * dt
            pose[c] = t + (d + q) * decay
            rates[c] = (v - w * q) * decay
        }
        let i = inputs.sanitized
        var moved = i
        if let f = flapTravel, f.isFinite { moved.flaps = f }
        let a = ControlSurfaces.angles(for: moved, config: config)
        ease(.leftAileron, a.leftAileron); ease(.rightAileron, a.rightAileron)
        ease(.elevator, a.elevator); ease(.rudder, a.rudder); ease(.flap, a.flap)
        ease(.trim, trim)
        ease(.yokePitch, i.elevator); ease(.yokeRoll, i.aileron); ease(.pedals, i.rudder); ease(.brakes, i.brakes)
        ease(.flapLever, i.flaps)
        ease(.noseSteer, i.rudder * (config.gear.first { $0.steerable }?.steerAngleMax ?? 0) * (onGround ? 1 : 0))
        pose[.gear] = config.retractableGear ? i.gear : 1
        for (n, c) in compression.enumerated() { ease(.strut(n), c) }
        // The wheels take a moment to spin up on touchdown and run on for a few seconds after lift-off.
        let rolling = onGround && groundSpeed.isFinite ? groundSpeed : 0
        treadSpeed += (rolling - treadSpeed) * (1 - exp(-dt / (onGround ? 0.08 : 3)))
        pose[.wheelSpin] = (pose[.wheelSpin] + treadSpeed * dt / max(wheelRadius, 0.05)).truncatingRemainder(dividingBy: 2 * .pi)
        for (n, e) in engines.enumerated() {
            let rpm = e.rpm.isFinite ? max(0, e.rpm) : 0
            pose[.propeller(n)] = (pose[.propeller(n)] + rpm / 60 * 2 * .pi * dt).truncatingRemainder(dividingBy: 2 * .pi)
            let speed = min(1.2, rpm / max(config.maxRPM, 1))
            pose[.propellerSpeed(n)] = speed
            pose[.propellerFan(n)] = (pose[.propellerFan(n)] + (rpm > 0 ? 0.2 + 2.8 * speed : 0) * 2 * .pi * dt).truncatingRemainder(dividingBy: 2 * .pi)
            pose[.propellerBlur(n)] = min(1, max(0, (rpm - blurRPM.lowerBound) / (blurRPM.upperBound - blurRPM.lowerBound)))
            ease(.bladePitch(n), e.bladePitch)
            ease(.throttle(n), e.throttle); ease(.mixture(n), e.mixture); ease(.propLever(n), e.propLever)
        }
        for (c, t) in targets where t.isFinite {
            let d = t - pose[c], step = min(switchRate, max(2.5, abs(d) * 25)) * dt
            pose[c] = abs(d) <= step ? t : pose[c] + (d > 0 ? step : -step)
        }
    }
}
