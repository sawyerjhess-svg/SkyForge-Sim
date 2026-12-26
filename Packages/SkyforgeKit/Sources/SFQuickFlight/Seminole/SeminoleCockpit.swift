// SKYFORGE — Apache-2.0
import Foundation
import SFPreview
enum SeminoleCockpit {
    static let eye = SIMD3<Double>(0.18, -0.27, -0.56), lookDown = 14 * Double.pi / 180, verticalFOVDegrees = 62.0
    static func build() -> (body: MeshKit, parts: [MovingPart], screens: [CockpitScreen]) { (MeshKit(), [], []) }
}
