// SKYFORGE — Apache-2.0
import Testing
import Foundation
@testable import SFQuickFlight
import SFFlightModel
import SFInstruments
import SFPreview
import SFSystems

@Suite struct SF260ModelTests {
    typealias V = SIMD3<Double>
    static let model = SF260Model.model
    private func part(_ n: String) throws -> MovingPart { try #require((Self.model.exteriorParts + Self.model.cabinParts).first { $0.name == n }, "\(n)") }
    private func middle(_ p: MovingPart, _ pose: RigPose) -> V {
        let t = p.transform(pose), all = p.mesh.positions
        return t.apply(all.reduce(V.zero) { $0 + V(Double($1.x), Double($1.y), Double($1.z)) } / Double(all.count))
    }

    @Test func meshIsSoundAndFitsThePublishedSize() {
        let m = Self.model, whole = m.exteriorAtRest
        #expect(m.triangleCount < 850_000)
        var lo = SIMD3<Float>(repeating: 1e9), hi = SIMD3<Float>(repeating: -1e9)
        for p in whole.positions {
            lo = SIMD3(min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)); hi = SIMD3(max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z))
        }
        for soup in [m.exterior, m.cabin] + (m.exteriorParts + m.cabinParts).map(\.mesh) {
            let bad = zip(soup.positions, soup.normals).filter { abs(($1 * $1).sum() - 1) >= 0.02 || !$0.x.isFinite }
            #expect(bad.isEmpty, "\(bad.count): \(bad.first.map { "\($0)" } ?? "")")
        }
        // Span 8.35 m, length 7.10 m, height 2.41 m (published).
        #expect(abs((hi.y - lo.y) - 8.35) < 0.08, "span \(hi.y - lo.y)")
        #expect(abs((hi.x - lo.x) - 7.10) < 0.15, "length \(hi.x - lo.x)")
        #expect(abs((1.02 - lo.z) - 2.41) < 0.10, "height \(1.02 - lo.z)")
        #expect(abs(hi.z - 1.02) < 0.02, "wheels at \(hi.z)")
    }

    @Test func controlsMoveTheRightWay() throws {
        let rest = RigPose()
        func moved(_ n: String, _ c: RigChannel, _ v: Double) throws -> V { let p = try part(n); return middle(p, RigPose([c: v])) - middle(p, rest) }
        #expect(try moved("left aileron", .leftAileron, 0.3).z > 0.02)
        #expect(try moved("right aileron", .rightAileron, 0.3).z > 0.02)
        #expect(try moved("right flap", .flap, 0.6).z > 0.05)
        #expect(try moved("left flap", .flap, 0.6).z > 0.05)
        #expect(try moved("rudder", .rudder, 0.3).y > 0.02)
        let lift = try moved("elevator", .elevator, -0.4).z
        #expect(lift < -0.02, "stick back lifts the elevator: \(lift)")
        #expect(try moved("left stick", .yokePitch, 1).x < -0.03 && moved("right stick", .yokePitch, 1).x < -0.03)
        #expect(try moved("left stick", .yokeRoll, 1).y > 0.03)
        #expect(try moved("gear lever", .gearLever, 1).z > 0.01)
        // Up is on for the panel switches.
        #expect(try moved("BATT switch", .switch("battery"), 1).z < -0.004)
        // The canopy and its frame inside slide back together.
        let glass = try moved("canopy", .switch("canopy"), 1), frame = try moved("canopy frame", .switch("canopy"), 1)
        #expect(glass.x < -0.8 && MeshKit.length(glass - frame) < 1e-6)
    }

    @Test func gearFoldsIntoTheAirframe() throws {
        let up = RigPose([.gear: 0]), down = RigPose([.gear: 1])
        for n in ["left main wheel", "right main wheel"] {
            let p = try part(n), a = middle(p, up)
            #expect(abs(a.y) < 0.75 && a.z < 0.56, "\(n) folds inward: \(a)")
            #expect(middle(p, down).z > 0.78)
        }
        let nose = middle(try part("nose wheel"), up)
        #expect(nose.x < 1.3 && nose.z < 0.36, "nose wheel folds back: \(nose)")
    }

    /// Raised, lowered or on the way: nothing of the main gear comes out of the top of the wing.
    @Test func mainGearStaysBelowTheUpperSkin() throws {
        let gear = Self.model.exteriorParts.filter { $0.name.hasPrefix("right main") }
        #expect(gear.count == 5)
        // The upper skin's height over a grid of the root, from its own function.
        func top(_ x: Double, _ y: Double) -> Double? {
            var a = 0.0, b = 1.0
            guard x < SF260Shape.wingPoint(y, a, side: -1).x, x > SF260Shape.wingPoint(y, b, side: -1).x else { return nil }
            for _ in 0..<24 { let m = (a + b) / 2; if SF260Shape.wingPoint(y, m, side: -1).x > x { a = m } else { b = m } }
            return SF260Shape.wingPoint(y, a, side: -1).z
        }
        var closest = 1.0, at = ""
        for p in gear {
            let points = stride(from: 0, to: p.mesh.positions.count, by: 5).map { p.mesh.positions[$0] }
            for step in 0...20 {
                let t = p.transform(RigPose([.gear: Double(step) / 20]))
                for v in points {
                    let q = t.apply(V(Double(v.x), Double(v.y), Double(v.z)))
                    if q.z < 0.45, let h = top(q.x, q.y), q.z - h < closest { closest = q.z - h; at = "\(p.name), gear \(Double(step) / 20)" }
                }
            }
        }
        #expect(closest > 0.004, "\(closest) m under the skin: \(at)")
    }

    /// One propeller that turns clockwise from the cockpit, as Lycoming engines do.
    @Test func propellerTurnsClockwise() throws {
        for n in ["A", "B"] {
            let p = try part("propeller blade \(n)"), far = p.mesh.positions.max { abs($0.y) < abs($1.y) }!, q = V(Double(far.x), Double(far.y), Double(far.z))
            let a = p.transform(RigPose()).apply(q), t = p.transform(RigPose([.propeller(0): 0.2])).apply(q)
            #expect((t.z - a.z) * a.y > 0)
        }
    }

    @Test func everySwitchFollowsItsSystem() throws {
        var s = QuickFlightSession(world: QuickFlightWorld(), start: .runway, aircraft: SF260.config, coldAndDark: true)
        #expect(SF260Model.targets(s)[.switch("battery")] == 0)
        s.systems.set(.battery, to: 1); s.systems.set(.fuelSelector(0), to: 2)
        let t = SF260Model.targets(s)
        #expect(t[.switch("battery")] == 1 && t[.switch("fuel.0")] == 2)
        let animated: Set<RigChannel> = [.yokePitch, .yokeRoll, .pedals, .brakes, .flapLever, .trim, .needle("compass"), .switch("canopy")]
        for p in Self.model.cabinParts {
            for j in p.joints where !animated.contains(j.channel) && !j.channel.name.hasPrefix("engine.") { #expect(t[j.channel] != nil, "\(p.name): \(j.channel.name)") }
        }
        #expect(s.rigEngines.count == 1)
    }

    /// Every control in the cabin works something, and tapping through a cold start ends with the engine running.
    @Test func itStartsFromTheCockpitSwitches() throws {
        var s = QuickFlightSession(world: QuickFlightWorld(), start: .runway, aircraft: SF260.config, coldAndDark: true)
        let controls = Set(Self.model.cabinParts.compactMap(\.control))
        for id in controls where !["mixture", "propeller", "throttleShare"].contains(String(id.split(separator: ".")[0])) { #expect(s.cockpitTap(id) != nil, "\(id)") }
        func tap(_ id: String) throws {
            #expect(controls.contains(id), "\(id)")
            let t = try #require(s.cockpitTap(id)); s.systems.set(t.id, to: t.value)
        }
        func run(_ t: Double) { for _ in 0..<Int(t * 120) { s.step() } }
        s.systems.set(.mixture(0), to: 1); s.systems.set(.propeller(0), to: 1)
        for _ in 0..<4 where s.systems.value(.fuelSelector(0)) == 0 { try tap("fuelSelector.0") }
        for m in ["left", "right"] { try tap("mag.0.\(m)") }
        for id in ["battery", "generator.0", "fuelPump.0"] { try tap(id) }
        run(3); try tap("starter.0"); run(6); s.systems.set(.starter(0), to: 0)
        try tap("avionics"); run(2)
        #expect(s.powerplant!.engines.allSatisfy { $0.firing && $0.rpm > 500 })
        #expect(s.data.displayPowered)
        var rig = RigAnimator()
        for _ in 0..<60 { s.animate(&rig, dt: 1.0 / 30) }
        #expect(rig.pose[.propellerBlur(0)] > 0.5 && rig.pose[.switch("battery")] > 0.95 && rig.pose[.gearLever] > 0.95)
    }

    @Test func screensFaceThePilotAndDraw() throws {
        let m = Self.model
        #expect(m.screens.count == SF260Panel.Screen.allCases.count)
        var s = QuickFlightSession(world: QuickFlightWorld(), start: .final, aircraft: SF260.config, approachSpeed: 43.7, approachFlaps: 0.4)
        for _ in 0..<60 { s.step() }
        for c in m.screens {
            let across = c.corners[1] - c.corners[0], down = c.corners[3] - c.corners[0]
            #expect(MeshKit.dot(MeshKit.cross(down, across), m.eye - c.corners[0]) > 0, "\(c.id) faces the pilot")
            let id = try #require(SF260Panel.Screen(rawValue: c.id)), size = id.size
            #expect(abs(MeshKit.length(across) - size.width) < 1e-6)
            #expect(abs(Double(c.pixelWidth) / Double(c.pixelHeight) * size.height / size.width - 1) < 0.01, "\(c.id) isn't stretched")
            #expect(SF260Panel.draw(id, s.data).primitiveCount > 4)
        }
        // Bad data must not reach the drawing.
        var bad = s.data
        bad.engines[0].rpm = .nan; bad.volts = .infinity; bad.amps = .nan; bad.loadFactor = .nan; bad.indicatedAirspeedKt = .nan
        for id in SF260Panel.Screen.allCases {
            for command in SF260Panel.draw(id, bad).commands {
                if case let .fill(p, _) = command { #expect(p.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "\(id)") }
            }
        }
    }

    @Test func nothingOfTheWingShowsInTheCabin() {
        for p in Self.model.exterior.positions where abs(p.y) < 0.50 && p.x < 0.3 && p.x > -0.8 && p.z > 0.0 && p.z < 0.34 {
            #expect(Double(abs(p.y)) > SF260Shape.halfWidth(Double(p.x), z: Double(p.z), grow: -0.03), "\(p)")
        }
    }
}
