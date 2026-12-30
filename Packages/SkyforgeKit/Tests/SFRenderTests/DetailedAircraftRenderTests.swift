// SKYFORGE — Apache-2.0
// Metal frames of the detailed aircraft, from outside and from the pilot's seat, with their moving parts deflected.
#if canImport(Metal)
import Testing
import Foundation
import simd
@testable import SFRender
import SFFlightModel
import SFPreview
import SFQuickFlight
import SFInstruments

@Suite struct DetailedAircraftRenderTests {
    @Test(.enabled(if: SkyRegressionTests.hasDevice, "no Metal device on this host"))
    func cessna172InsideAndOut() throws {
        let world = QuickFlightWorld()
        let model = try #require(QuickFlightWorld.aircraftModel(for: AircraftConfig.c172s.id))
        var s = QuickFlightSession(world: world, start: .runway, aircraft: .c172s, approachSpeed: 33, approachFlaps: 1, wind: .zero)
        for _ in 0..<240 { s.step() }
        let r = try CockpitRenderTests.renderer(world: world, cameraHeight: s.positionENU.z)
        try r.setAircraft(model: model)
        for screen in model.screens {
            let w = screen.pixelWidth / 2, h = screen.pixelHeight / 2
            r.updateCockpitScreen(id: screen.id, rgb: Raster2D.render(s.cockpitDisplay(screen.id, title: model.registration), width: w, height: h).bytes(), width: w, height: h)
        }
        var rig = RigAnimator()
        for _ in 0..<60 { s.animate(&rig, dt: 1.0 / 30) }
        r.aircraftPose = rig.pose
        let c = s.bodyToENUColumns, body = simd_double3x3(columns: (c.0, c.1, c.2)), p = s.positionENU
        let w = 960, h = 540
        func at(_ x: Double, _ y: Double, _ z: Double) -> SIMD3<Double> { p + body * SIMD3<Double>(x, y, z) }
        func frame(_ name: String, _ camera: WorldCamera) throws -> [UInt8] {
            let img = try r.render(width: w, height: h, camera: camera, aircraftPosition: p, aircraftBodyToENU: body)
            _ = VisualRegression.check(name: name, rgb: img, width: w, height: h, goldenDir: goldenDir)
            return img
        }
        func share(_ img: [UInt8], _ rows: Range<Int>, _ test: (Int, Int, Int) -> Bool) -> Double {
            var n = 0
            for y in rows { for x in 0..<w { let i = 3 * (y * w + x); if test(Int(img[i]), Int(img[i + 1]), Int(img[i + 2])) { n += 1 } } }
            return Double(n) / Double(rows.count * w)
        }
        let outside = try frame("metal_c172_outside", WorldCamera(position: at(8.5, -7.0, -1.6), target: at(-0.6, 0, -0.1), verticalFOVDeg: 38))
        #expect(share(outside, h / 4..<h * 3 / 4) { r, g, b in r > 170 && g > 170 && b > 165 } > 0.03, "white airframe")
        _ = try frame("metal_c172_tail", WorldCamera(position: at(-10, 6.0, -2.6), target: at(-1.5, 0, -0.3), verticalFOVDeg: 40))
        r.cockpitView = true
        let view = CockpitView(model), ck = s.cockpitCamera(view: view)
        let inside = try frame("metal_c172_cockpit", WorldCamera(position: ck.position, target: ck.target, verticalFOVDeg: view.verticalFOVDegrees, up: ck.up, near: 0.05))
        #expect(share(inside, 0..<h / 6) { r, _, b in b > r + 10 && b > 90 } > 0.3, "sky through the windscreen")
        #expect(share(inside, h / 2..<h) { r, _, b in b > 120 && b > r + 60 } > 0.02, "lit flight display")
    }

    @Test(.enabled(if: SkyRegressionTests.hasDevice, "no Metal device on this host"))
    func seminoleInsideAndOut() throws {
        let world = QuickFlightWorld()
        let model = try #require(QuickFlightWorld.aircraftModel(for: Seminole.id))
        var s = QuickFlightSession(world: world, start: .runway, aircraft: Seminole.config, wind: .zero)
        for _ in 0..<240 { s.step() }
        let r = try CockpitRenderTests.renderer(world: world, cameraHeight: s.positionENU.z)
        try r.setAircraft(model: model)
        for screen in model.screens {
            let w = screen.pixelWidth / 2, h = screen.pixelHeight / 2
            r.updateCockpitScreen(id: screen.id, rgb: Raster2D.render(s.cockpitDisplay(screen.id, title: model.registration), width: w, height: h).bytes(), width: w, height: h)
        }
        var rig = RigAnimator()
        for _ in 0..<60 { s.animate(&rig, dt: 1.0 / 30) }
        r.aircraftPose = rig.pose
        let c = s.bodyToENUColumns, body = simd_double3x3(columns: (c.0, c.1, c.2)), p = s.positionENU, w = 960, h = 540
        func frame(_ name: String, _ camera: WorldCamera) throws -> [UInt8] {
            let img = try r.render(width: w, height: h, camera: camera, aircraftPosition: p, aircraftBodyToENU: body)
            _ = VisualRegression.check(name: name, rgb: img, width: w, height: h, goldenDir: goldenDir)
            return img
        }
        func share(_ img: [UInt8], _ rows: Range<Int>, _ test: (Int, Int, Int) -> Bool) -> Double {
            var n = 0
            for y in rows { for x in 0..<w { let i = 3 * (y * w + x); if test(Int(img[i]), Int(img[i + 1]), Int(img[i + 2])) { n += 1 } } }
            return Double(n) / Double(rows.count * w)
        }
        let outside = try frame("metal_pa44_outside", WorldCamera(position: p + body * SIMD3(9.5, -8.0, -1.8), target: p + body * SIMD3(-0.8, 0, -0.1), verticalFOVDeg: 38))
        #expect(share(outside, h / 4..<h * 3 / 4) { r, g, b in r > 170 && g > 170 && b > 165 } > 0.02, "white airframe")
        _ = try frame("metal_pa44_tail", WorldCamera(position: p + body * SIMD3(-11, 6.5, -2.6), target: p + body * SIMD3(-1.5, 0, -0.3), verticalFOVDeg: 40))
        r.cockpitView = true
        let view = CockpitView(model), ck = s.cockpitCamera(view: view)
        let inside = try frame("metal_pa44_cockpit", WorldCamera(position: ck.position, target: ck.target, verticalFOVDeg: view.verticalFOVDegrees, up: ck.up, near: 0.05))
        #expect(share(inside, 0..<h / 6) { r, _, b in b > r + 10 && b > 90 } > 0.2, "sky through the windscreen")
    }

    @Test(.enabled(if: SkyRegressionTests.hasDevice, "no Metal device on this host"))
    func sf260InsideAndOut() throws {
        let world = QuickFlightWorld()
        let model = try #require(QuickFlightWorld.aircraftModel(for: SF260.id))
        var s = QuickFlightSession(world: world, start: .runway, aircraft: SF260.config, wind: .zero)
        for _ in 0..<240 { s.step() }
        let r = try CockpitRenderTests.renderer(world: world, cameraHeight: s.positionENU.z)
        try r.setAircraft(model: model)
        for screen in model.screens {
            let w = screen.pixelWidth / 2, h = screen.pixelHeight / 2
            r.updateCockpitScreen(id: screen.id, rgb: Raster2D.render(s.cockpitDisplay(screen.id, title: model.registration), width: w, height: h).bytes(), width: w, height: h)
        }
        var rig = RigAnimator()
        for _ in 0..<60 { s.animate(&rig, dt: 1.0 / 30) }
        r.aircraftPose = rig.pose
        let c = s.bodyToENUColumns, body = simd_double3x3(columns: (c.0, c.1, c.2)), p = s.positionENU, w = 960, h = 540
        func frame(_ name: String, _ camera: WorldCamera) throws -> [UInt8] {
            let img = try r.render(width: w, height: h, camera: camera, aircraftPosition: p, aircraftBodyToENU: body)
            _ = VisualRegression.check(name: name, rgb: img, width: w, height: h, goldenDir: goldenDir)
            return img
        }
        func share(_ img: [UInt8], _ rows: Range<Int>, _ test: (Int, Int, Int) -> Bool) -> Double {
            var n = 0
            for y in rows { for x in 0..<w { let i = 3 * (y * w + x); if test(Int(img[i]), Int(img[i + 1]), Int(img[i + 2])) { n += 1 } } }
            return Double(n) / Double(rows.count * w)
        }
        let outside = try frame("metal_sf260_outside", WorldCamera(position: p + body * SIMD3(9.5, -8.0, -1.8), target: p + body * SIMD3(-0.8, 0, -0.1), verticalFOVDeg: 38))
        #expect(share(outside, h / 4..<h * 3 / 4) { r, g, b in r > 170 && g > 170 && b > 165 } > 0.02, "white airframe")
        _ = try frame("metal_sf260_tail", WorldCamera(position: p + body * SIMD3(-11, 6.5, -2.6), target: p + body * SIMD3(-1.5, 0, -0.3), verticalFOVDeg: 40))
        r.cockpitView = true
        let view = CockpitView(model), ck = s.cockpitCamera(view: view)
        let inside = try frame("metal_sf260_cockpit", WorldCamera(position: ck.position, target: ck.target, verticalFOVDeg: view.verticalFOVDegrees, up: ck.up, near: 0.05))
        #expect(share(inside, 0..<h / 6) { r, _, b in b > r + 10 && b > 90 } > 0.2, "sky through the windscreen")
    }
}
#endif
