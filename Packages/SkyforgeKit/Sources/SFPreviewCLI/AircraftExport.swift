// SKYFORGE — Apache-2.0
// Writes a detailed aircraft for the web preview: one indexed vertex buffer per body and moving part, plus the joints.
// Vertex (20 bytes): position int16 ×3 in units of `scale`, material uint8, 0, normal int16 ×3, 0 0, colour uint8 ×3
// (square root of linear), surface field uint8 (0 … 255 = −1 … 1). 8-bit normals show as facets in the paint's shine.
import Foundation
import SFFlightModel
import SFPreview

enum AircraftExport {
    /// `shade` darkens every vertex by how closed in it is (`Occlusion`), which the web preview's renderer can't work out itself.
    static func write(_ source: AircraftModel, to dir: URL, shade: Bool = false) throws {
        let m = shade ? Occlusion.shaded(source) : source
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var bin = Data()
        func mesh(_ s: TriangleSoup) -> [String: Any] {
            let reach = max(0.01, s.positions.map { max(abs($0.x), abs($0.y), abs($0.z)) }.max() ?? 1)
            let scale = reach / 32_700
            var seen: [SIMD32<UInt8>: UInt32] = [:], vertices = Data(), indices: [UInt32] = []
            for t in 0..<s.triangleCount {
                for k in 0..<3 {
                    let p = s.positions[3 * t + k] / scale, n = s.normals[3 * t + k], c = s.colour(t, k)
                    func i16(_ x: Float) -> UInt16 { UInt16(bitPattern: Int16(max(-32_767, min(32_767, x.rounded())))) }
                    func u8(_ x: Float) -> UInt8 { UInt8(max(0, min(255, (max(0, x).squareRoot() * 255).rounded()))) }
                    let x = i16(p.x), y = i16(p.y), z = i16(p.z)
                    let f = UInt8(max(0, min(255, ((s.field(t, k) + 1) * 127.5).rounded())))
                    var v = SIMD32<UInt8>.zero
                    for (i, w) in [x, y, z, UInt16(s.material[t].rawValue), i16(n.x * 32_767), i16(n.y * 32_767), i16(n.z * 32_767)].enumerated() {
                        v[2 * i] = UInt8(w & 255); v[2 * i + 1] = UInt8(w >> 8)
                    }
                    v[16] = u8(c.x); v[17] = u8(c.y); v[18] = u8(c.z); v[19] = f
                    if let i = seen[v] { indices.append(i) } else {
                        let i = UInt32(seen.count); seen[v] = i; indices.append(i)
                        for b in 0..<20 { vertices.append(v[b]) }
                    }
                }
            }
            let vo = bin.count; bin.append(vertices)
            let io = bin.count; indices.withUnsafeBytes { bin.append(contentsOf: $0) }
            return ["scale": Double(scale), "vertexOffset": vo, "vertexCount": seen.count, "indexOffset": io, "indexCount": indices.count]
        }
        func vec(_ v: SIMD3<Double>) -> [Double] { [v.x, v.y, v.z] }
        func part(_ p: MovingPart) -> [String: Any] {
            var o: [String: Any] = ["name": p.name, "mesh": mesh(p.mesh), "joints": p.joints.map { j -> [String: Any] in
                ["motion": j.motion.rawValue, "channel": j.channel.name, "pivot": vec(j.pivot), "axis": vec(j.axis),
                 "keys": j.keys.map { [$0.x, $0.y] }, "clamped": j.clamped]
            }]
            if let c = p.control { o["control"] = c }
            if let v = p.visibility { o["visible"] = ["channel": v.channel.name, "min": max(v.min, -1e9), "max": min(v.max, 1e9)] }
            return o
        }
        let json: [String: Any] = [
            "id": m.id, "exterior": mesh(m.exterior), "exteriorParts": m.exteriorParts.map(part),
            "cabin": mesh(m.cabin), "cabinParts": m.cabinParts.map(part),
            "screens": m.screens.map { ["id": $0.id, "corners": $0.corners.map(vec), "width": $0.pixelWidth, "height": $0.pixelHeight] as [String: Any] },
            "propellers": m.propellers.map { ["engine": $0.engine, "centre": vec($0.centre), "radius": $0.radius, "blades": $0.blades] as [String: Any] },
            "eye": vec(m.eye), "lookDown": m.lookDown, "fov": m.verticalFOVDegrees,
        ]
        try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]).write(to: dir.appendingPathComponent("model.json"))
        try bin.write(to: dir.appendingPathComponent("model.bin"))
    }
}
