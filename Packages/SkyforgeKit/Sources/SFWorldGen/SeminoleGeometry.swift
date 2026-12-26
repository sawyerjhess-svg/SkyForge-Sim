// SKYFORGE — Apache-2.0
// Shapes shared by the Seminole's airframe and cabin: small vector helpers, signed-distance outlines used to cut
// windows, doors and paint lines cleanly out of curved skin, and the moving parts with their hinges.
import Foundation
import SFMath

/// Surface finishes. Each maps to a colour and a renderer material.
public enum SeminoleFinish: Int, Sendable, CaseIterable {
    case white, navy, gold, seam, glass, metal, chrome, rubber, dark, black
    case propeller, propellerTip, lensRed, lensGreen, lensClear, beacon
    case engine, exhaust, zinc, tread
}

public struct SeminoleTriangle: Sendable {
    public var a: SIMD3<Double>, b: SIMD3<Double>, c: SIMD3<Double>
    public var na: SIMD3<Double>, nb: SIMD3<Double>, nc: SIMD3<Double>
    public var finish: SeminoleFinish
}

/// Everything that moves on its own. The rest is `airframe`.
public enum SeminolePart: String, Sendable, CaseIterable {
    case airframe
    case leftAileron, rightAileron, leftFlap, rightFlap
    case stabilator, trimTab, rudder
    case leftSpinner, rightSpinner
    case leftBladeA, leftBladeB, rightBladeA, rightBladeB
    case leftPropDisc, rightPropDisc
    case leftCowlFlap, rightCowlFlap
    case noseGear, noseWheel, noseDoorLeft, noseDoorRight
    case leftGear, leftWheel, rightGear, rightWheel
}

/// Rotation then translation, body axes.
public struct SeminoleTransform: Sendable, Equatable {
    public var x: SIMD3<Double>, y: SIMD3<Double>, z: SIMD3<Double>      // columns
    public var origin: SIMD3<Double>
    public static let identity = SeminoleTransform(x: SIMD3(1, 0, 0), y: SIMD3(0, 1, 0), z: SIMD3(0, 0, 1), origin: .zero)
    public init(x: SIMD3<Double>, y: SIMD3<Double>, z: SIMD3<Double>, origin: SIMD3<Double>) {
        self.x = x; self.y = y; self.z = z; self.origin = origin
    }
    /// Rotation by `angle` (right-hand rule) about the line through `pivot` along `axis`.
    public init(angle: Double, axis: SIMD3<Double>, pivot: SIMD3<Double>) {
        let u = axis / (axis * axis).sum().squareRoot()
        let c = cos(angle), s = sin(angle), k = 1 - c
        x = SIMD3(c + u.x * u.x * k, u.y * u.x * k + u.z * s, u.z * u.x * k - u.y * s)
        y = SIMD3(u.x * u.y * k - u.z * s, c + u.y * u.y * k, u.z * u.y * k + u.x * s)
        z = SIMD3(u.x * u.z * k + u.y * s, u.y * u.z * k - u.x * s, c + u.z * u.z * k)
        origin = .zero
        origin = pivot - rotate(pivot)
    }
    public func rotate(_ v: SIMD3<Double>) -> SIMD3<Double> { x * v.x + y * v.y + z * v.z }
    public func apply(_ p: SIMD3<Double>) -> SIMD3<Double> { rotate(p) + origin }
    /// self after `inner`.
    public func after(_ inner: SeminoleTransform) -> SeminoleTransform {
        SeminoleTransform(x: rotate(inner.x), y: rotate(inner.y), z: rotate(inner.z), origin: apply(inner.origin))
    }
}

/// Positions of every moving part.
public struct SeminolePose: Sendable, Equatable {
    /// Surface angles (rad): trailing edge down is positive, rudder trailing edge right is positive.
    public var leftAileron = 0.0, rightAileron = 0.0, stabilator = 0.0, rudder = 0.0
    public var trim = 0.0                     // -1 nose down … 1 nose up
    public var flap = 0.0                     // rad
    public var gear = 1.0                     // 0 up … 1 down
    /// Propeller angle (rad, positive turns clockwise seen from the cockpit) and blade pitch (deg). Index 0 is the right engine.
    public var propeller = [0.0, 0.0]
    public var bladePitch = [12.4, 12.4]
    public var cowlFlap = [0.0, 0.0]          // 0 closed … 1 open
    public var wheelRoll = 0.0                // rad
    public var steering = 0.0                 // rad, nose wheel right positive
    public init() {}
}

enum SG {
    typealias V = SIMD3<Double>
    static func dot(_ a: V, _ b: V) -> Double { (a * b).sum() }
    static func cross(_ a: V, _ b: V) -> V { V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
    static func length(_ a: V) -> Double { (a * a).sum().squareRoot() }
    static func unit(_ a: V) -> V { let l = length(a); return l > 1e-12 ? a / l : V(0, 0, -1) }
    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

    // MARK: Outlines (negative inside)

    /// Rounded polygon. Points in order, either way round.
    static func polygon(_ p: SIMD2<Double>, _ v: [SIMD2<Double>], radius r: Double) -> Double {
        // Shrink by r, then grow the distance back: approximate, by moving each vertex toward the centroid's side.
        var d = Double.infinity, inside = false
        var j = v.count - 1
        for i in v.indices {
            let e = v[j] - v[i], w = p - v[i]
            let t = min(1, max(0, (w * e).sum() / (e * e).sum()))
            let b = w - e * t
            d = min(d, (b * b).sum())
            if (v[i].y > p.y) != (v[j].y > p.y), p.x < (v[j].x - v[i].x) * (p.y - v[i].y) / (v[j].y - v[i].y) + v[i].x { inside.toggle() }
            j = i
        }
        return (inside ? -1 : 1) * d.squareRoot() - r
    }
    static func box(_ p: SIMD2<Double>, _ c: SIMD2<Double>, _ half: SIMD2<Double>, radius r: Double) -> Double {
        let q = SIMD2(abs(p.x - c.x) - half.x + r, abs(p.y - c.y) - half.y + r)
        let o = SIMD2(max(q.x, 0), max(q.y, 0))
        return (o * o).sum().squareRoot() + min(max(q.x, q.y), 0) - r
    }

    // MARK: Cutting

    /// One region of a skin: where `inside` is negative the skin becomes `finish` (nil removes it).
    struct Region {
        var finish: SeminoleFinish?
        /// Moves cut pieces inward along the normal, so glass sits a little below its frame.
        var sink = 0.0
        var inside: (V) -> Double
        init(_ finish: SeminoleFinish?, sink: Double = 0, _ inside: @escaping (V) -> Double) { self.finish = finish; self.sink = sink; self.inside = inside }
    }

    /// Cuts triangles along the outlines of `regions`, first match wins.
    static func paint(_ source: [SeminoleTriangle], _ regions: [Region], finest: Double = 0.014) -> [SeminoleTriangle] {
        var out: [SeminoleTriangle] = []
        out.reserveCapacity(source.count * 2)
        func recurse(_ t: SeminoleTriangle, _ k: Int) {
            guard k < regions.count else { out.append(t); return }
            let r = regions[k]
            let da = r.inside(t.a), db = r.inside(t.b), dc = r.inside(t.c)
            let lab = length(t.b - t.a), lbc = length(t.c - t.b), lca = length(t.a - t.c)
            let longest = max(lab, max(lbc, lca))
            let lo = min(da, min(db, dc)), hi = max(da, max(db, dc))
            // Clear of the outline by more than the triangle's size: no need to look closer.
            if lo > longest { recurse(t, k + 1); return }
            if hi < -longest { keep(t, r); return }
            if longest > finest {
                // Split the longest edge.
                let (a, b, c, na, nb, nc) = longest == lab ? (t.a, t.b, t.c, t.na, t.nb, t.nc)
                    : (longest == lbc ? (t.b, t.c, t.a, t.nb, t.nc, t.na) : (t.c, t.a, t.b, t.nc, t.na, t.nb))
                let m = (a + b) / 2, nm = unit(na + nb)
                recurse(SeminoleTriangle(a: a, b: m, c: c, na: na, nb: nm, nc: nc, finish: t.finish), k)
                recurse(SeminoleTriangle(a: m, b: b, c: c, na: nm, nb: nb, nc: nc, finish: t.finish), k)
                return
            }
            if lo >= 0 { recurse(t, k + 1); return }
            if hi <= 0 { keep(t, r); return }
            // Cut across.
            let p = [t.a, t.b, t.c], n = [t.na, t.nb, t.nc], d = [da, db, dc]
            var inP: [V] = [], inN: [V] = [], outP: [V] = [], outN: [V] = []
            for i in 0..<3 {
                let j = (i + 1) % 3
                if d[i] < 0 { inP.append(p[i]); inN.append(n[i]) } else { outP.append(p[i]); outN.append(n[i]) }
                if (d[i] < 0) != (d[j] < 0) {
                    let f = d[i] / (d[i] - d[j]), q = p[i] + (p[j] - p[i]) * f, m = unit(n[i] + (n[j] - n[i]) * f)
                    inP.append(q); inN.append(m); outP.append(q); outN.append(m)
                }
            }
            func fan(_ p: [V], _ n: [V], _ emit: (SeminoleTriangle) -> Void) {
                guard p.count >= 3 else { return }
                for i in 1..<(p.count - 1) where length(cross(p[i] - p[0], p[i + 1] - p[0])) > 1e-10 {
                    emit(SeminoleTriangle(a: p[0], b: p[i], c: p[i + 1], na: n[0], nb: n[i], nc: n[i + 1], finish: t.finish))
                }
            }
            fan(inP, inN) { keep($0, r) }
            fan(outP, outN) { recurse($0, k + 1) }
        }
        func keep(_ t: SeminoleTriangle, _ r: Region) {
            guard let f = r.finish else { return }
            var t = t
            t.finish = f
            if r.sink != 0 { t.a -= t.na * r.sink; t.b -= t.nb * r.sink; t.c -= t.nc * r.sink }
            out.append(t)
        }
        for t in source { recurse(t, 0) }
        return out
    }

    // MARK: Solids

    /// Loft through rings of points with smooth normals.
    static func loft(_ rows: [[V]], closed: Bool = true, _ f: SeminoleFinish) -> [SeminoleTriangle] {
        var t: [AircraftTriangle] = []
        AircraftMesh.loft(rows, closed: closed, part: .surface, into: &t)
        return t.map { SeminoleTriangle(a: $0.a, b: $0.b, c: $0.c, na: $0.na, nb: $0.nb, nc: $0.nc, finish: f) }
    }

    /// Flat fan closing a ring, facing `normal`.
    static func cap(_ ring: [V], normal: V, _ f: SeminoleFinish) -> [SeminoleTriangle] {
        let c = ring.reduce(V.zero, +) / Double(ring.count), n = unit(normal)
        return ring.indices.compactMap { i in
            let p = ring[i], q = ring[(i + 1) % ring.count]
            let x = cross(p - c, q - c)
            guard length(x) > 1e-11 else { return nil }
            return dot(x, n) > 0 ? SeminoleTriangle(a: c, b: p, c: q, na: n, nb: n, nc: n, finish: f)
                                 : SeminoleTriangle(a: c, b: q, c: p, na: n, nb: n, nc: n, finish: f)
        }
    }

    static func frame(_ axis: V) -> (V, V) {
        let a = unit(axis)
        var u = abs(a.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)
        u = unit(u - a * dot(u, a))
        return (u, cross(a, u))
    }

    /// Round bar or cone between two points, with flat ends.
    static func rod(_ a: V, _ b: V, _ r0: Double, _ r1: Double? = nil, sides: Int = 14, ends: Bool = true, _ f: SeminoleFinish) -> [SeminoleTriangle] {
        let r1 = r1 ?? r0, ax = unit(b - a), (u, v) = frame(b - a)
        func ring(_ c: V, _ r: Double) -> [V] { (0..<sides).map { let t = 2 * .pi * Double($0) / Double(sides); return c + (u * cos(t) + v * sin(t)) * r } }
        var out: [SeminoleTriangle] = []
        let slope = (r0 - r1) / max(length(b - a), 1e-9)
        let ra = ring(a, r0), rb = ring(b, r1)
        for i in 0..<sides {
            let j = (i + 1) % sides
            let ti = 2 * .pi * Double(i) / Double(sides), tj = 2 * .pi * Double(j) / Double(sides)
            let ni = unit(u * cos(ti) + v * sin(ti) + ax * slope), nj = unit(u * cos(tj) + v * sin(tj) + ax * slope)
            if r0 > 1e-6 { out.append(SeminoleTriangle(a: ra[i], b: ra[j], c: rb[j], na: ni, nb: nj, nc: nj, finish: f)) }
            if r1 > 1e-6 { out.append(SeminoleTriangle(a: ra[i], b: rb[j], c: rb[i], na: ni, nb: nj, nc: ni, finish: f)) }
        }
        if ends {
            if r0 > 1e-6 { out += cap(ra, normal: -ax, f) }
            if r1 > 1e-6 { out += cap(rb, normal: ax, f) }
        }
        return out
    }

    /// Surface of revolution about the line through `c` along `axis`: (distance along, radius) pairs.
    static func lathe(_ c: V, _ axis: V, _ profile: [(Double, Double)], sides: Int = 32, _ f: SeminoleFinish) -> [SeminoleTriangle] {
        let ax = unit(axis), (u, v) = frame(axis)
        var out: [SeminoleTriangle] = []
        func p(_ k: Int, _ i: Int) -> V { let t = 2 * .pi * Double(i % sides) / Double(sides); return c + ax * profile[k].0 + (u * cos(t) + v * sin(t)) * profile[k].1 }
        for k in 0..<(profile.count - 1) {
            // Smooth along the profile, except where it folds sharply.
            func normal(_ k0: Int) -> (Double, Double) { let a = profile[k0], b = profile[k0 + 1]; let l = max(1e-12, hypot(b.0 - a.0, b.1 - a.1)); return (-(b.1 - a.1) / l, (b.0 - a.0) / l) }
            let here = normal(k)
            func blend(_ other: Int) -> (Double, Double) {
                guard other >= 0, other < profile.count - 1 else { return here }
                let o = normal(other)
                guard o.0 * here.0 + o.1 * here.1 > 0.55 else { return here }
                let l = hypot(o.0 + here.0, o.1 + here.1)
                return ((o.0 + here.0) / l, (o.1 + here.1) / l)
            }
            let n0 = blend(k - 1), n1 = blend(k + 1)
            for i in 0..<sides {
                func n(_ m: (Double, Double), _ i: Int) -> V { let t = 2 * .pi * Double(i) / Double(sides); return ax * m.0 + (u * cos(t) + v * sin(t)) * m.1 }
                let a = p(k, i), b = p(k, i + 1), d = p(k + 1, i), e = p(k + 1, i + 1)
                func add(_ a: V, _ b: V, _ c: V, _ na: V, _ nb: V, _ nc: V) {
                    let x = cross(b - a, c - a)
                    guard length(x) > 1e-12 else { return }
                    out.append(dot(x, na + nb + nc) > 0 ? SeminoleTriangle(a: a, b: b, c: c, na: na, nb: nb, nc: nc, finish: f)
                                                       : SeminoleTriangle(a: a, b: c, c: b, na: na, nb: nc, nc: nb, finish: f))
                }
                add(a, b, e, n(n0, i), n(n0, i + 1), n(n1, i + 1))
                add(a, e, d, n(n0, i), n(n1, i + 1), n(n1, i))
            }
        }
        return out
    }

    /// Box from a centre, three half-extent vectors.
    static func block(_ c: V, _ u: V, _ v: V, _ w: V, _ f: SeminoleFinish) -> [SeminoleTriangle] {
        var out: [SeminoleTriangle] = []
        for (n, a, b) in [(u, v, w), (v, w, u), (w, u, v)] {
            for s in [-1.0, 1.0] {
                let q = [c + n * s - a - b, c + n * s + a - b, c + n * s + a + b, c + n * s - a + b]
                out += cap(q, normal: n * s, f)
            }
        }
        return out
    }

    static func moved(_ t: [SeminoleTriangle], _ m: SeminoleTransform) -> [SeminoleTriangle] {
        t.map { SeminoleTriangle(a: m.apply($0.a), b: m.apply($0.b), c: m.apply($0.c), na: m.rotate($0.na), nb: m.rotate($0.nb), nc: m.rotate($0.nc), finish: $0.finish) }
    }
    /// Mirror image across the centreline.
    static func mirrored(_ t: [SeminoleTriangle]) -> [SeminoleTriangle] {
        func m(_ v: V) -> V { V(v.x, -v.y, v.z) }
        return t.map { SeminoleTriangle(a: m($0.a), b: m($0.c), c: m($0.b), na: m($0.na), nb: m($0.nc), nc: m($0.nb), finish: $0.finish) }
    }
}
