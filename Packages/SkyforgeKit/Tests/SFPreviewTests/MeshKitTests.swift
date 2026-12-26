// SKYFORGE — Apache-2.0
import Foundation
import Testing
import SFFlightModel
@testable import SFPreview

@Suite struct MeshKitTests {
    static func area(_ s: TriangleSoup) -> Double {
        (0..<s.triangleCount).reduce(0) { sum, t in
            func p(_ k: Int) -> SIMD3<Double> { let v = s.positions[3 * t + k]; return SIMD3(Double(v.x), Double(v.y), Double(v.z)) }
            return sum + MeshKit.length(MeshKit.cross(p(1) - p(0), p(2) - p(0))) / 2
        }
    }
    /// Signed volume: positive for a closed surface whose triangles all face outwards.
    static func volume(_ s: TriangleSoup) -> Double {
        (0..<s.triangleCount).reduce(0) { sum, t in
            func p(_ k: Int) -> SIMD3<Double> { let v = s.positions[3 * t + k]; return SIMD3(Double(v.x), Double(v.y), Double(v.z)) }
            return sum + MeshKit.dot(p(0), MeshKit.cross(p(1), p(2))) / 6
        }
    }

    @Test func solidsAreClosedAndFaceOutwards() {
        var box = MeshKit(); box.box(SIMD3(1, 2, 3), SIMD3(0.5, 0.4, 0.3), bevel: 1e-4)
        #expect(abs(Self.volume(box.soup) - 0.48) < 1e-3)
        var ball = MeshKit(); ball.sphere(SIMD3(0, 1, 0), 1, sides: 48)
        #expect(abs(Self.volume(ball.soup) - 4.19) < 0.06)
        var rod = MeshKit(); rod.cylinder(SIMD3(0, 0, 0), SIMD3(0, 0, 2), 0.5, sides: 64, bevel: 1e-4)
        #expect(abs(Self.volume(rod.soup) - 1.57) < 0.01)
    }

    @Test func cuttingKeepsTheWholeSurface() {
        var k = MeshKit(); k.sphere(.zero, 1, sides: 32)
        let r = k.soup.split { p, _ in p.x - 0.2 }
        #expect(abs(Self.area(r.inside) + Self.area(r.outside) - Self.area(k.soup)) < 1e-4)
        #expect(!r.edge.isEmpty && r.edge.allSatisfy { abs($0.a.x - 0.2) < 1e-5 })
        let fine = k.soup.refined(maxEdge: 0.05)
        #expect(abs(Self.area(fine) - Self.area(k.soup)) < 1e-3 && fine.triangleCount > 4 * k.soup.triangleCount)
    }

    @Test func mirroringKeepsNormalsOutward() {
        var k = MeshKit(); k.sphere(SIMD3(0, 3, 0), 1, sides: 24)
        let m = k.soup.mirroredY()
        #expect(abs(Self.volume(m) - Self.volume(k.soup)) < 1e-3)
        #expect(m.positions.allSatisfy { $0.y < 0 })
    }
}
