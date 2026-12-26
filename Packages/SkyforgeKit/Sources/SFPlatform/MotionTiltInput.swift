// SKYFORGE — Apache-2.0
// CoreMotion gravity → SFInput.TiltMapper (iPhone/iPad). Device-motion gravity needs no
// permission prompt (unlike motion-activity data), so no usage string is required.
#if canImport(CoreMotion) && os(iOS)
import CoreMotion
import UIKit
import SFInput

@MainActor
public final class MotionTiltInput {
    private let manager = CMMotionManager()
    private var steering: TiltSteering

    public init(reversePitch: Bool = false) {
        var mapper = TiltMapper()
        mapper.reversePitch = reversePitch
        steering = TiltSteering(mapper: mapper)
    }

    public var isAvailable: Bool { manager.isDeviceMotionAvailable }

    public func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates()
    }

    public func stop() { manager.stopDeviceMotionUpdates() }

    private var gravity: (x: Double, y: Double, z: Double)? {
        guard let g = manager.deviceMotion?.gravity else { return nil }
        return (x: g.x, y: g.y, z: g.z)
    }

    /// Makes the current hold level flight, at the next sensor reading.
    public func recentre() { steering.recentre() }

    public func poll() -> InputMapper.DeviceState {
        steering.poll(gravity: gravity, orientation: Self.heldOrientation)
    }

    /// How the screen is turned right now. UIKit names interface landscapes the opposite way round from the
    /// device orientations that TiltMapper uses: interface landscapeRight has the home indicator on the right.
    private static var heldOrientation: TiltMapper.Orientation {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        switch scene?.effectiveGeometry.interfaceOrientation {
        case .portrait: return .portrait
        case .portraitUpsideDown: return .portraitUpsideDown
        case .landscapeLeft: return .landscapeRight
        default: return .landscapeLeft
        }
    }
}
#endif
