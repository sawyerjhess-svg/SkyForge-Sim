// SKYFORGE — Apache-2.0
// One ground school lesson: read it, pass the quiz, then see what the flight asks for and fly it. There is no schedule:
// every answer is saved, so the pilot can stop at any time and the lesson opens where they left it.
// The words, the quiz rules and the flight all live in SFGameplay; this only draws them.
#if canImport(SwiftUI) && canImport(MetalKit)
import SwiftUI
import SFGameplay

struct GroundLessonView: View {
    let flightLesson: FlightLesson
    let lesson: GroundLesson
    let onFly: () -> Void
    @Environment(\.dismiss) private var dismiss

    private enum Step: String, CaseIterable, Identifiable {
        case read = "Read", quiz = "Quiz", fly = "Fly"
        var id: String { rawValue }
    }

    @State private var step: Step
    @State private var attempt: QuizAttempt
    @State private var progress: FlightSchoolProgress
    @State private var saveError: String?

    private var hasFlight: Bool { flightLesson.missionID != nil }

    init(flightLesson: FlightLesson, lesson: GroundLesson, onFly: @escaping () -> Void) {
        self.flightLesson = flightLesson
        self.lesson = lesson
        self.onFly = onFly
        let saved = FlightSchoolStore(url: FlightSchoolStore.defaultURL).load()
        let attempt = saved.quizAttempt(lesson)
        _progress = State(initialValue: saved)
        _attempt = State(initialValue: attempt)
        _step = State(initialValue: !attempt.answers.isEmpty ? .quiz : (saved.hasPassedQuiz(lesson) && flightLesson.missionID != nil ? .fly : .read))
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Step", selection: $step) {
                ForEach(hasFlight ? Step.allCases : [.read, .quiz]) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding()
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    switch step {
                    case .read: reading
                    case .quiz: quiz
                    case .fly: flight
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
            }
            .id(step)   // each step starts at its top
        }
        .navigationTitle(lesson.title)
    }

    // MARK: Read

    @ViewBuilder private var reading: some View {
        Text("\(lesson.summary) About \(lesson.minutes) minutes.").foregroundStyle(.secondary)
        ForEach(lesson.sections) { section in
            VStack(alignment: .leading, spacing: 10) {
                Text(section.heading).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                if let figure = section.figure { GroundFigureView(figure: figure) }
                if let drawing = section.drawing { GroundDrawingView(drawing: drawing) }
                ForEach(section.paragraphs, id: \.self) { Text($0) }
                if let table = section.table { GroundTableView(table: table) }
                ForEach(section.points, id: \.self) { Label($0, systemImage: "checkmark").font(.callout.weight(.medium)) }
                Text(section.source).font(.caption).foregroundStyle(.secondary)
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            Text("FAA sources").font(.headline)
            ForEach(lesson.references) { r in
                if let url = URL(string: r.url) { Link(r.title, destination: url).font(.callout) }
            }
        }
        wideButton("Take the quiz") { step = .quiz }
    }

    // MARK: Quiz

    @ViewBuilder private var quiz: some View {
        if let question = attempt.current {
            Text("Question \(attempt.index + 1) of \(lesson.quiz.count). \(lesson.passMark) right answers \(hasFlight && flightLesson.quizComesFirst ? "open the flight" : "pass it").")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(question.prompt).font(.title3.bold())
            VStack(spacing: 10) {
                ForEach(Array(question.choices.enumerated()), id: \.offset) { index, choice in
                    choiceButton(index, choice, question)
                }
            }
            if let answer = attempt.currentAnswer {
                VStack(alignment: .leading, spacing: 6) {
                    Text(answer == question.answer ? "Correct" : "Not quite").font(.headline)
                    Text(question.explanation)
                }
                wideButton(attempt.index + 1 < lesson.quiz.count ? "Next question" : "See your score") {
                    attempt.next()
                }
            }
        } else {
            Text("\(attempt.correct) of \(lesson.quiz.count) right").font(.title2.bold())
            Text(attempt.passed ? (hasFlight ? "You passed. The flight is open." : "You passed. That completes this lesson.")
                 : "You need \(lesson.passMark) to pass. Read the lesson again and have another try.")
            if let saveError { Text(saveError).font(.callout).foregroundStyle(.red) }
            if attempt.passed { wideButton(hasFlight ? "See the flight" : "Back to the course") { if hasFlight { step = .fly } else { dismiss() } } }
            else { wideButton("Read the lesson again") { attempt = QuizAttempt(lesson: lesson); step = .read } }
            Button("Take the quiz again") { attempt = QuizAttempt(lesson: lesson) }
        }
    }

    private func choiceButton(_ index: Int, _ choice: String, _ question: QuizQuestion) -> some View {
        let answered = attempt.currentAnswer
        let isRight = answered != nil && index == question.answer
        let isWrong = answered == index && index != question.answer
        return Button { attempt.choose(index); save() } label: {
            HStack {
                Text(choice).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if isRight { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                if isWrong { Image(systemName: "xmark.circle.fill").foregroundStyle(.red) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(answered != nil)
        .accessibilityValue(isRight ? "Right answer" : (isWrong ? "Your answer, not right" : ""))
    }

    private func save() {
        do {
            progress = try FlightSchoolStore(url: FlightSchoolStore.defaultURL).saveQuiz(attempt)
            saveError = nil
        } catch {
            saveError = "Your score could not be saved: \(error.localizedDescription)"
        }
    }

    // MARK: Fly

    @ViewBuilder private var flight: some View {
        let open = progress.isReadyToFly(flightLesson)
        ForEach(Array(lesson.flightSteps.enumerated()), id: \.element.id) { index, item in
            VStack(alignment: .leading, spacing: 6) {
                Text("\(index + 1). \(item.title)").font(.headline)
                Text(item.detail)
            }
        }
        Text("The instructor tells you what to fix as you fly. The next step begins as soon as you have done the one before it.")
            .font(.callout).foregroundStyle(.secondary)
        if !open { Text("Pass the quiz to open this flight.").font(.callout.weight(.medium)) }
        wideButton(open ? "Start the flight" : "Take the quiz") {
            if open { onFly() } else { step = .quiz }
        }
    }

    private func wideButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 4) }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
    }
}

/// A table that fits a phone held upright. The first column is the one to look things up in.
struct GroundTableView: View {
    let table: GroundTable

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 8) {
            GridRow {
                ForEach(Array(table.columns.enumerated()), id: \.offset) { _, name in Text(name) }
            }
            .font(.caption).foregroundStyle(.secondary)
            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                Divider()
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { column, cell in
                        Text(cell).font(column == 0 ? .callout.weight(.semibold) : .callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 16))
    }
}

/// Draws a `GroundDrawing`, scaled to the width it gets.
struct GroundDrawingView: View {
    let drawing: GroundDrawing

    var body: some View {
        VStack(spacing: 8) {
            Canvas { context, size in
                let k = size.width / GroundDrawing.width
                for mark in drawing.marks { Self.draw(mark, in: context, scale: k) }
            }
            .aspectRatio(GroundDrawing.width / drawing.height, contentMode: .fit)
            Text(drawing.caption).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(12)
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(drawing.label)
    }

    private static func draw(_ mark: DrawingMark, in context: GraphicsContext, scale k: CGFloat) {
        let points = mark.points.map { CGPoint(x: $0.x * k, y: $0.y * k) }
        guard let first = points.first else { return }
        let shade = color(mark.color)
        switch mark.kind {
        case .line, .area:
            var path = Path()
            path.addLines(points)
            if mark.kind == .area {
                path.closeSubpath()
                context.fill(path, with: .color(shade))
            } else {
                context.stroke(path, with: .color(shade), style: StrokeStyle(
                    lineWidth: mark.size * k, lineCap: mark.dashed ? .butt : .round, lineJoin: .round, dash: mark.dashed ? [7 * k, 5 * k] : []))
            }
        case .arrow:
            guard let last = points.last else { return }
            let angle = atan2(last.y - first.y, last.x - first.x), head = 10 * k, half = 6 * k
            let neck = CGPoint(x: last.x - head * cos(angle), y: last.y - head * sin(angle))
            var line = Path()
            line.addLines([first, neck])
            context.stroke(line, with: .color(shade), lineWidth: mark.size * k)
            var tip = Path()
            tip.addLines([last, CGPoint(x: neck.x + half * sin(angle), y: neck.y - half * cos(angle)),
                          CGPoint(x: neck.x - half * sin(angle), y: neck.y + half * cos(angle))])
            tip.closeSubpath()
            context.fill(tip, with: .color(shade))
        case .circle:
            let r = mark.size * k
            context.fill(Path(ellipseIn: CGRect(x: first.x - r, y: first.y - r, width: 2 * r, height: 2 * r)), with: .color(shade))
        case .text:
            let anchor: UnitPoint = mark.anchor < 0 ? .trailing : (mark.anchor > 0 ? .leading : .center)
            context.draw(Text(mark.text).font(.system(size: mark.size * k, weight: .semibold)).foregroundStyle(shade), at: first, anchor: anchor)
        }
    }

    private static func color(_ color: DrawingColor) -> Color {
        switch color {
        case .ink: .primary
        case .muted: .secondary
        case .blue: .blue
        case .green: .green
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .white: .white
        case .black: .black
        case .sky: .cyan.opacity(0.2)
        case .ground: .brown
        case .pavement: Color(white: 0.4)
        }
    }
}

/// The lesson drawings. Colours are paired with labels, so they do not rely on colour alone.
struct GroundFigureView: View {
    let figure: GroundFigure

    var body: some View {
        Group {
            switch figure {
            case .fourForces: fourForces
            case .speedAndAngle: speedAndAngle
            case .turnForces: turnForces
            case .bankAndLoad: bankAndLoad
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var label: String {
        switch figure {
        case .fourForces: "An airplane in level flight. Lift points up, weight down, thrust forward and drag backward, all the same length in each pair."
        case .speedAndAngle: "The same height flown two ways. Fast, the nose is near the horizon. Slow, the nose is higher."
        case .turnForces: "An airplane seen from behind, banked to the right. Lift tilts with the wings. Its upward part balances the weight and its sideways part, pointing right, turns the airplane."
        case .bankAndLoad: "Load factor and Cessna 172 stall speed by bank angle. " + Self.loads.map { "\($0.bank) degrees: \($0.load), \($0.stall) knots." }.joined(separator: " ")
        }
    }

    private var fourForces: some View {
        VStack(spacing: 6) {
            force("Lift", "arrow.up", .blue)
            HStack(spacing: 18) {
                force("Drag", "arrow.left", .orange)
                Image(systemName: "airplane").font(.system(size: 56))
                force("Thrust", "arrow.right", .green)
            }
            force("Weight", "arrow.down", .red)
        }
    }

    private func force(_ name: String, _ symbol: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).font(.title.bold()).foregroundStyle(color)
            Text(name).font(.callout.weight(.semibold))
        }
        .frame(minWidth: 64)
    }

    /// The view from behind in a 30 degree bank. The two parts of the lift make a rectangle with the lift as its diagonal.
    private var turnForces: some View {
        VStack(spacing: 10) {
            Canvas { context, size in
                let c = CGPoint(x: size.width / 2 - 30, y: size.height * 0.62), lift = size.height * 0.52
                let bank = CGFloat.pi / 6
                let up = CGPoint(x: c.x, y: c.y - lift * cos(bank)), side = CGPoint(x: c.x + lift * sin(bank), y: c.y)
                let tip = CGPoint(x: side.x, y: up.y)

                var plane = context
                plane.translateBy(x: c.x, y: c.y)
                plane.rotate(by: .degrees(30))
                plane.fill(Path(roundedRect: CGRect(x: -100, y: -10, width: 200, height: 5), cornerRadius: 2), with: .color(.secondary))
                plane.fill(Path(roundedRect: CGRect(x: -2, y: -30, width: 4, height: 24), cornerRadius: 2), with: .color(.secondary))
                plane.fill(Path(roundedRect: CGRect(x: -32, y: -14, width: 64, height: 4), cornerRadius: 2), with: .color(.secondary))
                plane.fill(Path(ellipseIn: CGRect(x: -13, y: -12, width: 26, height: 28)), with: .color(.secondary))

                var box = Path()
                box.move(to: up); box.addLine(to: tip); box.addLine(to: side)
                context.stroke(box, with: .color(.secondary), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                Self.arrow(context, from: c, to: CGPoint(x: c.x, y: c.y + lift * cos(bank) * 0.7), .red)
                Self.arrow(context, from: c, to: up, .cyan)
                Self.arrow(context, from: c, to: side, .green)
                Self.arrow(context, from: c, to: tip, .blue)

                func label(_ text: String, _ at: CGPoint, _ anchor: UnitPoint) {
                    context.draw(Text(text).font(.callout.weight(.semibold)), at: at, anchor: anchor)
                }
                label("Lift", CGPoint(x: tip.x + 8, y: tip.y), .leading)
                label("Holds you up", CGPoint(x: up.x - 8, y: up.y + 6), .trailing)
                label("Turns you", CGPoint(x: side.x + 10, y: side.y), .leading)
                label("Weight", CGPoint(x: c.x + 10, y: c.y + lift * cos(bank) * 0.66), .leading)
            }
            .frame(height: 230)
            Text("Seen from behind, turning right").font(.caption).foregroundStyle(.secondary)
        }
    }

    private static func arrow(_ context: GraphicsContext, from a: CGPoint, to b: CGPoint, _ color: Color) {
        let angle = atan2(b.y - a.y, b.x - a.x), head: CGFloat = 13
        let neck = CGPoint(x: b.x - head * cos(angle), y: b.y - head * sin(angle))
        var line = Path()
        line.move(to: a); line.addLine(to: neck)
        context.stroke(line, with: .color(color), lineWidth: 5)
        var tip = Path()
        tip.move(to: b)
        for side: CGFloat in [-1, 1] {
            tip.addLine(to: CGPoint(x: neck.x + side * 8 * sin(angle), y: neck.y - side * 8 * cos(angle)))
        }
        tip.closeSubpath()
        context.fill(tip, with: .color(color))
    }

    /// Level turns: the load factor is 1 / cos(bank), and stall speed grows with its square root from the 172's 48 knots.
    private struct BankLoad: Identifiable {
        let bank: Int
        var id: Int { bank }
        private var factor: Double { 1 / cos(Double(bank) * .pi / 180) }
        var load: String { String(format: "%.1f times the weight", factor) }
        var stall: Int { Int((48 * factor.squareRoot()).rounded()) }
    }

    private static let loads = [0, 30, 45, 60].map { BankLoad(bank: $0) }

    private var bankAndLoad: some View {
        Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
            GridRow {
                Text("Bank"); Text("Wings carry"); Text("172 stalls at")
            }
            .font(.caption).foregroundStyle(.secondary)
            ForEach(Self.loads) { row in
                GridRow {
                    Text("\(row.bank)°"); Text(row.load); Text("\(row.stall) knots")
                }
                .font(.callout.weight(.semibold)).monospacedDigit()
            }
        }
    }

    private var speedAndAngle: some View {
        HStack(alignment: .bottom, spacing: 24) {
            attitude("90 knots", "Nose near the horizon", degrees: -2)
            attitude("70 knots", "Nose higher", degrees: -10)
        }
    }

    private func attitude(_ speed: String, _ note: String, degrees: Double) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Rectangle().fill(.secondary).frame(height: 1)
                Image(systemName: "airplane").font(.system(size: 48)).rotationEffect(.degrees(degrees))
            }
            .frame(height: 76)
            Text(speed).font(.callout.weight(.semibold))
            Text(note).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
#endif
