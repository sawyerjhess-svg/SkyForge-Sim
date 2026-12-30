// SKYFORGE — Apache-2.0
// Bakes soft shade into a detailed aircraft's colours: corners, gaps and wells get darker the more the airframe around
// them hides the sky. Rays go out from every vertex against the whole aircraft at rest, glass left out.
import Foundation
import SFPreview

struct Occlusion: Sendable {
    typealias F3 = SIMD3<Float>
    /// Boxes of a binary tree over the triangles; a leaf holds `count` triangles from `first`, a branch its right child in `first`.
    struct Node { var lo: F3, hi: F3, first: Int32, count: Int32 }
    private(set) var nodes: [Node] = []
    private(set) var tri: [(a: F3, u: F3, v: F3)] = []

    init(_ soups: [TriangleSoup]) {
        var t: [(a: F3, u: F3, v: F3)] = []
        for s in soups {
            for i in 0..<s.triangleCount where s.material[i] != .canopy {
                let a = s.positions[3 * i], u = s.positions[3 * i + 1] - a, v = s.positions[3 * i + 2] - a
                t.append((a, u, v))
            }
        }
        var order = Array(0..<t.count)
        let mid = t.map { $0.a + ($0.u + $0.v) / 3 }
        var out: [Node] = []
        func build(_ lo: Int, _ hi: Int) {
            var a = F3(repeating: 1e9), b = F3(repeating: -1e9), ca = a, cb = b
            for k in lo..<hi {
                let q = t[order[k]]
                for p in [q.a, q.a + q.u, q.a + q.v] { a = pointwiseMin(a, p); b = pointwiseMax(b, p) }
                ca = pointwiseMin(ca, mid[order[k]]); cb = pointwiseMax(cb, mid[order[k]])
            }
            let me = out.count
            out.append(Node(lo: a, hi: b, first: Int32(lo), count: Int32(hi - lo)))
            guard hi - lo > 4 else { return }
            let e = cb - ca, axis = e.x > e.y && e.x > e.z ? 0 : (e.y > e.z ? 1 : 2), cut = (ca[axis] + cb[axis]) / 2
            var m = lo
            for k in lo..<hi where mid[order[k]][axis] < cut { order.swapAt(k, m); m += 1 }
            if m == lo || m == hi { m = (lo + hi) / 2 }
            build(lo, m)
            out[me].first = Int32(out.count); out[me].count = 0
            build(m, hi)
        }
        if !t.isEmpty { build(0, t.count) }
        nodes = out
        tri = order.map { t[$0] }
    }

    /// Distance to the first triangle, or `reach` when nothing is hit.
    func hit(_ o: F3, _ d: F3, _ reach: Float) -> Float {
        var best = reach, stack = [Int32](), i: Int32 = 0
        stack.reserveCapacity(48)
        let inv = F3(1 / (abs(d.x) < 1e-7 ? 1e-7 : d.x), 1 / (abs(d.y) < 1e-7 ? 1e-7 : d.y), 1 / (abs(d.z) < 1e-7 ? 1e-7 : d.z))
        while true {
            let n = nodes[Int(i)], a = (n.lo - o) * inv, b = (n.hi - o) * inv
            let near = max(0, pointwiseMin(a, b).max()), far = min(best, pointwiseMax(a, b).min())
            if near <= far {
                if n.count == 0 { stack.append(n.first); i += 1; continue }
                for k in Int(n.first)..<Int(n.first + n.count) {
                    let t = tri[k], p = cross(d, t.v), det = (t.u * p).sum()
                    if abs(det) < 1e-12 { continue }
                    let s = o - t.a, u = (s * p).sum() / det
                    if u < 0 || u > 1 { continue }
                    let q = cross(s, t.u), v = (d * q).sum() / det
                    if v < 0 || u + v > 1 { continue }
                    let l = (t.v * q).sum() / det
                    if l > 0, l < best { best = l }
                }
            }
            guard let next = stack.popLast() else { return best }
            i = next
        }
    }
    private func cross(_ a: F3, _ b: F3) -> F3 { F3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }

    /// 1 in the open, toward 0 the more is close by. Cosine-weighted directions, the same set for every point.
    func open(_ p: F3, _ n: F3, reach: Float, rays: Int) -> Float {
        let u0 = abs(n.x) < 0.9 ? F3(1, 0, 0) : F3(0, 1, 0), a = cross(n, u0), l = (a * a).sum().squareRoot(), t = a / l, b = cross(n, t)
        var sum: Float = 0
        for i in 0..<rays {
            let r = ((Float(i) + 0.5) / Float(rays)).squareRoot(), g = Float(i) * 2.399963
            let d = t * (r * cos(g)) + b * (r * sin(g)) + n * max(0.02, 1 - r * r).squareRoot()
            let h = hit(p + n * 0.0015, d, reach) / reach
            sum += h * (2 - h)
        }
        return sum / Float(rays)
    }

    static func shaded(_ m: AircraftModel) -> AircraftModel {
        var m = m
        // Long triangles would carry the shade of their corners right across.
        m.cabin = m.cabin.refined(maxEdge: 0.045)
        let tree = Occlusion([m.exterior, m.cabin] + (m.exteriorParts + m.cabinParts).map(\.mesh))
        func shade(_ s: TriangleSoup, inside: Bool) -> TriangleSoup {
            struct Key: Hashable { var p: F3, n: SIMD3<Int16> }
            var index: [Key: Int32] = [:], points: [(F3, F3)] = [], corner = [Int32](repeating: -1, count: s.positions.count)
            for i in s.positions.indices where s.material[i / 3] != .canopy {
                let n = s.normals[i], k = Key(p: s.positions[i], n: SIMD3<Int16>(Int16(n.x * 500), Int16(n.y * 500), Int16(n.z * 500)))
                if let j = index[k] { corner[i] = j } else { index[k] = Int32(points.count); corner[i] = Int32(points.count); points.append((k.p, n)) }
            }
            var light = [Float](repeating: 1, count: points.count)
            light.withUnsafeMutableBufferPointer { out in
                nonisolated(unsafe) let out = out
                let points = points
                let block = 512
                DispatchQueue.concurrentPerform(iterations: (points.count + block - 1) / block) { b in
                    for i in b * block..<min(points.count, (b + 1) * block) { out[i] = tree.open(points[i].0, points[i].1, reach: inside ? 0.38 : 0.55, rays: 40) }
                }
            }
            var o = s
            o.vertexAlbedo = s.positions.indices.map { i in
                let c = s.colour(i / 3, i % 3)
                guard corner[i] >= 0 else { return c }
                let l = light[Int(corner[i])]
                return c * (inside ? 0.30 + 0.80 * l : 0.30 + 0.70 * min(1, l * 1.06))
            }
            return o
        }
        m.exterior = shade(m.exterior, inside: false); m.cabin = shade(m.cabin, inside: true)
        for i in m.exteriorParts.indices { m.exteriorParts[i].mesh = shade(m.exteriorParts[i].mesh, inside: false) }
        for i in m.cabinParts.indices { m.cabinParts[i].mesh = shade(m.cabinParts[i].mesh, inside: true) }
        return m
    }
}
