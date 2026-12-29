// Guided Interactive Curriculum (LoomDocuments), Mastery Quizzes (LoomCharts) & Adaptive iOS Root.

import LinearAlgebraEngine
import Loom
import LoomCharts
import LoomDocuments
public import LoomViews
import VectorSymbols

// MARK: - Learn Tab (Guided Interactive Curriculum)

struct LearnView: View {
    let model: LabModel

    var body: some View {
        let doneCount = model.completedTopics.count
        let total = LinearTopic.allCases.count

        NavigationStack {
            ScrollView("Learn") {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) {
                        Gauge("Curriculum", value: Double(doneCount), in: 0...Double(total)) {
                            Text("\(doneCount)/\(total)").font(TextLook.caption.bold.tabular)
                        }
                        .tint(Color(0x2F6FED), Color(0x00B894))
                        .lineWidth(5)
                        .frame(width: 60, height: 60)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Linear Algebra").font(.title)
                            Text("6 visual chapters · tap any chapter to read & launch live lab")
                                .font(.caption).secondary()
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glass(radius: 20)

                    VStack(spacing: 10) {
                        ForEach(LinearTopic.allCases) { topic in
                            let isDone = model.completedTopics.contains(topic)
                            NavigationLink(topic.title) {
                                LessonDetailView(model: model, topic: topic)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(isDone ? .checkCircle : .book)
                                        .symbolStyle(.symbol(20).bold)
                                        .foregroundStyle(isDone ? Color(0x00B894) : Color(0x2F6FED))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(topic.rawValue + 1). \(topic.title)").bold()
                                        Text(topic.subtitle).font(.caption).secondary()
                                    }
                                    Spacer()
                                    Image(.chevronForward).symbolStyle(.symbol(12).bold).foregroundStyle(Color(0x8E8E93))
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glass(radius: 18)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
    }
}

struct LessonDetailView: View {
    let model: LabModel
    let topic: LinearTopic

    var body: some View {
        let isDone = model.completedTopics.contains(topic)
        ScrollView(topic.title) {
            VStack(alignment: .leading, spacing: 16) {
                DocumentView(Document(topic.markdown))
                    .padding(16)
                    .glass(radius: 20)

                HStack(spacing: 10) {
                    Button("Try in Interactive Lab", symbol: .wand) {
                        model.launchSandbox(for: topic)
                    }
                    .buttonStyle(.prominent)

                    Spacer()

                    Button(isDone ? "Completed" : "Mark Complete", symbol: isDone ? .checkCircle : .circle) {
                        model.toggleTopicCompleted(topic)
                    }
                    .reaction(.bounce, on: isDone)
                }
            }
            .padding(16)
        }
    }
}

// MARK: - Practice Tab (Mastery Quizzes & Analytics)

struct PracticeView: View {
    let model: LabModel
    @Environment({ $0.colorScheme }) private var colorScheme

    var body: some View {
        let palette = LabPalette(isDark: colorScheme == .dark)
        let questions = QuizQuestion.bank
        let idx = min(max(model.quizIndex, 0), questions.count - 1)
        let q = questions[idx]
        let chosen = model.answers[q.id]
        let isCorrect = chosen == q.correctIndex

        ScrollView("Practice") {
            VStack(alignment: .leading, spacing: 14) {
                // Header & Mastery Summary
                HStack(spacing: 14) {
                    Gauge("Mastery", value: model.masteryFraction, in: 0...1) {
                        Text("\(Int((model.masteryFraction * 100).rounded()))%")
                            .font(TextLook.caption.bold.tabular)
                    }
                    .tint(Color(0x7C3AED), Color(0x00B894))
                    .lineWidth(5)
                    .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Practice & Mastery").font(.title)
                        Text("\(model.correctQuizCount) of \(questions.count) correct · Streak \(model.streak) (Best \(model.bestStreak))")
                            .font(TextLook.caption.tabular).secondary()
                    }
                    Spacer()
                    Button("Reset", symbol: .refresh) { model.resetQuiz() }
                        .font(.caption)
                }
                .padding(14)
                .glass(radius: 20)

                // Active Question Card
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Question \(idx + 1) of \(questions.count)").font(TextLook.caption.bold.tabular).foregroundStyle(palette.vectorU)
                        Spacer()
                        Text(q.topic.shortTitle).font(.caption).secondary()
                    }

                    Text(q.prompt).font(.heading)

                    Text(q.formula)
                        .font(TextLook.code.tabular)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .glass(.hollow, radius: 10)

                    // Answer choices
                    VStack(spacing: 8) {
                        ForEach(0..<q.choices.count) { choiceIdx in
                            let isPicked = chosen == choiceIdx
                            let isRightChoice = choiceIdx == q.correctIndex
                            let sym: Symbol = {
                                if chosen == nil { return .circle }
                                if isRightChoice { return .checkCircle }
                                if isPicked { return .crossCircle }
                                return .circle
                            }()
                            Button(q.choices[choiceIdx], symbol: sym) {
                                model.submitAnswer(questionID: q.id, choiceIndex: choiceIdx)
                            }
                            .buttonStyle(isPicked ? .prominent : .plain)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    // Hint or Feedback
                    if chosen != nil {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isCorrect ? "Correct!" : "Not quite — review why:")
                                .font(.body).bold()
                                .foregroundStyle(isCorrect ? palette.basisE1 : palette.basisE2)
                            Text(q.explanation).font(.caption).secondary()
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glass(.hollow, radius: 12)
                        .reaction(isCorrect ? .bounce : .shake, on: chosen ?? -1)
                    } else if model.showQuizHint {
                        Text("Hint: \(q.hint)").font(.caption).foregroundStyle(palette.projection)
                    }

                    HStack {
                        if chosen == nil {
                            Button(model.showQuizHint ? "Hide Hint" : "Show Hint", symbol: .question) {
                                model.showQuizHint.toggle()
                            }
                            .font(.caption)
                        }
                        Spacer()
                        Button("Prev", symbol: .chevronBack) {
                            model.quizIndex = (idx - 1 + questions.count) % questions.count
                            model.showQuizHint = false
                        }
                        Button("Next", symbol: .chevronForward) {
                            model.quizIndex = (idx + 1) % questions.count
                            model.showQuizHint = false
                        }
                        .buttonStyle(.prominent)
                    }
                }
                .padding(16)
                .glass(radius: 20)

                // Topic Breakdown Shares Chart (LoomCharts)
                let shares: [(String, Double)] = LinearTopic.allCases.map { topic in
                    let topicQs = questions.filter { $0.topic == topic }
                    let hits = topicQs.filter { model.answers[$0.id] == $0.correctIndex }.count
                    let lessonBonus = model.completedTopics.contains(topic) ? 1.0 : 0.0
                    return (topic.shortTitle, Double(hits) + lessonBonus + 0.1)
                }
                Section("Progress Across Topics") {
                    Shares("Topic Activity", shares) { v in
                        let pts = max(Int((v - 0.1).rounded()), 0)
                        return "\(pts) pts"
                    }
                }
            }
            .padding(16)
        }
    }
}

// MARK: - Adaptive iOS / iPad / Mac Root View

/// Root view of LinearLab. Uses a floating frosted-glass bottom TabView on iPhone (`isNarrow`)
/// and a NavigationSplitView sidebar on iPad and Mac.
public struct LinearLabRootView: View {
    @Environment({ $0.isNarrow }) private var isNarrow
    @State private var model = LabModel()

    public init() {}

    public var body: some View {
        Group {
            if isNarrow {
                TabView {
                    Tab(LabSection.transform.title, symbol: LabSection.transform.symbol) { TransformLabView(model: model) }
                    Tab(LabSection.vectors.title, symbol: LabSection.vectors.symbol) { VectorLabView(model: model) }
                    Tab(LabSection.solver.title, symbol: LabSection.solver.symbol) { SolverLabView(model: model) }
                    Tab(LabSection.learn.title, symbol: LabSection.learn.symbol, badge: LinearTopic.allCases.count - model.completedTopics.count) { LearnView(model: model) }
                    Tab(LabSection.practice.title, symbol: LabSection.practice.symbol) { PracticeView(model: model) }
                }
            } else {
                NavigationSplitView(selection: model.$section) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Image(.grid).symbolStyle(.symbol(20).bold).foregroundStyle(Color(0x2F6FED))
                            Text("LinearLab").font(.heading)
                        }
                        .padding(10)

                        ForEach(LabSection.allCases, id: { $0 }) { sec in
                            let badge = sec == .learn ? (LinearTopic.allCases.count - model.completedTopics.count) : 0
                            SidebarItem(sec.title, symbol: sec.symbol, value: sec, badge: badge, selection: model.$section)
                        }
                        Spacer()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Mastery \(Int((model.masteryFraction * 100).rounded()))%")
                                .font(TextLook.caption.bold.tabular)
                            ProgressView("Mastery", value: model.masteryFraction, total: 1.0)
                        }
                        .padding(10)
                    }
                } detail: { sec in
                    switch sec {
                    case .transform: TransformLabView(model: model)
                    case .vectors: VectorLabView(model: model)
                    case .solver: SolverLabView(model: model)
                    case .learn: LearnView(model: model)
                    case .practice: PracticeView(model: model)
                    }
                }
            }
        }
    }
}
