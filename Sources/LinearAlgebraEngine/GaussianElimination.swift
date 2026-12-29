// Step-by-step Gaussian Elimination to RREF & Fundamental Subspaces in pure Embedded Swift.

/// A single elementary row operation performed during Gaussian elimination.
public enum RowOperation: Equatable, Sendable {
    case initial
    case swap(Int, Int)
    case scale(row: Int, factor: Float)
    case addMultiple(target: Int, source: Int, factor: Float)

    public var notation: String {
        switch self {
        case .initial:
            "Initial augmented matrix [A | b]"
        case .swap(let r1, let r2):
            "R\(mathSubscript(r1 + 1)) ↔ R\(mathSubscript(r2 + 1))"
        case .scale(let row, let factor):
            "R\(mathSubscript(row + 1)) ← \(fmt(factor)) · R\(mathSubscript(row + 1))"
        case .addMultiple(let target, let source, let factor):
            if factor < 0 {
                "R\(mathSubscript(target + 1)) ← R\(mathSubscript(target + 1)) − \(fmt(-factor)) · R\(mathSubscript(source + 1))"
            } else {
                "R\(mathSubscript(target + 1)) ← R\(mathSubscript(target + 1)) + \(fmt(factor)) · R\(mathSubscript(source + 1))"
            }
        }
    }

    public var explanation: String {
        switch self {
        case .initial:
            "Start with the coefficient matrix A augmented with target vector b."
        case .swap(let r1, let r2):
            "Swap rows \(r1 + 1) and \(r2 + 1) to place the largest pivot on top for numerical stability."
        case .scale(let row, _):
            "Normalize row \(row + 1) so its leading pivot becomes 1."
        case .addMultiple(let target, let source, _):
            "Eliminate the entry in row \(target + 1) using the pivot in row \(source + 1)."
        }
    }
}

/// Snapshot of the augmented matrix at one step of Gaussian elimination.
public struct ReductionStep: Equatable, Sendable {
    public let operation: RowOperation
    public let rows: Int
    public let cols: Int // total columns in augmented matrix (n + 1)
    public let entries: [[Float]]
    public let pivotRow: Int?
    public let pivotCol: Int?
    public let activeRow: Int?

    public init(
        operation: RowOperation,
        entries: [[Float]],
        pivotRow: Int? = nil,
        pivotCol: Int? = nil,
        activeRow: Int? = nil
    ) {
        self.operation = operation
        self.rows = entries.count
        self.cols = entries.first?.count ?? 0
        self.entries = entries
        self.pivotRow = pivotRow
        self.pivotCol = pivotCol
        self.activeRow = activeRow
    }
}

/// Classification of the solution set of Ax = b.
public enum SystemSolution: Equatable, Sendable {
    case unique([Float])
    case infinite(particular: [Float], nullBasis: [[Float]])
    case inconsistent(contradictionRow: Int)

    public var headline: String {
        switch self {
        case .unique: "Unique Solution"
        case .infinite(_, let basis): "Infinitely Many Solutions (\(basis.count) free variable\(basis.count == 1 ? "" : "s"))"
        case .inconsistent: "Inconsistent System (No Solution)"
        }
    }

    public var detail: String {
        switch self {
        case .unique(let x):
            return "x = \(fmtVector(x))"
        case .infinite(let p, let basis):
            var s = "x = \(fmtVector(p))"
            for (i, b) in basis.enumerated() {
                s += " + t\(mathSubscript(i + 1))·\(fmtVector(b))"
            }
            return s
        case .inconsistent(let r):
            return "Row \(r + 1) reduces to 0 = c ≠ 0 — b is outside Col(A)."
        }
    }
}

/// Full result of Gauss-Jordan elimination to Reduced Row Echelon Form (RREF).
public struct RREFAnalysis: Equatable, Sendable {
    public let m: Int // equations (rows of A)
    public let n: Int // unknowns (columns of A)
    public let steps: [ReductionStep]
    public let rref: [[Float]]
    public let pivotCols: [Int]
    public let freeCols: [Int]
    public let solution: SystemSolution
    public let colSpaceBasis: [[Float]]
    public let rowSpaceBasis: [[Float]]
    public let nullSpaceBasis: [[Float]]

    public var rank: Int { pivotCols.count }
    public var nullity: Int { freeCols.count }

    /// Computes step-by-step Gauss-Jordan elimination on `[A | b]`.
    public static func solve(a: [[Float]], b: [Float]) -> RREFAnalysis {
        let m = a.count
        let n = a.first?.count ?? 0
        let eps: Float = 1e-4

        var mat: [[Float]] = []
        for r in 0..<m {
            var row = a[r]
            row.append(r < b.count ? b[r] : 0)
            mat.append(row)
        }

        var steps: [ReductionStep] = [ReductionStep(operation: .initial, entries: mat)]
        var pivotCols: [Int] = []
        var pivotRow = 0

        for col in 0..<n {
            if pivotRow >= m { break }

            // Partial pivoting: pick largest magnitude entry in column from pivotRow..<m
            var bestRow = pivotRow
            var bestVal: Float = 0
            for r in pivotRow..<m {
                let v = mat[r][col]
                let mag = v < 0 ? -v : v
                if mag > bestVal {
                    bestVal = mag
                    bestRow = r
                }
            }
            if bestVal <= eps { continue }

            if bestRow != pivotRow {
                mat.swapAt(pivotRow, bestRow)
                steps.append(ReductionStep(
                    operation: .swap(pivotRow, bestRow),
                    entries: mat,
                    pivotRow: pivotRow,
                    pivotCol: col,
                    activeRow: pivotRow
                ))
            }

            // Scale pivot row to leading 1
            let pVal = mat[pivotRow][col]
            let diffFromOne = pVal - 1
            if (diffFromOne < 0 ? -diffFromOne : diffFromOne) > eps {
                let inv = 1 / pVal
                for c in col..<(n + 1) {
                    mat[pivotRow][c] = cleanZero(mat[pivotRow][c] * inv)
                }
                steps.append(ReductionStep(
                    operation: .scale(row: pivotRow, factor: inv),
                    entries: mat,
                    pivotRow: pivotRow,
                    pivotCol: col,
                    activeRow: pivotRow
                ))
            }

            // Eliminate all other entries in this column (both below and above for RREF)
            for r in 0..<m where r != pivotRow {
                let factor = mat[r][col]
                if (factor < 0 ? -factor : factor) > eps {
                    for c in col..<(n + 1) {
                        mat[r][c] = cleanZero(mat[r][c] - factor * mat[pivotRow][c])
                    }
                    steps.append(ReductionStep(
                        operation: .addMultiple(target: r, source: pivotRow, factor: -factor),
                        entries: mat,
                        pivotRow: pivotRow,
                        pivotCol: col,
                        activeRow: r
                    ))
                }
            }

            pivotCols.append(col)
            pivotRow += 1
        }

        // Free columns
        var freeCols: [Int] = []
        for c in 0..<n where !pivotCols.contains(c) {
            freeCols.append(c)
        }

        // Basis for Col(A): original columns of A at pivot column indices
        var colBasis: [[Float]] = []
        for pc in pivotCols {
            var colVec: [Float] = []
            for r in 0..<m { colVec.append(a[r][pc]) }
            colBasis.append(colVec)
        }

        // Basis for Row(A): nonzero rows of RREF (coefficient part)
        var rowBasis: [[Float]] = []
        for r in 0..<pivotCols.count {
            rowBasis.append(Array(mat[r][0..<n]))
        }

        // Basis for Null(A): one special solution per free variable
        var nullBasis: [[Float]] = []
        for fc in freeCols {
            var vec = [Float](repeating: 0, count: n)
            vec[fc] = 1
            for (r, pc) in pivotCols.enumerated() {
                vec[pc] = cleanZero(-mat[r][fc])
            }
            nullBasis.append(vec)
        }

        // Check consistency
        var contradictionRow: Int? = nil
        for r in pivotCols.count..<m {
            let rhs = mat[r][n]
            if (rhs < 0 ? -rhs : rhs) > eps {
                contradictionRow = r
                break
            }
        }

        let solution: SystemSolution
        if let bad = contradictionRow {
            solution = .inconsistent(contradictionRow: bad)
        } else if freeCols.isEmpty {
            var x = [Float](repeating: 0, count: n)
            for (r, pc) in pivotCols.enumerated() {
                x[pc] = cleanZero(mat[r][n])
            }
            solution = .unique(x)
        } else {
            var p = [Float](repeating: 0, count: n)
            for (r, pc) in pivotCols.enumerated() {
                p[pc] = cleanZero(mat[r][n])
            }
            solution = .infinite(particular: p, nullBasis: nullBasis)
        }

        return RREFAnalysis(
            m: m,
            n: n,
            steps: steps,
            rref: mat,
            pivotCols: pivotCols,
            freeCols: freeCols,
            solution: solution,
            colSpaceBasis: colBasis,
            rowSpaceBasis: rowBasis,
            nullSpaceBasis: nullBasis
        )
    }

    private static func cleanZero(_ x: Float) -> Float {
        (x < 0 ? -x : x) < 1e-5 ? 0 : x
    }
}

/// Curated linear systems for interactive step-by-step exploration.
public enum SystemPreset: String, CaseIterable, Hashable, Sendable {
    case twoByTwoUnique = "2×2 Intersect"
    case twoByTwoParallel = "2×2 Parallel"
    case twoByTwoCoincident = "2×2 Coincident"
    case threeByThreeUnique = "3×3 Unique"
    case threeByThreeFree = "3×3 Free Line"
    case threeByThreeInconsistent = "3×3 Conflict"

    public var matrixA: [[Float]] {
        switch self {
        case .twoByTwoUnique:
            [[2, 1], [1, -1]]
        case .twoByTwoParallel:
            [[1, 2], [2, 4]]
        case .twoByTwoCoincident:
            [[1, -2], [2, -4]]
        case .threeByThreeUnique:
            [[2, 1, -1], [-3, -1, 2], [-2, 1, 2]]
        case .threeByThreeFree:
            [[1, 2, -1], [2, 4, 1], [3, 6, 0]]
        case .threeByThreeInconsistent:
            [[1, 1, 1], [2, 2, 2], [1, -1, 0]]
        }
    }

    public var vectorB: [Float] {
        switch self {
        case .twoByTwoUnique: [4, -1]
        case .twoByTwoParallel: [3, 10]
        case .twoByTwoCoincident: [2, 4]
        case .threeByThreeUnique: [8, -11, -3]
        case .threeByThreeFree: [3, 9, 12]
        case .threeByThreeInconsistent: [3, 8, 1]
        }
    }

    public var is2D: Bool {
        matrixA.count == 2 && (matrixA.first?.count ?? 0) == 2
    }

    public var description: String {
        switch self {
        case .twoByTwoUnique: "Two lines crossing at a single point (1, 2). Full rank 2, trivial null space."
        case .twoByTwoParallel: "Parallel lines that never meet. Rank 1, and b lies outside Col(A)."
        case .twoByTwoCoincident: "Identical lines! Rank 1 with 1 free variable — a 1D family of solutions."
        case .threeByThreeUnique: "Classic 3×3 invertible system converging to x = [2, 3, −1]."
        case .threeByThreeFree: "Rank-2 system in ℝ³: columns 1 & 2 are dependent, leaving 1 free variable."
        case .threeByThreeInconsistent: "Rows 1 & 2 conflict (x+y+z cannot equal both 3 and 4)."
        }
    }
}
