// SKYFORGE — Apache-2.0
// Flight school menu: the course in order, with what is locked, open and passed. Tapping an open lesson
// flies it, or opens its reading and quiz first when it has them.
#if canImport(SwiftUI) && canImport(MetalKit)
import SwiftUI
import SFGameplay

struct FlightSchoolView: View {
    /// True while a flight covers the menu. The course is read again when it ends.
    let isFlying: Bool
    let onStart: (FlightLesson) -> Void
    @State private var progress = FlightSchoolStore(url: FlightSchoolStore.defaultURL).load()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let next = progress.nextLesson {
                Section {
                    lessonRow(next)
                } header: {
                    Text("Next lesson")
                } footer: {
                    Text("Lessons open in order. There is no schedule: do as many as you like, whenever you like.")
                }
            }
            ForEach(CourseUnit.allCases, id: \.self) { unit in
                Section(unit.title) {
                    ForEach(FlightSchoolCurriculum.lessons.filter { $0.unit == unit }) { lessonRow($0) }
                }
            }
            Section {
                ForEach(Licence.allCases, id: \.self) { licence in
                    LabeledContent(licence.displayName) {
                        Text(progress.holds(licence) ? "Held" : "Not yet")
                    }
                }
            } header: {
                Text("Licences")
            }
        }
        .navigationTitle("Flight school")
        .onAppear(perform: reload)
        .onChange(of: isFlying) { _, flying in if !flying { reload() } }
    }

    private func reload() { progress = FlightSchoolStore(url: FlightSchoolStore.defaultURL).load() }

    @ViewBuilder private func lessonRow(_ lesson: FlightLesson) -> some View {
        let open = progress.isUnlocked(lesson)
        if lesson.kind == .writtenTest {
            NavigationLink {
                WrittenTestView().onDisappear(perform: reload)
            } label: {
                rowLabel(lesson)
            }
            .disabled(!open)
            .accessibilityHint(open ? "Opens the practice test" : "Locked until the lesson before it is passed")
        } else if let ground = lesson.groundLesson {
            NavigationLink {
                GroundLessonView(flightLesson: lesson, lesson: ground) { onStart(lesson) }.onDisappear(perform: reload)
            } label: {
                rowLabel(lesson)
            }
            .disabled(!open)
            .accessibilityHint(open ? "Opens the reading and quiz" : "Locked until the lesson before it is passed")
        } else {
            Button {
                onStart(lesson)
                dismiss()
            } label: {
                rowLabel(lesson)
            }
            .disabled(!open)
            .accessibilityHint(open ? "Starts this lesson" : "Locked until the lesson before it is passed")
        }
    }

    private func rowLabel(_ lesson: FlightLesson) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(lesson.title).font(.headline)
            Text(status(for: lesson)).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func status(for lesson: FlightLesson) -> String {
        if progress.isCompleted(lesson) {
            return lesson.kind == .checkride ? "Passed" : "Completed"
        }
        guard progress.isUnlocked(lesson) else { return "Locked. Pass the lesson before it first." }
        if lesson.kind == .checkride {
            let attempts = progress.checkrideAttempts[lesson.id] ?? 0
            return attempts == 0 ? "Checkride. Stricter standards." : "Checkride. Attempts so far: \(attempts)."
        }
        if lesson.kind == .writtenTest {
            if progress.writtenTest != nil { return "Started. Pick up where you left it." }
            return progress.writtenTestScores.last.map { "Last score: \($0)%. You need \(WrittenTest.passPercent)%." } ?? "60 questions, two hours."
        }
        if let ground = lesson.groundLesson {
            if lesson.missionID == nil { return "Read, then pass the quiz. No flight." }
            if progress.hasPassedQuiz(ground) { return "Quiz passed. Ready to fly." }
            return lesson.quizComesFirst ? "Read, take the quiz, then fly." : "Read, then fly. The quiz can wait."
        }
        return lesson.instructorBriefing.first ?? "Ready to fly"
    }
}
#endif
