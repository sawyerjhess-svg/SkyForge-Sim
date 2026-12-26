// SKYFORGE — Apache-2.0
// A detailed aircraft: a fixed exterior, a fixed cabin, and parts that move on named channels (`RigChannel`).
// Everything is modelled at rest in body axes (x forward, y right, z down, origin at the centre of gravity), so a
// renderer that ignores the parts' joints still draws a complete aircraft with neutral controls.
import Foundation
import SFFlightModel

/// A piece of the aircraft that moves as one rigid body.
public struct MovingPart: Sendable {
    public var name: String
    public var mesh: TriangleSoup
    /// Applied in order, the joint nearest the part first.
    public var joints: [RigJoint]
    public var visibility: RigVisibility?
    /// A cockpit control the pilot can touch: its switch id, for hit testing and the systems panel.
    public var control: String?

    public init(name: String, mesh: TriangleSoup, joints: [RigJoint], visibility: RigVisibility? = nil, control: String? = nil) {
        self.name = name; self.mesh = mesh; self.joints = joints; self.visibility = visibility; self.control = control
    }
    public func transform(_ pose: RigPose) -> RigTransform { joints.transform(pose) }
}

/// A live display or dial face on the panel. The app draws instrument `id` into a texture for these corners.
public struct CockpitScreen: Sendable, Equatable {
    public var id: String
    /// As the pilot sees them: top-left, top-right, bottom-right, bottom-left.
    public var corners: [SIMD3<Double>]
    /// Texture size that gives sharp text at the closest view.
    public var pixelWidth: Int, pixelHeight: Int
    public init(id: String, corners: [SIMD3<Double>], pixelWidth: Int, pixelHeight: Int) {
        self.id = id; self.corners = corners; self.pixelWidth = pixelWidth; self.pixelHeight = pixelHeight
    }
}

/// The blurred disc of a turning propeller, drawn while `RigChannel.propellerBlur(engine)` is above zero.
public struct PropellerDisc: Sendable, Equatable {
    public var engine: Int
    public var centre: SIMD3<Double>
    public var radius: Double
    public var blades: Int
    public init(engine: Int, centre: SIMD3<Double>, radius: Double, blades: Int) {
        self.engine = engine; self.centre = centre; self.radius = radius; self.blades = blades
    }
}

public struct AircraftModel: Sendable {
    public var id: String
    public var exterior: TriangleSoup
    public var exteriorParts: [MovingPart]
    public var cabin: TriangleSoup
    public var cabinParts: [MovingPart]
    public var screens: [CockpitScreen]
    public var propellers: [PropellerDisc]
    /// Pilot's eye, the default view angle below the horizon (rad) and the vertical field of view (degrees).
    public var eye: SIMD3<Double>
    public var lookDown: Double
    public var verticalFOVDegrees: Double
    /// Landing and taxi light, when it is not at the nose.
    public var landingLight: SIMD3<Double>?
    /// Painted on the aircraft and shown on its flight display.
    public var registration = ""
    /// The stall warning is a reed blown by the airflow, not an electric horn.
    public var stallReed = false

    public init(id: String, exterior: TriangleSoup, exteriorParts: [MovingPart] = [], cabin: TriangleSoup, cabinParts: [MovingPart] = [],
                screens: [CockpitScreen] = [], propellers: [PropellerDisc] = [], eye: SIMD3<Double>, lookDown: Double, verticalFOVDegrees: Double = 62,
                landingLight: SIMD3<Double>? = nil) {
        self.id = id; self.exterior = exterior; self.exteriorParts = exteriorParts; self.cabin = cabin; self.cabinParts = cabinParts
        self.screens = screens; self.propellers = propellers; self.eye = eye; self.lookDown = lookDown; self.verticalFOVDegrees = verticalFOVDegrees
        self.landingLight = landingLight
    }

    /// Moves the whole aircraft, hinges and displays included, relative to its centre of gravity.
    public mutating func move(_ d: SIMD3<Double>) {
        let f = SIMD3(Float(d.x), Float(d.y), Float(d.z))
        func shift(_ s: inout TriangleSoup) { for i in s.positions.indices { s.positions[i] += f } }
        func shift(_ p: inout MovingPart) { shift(&p.mesh); for i in p.joints.indices { p.joints[i].pivot += d } }
        shift(&exterior); shift(&cabin)
        for i in exteriorParts.indices { shift(&exteriorParts[i]) }
        for i in cabinParts.indices { shift(&cabinParts[i]) }
        for i in screens.indices { for j in screens[i].corners.indices { screens[i].corners[j] += d } }
        for i in propellers.indices { propellers[i].centre += d }
        eye += d
        if let l = landingLight { landingLight = l + d }
    }

    public var triangleCount: Int {
        exterior.triangleCount + cabin.triangleCount + (exteriorParts + cabinParts).reduce(0) { $0 + $1.mesh.triangleCount }
    }
    /// The whole exterior at rest as one mesh (AI traffic, previews, the CPU renderer).
    public var exteriorAtRest: TriangleSoup { exteriorParts.reduce(into: exterior) { $0.append($1.mesh) } }
    /// Every channel the parts react to.
    public var channels: Set<RigChannel> { Set((exteriorParts + cabinParts).flatMap { $0.joints.map(\.channel) }) }
}

extension TriangleSoup {
    /// Adds another soup with the same origin.
    public mutating func append(_ o: TriangleSoup) {
        precondition(origin == o.origin)
        if !o.vertexAlbedo.isEmpty && vertexAlbedo.isEmpty { vertexAlbedo = albedo.flatMap { [$0, $0, $0] } }
        if !o.vertexField.isEmpty && vertexField.isEmpty { vertexField = [Float](repeating: 0, count: 3 * triangleCount) }
        let before = triangleCount
        positions += o.positions; normals += o.normals; albedo += o.albedo; material += o.material
        if !vertexAlbedo.isEmpty { vertexAlbedo += o.vertexAlbedo.isEmpty ? o.albedo.flatMap { [$0, $0, $0] } : o.vertexAlbedo }
        if !vertexField.isEmpty { vertexField += o.vertexField.isEmpty ? [Float](repeating: 0, count: 3 * o.triangleCount) : o.vertexField }
        assert(before + o.triangleCount == triangleCount)
    }

    /// The soup moved by a rigid transform.
    public func transformed(_ t: RigTransform) -> TriangleSoup {
        var s = self
        func d(_ v: SIMD3<Float>) -> SIMD3<Double> { SIMD3(Double(v.x), Double(v.y), Double(v.z)) }
        func f(_ v: SIMD3<Double>) -> SIMD3<Float> { SIMD3(Float(v.x), Float(v.y), Float(v.z)) }
        for i in s.positions.indices { s.positions[i] = f(t.apply(d(s.positions[i]))); s.normals[i] = f(t.direction(d(s.normals[i]))) }
        return s
    }

    /// Mirror image across the aircraft's centre plane (y → −y), winding kept outward.
    public func mirroredY() -> TriangleSoup {
        var s = self
        func m(_ v: SIMD3<Float>) -> SIMD3<Float> { SIMD3(v.x, -v.y, v.z) }
        for t in 0..<triangleCount {
            for (k, j) in [(0, 0), (1, 2), (2, 1)] {
                s.positions[3 * t + k] = m(positions[3 * t + j]); s.normals[3 * t + k] = m(normals[3 * t + j])
                if !vertexAlbedo.isEmpty { s.vertexAlbedo[3 * t + k] = vertexAlbedo[3 * t + j] }
                if !vertexField.isEmpty { s.vertexField[3 * t + k] = vertexField[3 * t + j] }
            }
        }
        return s
    }
}
