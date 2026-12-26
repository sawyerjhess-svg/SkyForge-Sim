// SKYFORGE — Apache-2.0
// Modelling tools for detailed aircraft: lofts, lathes, sweeps, bevelled boxes, flat lettering, and cutting a surface
// along a curve. Cutting puts paint edges, window openings and panel seams into the geometry, so they stay sharp at
// any distance and need no textures.
import Foundation
import SFMath
import SFFlightModel

public struct MeshKit: Sendable {
    public typealias V = SIMD3<Double>
    public typealias C = SIMD3<Float>
    public var soup = TriangleSoup(origin: .zero)
    /// Colour (linear), material and surface data (see `Material.skin`) for what is added next.
    public var colour = C(0.5, 0.5, 0.5)
    public var material = Material.cabin
    public var field: Float = 0

    public init() {}
    public init(_ colour: C, _ material: Material, _ field: Float = 0) { self.colour = colour; self.material = material; self.field = field }
    public mutating func use(_ c: C, _ m: Material, _ f: Float = 0) { colour = c; material = m; field = f }

    // MARK: Vectors
    public static func cross(_ a: V, _ b: V) -> V { V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
    public static func dot(_ a: V, _ b: V) -> Double { (a * b).sum() }
    public static func length(_ a: V) -> Double { (a * a).sum().squareRoot() }
    public static func unit(_ a: V) -> V { let l = length(a); return l > 1e-12 ? a / l : V(1, 0, 0) }
    public static func perpendicular(_ axis: V) -> (V, V) {
        let ax = unit(axis)
        var u = abs(ax.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)
        u = unit(u - ax * dot(u, ax))
        return (u, cross(ax, u))
    }
    static func f(_ v: V) -> C { C(Float(v.x), Float(v.y), Float(v.z)) }

    // MARK: Triangles
    public mutating func triangle(_ a: V, _ b: V, _ c: V, _ na: V, _ nb: V, _ nc: V) {
        let fn = Self.cross(b - a, c - a)
        if Self.dot(fn, fn) < 1e-20 { return }
        let fl = SIMD3<Float>(repeating: field)
        if Self.dot(fn, na + nb + nc) >= 0 {
            soup.add(a, b, c, na: Self.f(na), nb: Self.f(nb), nc: Self.f(nc), ca: colour, cb: colour, cc: colour, material: material, fields: fl)
        } else {
            soup.add(a, c, b, na: Self.f(na), nb: Self.f(nc), nc: Self.f(nb), ca: colour, cb: colour, cc: colour, material: material, fields: fl)
        }
    }
    /// Flat quad whose normal points to the side of `toward` (a direction).
    public mutating func quad(_ a: V, _ b: V, _ c: V, _ d: V, toward: V? = nil) {
        var n = Self.cross(c - a, d - b)
        if Self.length(n) < 1e-14 { n = Self.cross(b - a, c - a) }
        n = Self.unit(n)
        if let t = toward, Self.dot(n, t) < 0 { n = -n }
        triangle(a, b, c, n, n, n); triangle(a, c, d, n, n, n)
    }

    /// A grid of points as a smooth surface. `closed`: columns wrap round. Normals point away from each row's centre
    /// (closed) or to the side of `toward` (open).
    public mutating func loft(_ g: [[V]], closed: Bool = true, toward: V? = nil, inward: Bool = false) {
        let rows = g.count, cols = g.first?.count ?? 0
        guard rows >= 2, cols >= 2 else { return }
        let centre = g.map { r in r.reduce(V.zero, +) / Double(cols) }
        var n = [[V]](repeating: [V](repeating: .zero, count: cols), count: rows)
        for i in 0..<rows {
            for j in 0..<cols {
                let jp = closed ? (j + 1) % cols : min(j + 1, cols - 1), jm = closed ? (j + cols - 1) % cols : max(j - 1, 0)
                var v = Self.cross(g[min(i + 1, rows - 1)][j] - g[max(i - 1, 0)][j], g[i][jp] - g[i][jm])
                let l = Self.length(v)
                guard l > 1e-13 else { continue }
                v /= l
                let out = toward ?? (g[i][j] - centre[i])
                if (Self.dot(v, out) < 0) != inward { v = -v }
                n[i][j] = v
            }
        }
        for i in 0..<rows {
            for j in 0..<cols where n[i][j] == .zero {
                let o = i == 0 ? centre[min(1, rows - 1)] : centre[i - 1]
                let d = centre[i] - o
                n[i][j] = Self.length(d) > 1e-9 ? Self.unit(d) * (inward ? -1 : 1) : V(1, 0, 0)
            }
        }
        for i in 0..<(rows - 1) {
            for j in 0..<(closed ? cols : cols - 1) {
                let k = (j + 1) % cols
                triangle(g[i][j], g[i][k], g[i + 1][k], n[i][j], n[i][k], n[i + 1][k])
                triangle(g[i][j], g[i + 1][k], g[i + 1][j], n[i][j], n[i + 1][k], n[i + 1][j])
            }
        }
    }

    /// A grid of points as one smooth sheet, for shapes that wrap round an edge (wing skins). The side that faces away
    /// from the rows' centres is outward for most of the grid; `flipped` turns it over.
    public mutating func sheet(_ g: [[V]], flipped: Bool = false) {
        let rows = g.count, cols = g.first?.count ?? 0
        guard rows >= 2, cols >= 2 else { return }
        let centre = g.map { r in r.reduce(V.zero, +) / Double(cols) }
        var n = [[V]](repeating: [V](repeating: .zero, count: cols), count: rows)
        var vote = 0.0
        for i in 0..<rows {
            for j in 0..<cols {
                let v = Self.cross(g[min(i + 1, rows - 1)][j] - g[max(i - 1, 0)][j], g[i][min(j + 1, cols - 1)] - g[i][max(j - 1, 0)])
                vote += Self.dot(v, g[i][j] - centre[i])
                n[i][j] = v
            }
        }
        let sign = (vote < 0) != flipped ? -1.0 : 1.0
        for i in 0..<rows { for j in 0..<cols { n[i][j] = Self.length(n[i][j]) > 1e-14 ? Self.unit(n[i][j]) * sign : V(0, 0, 1) } }
        for i in 0..<(rows - 1) {
            for j in 0..<(cols - 1) {
                triangle(g[i][j], g[i][j + 1], g[i + 1][j + 1], n[i][j], n[i][j + 1], n[i + 1][j + 1])
                triangle(g[i][j], g[i + 1][j + 1], g[i + 1][j], n[i][j], n[i + 1][j + 1], n[i + 1][j])
            }
        }
    }

    /// The wall of an opening: a strip from a cut edge along `depth`, facing `toward` (a direction for each point).
    public mutating func reveal(_ edge: [CutSegment], depth: (V, V) -> V, toward: (V) -> V) {
        for e in edge { quad(e.a, e.b, e.b + depth(e.b, e.nb), e.a + depth(e.a, e.na), toward: toward((e.a + e.b) / 2)) }
    }

    /// Flat cap over a ring of points (fan from the centre).
    public mutating func cap(_ r: [V], toward: V) {
        let c = r.reduce(V.zero, +) / Double(max(r.count, 1)), n = Self.unit(toward)
        for i in r.indices { triangle(c, r[i], r[(i + 1) % r.count], n, n, n) }
    }

    /// Surface of revolution about `axis` from `origin`: profile points are (distance along the axis, radius). Sharp
    /// profile corners stay sharp where the direction turns by more than ~35°.
    public mutating func lathe(_ origin: V, _ axis: V, _ profile: [SIMD2<Double>], sides: Int = 24) {
        let ax = Self.unit(axis), (u, v) = Self.perpendicular(ax)
        guard profile.count >= 2 else { return }
        func normal(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
            let d = b - a, l = (d * d).sum().squareRoot()
            return l > 1e-12 ? SIMD2(-d.y, d.x) / l : SIMD2(0, 1)
        }
        for s in 0..<(profile.count - 1) {
            let a = profile[s], b = profile[s + 1], m = normal(a, b)
            func blend(_ o: SIMD2<Double>?) -> SIMD2<Double> {
                guard let o, (o * m).sum() > 0.82 else { return m }
                let t = o + m; return t / (t * t).sum().squareRoot()
            }
            let na = blend(s > 0 ? normal(profile[s - 1], a) : nil), nb = blend(s + 2 < profile.count ? normal(b, profile[s + 2]) : nil)
            for i in 0..<sides {
                let t0 = Double(i) / Double(sides) * 2 * .pi, t1 = Double(i + 1) / Double(sides) * 2 * .pi
                let d0 = u * cos(t0) + v * sin(t0), d1 = u * cos(t1) + v * sin(t1)
                let p = origin + ax * a.x, q = origin + ax * b.x
                triangle(p + d0 * a.y, p + d1 * a.y, q + d1 * b.y, ax * na.x + d0 * na.y, ax * na.x + d1 * na.y, ax * nb.x + d1 * nb.y)
                triangle(p + d0 * a.y, q + d1 * b.y, q + d0 * b.y, ax * na.x + d0 * na.y, ax * nb.x + d1 * nb.y, ax * nb.x + d0 * nb.y)
            }
        }
    }
    /// Closed cylinder with slightly rounded ends.
    public mutating func cylinder(_ a: V, _ b: V, _ r: Double, sides: Int = 20, bevel: Double? = nil) {
        let l = Self.length(b - a), e = min(bevel ?? r * 0.12, l * 0.45, r * 0.9)
        lathe(a, b - a, [SIMD2(0, 0), SIMD2(0, r - e), SIMD2(e, r), SIMD2(l - e, r), SIMD2(l, r - e), SIMD2(l, 0)], sides: sides)
    }
    public mutating func sphere(_ c: V, _ r: Double, sides: Int = 16, scale: V = V(1, 1, 1)) {
        loft((0...(sides / 2)).map { i in
            let t = Double(i) / Double(sides / 2) * .pi
            return (0..<sides).map { j in
                let p = Double(j) / Double(sides) * 2 * .pi
                return c + V(cos(t), sin(t) * cos(p), sin(t) * sin(p)) * r * scale
            }
        })
    }

    /// Rounded tube along a path. `radius(t)` for t in 0 … 1; `flatten` squashes the section along the second axis.
    public mutating func sweep(_ path: [V], sides: Int = 12, flatten: Double = 1, up: V = V(1, 0, 0), capped: Bool = true, radius: (Double) -> Double) {
        guard path.count >= 2 else { return }
        var g: [[V]] = []
        for i in path.indices {
            let d = Self.unit(path[min(i + 1, path.count - 1)] - path[max(i - 1, 0)])
            var u = up - d * Self.dot(up, d)
            u = Self.length(u) < 1e-6 ? Self.perpendicular(d).0 : Self.unit(u)
            let v = Self.cross(d, u), r = radius(Double(i) / Double(path.count - 1))
            g.append((0..<sides).map { k in let a = Double(k) / Double(sides) * 2 * .pi; return path[i] + u * (r * cos(a)) + v * (r * flatten * sin(a)) })
        }
        loft(g)
        if capped { cap(g[0], toward: path[0] - path[1]); cap(g[g.count - 1], toward: path[path.count - 1] - path[path.count - 2]) }
    }
    public mutating func tube(_ a: V, _ b: V, _ r: Double, sides: Int = 12) { sweep([a, b], sides: sides) { _ in r } }

    /// Box with chamfered edges. `half` is along the frame axes (default body axes).
    public mutating func box(_ c: V, _ half: V, bevel: Double = 0.002, frame: (V, V, V) = (V(1, 0, 0), V(0, 1, 0), V(0, 0, 1))) {
        let e = min(bevel, half.min() * 0.9), i = half - V(repeating: e)
        func p(_ x: Double, _ y: Double, _ z: Double) -> V { c + frame.0 * x + frame.1 * y + frame.2 * z }
        for s in [-1.0, 1.0] {
            quad(p(s * half.x, -i.y, -i.z), p(s * half.x, i.y, -i.z), p(s * half.x, i.y, i.z), p(s * half.x, -i.y, i.z), toward: frame.0 * s)
            quad(p(-i.x, s * half.y, -i.z), p(i.x, s * half.y, -i.z), p(i.x, s * half.y, i.z), p(-i.x, s * half.y, i.z), toward: frame.1 * s)
            quad(p(-i.x, -i.y, s * half.z), p(i.x, -i.y, s * half.z), p(i.x, i.y, s * half.z), p(-i.x, i.y, s * half.z), toward: frame.2 * s)
        }
        for s in [-1.0, 1.0] {
            for t in [-1.0, 1.0] {
                quad(p(s * half.x, t * i.y, -i.z), p(s * half.x, t * i.y, i.z), p(s * i.x, t * half.y, i.z), p(s * i.x, t * half.y, -i.z), toward: frame.0 * s + frame.1 * t)
                quad(p(s * half.x, -i.y, t * i.z), p(s * half.x, i.y, t * i.z), p(s * i.x, i.y, t * half.z), p(s * i.x, -i.y, t * half.z), toward: frame.0 * s + frame.2 * t)
                quad(p(-i.x, s * half.y, t * i.z), p(i.x, s * half.y, t * i.z), p(i.x, s * i.y, t * half.z), p(-i.x, s * i.y, t * half.z), toward: frame.1 * s + frame.2 * t)
                for w in [-1.0, 1.0] {
                    let n = Self.unit(frame.0 * s + frame.1 * t + frame.2 * w)
                    triangle(p(s * half.x, t * i.y, w * i.z), p(s * i.x, t * half.y, w * i.z), p(s * i.x, t * i.y, w * half.z), n, n, n)
                }
            }
        }
    }

    /// Prism over a convex or star-shaped outline in the plane (`right`, `up`) through `origin`, raised along
    /// `normal`, with a chamfered front edge. The outline is in metres.
    public mutating func plate(_ outline: [SIMD2<Double>], origin: V, right: V, up: V, normal: V, thickness: Double, bevel: Double = 0.001) {
        let n = outline.count
        guard n >= 3 else { return }
        let c = outline.reduce(SIMD2<Double>.zero, +) / Double(n)
        func at(_ p: SIMD2<Double>, _ h: Double) -> V { origin + right * p.x + up * p.y + normal * h }
        func inset(_ p: SIMD2<Double>) -> SIMD2<Double> { let d = c - p, l = (d * d).sum().squareRoot(); return l > 1e-9 ? p + d / l * min(bevel, l * 0.9) : p }
        cap(outline.map { at(inset($0), thickness) }, toward: normal)
        for i in 0..<n {
            let a = outline[i], b = outline[(i + 1) % n], m = (a + b) / 2 - c
            let side = right * m.x + up * m.y
            quad(at(a, 0), at(b, 0), at(b, thickness - bevel), at(a, thickness - bevel), toward: side)
            quad(at(a, thickness - bevel), at(b, thickness - bevel), at(inset(b), thickness), at(inset(a), thickness), toward: side + normal * MeshKit.length(side))
        }
    }

    /// Outline of a rounded rectangle centred on zero.
    public static func roundedRect(_ w: Double, _ h: Double, _ r: Double, steps: Int = 5) -> [SIMD2<Double>] {
        let r = min(r, w / 2, h / 2)
        var out: [SIMD2<Double>] = []
        for (k, c) in [(w / 2 - r, h / 2 - r), (-(w / 2 - r), h / 2 - r), (-(w / 2 - r), -(h / 2 - r)), (w / 2 - r, -(h / 2 - r))].enumerated() {
            for s in 0...steps {
                let a = (Double(k) + Double(s) / Double(steps)) * .pi / 2
                out.append(SIMD2(c.0 + r * cos(a), c.1 + r * sin(a)))
            }
        }
        return out
    }

    /// Flat strokes (lettering, scale marks): each polyline becomes a ribbon of `width` on the plane, facing `normal`.
    public mutating func strokes(_ lines: [[SIMD2<Double>]], origin: V, right: V, up: V, normal: V, width: Double) {
        for l in lines where l.count >= 2 {
            for i in 0..<(l.count - 1) {
                let a = l[i], b = l[i + 1], d = b - a, len = (d * d).sum().squareRoot()
                guard len > 1e-9 else { continue }
                let t = d / len * (width / 2), s = SIMD2(-t.y, t.x)
                func at(_ p: SIMD2<Double>) -> V { origin + right * p.x + up * p.y }
                quad(at(a - t + s), at(b + t + s), at(b + t - s), at(a - t - s), toward: normal)
            }
        }
    }

    /// Strokes laid on a curved surface: `at` maps a point of the drawing to a surface point and its normal. Corners and
    /// ends are round.
    public mutating func strokes(_ lines: [[SIMD2<Double>]], width: Double, step: Double = 0.03, at: (SIMD2<Double>) -> (V, V)) {
        for l in lines where l.count >= 2 {
            for i in 0..<(l.count - 1) {
                let a = l[i], b = l[i + 1], d = b - a, len = (d * d).sum().squareRoot()
                guard len > 1e-9 else { continue }
                let t = d / len * (width / 2), s = SIMD2(-t.y, t.x)
                let n = max(1, Int((len / step).rounded(.up)))
                for k in 0..<n {
                    let u = a + d * (Double(k) / Double(n)), v = a + d * (Double(k + 1) / Double(n))
                    let c = [u + s, v + s, v - s, u - s].map(at)
                    triangle(c[0].0, c[1].0, c[2].0, c[0].1, c[1].1, c[2].1)
                    triangle(c[0].0, c[2].0, c[3].0, c[0].1, c[2].1, c[3].1)
                }
            }
            for p in l {
                let c = at(p), rim = (0..<20).map { i in let a = Double(i) / 20 * 2 * .pi; return at(p + SIMD2(cos(a), sin(a)) * (width / 2)) }
                for i in 0..<20 { let a = rim[i], b = rim[(i + 1) % 20]; triangle(c.0, a.0, b.0, c.1, a.1, b.1) }
            }
        }
    }

    /// Rounds the corners of a polyline by cutting them `passes` times; the ends stay where they are.
    public static func rounded(_ l: [SIMD2<Double>], passes: Int = 3) -> [SIMD2<Double>] {
        guard l.count > 2 else { return l }
        let closed = l[0] == l[l.count - 1]
        var p = l
        for _ in 0..<passes {
            var q: [SIMD2<Double>] = closed ? [] : [p[0]]
            for i in 0..<(p.count - 1) {
                let a = p[i], b = p[i + 1]
                if closed || i > 0 { q.append(a * 0.75 + b * 0.25) }
                if closed || i < p.count - 2 { q.append(a * 0.25 + b * 0.75) }
            }
            q.append(closed ? q[0] : p[p.count - 1])
            p = q
        }
        return p
    }

    public mutating func add(_ s: TriangleSoup) { soup.append(s) }
    public mutating func add(_ s: TriangleSoup, _ t: RigTransform) { soup.append(s.transformed(t)) }
}

extension TriangleSoup {
    /// Cuts every triangle along f = 0. Returns the pieces where f < 0 and f ≥ 0, and the cut line as segments
    /// (position and normal at both ends). `f` should be close to a signed distance, sampled at the vertices.
    public func split(_ f: (SIMD3<Double>, SIMD3<Double>) -> Double) -> (inside: TriangleSoup, outside: TriangleSoup, edge: [CutSegment]) {
        var lo = TriangleSoup(origin: origin), hi = TriangleSoup(origin: origin)
        var edge: [CutSegment] = []
        func d(_ v: SIMD3<Float>) -> SIMD3<Double> { SIMD3(Double(v.x), Double(v.y), Double(v.z)) }
        for t in 0..<triangleCount {
            var v = (0..<3).map { k in CutVertex(p: d(positions[3 * t + k]), n: normals[3 * t + k], c: colour(t, k), f: field(t, k)) }
            var s = v.map { f($0.p, d($0.n)) }
            func put(_ out: inout TriangleSoup, _ a: CutVertex, _ b: CutVertex, _ c: CutVertex) {
                out.add(a.p, b.p, c.p, na: a.n, nb: b.n, nc: c.n, ca: a.c, cb: b.c, cc: c.c, material: material[t], fields: SIMD3(a.f, b.f, c.f))
            }
            if s.allSatisfy({ $0 < 0 }) { put(&lo, v[0], v[1], v[2]); continue }
            if s.allSatisfy({ $0 >= 0 }) { put(&hi, v[0], v[1], v[2]); continue }
            // Rotate so that vertex 0 is alone on its side.
            while (s[1] < 0) != (s[2] < 0) { v = [v[1], v[2], v[0]]; s = [s[1], s[2], s[0]] }
            let a = CutVertex.cut(v[0], v[1], s[0], s[1]), b = CutVertex.cut(v[0], v[2], s[0], s[2])
            if s[0] < 0 { put(&lo, v[0], a, b); put(&hi, a, v[1], v[2]); put(&hi, a, v[2], b) }
            else { put(&hi, v[0], a, b); put(&lo, a, v[1], v[2]); put(&lo, a, v[2], b) }
            edge.append(CutSegment(a: a.p, b: b.p, na: d(a.n), nb: d(b.n)))
        }
        return (lo, hi, edge)
    }

    /// Splits long edges until none is longer than `maxEdge`, so a later cut follows its curve closely. Whether an edge
    /// is split depends on that edge alone, so the triangles on its two sides always agree and no pinholes open.
    public func refined(maxEdge: Double, where near: (SIMD3<Double>) -> Bool = { _ in true }) -> TriangleSoup {
        var out = TriangleSoup(origin: origin)
        func d(_ v: SIMD3<Float>) -> SIMD3<Double> { SIMD3(Double(v.x), Double(v.y), Double(v.z)) }
        for t in 0..<triangleCount {
            var stack = [((0..<3).map { k in CutVertex(p: d(positions[3 * t + k]), n: normals[3 * t + k], c: colour(t, k), f: field(t, k)) }, 0)]
            while let (v, depth) = stack.popLast() {
                let l = (0..<3).map { i -> Double in
                    let a = v[i].p, b = v[(i + 1) % 3].p, e = b - a, q = (e * e).sum()
                    return q > maxEdge * maxEdge && near((a + b) / 2) ? q : 0
                }
                let k = l[0] >= l[1] && l[0] >= l[2] ? 0 : (l[1] >= l[2] ? 1 : 2)
                if l[k] == 0 || depth > 40 {
                    out.add(v[0].p, v[1].p, v[2].p, na: v[0].n, nb: v[1].n, nc: v[2].n, ca: v[0].c, cb: v[1].c, cc: v[2].c, material: material[t], fields: SIMD3(v[0].f, v[1].f, v[2].f))
                    continue
                }
                let m = CutVertex.mix(v[k], v[(k + 1) % 3], 0.5)
                stack.append(([v[k], m, v[(k + 2) % 3]], depth + 1)); stack.append(([m, v[(k + 1) % 3], v[(k + 2) % 3]], depth + 1))
            }
        }
        return out
    }

    /// One colour, material and surface value for the whole soup.
    public func painted(_ c: SIMD3<Float>, _ m: Material? = nil, field: Float? = nil) -> TriangleSoup {
        var s = self
        s.albedo = [SIMD3<Float>](repeating: c, count: triangleCount)
        if !s.vertexAlbedo.isEmpty { s.vertexAlbedo = [SIMD3<Float>](repeating: c, count: 3 * triangleCount) }
        if let m { s.material = [Material](repeating: m, count: triangleCount) }
        if let field { s.vertexField = [Float](repeating: field, count: 3 * triangleCount) }
        return s
    }
    /// A thin line of `width` along f = 0, on the side where f ≥ 0 (panel seams, door gaps).
    public func seam(_ c: SIMD3<Float>, width: Double, along f: (SIMD3<Double>, SIMD3<Double>) -> Double) -> TriangleSoup {
        let r = split(f), q = r.outside.split { p, n in f(p, n) - width }
        var out = r.inside
        out.append(q.outside); out.append(q.inside.painted(c))
        return out
    }

    /// Paints the region where f < 0, cutting triangles so the edge is exact.
    public func painting(_ c: SIMD3<Float>, material m: Material? = nil, field: Float? = nil, where f: (SIMD3<Double>, SIMD3<Double>) -> Double) -> TriangleSoup {
        let r = split(f)
        var out = r.outside
        out.append(r.inside.painted(c, m, field: field))
        return out
    }
}

/// A piece of a cut line with the surface normals at its ends.
public struct CutSegment: Sendable {
    public var a: SIMD3<Double>, b: SIMD3<Double>, na: SIMD3<Double>, nb: SIMD3<Double>
    public init(a: SIMD3<Double>, b: SIMD3<Double>, na: SIMD3<Double>, nb: SIMD3<Double>) { self.a = a; self.b = b; self.na = na; self.nb = nb }
}

struct CutVertex {
    var p: SIMD3<Double>, n: SIMD3<Float>, c: SIMD3<Float>, f: Float
    /// Where the line from a to b crosses zero. The two triangles on an edge see it in opposite directions, so it is
    /// always worked out from the same end; otherwise rounding leaves pinholes along the cut.
    static func cut(_ a: CutVertex, _ b: CutVertex, _ sa: Double, _ sb: Double) -> CutVertex {
        let first = a.p.x != b.p.x ? a.p.x < b.p.x : a.p.y != b.p.y ? a.p.y < b.p.y : a.p.z < b.p.z
        return first ? mix(a, b, sa / (sa - sb)) : mix(b, a, sb / (sb - sa))
    }
    static func mix(_ a: CutVertex, _ b: CutVertex, _ t: Double) -> CutVertex {
        let u = Float(t)
        var n = a.n + (b.n - a.n) * u
        let l = (n * n).sum().squareRoot()
        n = l > 1e-6 ? n / l : a.n
        return CutVertex(p: a.p + (b.p - a.p) * t, n: n, c: a.c + (b.c - a.c) * u, f: a.f + (b.f - a.f) * u)
    }
}

/// Signed distances in a plane (negative inside), for cutting and painting.
public enum Shape2D {
    /// A polygon with corners rounded to radius `r`.
    public static func polygon(_ pts: [SIMD2<Double>], round r: Double = 0, _ p: SIMD2<Double>) -> Double {
        // Shrink by r (offset every edge inwards), then grow the distance back.
        let c = pts.reduce(SIMD2<Double>.zero, +) / Double(max(pts.count, 1)), n = pts.count
        var lines: [(SIMD2<Double>, SIMD2<Double>)] = []
        for i in 0..<n {
            let d = pts[(i + 1) % n] - pts[i], l = (d * d).sum().squareRoot()
            var m = SIMD2(d.y, -d.x) / max(l, 1e-12)
            if ((c - pts[i]) * m).sum() > 0 { m = -m }
            lines.append((pts[i] - m * r, m))
        }
        var q: [SIMD2<Double>] = []
        for i in 0..<n {
            let (a, m) = lines[(i + n - 1) % n], (b, k) = lines[i]
            let det = m.x * k.y - m.y * k.x, da = (a * m).sum(), db = (b * k).sum()
            q.append(abs(det) < 1e-9 ? b : SIMD2(da * k.y - db * m.y, m.x * db - k.x * da) / det)
        }
        var best = Double.infinity, inside = true
        for i in 0..<n {
            let a = q[i], e = q[(i + 1) % n] - a, w = p - a
            let t = min(1, max(0, (w * e).sum() / max((e * e).sum(), 1e-12))), d = w - e * t
            best = min(best, (d * d).sum())
            if ((p - lines[i].0) * lines[i].1).sum() > 0 { inside = false }
        }
        return best.squareRoot() * (inside ? -1 : 1) - r
    }
    public static func ellipse(_ p: SIMD2<Double>, _ c: SIMD2<Double>, _ r: SIMD2<Double>) -> Double {
        let q = (p - c) / r
        return ((q * q).sum().squareRoot() - 1) * min(r.x, r.y)
    }
}
