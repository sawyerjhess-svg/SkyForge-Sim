import Testing
import Foundation
@testable import SFInput

@Suite struct TouchLayoutTests {
    @Test func defaultsKeepTheStickCurveAndSensitivity() {
        let stick = TouchLayout().profile.bindings.first { $0.control == TouchControls.stickX }
        #expect(stick?.axis.curve == .exponential(0.3))
        #expect(stick?.axis.sensitivity == 1)
    }

    @Test func sensitivityScalesFullDeflection() {
        var layout = TouchLayout()
        layout.stickSensitivity = 0.5
        var mapper = InputMapper(profiles: [.defaults, layout.profile])
        let out = mapper.evaluate(InputMapper.DeviceState(analog: [TouchControls.stickX: 1]))
        #expect(abs((out.axes[.roll] ?? 0) - 0.5) < 1e-9)
    }

    @Test func touchButtonsDriveFlapActions() {
        var mapper = InputMapper(profiles: [.defaults, TouchLayout().profile])
        let out = mapper.evaluate(InputMapper.DeviceState(pressed: [TouchControls.flapsDown]))
        #expect(out.actions.contains(.flapsDown))
        #expect(!out.actions.contains(.flapsUp))
    }

    @Test func layoutValuesAreClampedToTheirRanges() {
        var layout = TouchLayout()
        layout.scale = 10
        layout.opacity = .nan
        layout.stickSensitivity = -3
        layout.stickExpo = 2
        let c = layout.clamped
        #expect(c.scale == 1.4)
        #expect(c.opacity == 0.85)
        #expect(c.stickSensitivity == 0.3)
        #expect(c.stickExpo == 1)
    }

    @Test func layoutRoundTripsAndRefusesNewerSchemas() throws {
        var layout = TouchLayout()
        layout.stickSide = .left
        layout.tiltEnabled = false
        layout.tiltReversePitch = true
        let back = try TouchLayout.decode(try layout.encoded())
        #expect(back == layout)
        var future = layout
        future.schemaVersion = TouchLayout.schemaVersion + 1
        let futureData = try JSONEncoder().encode(future)
        #expect(throws: BindingProfile.ImportError.unsupportedSchema(TouchLayout.schemaVersion + 1)) {
            try TouchLayout.decode(futureData)
        }
    }

    @Test func tiltIsOnByDefaultAndOlderFilesKeepTheirSettings() throws {
        #expect(TouchLayout().tiltEnabled)
        let old = Data(#"{"schemaVersion":1,"stickSide":"left","scale":1.2,"tiltEnabled":false}"#.utf8)
        let l = try TouchLayout.decode(old)
        #expect(l.stickSide == .left && l.scale == 1.2 && !l.tiltEnabled)
        #expect(!l.tiltReversePitch && l.showRudder)
    }

    @Test func pinchZoomsWithinLimitsAndDragOrbits() {
        var cam = ChaseCameraControl()
        cam.pinch(scale: 2)
        #expect(cam.distance == 11)
        cam.pinch(scale: 0.01)
        #expect(cam.distance == ChaseCameraControl.maxDistance)
        cam.pinch(scale: .nan)
        #expect(cam.distance == ChaseCameraControl.maxDistance)
        cam.drag(points: 10)
        #expect(abs(cam.orbit - 0.08) < 1e-9)
        cam.drag(points: 2 * Double.pi / 0.008)
        #expect(abs(cam.orbit - 0.08) < 1e-6)
    }

    @Test func headLookFollowsTheFingerAndStops() {
        var look = HeadLook()
        #expect(look.isCentred)
        // The scene moves with the finger: drag left to look right, drag down to look up.
        look.drag(dx: -100, dy: 50, viewHeight: 390, verticalFOVDegrees: 62)
        #expect(look.yaw > 0.25 && look.yaw < 0.35)
        #expect(look.pitch > 0.12 && look.pitch < 0.18)
        #expect(!look.isCentred)
        let held = look
        look.step(dt: 1)
        #expect(look == held, "the head stays where it was left")
        look.drag(dx: -1e6, dy: -1e6, viewHeight: 390, verticalFOVDegrees: 62)
        #expect(look.yaw == HeadLook.maxYaw && look.pitch == -HeadLook.maxDown)
        look.drag(dx: .nan, dy: 0, viewHeight: 390, verticalFOVDegrees: 62)
        look.drag(dx: 5, dy: 5, viewHeight: 0, verticalFOVDegrees: 62)
        #expect(look.yaw == HeadLook.maxYaw && look.pitch == -HeadLook.maxDown)
    }

    @Test func recentreEasesTheHeadBackAndADragStopsIt() {
        var look = HeadLook()
        look.drag(dx: -200, dy: 0, viewHeight: 390, verticalFOVDegrees: 62)
        let start = look.yaw
        look.recentre()
        look.step(dt: 1.0 / 60)
        #expect(look.yaw < start && look.yaw > 0)
        look.drag(dx: 0, dy: 0, viewHeight: 390, verticalFOVDegrees: 62)
        let stopped = look
        look.step(dt: 1)
        #expect(look == stopped)
        look.recentre()
        for _ in 0..<60 { look.step(dt: 1.0 / 60) }
        #expect(look == HeadLook())
    }
}
