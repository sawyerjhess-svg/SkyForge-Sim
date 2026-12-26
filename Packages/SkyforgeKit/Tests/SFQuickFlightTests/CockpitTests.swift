// SKYFORGE — Apache-2.0
import Testing
import Foundation
import SFInput
import SFInstruments
@testable import SFQuickFlight

@Suite struct CockpitTests {
    @Test func eyeIsInsideTheCabinAndThePFDIsInReach() {
        let e = Cockpit.eye
        #expect(e.z < -0.6 && e.z > -1.0 && abs(e.y) < 0.5 && e.x > -0.5 && e.x < 1.0)
        let c = Cockpit.displayCorners
        #expect(c.count == 4)
        let centre = c.reduce(SIMD3<Double>.zero, +) / 4
        let d = centre - e
        let dist = (d * d).sum().squareRoot()
        #expect(dist > 0.6 && dist < 1.1, "PFD at \(dist) m")
        #expect(d.z > 0, "PFD is below eye level")
        // Corner order: top-left, top-right, bottom-right, bottom-left as the pilot sees them.
        #expect(c[0].y < c[1].y && c[3].y < c[2].y && c[0].z < c[3].z && c[1].z < c[2].z)
    }

    @Test func interiorMeshIsSane() {
        let m = Cockpit.mesh()
        #expect(m.triangleCount > 2_000)
        for n in m.normals { #expect(n.x.isFinite && n.y.isFinite && n.z.isFinite, "degenerate triangle in the interior") }
        for p in m.positions { #expect(p.x.isFinite && abs(p.x) < 2 && abs(p.y) < 0.7 && p.z > -1.1 && p.z < 0.7) }
    }

    @Test func cockpitCameraLooksDownTheRunway() {
        let s = QuickFlightSession(start: .runway)
        let cam = s.cockpitCamera()
        let f = cam.target - cam.position
        let hdg = atan2(f.x, f.y), rwy = s.world.runwayHeading
        #expect(abs(remainder(hdg - rwy, 2 * .pi)) < 0.03)
        #expect(cam.up.z > 0.95, "level on the ground: up \(cam.up)")
        #expect(cam.position.z > s.positionENU.z + 0.5)
    }

    /// Where a body-axis point lands in the default view: (0, 0) is the centre, ±1 the top and bottom edges.
    private func inDefaultView(_ p: SIMD3<Double>) -> SIMD2<Double> {
        let d = p - Cockpit.eye, a = Cockpit.lookDown
        let depth = d.x * cos(a) + d.z * sin(a), up = d.x * sin(a) - d.z * cos(a)
        let edge = tan(Cockpit.verticalFOVDegrees * .pi / 360)
        return SIMD2(d.y / depth / edge, up / depth / edge)
    }

    @Test func defaultViewHoldsTheInstrumentsAndTheHorizon() {
        for corner in Cockpit.displayCorners {
            let v = inDefaultView(corner)
            // 1.78 is the side edge of a 16:9 screen; current iPhones are wider.
            #expect(v.y > -0.98 && v.y < 0 && abs(v.x) < 1.78, "instrument corner at \(v)")
        }
        let horizon = inDefaultView(Cockpit.eye + SIMD3(1_000, 0, 0))
        #expect(horizon.y > 0.3 && horizon.y < 0.55, "horizon at \(horizon)")
    }

    /// The airframe's back faces are not drawn from the cabin, so an opening here shows the ground through the aircraft.
    @Test func noDaylightAroundThePanel() {
        let m = Cockpit.mesh(), eye = SIMD3<Float>(Cockpit.eye)
        func cross(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
            SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
        }
        func isCovered(_ target: SIMD3<Float>) -> Bool {
            let d = target - eye
            return stride(from: 0, to: m.positions.count, by: 3).contains { i in
                let a = m.positions[i], u = m.positions[i + 1] - a, v = m.positions[i + 2] - a
                let h = cross(d, v), det = (u * h).sum()
                guard abs(det) > 1e-12 else { return false }
                let s = eye - a, q = cross(s, u)
                let b = (s * h).sum() / det, c = (d * q).sum() / det
                return b >= 0 && c >= 0 && b + c <= 1 && (v * q).sum() / det > 0
            }
        }
        for y in stride(from: Float(-0.35), through: 0.35, by: 0.1) {
            #expect(isCovered(SIMD3(1.48, y, -0.445)) && isCovered(SIMD3(1.48, y, -0.48)), "between the glare shield and the cowling at y \(y)")
        }
        for z in stride(from: Float(-0.36), through: 0, by: 0.06) {
            #expect(isCovered(SIMD3(1.15, -0.55, z)) && isCovered(SIMD3(1.15, 0.55, z)), "beside the panel at z \(z)")
        }
    }

    @Test func tapsFindTheInstrumentUnderTheFinger() {
        let c = Cockpit.displayCorners
        for i in PanelInstrument.allCases {
            let f = CockpitPanel.frame(i)
            let u = (f.x + f.width / 2) / CockpitPanel.width, v = (f.y + f.height / 2) / CockpitPanel.height
            let p = inDefaultView(c[0] + (c[1] - c[0]) * u + (c[3] - c[0]) * v)
            #expect(Cockpit.instrument(atX: p.x / 2.16, y: p.y, aspect: 2.16) == i)
        }
        #expect(Cockpit.instrument(atX: 0, y: 0.5, aspect: 2.16) == nil, "the windscreen")
        var look = HeadLook()
        look.drag(dx: -1e6, dy: 0, viewHeight: 390, verticalFOVDegrees: 62)
        #expect(Cockpit.instrument(atX: 0, y: 0, aspect: 2.16, look: look) == nil, "looking away from the panel")
    }

    /// Flies the real model and reads the panel against the aircraft's true state.
    @Test func panelReadingsFollowTheFlight() {
        var s = QuickFlightSession(start: .final)
        s.setSpeeds(.sf1Trainer)
        let start = s.data.trim
        for _ in 0..<600 {
            s.update(realDt: 1.0 / 60, device: InputMapper.DeviceState(analog: [TouchControls.throttle: 0.8, TouchControls.stickX: 0.05],
                                                                        pressed: [TouchControls.trimUp]))
            if s.crashed { break }
        }
        let d = s.data, e = s.state.attitude.euler, o = s.lastOutputs
        #expect(!s.crashed)
        #expect(abs(d.pitchDeg - e.pitch * 180 / .pi) < 1 && abs(d.rollDeg - e.roll * 180 / .pi) < 1)
        #expect(abs(remainder(d.headingDeg - e.yaw * 180 / .pi, 360)) < 1)
        #expect(abs(d.indicatedAirspeedKt - (o?.calibratedAirspeed ?? 0) / 0.514_444) < 2)
        #expect(abs(d.indicatedAltitudeFt - s.state.altitude / 0.3048) < 30)
        #expect(d.power == s.inputs.throttle && d.trim == s.elevatorTrim && d.trim > start)
        #expect(d.rpm > 1_500 && d.rpm < 2_920)
        #expect(abs(d.flapsDegrees - s.inputs.flaps * 30) < 1e-9 && d.gear == nil)
    }

    @Test func otherAircraftGetTheirOwnEngineFlapsAndGearReadings() {
        let jet = QuickFlightSession(start: .runway, aircraft: .sf9Fighter).data
        #expect(jet.maxRPM == nil && abs(jet.maxFlapsDeg - 25) < 1e-9 && jet.gear == 1)
        let cruiser = QuickFlightSession(start: .runway, aircraft: .sf2Cruiser).data
        #expect(cruiser.maxRPM == 2_500 && cruiser.gear == 1)
    }

    @Test func turningTheHeadTurnsTheCockpitCamera() {
        var s = QuickFlightSession(start: .runway)
        func direction(_ look: HeadLook) -> SIMD3<Double> {
            let c = s.cockpitCamera(look: look)
            return (c.target - c.position) / 50
        }
        let ahead = direction(HeadLook())
        let h = s.world.runwayHeading, right = SIMD3(cos(h), -sin(h), 0)
        var look = HeadLook()
        look.drag(dx: -300, dy: 0, viewHeight: 390, verticalFOVDegrees: 62)
        #expect((direction(look) * right).sum() > 0.5, "a drag to the left looks right")
        look = HeadLook()
        look.drag(dx: 0, dy: 100, viewHeight: 390, verticalFOVDegrees: 62)
        #expect(direction(look).z > ahead.z + 0.2, "a drag down looks up")
        // Mouse-look turns the same head.
        s.applyLook((dx: 100, dy: 0), dt: 1.0 / 60)
        #expect((direction(HeadLook()) * right).sum() > 0.3)
    }
}
