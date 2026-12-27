// SKYFORGE — Apache-2.0
// The practice written test: one question at a time, a clock, and the result with what to read again. The clock runs only
// while this screen is open, and the test is saved, so it can be left at any time. `WrittenTest` holds the rules.
#if canImport(SwiftUI) && canImport(MetalKit)
import SwiftUI
import SFGameplay

struct WrittenTestView: View {
    @State private var test: WrittenTest?
    @State private var scores: [Int]
    /// The test just handed in, with its marks.
    @State private var finished: (test: WrittenTest, result: WrittenTestResult)?
    @State private var askToHandIn = false
    @State private var saveError: String?
    @Environment(\.scenePhase) private var scenePhase

    private var store: FlightSchoolStore { FlightSchoolStore(url: FlightSchoolStore.defaultURL) }

    init() {
        let saved = FlightSchoolStore(url: FlightSchoolStore.defaultURL).load()
        _test = State(initialValue: saved.writtenTest)
        _scores = State(initialValue: saved.writtenTestScores)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let finished { results(finished.test, finished.result) }
                else if let test { question(test) }
                else { intro }
                if let saveError { Text(saveError).font(.callout).foregroundStyle(.red) }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Practice written test")
        .task(id: test != nil && scenePhase == .active) { await runClock() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { save() } }
        .onDisappear(perform: save)
        .confirmationDialog("Hand in the test?", isPresented: $askToHandIn, titleVisibility: .visible) {
            Button("Hand it in", action: handIn)
            Button("Keep working", role: .cancel) {}
        } message: {
            Text(openQuestions == 0 ? "Every question has an answer." : "\(openQuestions) without an answer count as wrong.")
        }
    }

    private var openQuestions: Int { test.map { $0.items.count - $0.answered } ?? 0 }

    // MARK: Start

    @ViewBuilder private var intro: some View {
        Text("60 questions, two hours, and 70% to pass, like the FAA's own test. The questions are ours, drawn from every lesson, so each test is different.")
        Text("You see your score at the end. The clock stops when you leave, and your place is saved.").foregroundStyle(.secondary)
        if !scores.isEmpty {
            Text("Your scores so far: " + scores.map { "\($0)%" }.joined(separator: ", ")).font(.callout.weight(.medium))
        }
        wideButton("Start the test", action: start)
    }

    private func start() {
        finished = nil
        test = WrittenTest(seed: .random(in: .min ... .max))
        save()
    }

    // MARK: Question

    @ViewBuilder private func question(_ test: WrittenTest) -> some View {
        HStack {
            Text("Question \(test.index + 1) of \(test.items.count)")
            Spacer()
            Label(timeText(test.timeLeft), systemImage: "clock").monospacedDigit()
                .accessibilityLabel("Time left \(timeText(test.timeLeft))")
        }
        .font(.subheadline).foregroundStyle(.secondary)
        ProgressView(value: Double(test.answered), total: Double(test.items.count))
            .accessibilityLabel("\(test.answered) answered")
        if let q = test.current {
            Text(q.prompt).font(.title3.bold())
            VStack(spacing: 10) {
                ForEach(Array(q.choices.enumerated()), id: \.offset) { i, choice in
                    let chosen = test.answers[test.index] == i
                    Button { self.test?.choose(i); save() } label: {
                        HStack {
                            Image(systemName: chosen ? "largecircle.fill.circle" : "circle").foregroundStyle(chosen ? Color.accentColor : .secondary)
                            Text(choice).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
        }
        HStack {
            Button("Back") { self.test?.go(to: test.index - 1) }.disabled(test.index == 0)
            Spacer()
            Button("Next") { self.test?.go(to: test.index + 1) }.disabled(test.index + 1 == test.items.count)
        }
        .buttonStyle(.bordered).controlSize(.large)
        if let open = test.firstOpen, test.index + 1 == test.items.count {
            Button("Go to the first question without an answer") { self.test?.go(to: open) }
        }
        Button("Hand in the test") { askToHandIn = true }
    }

    private func timeText(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.up))
        return String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
    }

    /// Counts whole seconds while the test is on screen. At two hours the test hands itself in.
    private func runClock() async {
        guard scenePhase == .active else { return }
        while test != nil {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            test?.addTime(1)
            if let test, test.timeLeft <= 0 { handIn() }
        }
    }

    private func save() {
        guard let test else { return }
        do { try store.saveWrittenTest(test); saveError = nil }
        catch { saveError = "Your test could not be saved: \(error.localizedDescription)" }
    }

    private func handIn() {
        guard let done = test else { return }
        do {
            finished = (done, try store.finishWrittenTest(done))
            saveError = nil
        } catch {
            finished = (done, done.result)
            saveError = "Your score could not be saved: \(error.localizedDescription)"
        }
        test = nil
        scores = store.load().writtenTestScores
    }

    // MARK: Results

    @ViewBuilder private func results(_ test: WrittenTest, _ result: WrittenTestResult) -> some View {
        Text("\(result.percent)%").font(.largeTitle.bold())
        Text("\(result.correct) of \(result.total) right. " + (result.passed ? "You passed." : "You need \(WrittenTest.passPercent)% to pass."))
        if !result.review.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Read these again").font(.headline)
                ForEach(result.review, id: \.lessonID) { item in
                    LabeledContent(GroundSchool.lesson(id: item.lessonID)?.title ?? item.lessonID, value: "\(item.wrong) wrong")
                }
            }
            Text("What you missed").font(.headline)
            ForEach(Array(test.missed.enumerated()), id: \.offset) { _, miss in
                if let q = miss.item.question {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(q.prompt).font(.callout.weight(.semibold))
                        Text("Your answer: " + (miss.answer.map { q.choices[$0] } ?? "none")).font(.callout).foregroundStyle(.secondary)
                        Text("Right answer: " + q.choices[q.answer]).font(.callout)
                        Text(q.explanation).font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
        }
        wideButton("Take another test", action: start)
    }

    private func wideButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 4) }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
    }
}
#endif
