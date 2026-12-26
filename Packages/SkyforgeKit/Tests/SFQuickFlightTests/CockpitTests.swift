// SKYFORGE — Apache-2.0
import Testing
import Foundation
import SFInput
@testable import SFQuickFlight

@Suite struct CockpitTests {
    @Test func eyeIsInsideTheCabinAndThePFDIsInReach() {
        let e = Cockpit.eye
        #expect(e.z < -0.6 && e.z > -1.0 && abs(e.y) < 0.5 && e.x > -0.5 && e.x < 1.0)
        let c = Cockpit.pfdCorners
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
        for corner in Cockpit.pfdCorners {
            let v = inDefaultView(corner)
            #expect(v.y > -0.85 && abs(v.x) < 0.4, "flight display corner at \(v)")
        }
        // Lowest row of engine and flight gauges, to the right of the display.
        let gauge = inDefaultView(Cockpit.panel(0.185, -0.12))
        #expect(gauge.y > -0.95 && gauge.x < 1.0, "gauges at \(gauge)")
        let horizon = inDefaultView(Cockpit.eye + SIMD3(1_000, 0, 0))
        #expect(horizon.y > 0.3 && horizon.y < 0.55, "horizon at \(horizon)")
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
