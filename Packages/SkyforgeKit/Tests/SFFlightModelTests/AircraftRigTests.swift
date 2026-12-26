// SKYFORGE — Apache-2.0
import Foundation
import Testing
@testable import SFFlightModel

@Suite struct AircraftRigTests {
    static func near(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ e: Double = 1e-9) -> Bool { let d = a - b; return (d * d).sum().squareRoot() < e }

    @Test func aHingeTurnsAboutItsOwnLine() {
        let j = RigJoint(.rotate, .elevator, pivot: SIMD3(-5, 0, 0), axis: SIMD3(0, 1, 0))
        var pose = RigPose(); pose[.elevator] = .pi / 2
        // Points on the hinge stay; the trailing edge (aft) goes down (+z).
        #expect(Self.near(j.transform(pose).apply(SIMD3(-5, 2, 0)), SIMD3(-5, 2, 0)))
        #expect(Self.near(j.transform(pose).apply(SIMD3(-6, 0, 0)), SIMD3(-5, 0, 1)))
    }

    @Test func jointsApplyFromThePartOutwards() {
        // A wheel spins on its axle, then its leg slides up: the hub only moves by the slide.
        let joints = [RigJoint(.rotate, .wheelSpin, pivot: SIMD3(1, 0, 1), axis: SIMD3(0, -1, 0)),
                      RigJoint(.slide, .strut(0), axis: SIMD3(0, 0, -1))]
        let t = joints.transform(RigPose([.wheelSpin: 1.3, .strut(0): 0.1]))
        #expect(Self.near(t.apply(SIMD3(1, 0, 1)), SIMD3(1, 0, 0.9)))
    }

    @Test func keysInterpolateAndStopAtTheEnds() {
        let j = RigJoint(.rotate, .flap, axis: SIMD3(0, 1, 0), keys: [SIMD2(0, 0), SIMD2(1, 0.2), SIMD2(2, 0.8)])
        #expect(j.amount(0.5) == 0.1 && abs(j.amount(1.5) - 0.5) < 1e-12)
        #expect(j.amount(-3) == 0 && j.amount(9) == 0.8 && j.amount(.nan) == 0)
    }

    @Test func enginesTurnOnTheirOwnAndBlurWithSpeed() {
        var a = RigAnimator()
        for _ in 0..<10 {
            a.update(dt: 0.02, inputs: ControlInputs(), config: .sf1Trainer, engines: [.init(rpm: 2_310), .init(rpm: 0, bladePitch: 1)])
        }
        #expect(a.pose[.propellerBlur(0)] == 1 && a.pose[.propellerBlur(1)] == 0)
        #expect(a.pose[.propeller(0)] != 0 && a.pose[.propeller(1)] == 0)
        #expect(a.pose[.bladePitch(1)] > 0.9)
    }

    @Test func switchesTravelRatherThanJump() {
        var a = RigAnimator(targets: [.switch("master"): 0])
        a.targets[.switch("master")] = 1
        a.update(dt: 0.02, inputs: ControlInputs(), config: .sf1Trainer, engines: [])
        let part = a.pose[.switch("master")]
        #expect(part > 0 && part < 1)
        for _ in 0..<20 { a.update(dt: 0.02, inputs: ControlInputs(), config: .sf1Trainer, engines: []) }
        #expect(a.pose[.switch("master")] == 1)
    }

    @Test func badInputsLeaveAFinitePose() {
        var a = RigAnimator()
        a.update(dt: .nan, inputs: ControlInputs(elevator: .nan), config: .sf1Trainer, engines: [.init(rpm: .infinity, throttle: .nan)],
                 groundSpeed: .nan, onGround: true, compression: [.nan], trim: .infinity)
        #expect(a.pose.values.values.allSatisfy { $0.isFinite })
    }
}
