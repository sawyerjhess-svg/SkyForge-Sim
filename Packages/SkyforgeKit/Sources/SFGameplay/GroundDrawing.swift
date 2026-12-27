// SKYFORGE — Apache-2.0
// Simple line drawings and tables for ground school, as plain values. The app draws them in SwiftUI and the web preview
// as SVG, so both show the same picture.
import Foundation

/// A small table: up to three columns, so it fits a phone held upright.
public struct GroundTable: Sendable, Codable, Equatable {
    public var columns: [String]
    public var rows: [[String]]

    public init(_ columns: [String], _ rows: [[String]]) { self.columns = columns; self.rows = rows }
}

public struct DrawingPoint: Sendable, Codable, Equatable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

/// Colours by role, so each screen can pick its own light and dark versions.
public enum DrawingColor: String, Sendable, Codable, CaseIterable {
    case ink, muted, blue, green, red, orange, yellow, white, black, sky, ground, pavement
}

public struct DrawingMark: Sendable, Codable, Equatable {
    public enum Kind: String, Sendable, Codable { case line, arrow, area, circle, text }
    public var kind: Kind
    public var points: [DrawingPoint]
    public var color: DrawingColor
    /// Line width, circle radius or text height, in drawing units.
    public var size: Double
    public var dashed = false
    public var text = ""
    /// Where the text sits from its point: -1 ends there, 0 is centred on it, 1 starts there.
    public var anchor = 0

    public static func line(_ points: [(Double, Double)], _ color: DrawingColor = .ink, width: Double = 2, dashed: Bool = false) -> DrawingMark {
        DrawingMark(kind: .line, points: points.map { DrawingPoint($0.0, $0.1) }, color: color, size: width, dashed: dashed)
    }
    public static func arrow(_ from: (Double, Double), _ to: (Double, Double), _ color: DrawingColor = .ink, width: Double = 3) -> DrawingMark {
        DrawingMark(kind: .arrow, points: [DrawingPoint(from.0, from.1), DrawingPoint(to.0, to.1)], color: color, size: width)
    }
    public static func area(_ points: [(Double, Double)], _ color: DrawingColor) -> DrawingMark {
        DrawingMark(kind: .area, points: points.map { DrawingPoint($0.0, $0.1) }, color: color, size: 0)
    }
    public static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: DrawingColor) -> DrawingMark {
        area([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], color)
    }
    public static func circle(_ x: Double, _ y: Double, _ radius: Double, _ color: DrawingColor) -> DrawingMark {
        DrawingMark(kind: .circle, points: [DrawingPoint(x, y)], color: color, size: radius)
    }
    public static func text(_ text: String, _ x: Double, _ y: Double, _ color: DrawingColor = .ink, size: Double = 13, anchor: Int = 0) -> DrawingMark {
        DrawingMark(kind: .text, points: [DrawingPoint(x, y)], color: color, size: size, text: text, anchor: anchor)
    }
}

/// Marks in the order they are drawn, on a canvas 320 wide.
public struct GroundDrawing: Sendable, Codable, Equatable {
    public static let width = 320.0
    public var height: Double
    /// What the picture shows, read out by VoiceOver.
    public var label: String
    public var caption: String
    public var marks: [DrawingMark]

    public init(height: Double, label: String, caption: String, marks: [DrawingMark]) {
        self.height = height; self.label = label; self.caption = caption; self.marks = marks
    }
}

public extension GroundDrawing {
    /// A small airplane seen from above, nose toward `heading` (degrees, 0 up, clockwise).
    static func airplane(_ x: Double, _ y: Double, heading: Double, scale s: Double = 1, _ color: DrawingColor = .ink) -> [DrawingMark] {
        let a = heading * .pi / 180
        func at(_ right: Double, _ forward: Double) -> (Double, Double) {
            (x + (right * cos(a) + forward * sin(a)) * s, y + (right * sin(a) - forward * cos(a)) * s)
        }
        return [.line([at(0, 12), at(0, -12)], color, width: 4 * s), .line([at(-14, 3), at(14, 3)], color, width: 4.5 * s),
                .line([at(-6, -10), at(6, -10)], color, width: 3 * s)]
    }

    static let threeAxes = GroundDrawing(
        height: 200,
        label: "An airplane from above. The ailerons on the wings roll it, the elevator on the tail pitches the nose up and down, and the rudder yaws the nose left and right.",
        caption: "The three controls, seen from above",
        marks: [
            .area([(152, 28), (168, 28), (170, 90), (164, 158), (156, 158), (150, 90)], .muted),
            .area([(40, 66), (280, 66), (280, 88), (40, 88)], .muted), .area([(118, 142), (202, 142), (202, 154), (118, 154)], .muted),
            .box(44, 84, 56, 8, .blue), .box(220, 84, 56, 8, .blue), .box(118, 152, 84, 7, .orange), .box(157.5, 150, 5, 22, .green),
            .text("Ailerons: roll", 72, 110), .text("Elevator: pitch", 256, 150), .text("Rudder: yaw", 160, 184), .text("Nose", 160, 18, .muted),
        ])

    static let stall = GroundDrawing(
        height: 200,
        label: "Two wings from the side. At a small angle the air follows the top of the wing. Past the critical angle the air breaks away from the top and lift drops.",
        caption: "Top: flying. Bottom: stalled.",
        marks: [
            airfoil(leading: (100, 58), chord: 124, angle: 4),
            flow([(20, 60), (70, 57), (96, 46), (120, 36), (150, 34), (190, 44), (240, 60), (300, 70)], .blue),
            flow([(20, 78), (90, 77), (160, 80), (230, 82), (300, 86)], .blue),
            .text("Air follows the wing", 160, 18),
            airfoil(leading: (100, 132), chord: 124, angle: 20),
            flow([(20, 168), (60, 158), (86, 138), (100, 122), (130, 112), (190, 108), (300, 108)], .orange),
            flow([(20, 188), (90, 176), (160, 186), (230, 194), (300, 194)], .orange),
            swirl(160, 128, 10), swirl(204, 138, 14), swirl(258, 144, 17),
            .text("Air breaks away", 246, 98, .red),
        ])

    /// A wing from the side: thick at the front, a thin edge at the back, nose up by `angle` degrees.
    private static func airfoil(leading: (Double, Double), chord: Double, angle: Double) -> DrawingMark {
        let a = angle * .pi / 180, steps = (0...16).map { Double($0) / 16 }
        func at(_ t: Double, _ h: Double) -> (Double, Double) {
            (leading.0 + (t * cos(a) + h * sin(a)) * chord, leading.1 + (t * sin(a) - h * cos(a)) * chord)
        }
        // Half thickness of a standard 12% section, on a gently curved middle line.
        func half(_ t: Double) -> Double { 0.6 * (0.2969 * t.squareRoot() - 0.126 * t - 0.3516 * t * t + 0.2843 * t * t * t - 0.1036 * t * t * t * t) }
        func middle(_ t: Double) -> Double { 0.16 * t * (1 - t) }
        return .area(steps.map { at($0, middle($0) + half($0)) } + steps.reversed().map { at($0, middle($0) - half($0)) }, .ink)
    }

    /// A smooth line through the points.
    private static func flow(_ p: [(Double, Double)], _ color: DrawingColor) -> DrawingMark {
        var out = [p[0]]
        for i in 0..<(p.count - 1) {
            let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
            for step in 1...6 {
                let t = Double(step) / 6, t2 = t * t, t3 = t2 * t
                func mix(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
                    let slope = (c - a) * t, bend = (2 * a - 5 * b + 4 * c - d) * t2, twist = (3 * b - a - 3 * c + d) * t3
                    return b + (slope + bend + twist) / 2
                }
                out.append((mix(a.0, b.0, c.0, d.0), mix(a.1, b.1, c.1, d.1)))
            }
        }
        return .line(out, color)
    }

    /// Air turning over on itself.
    private static func swirl(_ x: Double, _ y: Double, _ radius: Double) -> DrawingMark {
        .line((0...20).map { i in
            let t = Double(i) / 20, a = t * 3.4 * Double.pi
            return (x + radius * (1 - 0.8 * t) * cos(a), y + radius * (1 - 0.8 * t) * sin(a))
        }, .red)
    }

    static let trafficPattern = GroundDrawing(
        height: 250,
        label: "A left-hand traffic pattern around a runway: departure, crosswind, downwind the opposite way to landing, base, and final.",
        caption: "Left-hand pattern, seen from above. The wind blows from the top of the picture.",
        marks: [
            .box(206, 88, 18, 92, .pavement), .line([(215, 94), (215, 174)], .white, width: 1.5, dashed: true),
            .arrow((215, 84), (215, 36), .blue), .arrow((211, 30), (84, 30), .blue), .arrow((78, 36), (78, 214), .blue),
            .arrow((84, 222), (208, 222), .blue), .arrow((215, 216), (215, 186), .blue),
            .text("Departure", 224, 62, anchor: 1), .text("Crosswind", 146, 20), .text("Downwind", 70, 140, anchor: -1),
            .text("Base", 146, 240), .text("Final", 224, 206, anchor: 1), .text("Runway", 232, 138, .muted, anchor: 1),
        ] + airplane(78, 92, heading: 180) + [.arrow((300, 82), (300, 108), .muted), .text("Wind", 300, 120, .muted, size: 12)])

    static let runwaySigns = GroundDrawing(
        height: 210,
        label: "Airport signs. White on red, 4-22: a runway is ahead, stop. Yellow on black, A: you are on taxiway A. Black on yellow with an arrow: the way to a taxiway or runway. Below, the hold short line: two solid and two dashed yellow lines. Stop on the solid side.",
        caption: "Stop when the solid lines are on your side",
        marks: [
            .box(14, 16, 84, 36, .red), .text("4-22", 56, 34, .white, size: 20), .text("Runway ahead", 56, 68),
            .box(118, 16, 84, 36, .black), .text("A", 160, 34, .yellow, size: 20), .text("You are here", 160, 68),
            .box(222, 16, 84, 36, .yellow), .text("B →", 264, 34, .black, size: 20), .text("This way to B", 264, 68),
            .box(90, 92, 140, 104, .pavement),
            .line([(90, 132), (230, 132)], .yellow, width: 3, dashed: true), .line([(90, 140), (230, 140)], .yellow, width: 3, dashed: true),
            .line([(90, 148), (230, 148)], .yellow, width: 3), .line([(90, 156), (230, 156)], .yellow, width: 3),
            .text("Runway side", 160, 110, .white), .text("Hold here", 160, 180, .white),
        ])

    static let papi = GroundDrawing(
        height: 170,
        label: "Four lights beside the runway. Four white: too high. Two white and two red: on the path. Four red: too low.",
        caption: "PAPI lights beside the runway",
        marks: papiRow(34, whites: 4, "Too high") + papiRow(86, whites: 2, "On the path") + papiRow(138, whites: 0, "Too low"))

    private static func papiRow(_ y: Double, whites: Int, _ label: String) -> [DrawingMark] {
        let lights: [DrawingMark] = (0..<4).map { .circle(44 + Double($0) * 34, y, 10, $0 < whites ? .white : .red) }
        return [.box(20, y - 20, 150, 40, .black)] + lights + [.text(label, 184, y, size: 15, anchor: 1)]
    }

    static let crab = GroundDrawing(
        height: 220,
        label: "Landing with the wind from the right. In the crab, the nose points into the wind and the airplane tracks straight to the runway. In the sideslip, the right wing is low and the nose points straight down the runway.",
        caption: "Wind from the right: crab on the way in, wing low to touch down",
        marks: [
            .box(70, 14, 26, 64, .pavement), .line([(83, 200), (83, 82)], .muted, dashed: true),
            .box(196, 14, 26, 64, .pavement), .line([(209, 200), (209, 82)], .muted, dashed: true),
            .text("Crab", 83, 212), .text("Wing low", 209, 212), .text("low", 246, 138, .muted, size: 12),
            .arrow((312, 110), (270, 110), .blue), .text("Wind", 291, 96, .blue), .arrow((160, 110), (124, 110), .blue),
        ] + airplane(83, 144, heading: 18, scale: 1.3) + airplane(209, 144, heading: 0, scale: 1.3))

    static let balance = GroundDrawing(
        height: 170,
        label: "Weight and balance as a see-saw. Each weight is multiplied by its distance from the datum, called the arm. The total moment divided by the total weight gives the center of gravity.",
        caption: "Weight times arm is moment",
        marks: [
            .line([(24, 104), (296, 104)], .ink, width: 4), .area([(150, 108), (134, 138), (166, 138)], .orange),
            .text("Center of gravity", 150, 154), .box(92, 74, 34, 28, .blue), .text("You", 109, 64), .box(168, 80, 26, 22, .blue),
            .text("Fuel", 181, 70), .box(244, 86, 22, 16, .blue), .text("Bags", 255, 76), .line([(24, 90), (24, 122)], .red), .text("Datum", 28, 80, .red, anchor: 0),
            .arrow((26, 26), (107, 26), .muted, width: 2), .text("arm to you", 66, 14, .muted, size: 12), .arrow((26, 44), (253, 44), .muted, width: 2),
            .text("arm to the bags", 180, 34, .muted, size: 12),
        ])

    static let airspace = GroundDrawing(
        height: 240,
        label: "Airspace from the side. Class A from 18,000 feet up. Class E below it. Class B like an upside-down wedding cake around the busiest airports, Class C two layers, Class D a single cylinder, and Class G near the ground.",
        caption: "Airspace from the side. Heights are not to scale.",
        marks: [
            .box(0, 0, 320, 34, .blue), .text("Class A: 18,000 ft and up", 160, 17, .white), .box(0, 34, 320, 186, .sky), .box(0, 206, 320, 14, .ground),
            .area([(14, 74), (130, 74), (130, 104), (110, 104), (110, 138), (90, 138), (90, 206), (54, 206), (54, 138), (34, 138), (34, 104), (14, 104)], .blue),
            .text("B", 72, 92, .white, size: 20),
            .area([(150, 118), (230, 118), (230, 150), (212, 150), (212, 206), (168, 206), (168, 150), (150, 150)], .orange), .text("C", 190, 136, .white, size: 20),
            .box(252, 152, 52, 54, .green), .text("D", 278, 180, .white, size: 20),
            .text("Class E", 210, 60), .text("to 10,000 ft", 72, 64, size: 12), .text("to 4,000 ft", 190, 110, size: 12),
            .text("to 2,500 ft", 278, 144, size: 12), .text("Class G near the ground", 160, 232),
        ])

    static let windTriangle = GroundDrawing(
        height: 180,
        label: "The wind triangle. The heading arrow at airspeed plus the wind arrow gives the track over the ground at groundspeed.",
        caption: "Point into the wind so the track goes where you want",
        marks: [
            .arrow((30, 150), (242, 54), .blue), .arrow((246, 54), (284, 128), .orange), .arrow((30, 152), (280, 132), .green),
            .text("Heading and airspeed", 96, 62, .blue), .text("Wind", 274, 84, .orange, anchor: 1), .text("Track and groundspeed", 160, 162, .green),
        ])
}
