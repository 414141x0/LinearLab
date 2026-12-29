// Structured Linear Algebra curriculum and mastery quiz engine in pure Embedded Swift.

/// The 6 core topics in the LinearLab curriculum.
public enum LinearTopic: Int, CaseIterable, Hashable, Identifiable, Sendable {
    case vectorsAndSpan = 0
    case linearTransformations = 1
    case determinantsAndArea = 2
    case eigenvalues = 3
    case svdGeometry = 4
    case rowReduction = 5

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .vectorsAndSpan: "Vectors, Dot Products & Span"
        case .linearTransformations: "Matrices as Transformations"
        case .determinantsAndArea: "Determinant & Signed Area"
        case .eigenvalues: "Eigenvectors & Invariant Lines"
        case .svdGeometry: "SVD: Rotate · Stretch · Rotate"
        case .rowReduction: "RREF & Fundamental Subspaces"
        }
    }

    public var shortTitle: String {
        switch self {
        case .vectorsAndSpan: "Vectors"
        case .linearTransformations: "Transforms"
        case .determinantsAndArea: "Determinant"
        case .eigenvalues: "Eigen"
        case .svdGeometry: "SVD"
        case .rowReduction: "Subspaces"
        }
    }

    public var subtitle: String {
        switch self {
        case .vectorsAndSpan: "Linear combinations, projections, and Gram-Schmidt"
        case .linearTransformations: "Where basis vectors land defines the entire space"
        case .determinantsAndArea: "How transformations scale area and flip orientation"
        case .eigenvalues: "Directions that stay on their own span under A"
        case .svdGeometry: "Mapping the unit circle onto a principal ellipse"
        case .rowReduction: "Pivots, rank-nullity, and solving Ax = b"
        }
    }

    /// Suggested interactive preset when jumping from this lesson into a live lab.
    public var suggestedPreset: Mat2Preset {
        switch self {
        case .vectorsAndSpan: .identity
        case .linearTransformations: .shear
        case .determinantsAndArea: .reflect
        case .eigenvalues: .scale
        case .svdGeometry: .spiral
        case .rowReduction: .project
        }
    }

    /// Rich Markdown lesson content rendered natively by `LoomDocuments`.
    public var markdown: String {
        switch self {
        case .vectorsAndSpan:
            """
            # Vectors, Dot Products & Span

            A vector **u** = (x, y) in ℝ² is both a displacement arrow and a coordinate pair. Scaling and adding two vectors builds every **linear combination**:

            `w = c₁·u + c₂·v`

            ## Linear Independence & Span
            - When **u** and **v** point along different lines, their **span** covers all of ℝ² (dimension 2).
            - When **u** and **v** are collinear, one is a scalar multiple of the other, and their span collapses to a **1D line** — their 2D cross product `u × v = uₓvᵧ − uᵧvₓ` equals **0**.

            ## Dot Product & Projection
            The dot product `u · v = ‖u‖ ‖v‖ cos θ` measures alignment:
            - **Positive** when the angle is acute (θ < 90°).
            - **Zero** when **u ⊥ v** (orthogonal).
            - **Negative** when the angle is obtuse (θ > 90°).

            The shadow of **u** cast onto **v** is the orthogonal projection:

            `proj_v(u) = ((u · v) / (v · v)) · v`

            Subtracting that projection yields the **rejection** `u − proj_v(u)`, which is always perpendicular to **v** — the exact building block of **Gram-Schmidt orthogonalization**.
            """

        case .linearTransformations:
            """
            # Matrices as Transformations

            A 2×2 matrix `A` is not just a grid of four numbers — it is a **machine that warps space** while keeping the origin fixed and grid lines parallel and evenly spaced.

            ## The Columns Tell the Entire Story
            Every vector `v = x·e₁ + y·e₂` transforms by linearity into:

            `A·v = x·A(e₁) + y·A(e₂)`

            - **Column 1** of `A` is simply where **e₁ = (1, 0)** lands.
            - **Column 2** of `A` is simply where **e₂ = (0, 1)** lands.

            Drag the green and coral basis tips in the **Transform** tab and watch the entire coordinate grid deform continuously as `t` morphs from `0` to `1`!

            ## Composition = Matrix Multiplication
            Applying `A` first and then `B` gives a single combined matrix `B · A`. Order matters: a rotation followed by a shear is **not** the same as a shear followed by a rotation (`B·A ≠ A·B`).
            """

        case .determinantsAndArea:
            """
            # Determinant & Signed Area

            For `A = [a b; c d]`, the determinant `det(A) = a·d − b·c` has a crystal-clear geometric meaning: **the signed area of the transformed unit square**.

            ## Three Regimes of det(A)
            1. **det(A) > 0** — Preserves orientation; every region's area scales by `det(A)`.
            2. **det(A) < 0** — **Flips space over** like turning a sheet of paper upside down (for instance, reflections have `det = −1`).
            3. **det(A) = 0** — **Dimensional collapse!** Space is squashed onto a 1D line or single point, destroying information so `A⁻¹` does not exist.

            Notice that `det(B · A) = det(B) · det(A)` because area scaling factors simply multiply!
            """

        case .eigenvalues:
            """
            # Eigenvectors & Invariant Lines

            Most vectors are knocked off their original line when multiplied by a matrix `A`. **Eigenvectors** are the special nonzero directions that stay right on their own line — they are only scaled by an **eigenvalue** λ:

            `A·v = λ·v   ⟺   (A − λI)·v = 0`

            ## Characteristic Polynomial
            For a 2×2 matrix, `λ` satisfies:

            `λ² − tr(A)·λ + det(A) = 0`

            where `tr(A) = a + d = λ₁ + λ₂` and `det(A) = λ₁ · λ₂`.

            ## Three Geometric Behaviors
            - **Real distinct λ₁, λ₂**: Two invariant axes (toggle **Eigen** on *Stretch* or *Reflect*).
            - **Repeated defective λ**: Only one invariant line (try *Shear* — only the horizontal axis stays put!).
            - **Complex conjugate α ± βi**: Pure rotation or spiral with **no real invariant lines** (try *Rotate 45°* or *Spiral*).
            """

        case .svdGeometry:
            """
            # SVD: Rotate · Stretch · Rotate

            Not every matrix has a full set of real eigenvectors, **but every matrix has a Singular Value Decomposition**:

            `A = U · Σ · Vᵀ`

            ## What SVD Does to the Unit Circle
            1. **Vᵀ** (orthogonal): rotates the input unit circle to align two perpendicular input axes `(v₁, v₂)`.
            2. **Σ** (diagonal): stretches those axes by non-negative **singular values** `σ₁ ≥ σ₂ ≥ 0`, turning the circle into an ellipse.
            3. **U** (orthogonal): rotates the ellipse into its final output orientation `(u₁, u₂)`.

            ## Key Identities
            - `|det(A)| = σ₁ · σ₂` (the area scale equals the product of the ellipse's semi-axes).
            - **Condition number** `κ(A) = σ₁ / σ₂` measures how elongated (or close to singular) the transformation is.
            - **Rank(A)** is simply the count of nonzero singular values!
            """

        case .rowReduction:
            """
            # RREF & Fundamental Subspaces

            Solving `A·x = b` asks: *what linear combination of the columns of `A` produces `b`?*

            ## Three Elementary Row Operations
            Gauss-Jordan elimination simplifies `[A | b]` to **Reduced Row Echelon Form (RREF)** without changing its solution set:
            1. **Swap** two rows (`Rᵢ ↔ Rⱼ`).
            2. **Scale** a row by a nonzero factor (`Rᵢ ← c·Rᵢ`).
            3. **Add** a multiple of one row to another (`Rᵢ ← Rᵢ + c·Rⱼ`).

            ## The Rank-Nullity Theorem
            Once in RREF, every column is either a **pivot column** (counted by `rank`) or a **free column** (counted by `nullity`):

            `rank(A) + nullity(A) = n`

            - **Col(A)** is spanned by the *original* pivot columns of `A`.
            - **Row(A)** is spanned by the nonzero rows of `RREF(A)`.
            - **Null(A)** is spanned by the special solutions obtained by setting one free variable to 1 and the rest to 0.
            """
        }
    }
}

/// A multiple-choice conceptual or computational linear algebra question.
public struct QuizQuestion: Equatable, Identifiable, Sendable {
    public let id: Int
    public let topic: LinearTopic
    public let prompt: String
    public let formula: String
    public let choices: [String]
    public let correctIndex: Int
    public let hint: String
    public let explanation: String

    public static let bank: [QuizQuestion] = [
        QuizQuestion(
            id: 0,
            topic: .vectorsAndSpan,
            prompt: "What is the dot product of u = (3, −2) and v = (4, 6)?",
            formula: "u · v = uₓvₓ + uᵧvᵧ",
            choices: ["0 (orthogonal)", "24", "−12", "10"],
            correctIndex: 0,
            hint: "Multiply corresponding components: 3·4 + (−2)·6.",
            explanation: "3·4 + (−2)·6 = 12 − 12 = 0, so u and v meet at a 90° angle."
        ),
        QuizQuestion(
            id: 1,
            topic: .vectorsAndSpan,
            prompt: "When do two nonzero vectors u, v ∈ ℝ² span only a 1D line?",
            formula: "Span{u, v} = { c₁u + c₂v }",
            choices: [
                "When u · v = 0",
                "When one is a scalar multiple of the other (u × v = 0)",
                "When ‖u‖ = ‖v‖",
                "When both lie in the first quadrant",
            ],
            correctIndex: 1,
            hint: "Think about linear dependence and the area of the parallelogram they form.",
            explanation: "If v = k·u, every combination (c₁ + k·c₂)u lies on the same line, and their parallelogram area u × v is zero."
        ),
        QuizQuestion(
            id: 2,
            topic: .linearTransformations,
            prompt: "If T(e₁) = (2, 1) and T(e₂) = (−1, 3), what is T(2, −1)?",
            formula: "T(x, y) = x·T(e₁) + y·T(e₂)",
            choices: ["(5, −1)", "(3, 5)", "(4, −3)", "(1, 4)"],
            correctIndex: 0,
            hint: "Compute 2·(2, 1) + (−1)·(−1, 3).",
            explanation: "2·(2, 1) − (−1, 3) = (4 + 1, 2 − 3) = (5, −1)."
        ),
        QuizQuestion(
            id: 3,
            topic: .linearTransformations,
            prompt: "Which statement is ALWAYS true for matrix multiplication of 2×2 matrices A and B?",
            formula: "(B · A)v = B(A·v)",
            choices: [
                "A · B = B · A always",
                "Columns of B·A are B applied to each column of A",
                "det(A + B) = det(A) + det(B)",
                "Every nonzero matrix has an inverse",
            ],
            correctIndex: 1,
            hint: "Track where e₁ and e₂ land under A first, then B.",
            explanation: "Column j of B·A is B(A·eⱼ) = B(colⱼ(A)). Commutativity fails in general, and det is multiplicative, not additive."
        ),
        QuizQuestion(
            id: 4,
            topic: .determinantsAndArea,
            prompt: "What is the determinant of the horizontal shear [1  3; 0  1]?",
            formula: "det([a b; c d]) = ad − bc",
            choices: ["0", "3", "1", "−2"],
            correctIndex: 2,
            hint: "Compute 1·1 − 3·0, or visualize sliding a deck of cards.",
            explanation: "det = 1·1 − 3·0 = 1. A shear slides layers parallel to the base without changing the parallelogram's area!"
        ),
        QuizQuestion(
            id: 5,
            topic: .determinantsAndArea,
            prompt: "A transformation has det(A) = −2. What happens to a triangle of area 5?",
            formula: "Area(A(S)) = |det(A)| · Area(S)",
            choices: [
                "It shrinks to area 2.5",
                "It flips orientation and scales to area 10",
                "It collapses onto a line",
                "Its area becomes negative and disappears",
            ],
            correctIndex: 1,
            hint: "The magnitude scales area; the negative sign controls orientation.",
            explanation: "The new area is |−2| × 5 = 10, and the negative determinant means clockwise and counterclockwise orientations swap."
        ),
        QuizQuestion(
            id: 6,
            topic: .eigenvalues,
            prompt: "For A = [4  0; 0  −2], which pairs are (eigenvalue, eigenvector)?",
            formula: "A·v = λ·v",
            choices: [
                "λ₁ = 4 with (1, 0), and λ₂ = −2 with (0, 1)",
                "λ₁ = 2 with (1, 1), only",
                "Complex conjugate pair ±2i",
                "λ = 0 with (4, −2)",
            ],
            correctIndex: 0,
            hint: "A diagonal matrix simply scales each coordinate axis.",
            explanation: "A(1, 0) = (4, 0) = 4(1, 0) and A(0, 1) = (0, −2) = −2(0, 1)."
        ),
        QuizQuestion(
            id: 7,
            topic: .eigenvalues,
            prompt: "Why does a 90° counterclockwise rotation in ℝ² have NO real eigenvectors?",
            formula: "R₉₀ = [0  −1; 1  0]",
            choices: [
                "Its determinant is 0",
                "It maps every nonzero vector to a perpendicular line",
                "Its trace is infinite",
                "It is not a linear transformation",
            ],
            correctIndex: 1,
            hint: "An eigenvector must stay on its own line through the origin.",
            explanation: "Rotating any nonzero vector by 90° moves it off its span; its characteristic equation λ² + 1 = 0 has only complex roots ±i."
        ),
        QuizQuestion(
            id: 8,
            topic: .svdGeometry,
            prompt: "In A = U Σ Vᵀ, what do the singular values σ₁, σ₂ represent geometrically?",
            formula: "A(unit circle) = ellipse",
            choices: [
                "The angles of rotation in degrees",
                "The lengths of the semi-axes of the image of the unit circle",
                "The diagonal entries of A itself",
                "The coordinates of the origin",
            ],
            correctIndex: 1,
            hint: "Track the unit circle through Vᵀ (rotate), Σ (stretch), U (rotate).",
            explanation: "Σ stretches the orthogonal right singular vectors v₁, v₂ by σ₁ and σ₂, forming the major and minor semi-axes of the output ellipse."
        ),
        QuizQuestion(
            id: 9,
            topic: .svdGeometry,
            prompt: "If a 2×2 matrix has singular values σ₁ = 3 and σ₂ = 0.5, what is |det(A)|?",
            formula: "|det(A)| = |det(U)| · det(Σ) · |det(Vᵀ)|",
            choices: ["3.5", "6.0", "1.5", "0.5"],
            correctIndex: 2,
            hint: "Orthogonal matrices U and Vᵀ have |det| = 1.",
            explanation: "|det(A)| = 1 · (σ₁ · σ₂) · 1 = 3 × 0.5 = 1.5."
        ),
        QuizQuestion(
            id: 10,
            topic: .rowReduction,
            prompt: "A 3×5 matrix A has 2 pivot columns in RREF. What is dim(Null(A))?",
            formula: "rank(A) + nullity(A) = n",
            choices: ["1", "2", "3", "5"],
            correctIndex: 2,
            hint: "Remember n is the number of columns (unknowns), not rows!",
            explanation: "By Rank-Nullity, nullity = n − rank = 5 − 2 = 3 free variables forming a 3D null space."
        ),
        QuizQuestion(
            id: 11,
            topic: .rowReduction,
            prompt: "When does [A | b] have NO solution after reducing to RREF?",
            formula: "Ax = b",
            choices: [
                "When there is at least one free variable",
                "When a row becomes [0  0  …  0 | c] with c ≠ 0",
                "When a pivot equals 1",
                "When A has more columns than rows",
            ],
            correctIndex: 1,
            hint: "Translate the augmented row back into a scalar equation.",
            explanation: "The row [0 … 0 | c] asserts 0 = c (impossible for c ≠ 0), meaning b is not in the column space of A."
        ),
    ]
}
