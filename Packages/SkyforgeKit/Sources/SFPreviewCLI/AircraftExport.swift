// SKYFORGE — Apache-2.0
// sfpreview aircraft <id> <out folder>: a detailed aircraft as one compact binary mesh and a JSON rig, for web previews.
import Foundation
import SFFlightModel
import SFPreview
import SFQuickFlight
import SFInstruments

enum AircraftExport {
    /// Vertex: position 3 × Int16 (0.2 mm steps), surface data Int8, material UInt8, normal 3 × Int8, pad, colour 3 × UInt8 (square root), pad.
    static let unitsPerMetre = 5_000.0

    static func write(_ m: AircraftModel, to folder: URL) throws {
        var vertices = Data(), indices = Data()
        var vertexCount = 0, indexCount = 0
        func mesh(_ s: TriangleSoup) -> [String: Any] {
            var out: [String: Any] = [:]
            // Solid first, then glazing, so each draws in one call.
            for (key, glass) in [("solid", false), ("glass", true)] {
                let base = vertexCount, first = indexCount
                var seen: [Data: UInt32] = [:]
                for t in 0..<s.triangleCount where (s.material[t] == .canopy) == glass {
                    for k in 0..<3 {
                        let p = s.positions[3 * t + k], n = s.normals[3 * t + k], c = s.colour(t, k)
                        var d = Data(capacity: 16)
                        func i16(_ v: Float) { let q = Int16(max(-32_767, min(32_767, (Double(v) * unitsPerMetre).rounded()))); withUnsafeBytes(of: q.littleEndian) { d.append(contentsOf: $0) } }
                        func i8(_ v: Float) { d.append(UInt8(bitPattern: Int8(max(-127, min(127, (v * 127).rounded()))))) }
                        i16(p.x); i16(p.y); i16(p.z)
                        i8(s.field(t, k)); d.append(s.material[t].rawValue)
                        i8(n.x); i8(n.y); i8(n.z); d.append(0)
                        for v in [c.x, c.y, c.z] { d.append(UInt8(max(0, min(255, (max(0, v).squareRoot() * 255).rounded())))) }
                        d.append(0)
                        let i: UInt32
                        if let e = seen[d] { i = e } else { i = UInt32(vertexCount - base); seen[d] = i; vertices.append(d); vertexCount += 1 }
                        withUnsafeBytes(of: (UInt32(base) + i).littleEndian) { indices.append(contentsOf: $0) }
                        indexCount += 1
                    }
                }
                out[key] = [first, indexCount - first]
            }
            return out
        }
        func v(_ p: SIMD3<Double>) -> [Double] { [p.x, p.y, p.z].map { ($0 * 1e6).rounded() / 1e6 } }
        func part(_ p: MovingPart) -> [String: Any] {
            var o = mesh(p.mesh)
            o["name"] = p.name
            o["joints"] = p.joints.map { j in
                ["motion": j.motion.rawValue, "channel": j.channel.name, "pivot": v(j.pivot), "axis": v(j.axis), "clamped": j.clamped, "keys": j.keys.map { [$0.x, $0.y] }] as [String: Any]
            }
            if let s = p.visibility { o["visibility"] = ["channel": s.channel.name, "min": max(s.min, -1e9), "max": min(s.max, 1e9)] as [String: Any] }
            if let c = p.control { o["control"] = c }
            return o
        }
        var root: [String: Any] = ["id": m.id, "unitsPerMetre": unitsPerMetre, "eye": v(m.eye), "lookDown": m.lookDown, "fov": m.verticalFOVDegrees]
        root["exterior"] = mesh(m.exterior); root["exteriorParts"] = m.exteriorParts.map(part)
        root["cabin"] = mesh(m.cabin); root["cabinParts"] = m.cabinParts.map(part)
        root["screens"] = m.screens.map { ["id": $0.id, "corners": $0.corners.map(v), "width": $0.pixelWidth, "height": $0.pixelHeight] as [String: Any] }
        root["propellers"] = m.propellers.map { ["engine": $0.engine, "centre": v($0.centre), "radius": $0.radius, "blades": $0.blades] as [String: Any] }
        root["vertexBytes"] = vertices.count; root["indexCount"] = indexCount
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try (vertices + indices).write(to: folder.appendingPathComponent("model.bin"))
        try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys]).write(to: folder.appendingPathComponent("model.json"))
        try faces(m, to: folder)
        print("sfpreview: \(m.id): \(m.triangleCount) triangles, \(vertexCount) vertices, \((vertices.count + indices.count) / 1024) KB")
    }

    /// Every instrument face as a picture, from a few seconds of the aircraft's own approach.
    static func faces(_ m: AircraftModel, to folder: URL) throws {
        var s = QuickFlightSession(world: QuickFlightWorld(), start: .final, aircraft: Seminole.config, approachSpeed: 45.3, approachFlaps: 0.625)
        s.setSpeeds(.seminole)
        for _ in 0..<480 { s.step() }
        for f in m.screens {
            guard let id = SeminolePanel.Screen(rawValue: f.id) else { continue }
            let img = Raster2D.render(SeminolePanel.draw(id, s.data), width: f.pixelWidth, height: f.pixelHeight)
            try PNGEncoder.encodeRGB(width: f.pixelWidth, height: f.pixelHeight, rgb: img.bytes()).write(to: folder.appendingPathComponent("face-\(f.id).png"))
        }
    }
}
