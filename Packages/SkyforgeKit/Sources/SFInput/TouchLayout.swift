// SKYFORGE — Apache-2.0
// Touch layout, chase-camera gestures and their encoding for iPhone and iPad. Pure logic, tested on Linux.
// The SwiftUI controls read a `TouchLayout` to place themselves, and the flight mapper reads
// `TouchLayout.profile`, so sensitivity and the bindings screen apply to touch as they do to any device.
import Foundation

public enum TouchSide: String, Codable, Sendable, CaseIterable { case left, right }

/// Player-chosen touch control settings. Every value is clamped to its allowed range on load.
public struct TouchLayout: Codable, Sendable, Equatable {
    public static let schemaVersion = 1
    public var schemaVersion: Int = TouchLayout.schemaVersion
    /// Side of the stick. The throttle sits on the other side.
    public var stickSide: TouchSide = .right
    /// Control size as a multiple of the default, 0.7 … 1.4.
    public var scale: Double = 1
    /// Control opacity, 0.2 … 1.
    public var opacity: Double = 0.85
    /// The stick returns to centre when released; false holds the last deflection.
    public var stickSpringReturn: Bool = true
    /// Stick sensitivity multiplier, 0.3 … 1.5.
    public var stickSensitivity: Double = 1
    /// Response curve on the stick, 0 (linear) … 1 (cubic).
    public var stickExpo: Double = 0.3
    /// Tilting the device steers roll and pitch, and the on-screen stick is hidden. False brings the stick back.
    public var tiltEnabled: Bool = true
    /// Swaps nose up and nose down for tilt steering.
    public var tiltReversePitch: Bool = false
    public var showRudder: Bool = true
    public var showFlapButtons: Bool = true

    public init() {}

    /// Settings missing from an older file keep their defaults.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = TouchLayout()
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        stickSide = try c.decodeIfPresent(TouchSide.self, forKey: .stickSide) ?? d.stickSide
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? d.scale
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? d.opacity
        stickSpringReturn = try c.decodeIfPresent(Bool.self, forKey: .stickSpringReturn) ?? d.stickSpringReturn
        stickSensitivity = try c.decodeIfPresent(Double.self, forKey: .stickSensitivity) ?? d.stickSensitivity
        stickExpo = try c.decodeIfPresent(Double.self, forKey: .stickExpo) ?? d.stickExpo
        tiltEnabled = try c.decodeIfPresent(Bool.self, forKey: .tiltEnabled) ?? d.tiltEnabled
        tiltReversePitch = try c.decodeIfPresent(Bool.self, forKey: .tiltReversePitch) ?? d.tiltReversePitch
        showRudder = try c.decodeIfPresent(Bool.self, forKey: .showRudder) ?? d.showRudder
        showFlapButtons = try c.decodeIfPresent(Bool.self, forKey: .showFlapButtons) ?? d.showFlapButtons
    }

    /// Every value pulled into its allowed range, so a hand-edited file cannot break the controls.
    public var clamped: TouchLayout {
        var l = self
        l.scale = Self.clamp(scale, 0.7, 1.4, fallback: 1)
        l.opacity = Self.clamp(opacity, 0.2, 1, fallback: 0.85)
        l.stickSensitivity = Self.clamp(stickSensitivity, 0.3, 1.5, fallback: 1)
        l.stickExpo = Self.clamp(stickExpo, 0, 1, fallback: 0.3)
        return l
    }

    static func clamp(_ v: Double, _ lo: Double, _ hi: Double, fallback: Double) -> Double {
        v.isFinite ? min(hi, max(lo, v)) : fallback
    }

    /// The touch binding profile for this layout. The stick's sensitivity and curve are applied here,
    /// so the flight mapper and the bindings screen see the same settings.
    public var profile: BindingProfile {
        let c = clamped
        var stick = AxisSettings()
        stick.innerDeadZone = 0.04
        stick.curve = .exponential(c.stickExpo)
        stick.sensitivity = c.stickSensitivity
        var p = BindingProfile.touchDefaults
        p.bindings = p.bindings.map { b in
            guard b.device == .touch, b.control == TouchControls.stickX || b.control == TouchControls.stickY else { return b }
            var out = b
            out.axis = stick
            return out
        }
        return p
    }

    public func encoded() throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(clamped)
    }

    /// Decodes a stored layout. A newer schema is refused so an older app never misreads it.
    public static func decode(_ data: Data) throws -> TouchLayout {
        let l = try JSONDecoder().decode(TouchLayout.self, from: data)
        guard l.schemaVersion <= schemaVersion else { throw BindingProfile.ImportError.unsupportedSchema(l.schemaVersion) }
        return l.clamped
    }
}

/// Where the pilot is looking in the cockpit view, as angles away from the default view over the panel.
/// A drag moves the scene with the finger, so dragging left turns the head right. The head stays where the
/// drag leaves it until `recentre`.
public struct HeadLook: Sendable, Equatable {
    /// Furthest turn to either side: past the shoulder, to check the traffic pattern behind the wing.
    public static let maxYaw = 130 * Double.pi / 180
    public static let maxUp = 60 * Double.pi / 180
    /// Down to the pedestal and the pedals from the default view.
    public static let maxDown = 45 * Double.pi / 180
    /// Radians, positive right.
    public private(set) var yaw = 0.0
    /// Radians, positive up.
    public private(set) var pitch = 0.0
    private var returning = false

    public init() {}

    /// True within about a degree of the default view.
    public var isCentred: Bool { abs(yaw) < 0.02 && abs(pitch) < 0.02 }

    /// Applies finger travel in points (y down) on a view `viewHeight` points high that shows `verticalFOVDegrees`.
    public mutating func drag(dx: Double, dy: Double, viewHeight: Double, verticalFOVDegrees: Double) {
        guard dx.isFinite, dy.isFinite, viewHeight.isFinite, viewHeight > 0 else { return }
        returning = false
        let radiansPerPoint = 2 * tan(verticalFOVDegrees * Double.pi / 360) / viewHeight
        yaw = min(Self.maxYaw, max(-Self.maxYaw, yaw - dx * radiansPerPoint))
        pitch = min(Self.maxUp, max(-Self.maxDown, pitch + dy * radiansPerPoint))
    }

    /// Starts easing back to the default view. A new drag stops it.
    public mutating func recentre() { returning = true }

    /// Advances the ease back to the default view.
    public mutating func step(dt: Double) {
        guard returning, dt.isFinite, dt > 0 else { return }
        let keep = exp(-12 * dt)
        yaw *= keep
        pitch *= keep
        if abs(yaw) < 0.002 && abs(pitch) < 0.002 { self = HeadLook() }
    }
}

/// Chase-camera gestures: a pinch sets the distance behind the aircraft, a two-finger drag orbits it.
public struct ChaseCameraControl: Sendable, Equatable {
    public static let minDistance = 8.0
    public static let maxDistance = 80.0
    public static let defaultDistance = 22.0
    public private(set) var distance = ChaseCameraControl.defaultDistance
    /// Orbit about the aircraft in radians (0 = directly behind).
    public private(set) var orbit = 0.0

    public init() {}

    /// A pinch scale above 1 moves the camera closer.
    public mutating func pinch(scale: Double) {
        guard scale.isFinite, scale > 0 else { return }
        distance = min(Self.maxDistance, max(Self.minDistance, distance / scale))
    }

    /// Horizontal two-finger travel in points orbits the camera (0.008 rad per point).
    public mutating func drag(points: Double) {
        guard points.isFinite else { return }
        orbit = (orbit + points * 0.008).truncatingRemainder(dividingBy: 2 * Double.pi)
    }
}
