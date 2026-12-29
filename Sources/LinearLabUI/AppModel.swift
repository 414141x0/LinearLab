// Reactive shared application state for LinearLab — pure Embedded Swift.

public import LinearAlgebraEngine
public import Loom
import LoomFlow
public import LoomViews
public import VectorSymbols

/// Top-level sections of the LinearLab iOS app.
public enum LabSection: Int, CaseIterable, Hashable, Sendable {
    case transform = 0
    case vectors = 1
    case solver = 2
    case learn = 3
    case practice = 4

    public var title: String {
        switch self {
        case .transform: "Transform"
        case .vectors: "Vectors"
        case .solver: "Solve"
        case .learn: "Learn"
        case .practice: "Practice"
        }
    }

    public var symbol: Symbol {
        switch self {
        case .transform: .grid
        case .vectors: .arrowOut
        case .solver: .columns
        case .learn: .book
        case .practice: .checkCircle
        }
    }
}

/// Shared reactive model across all tabs and interactive labs.
public final class LabModel {
    // MARK: Navigation
    @Shared public var section: LabSection? = .transform

    // MARK: Transform Sandbox
    @Shared public var matrix: Mat2 = Mat2Preset.shear.matrix
    /// Updated when drag ends or presets/sliders change so heavy off-canvas charts never stall active drags.
    @Shared public var settledMatrix: Mat2 = Mat2Preset.shear.matrix
    @Shared public var activePreset: Mat2Preset? = .shear
    @Shared public var morphT: Double = 1.0
    @Shared public var isAnimatingMorph: Bool = false
    @Shared public var probe: Vec2 = Vec2(1.0, 1.0)
    @Shared public var showUnitSquare: Bool = true
    @Shared public var showEigen: Bool = true
    @Shared public var showSVD: Bool = false
    @Shared public var showProbe: Bool = true
    @Shared public var composePreset: Mat2Preset = .rotate45

    // MARK: Vector Lab
    @Shared public var vecU: Vec2 = Vec2(2.0, 1.5)
    @Shared public var vecV: Vec2 = Vec2(2.5, -0.5)
    @Shared public var scalarC1: Double = 1.0
    @Shared public var scalarC2: Double = 0.5
    @Shared public var showSum: Bool = true
    @Shared public var showProjection: Bool = true
    @Shared public var showSpanGrid: Bool = false
    @Shared public var showGramSchmidt: Bool = false

    // MARK: RREF & Subspaces Lab
    @Shared public var systemPreset: SystemPreset = .twoByTwoUnique
    @Shared public var rrefStepIndex: Int = 0

    // MARK: Curriculum & Mastery
    @Shared public var completedTopics: Set<LinearTopic> = []
    @Shared public var answers: [Int: Int] = [:]
    @Shared public var quizIndex: Int = 0
    @Shared public var showQuizHint: Bool = false
    @Shared public var streak: Int = 0
    @Shared public var bestStreak: Int = 0

    public init() {}

    // MARK: Actions

    public func selectPreset(_ preset: Mat2Preset) {
        activePreset = preset
        matrix = preset.matrix
        settledMatrix = preset.matrix
        morphT = 1.0
        isAnimatingMorph = false
    }

    public func updateMatrix(_ m: Mat2, settle: Bool = true) {
        activePreset = nil
        matrix = m
        if settle { settledMatrix = m }
    }

    public func settleMatrix() {
        settledMatrix = matrix
    }

    public func applyComposition() {
        let composed = composePreset.matrix * matrix
        activePreset = nil
        matrix = composed
        settledMatrix = composed
        morphT = 1.0
        isAnimatingMorph = false
    }

    public func toggleMorphPlayback() {
        if isAnimatingMorph {
            isAnimatingMorph = false
        } else {
            if morphT >= 0.99 { morphT = 0.0 }
            isAnimatingMorph = true
        }
    }

    public func advanceMorphTick() {
        guard isAnimatingMorph else { return }
        let next = morphT + 0.035
        if next >= 1.0 {
            morphT = 1.0
            isAnimatingMorph = false
        } else {
            morphT = next
        }
    }

    public func selectSystem(_ preset: SystemPreset) {
        systemPreset = preset
        rrefStepIndex = 0
    }

    public var currentRREF: RREFAnalysis {
        RREFAnalysis.solve(a: systemPreset.matrixA, b: systemPreset.vectorB)
    }

    public func toggleTopicCompleted(_ topic: LinearTopic) {
        var set = completedTopics
        if set.contains(topic) {
            set.remove(topic)
        } else {
            set.insert(topic)
        }
        completedTopics = set
    }

    public func launchSandbox(for topic: LinearTopic) {
        switch topic {
        case .vectorsAndSpan:
            section = .vectors
        case .linearTransformations:
            selectPreset(.shear)
            showUnitSquare = true
            showEigen = false
            showSVD = false
            section = .transform
        case .determinantsAndArea:
            selectPreset(.reflect)
            showUnitSquare = true
            showEigen = false
            showSVD = false
            section = .transform
        case .eigenvalues:
            selectPreset(.scale)
            showUnitSquare = true
            showEigen = true
            showSVD = false
            section = .transform
        case .svdGeometry:
            selectPreset(.spiral)
            showUnitSquare = false
            showEigen = false
            showSVD = true
            section = .transform
        case .rowReduction:
            selectSystem(.threeByThreeFree)
            section = .solver
        }
    }

    public func submitAnswer(questionID: Int, choiceIndex: Int) {
        guard let q = QuizQuestion.bank.first(where: { $0.id == questionID }) else { return }
        var map = answers
        let wasAnswered = map[questionID] != nil
        map[questionID] = choiceIndex
        answers = map
        showQuizHint = false
        if !wasAnswered {
            if choiceIndex == q.correctIndex {
                let nextStreak = streak + 1
                streak = nextStreak
                if nextStreak > bestStreak { bestStreak = nextStreak }
            } else {
                streak = 0
            }
        }
    }

    public func resetQuiz() {
        answers = [:]
        quizIndex = 0
        streak = 0
        showQuizHint = false
    }

    public var correctQuizCount: Int {
        var n = 0
        for q in QuizQuestion.bank {
            if answers[q.id] == q.correctIndex { n += 1 }
        }
        return n
    }

    public var masteryFraction: Double {
        let lessons = Double(completedTopics.count) / Double(LinearTopic.allCases.count)
        let quizzes = Double(correctQuizCount) / Double(QuizQuestion.bank.count)
        return 0.45 * lessons + 0.55 * quizzes
    }
}
