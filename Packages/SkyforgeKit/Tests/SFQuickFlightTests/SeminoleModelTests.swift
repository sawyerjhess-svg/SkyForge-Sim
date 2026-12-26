// SKYFORGE — Apache-2.0
import Testing
import Foundation
@testable import SFQuickFlight
import SFFlightModel
import SFInstruments
import SFPreview
import SFSystems

@Suite struct SeminoleModelTests {
    typealias V = SIMD3<Double>
    static let model = SeminoleModel.model
    private func part(_ n: String) throws -> MovingPart { try #require((Self.model.exteriorParts + Self.model.cabinParts).first { $0.name == n }) }
    private func middle(_ p: MovingPart, _ pose: RigPose) -> V {
        let t = p.transform(pose), all = p.mesh.positions
        return t.apply(all.reduce(V.zero) { $0 + V(Double($1.x), Double($1.y), Double($1.z)) } / Double(all.count))
    }

    @Test func meshIsSoundAndFitsThePublishedSize() {
        let m = Self.model, whole = m.exteriorAtRest
        #expect(m.triangleCount < 420_000)
        var lo = SIMD3<Float>(repeating: 1e9), hi = SIMD3<Float>(repeating: -1e9)
        for (p, n) in zip(whole.positions, whole.normals) {
            lo = SIMD3(min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)); hi = SIMD3(max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z))
            #expect(abs((n * n).sum() - 1) < 0.02)
        }
        // Span 11.75 m, length 8.41 m, height 2.59 m (published).
        #expect(abs((hi.y - lo.y) - 11.75) < 0.08, "span \(hi.y - lo.y)")
        #expect(abs((hi.x - lo.x) - 8.41) < 0.12, "length \(hi.x - lo.x)")
        #expect(abs((1.12 - lo.z) - 2.62) < 0.08, "height \(1.12 - lo.z), with the beacon")
        #expect(abs(hi.z - 1.12) < 0.02, "wheels at \(hi.z)")
        #expect(abs(whole.positions.reduce(0) { $0 + $1.y } / Float(whole.positions.count)) < 0.1)
    }

    @Test func controlsMoveTheRightWay() throws {
        let rest = RigPose()
        func moved(_ n: String, _ c: RigChannel, _ v: Double) throws -> V { let p = try part(n); return middle(p, RigPose([c: v])) - middle(p, rest) }
        #expect(try moved("left aileron", .leftAileron, 0.3).z > 0.02)
        #expect(try moved("right aileron", .rightAileron, 0.3).z > 0.02)
        #expect(try moved("right flap", .flap, 0.6).z > 0.05)
        #expect(try moved("rudder", .rudder, 0.3).y > 0.02)
        #expect(try moved("anti-servo tab", .elevator, -0.2).z < -0.05, "stick back lifts the tab")
        #expect(try moved("left yoke", .yokePitch, 1).x < -0.1)
        #expect(try moved("left throttle", .throttle(1), 1).x > 0.08)
        #expect(try moved("right mixture", .mixture(0), 1).x > 0.08)
        #expect(try moved("left throttle", .throttle(0), 1) == .zero, "each lever belongs to one engine")
        #expect(try moved("gear lever", .gearLever, 1).z > 0.01)
        #expect(try moved("left seat right pedal", .pedals, 1).x > 0.05)
        #expect(try moved("left seat left pedal", .pedals, 1).x < -0.05)
    }

    @Test func gearFoldsIntoTheAirframe() throws {
        let up = RigPose([.gear: 0]), down = RigPose([.gear: 1])
        for (n, y) in [("left main wheel", -0.9), ("right main wheel", 0.9)] {
            let p = try part(n), a = middle(p, up)
            #expect(abs(a.y - y) < 0.15 && a.z < 0.35, "\(n) retracts inboard into the wing: \(a)")
            #expect(middle(p, down).z > 0.85)
        }
        let nose = middle(try part("nose wheel"), up)
        #expect(nose.x < 1.5 && abs(nose.z) < 0.3, "nose wheel folds back: \(nose)")
    }

    @Test func propellersTurnOppositeWaysAndFeather() throws {
        // A blade tip starting at 3 o'clock from the cockpit: the left propeller takes it down, the right one up.
        func tip(_ n: String, _ pose: RigPose) throws -> V {
            let p = try part(n), hub = p.mesh.positions.max { abs($0.y) < abs($1.y) }!
            return p.transform(pose).apply(V(Double(hub.x), Double(hub.y), Double(hub.z)))
        }
        for (i, side) in ["right", "left"].enumerated() {
            let blade = ["A", "B"].map { "\(side) propeller blade \($0)" }
            for b in blade {
                let a = try tip(b, RigPose()), t = try tip(b, RigPose([.propeller(i): 0.2]))
                let outward = a.y - (i == 0 ? 1.0 : -1.0) * SeminoleShape.engineY
                #expect((t.z - a.z) * outward * (i == 0 ? -1 : 1) > 0, "\(b)")
                // Feathered, the blade lies along the airflow.
                let p = try part(b), pose = RigPose([.bladePitch(i): 1])
                let x = p.mesh.positions.map { p.transform(pose).apply(V(Double($0.x), Double($0.y), Double($0.z))).x }
                let flat = p.mesh.positions.map { Double($0.x) }
                #expect(x.max()! - x.min()! > 2 * (flat.max()! - flat.min()!), "\(b)")
            }
        }
    }

    @Test func everySwitchFollowsItsSystem() throws {
        var s = QuickFlightSession(world: QuickFlightWorld(), start: .runway, aircraft: Seminole.config, coldAndDark: true)
        let cold = SeminoleModel.targets(s)
        #expect(cold[.switch("battery")] == 0 && cold[.switch("mag.0.left")] == 0)
        s.systems.set(.battery, to: 1); s.systems.set(.magnetos(1), to: Double(MagnetoSwitch.both.rawValue)); s.systems.set(.cowlFlaps(0), to: 1)
        let t = SeminoleModel.targets(s)
        #expect(t[.switch("battery")] == 1 && t[.switch("mag.1.left")] == 1 && t[.switch("mag.1.right")] == 1 && t[.switch("mag.0.left")] == 0)
        #expect(t[.cowlFlap(0)] == 1)
        // Every switch in the cabin has a source, or is moved by the animator.
        let animated: Set<RigChannel> = [.yokePitch, .yokeRoll, .pedals, .brakes, .flapLever, .trim, .needle("compass")]
        for p in Self.model.cabinParts {
            for j in p.joints where !animated.contains(j.channel) && !j.channel.name.hasPrefix("engine.") { #expect(t[j.channel] != nil, "\(p.name): \(j.channel.name)") }
        }
        #expect(s.rigEngines.count == 2)
    }

    @Test func screensFaceThePilotAndDraw() throws {
        let m = Self.model
        #expect(m.screens.count == SeminolePanel.Screen.allCases.count)
        var s = QuickFlightSession(world: QuickFlightWorld(), start: .final, aircraft: Seminole.config, approachSpeed: 45.3, approachFlaps: 0.625)
        for _ in 0..<60 { s.step() }
        for c in m.screens {
            let across = c.corners[1] - c.corners[0], down = c.corners[3] - c.corners[0]
            let face = MeshKit.cross(down, across)
            #expect(MeshKit.dot(face, m.eye - c.corners[0]) > 0, "\(c.id) faces the pilot")
            let id = try #require(SeminolePanel.Screen(rawValue: c.id)), size = id.size
            #expect(abs(MeshKit.length(across) - size.width) < 1e-6)
            #expect(abs(Double(c.pixelWidth) / Double(c.pixelHeight) - size.width / size.height) < 0.03)
            #expect(SeminolePanel.draw(id, s.data).primitiveCount > 4)
        }
        // Bad data must not reach the drawing.
        var bad = s.data
        bad.engines[0].rpm = .nan; bad.volts = .infinity; bad.amps = .nan
        for id in SeminolePanel.Screen.allCases {
            for command in SeminolePanel.draw(id, bad).commands {
                if case let .fill(p, _) = command { #expect(p.allSatisfy { $0.x.isFinite && $0.y.isFinite }) }
            }
        }
    }

    @Test func nothingOfTheWingShowsInTheCabin() {
        for p in Self.model.exterior.positions where abs(p.y) < 0.62 && p.x < 1.0 && p.x > -1.3 && p.z > 0.0 && p.z < 0.30 {
            #expect(Double(abs(p.y)) > SeminoleShape.halfWidth(Double(p.x), z: Double(p.z), grow: -0.03), "\(p)")
        }
    }
}
