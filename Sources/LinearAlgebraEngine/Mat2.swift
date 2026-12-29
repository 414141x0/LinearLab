// 2x2 Matrix algebra, Eigenanalysis, SVD, QR, and Transformation Presets.
// Built strictly on local SIMDKit and MatrixKit — zero Apple frameworks.

public import MatrixKit
import SIMDKit

/// A 2×2 real matrix:
///   [ a  b ]   column 1 = (a, c) = T(e₁)
///   [ c  d ]   column 2 = (b, d) = T(e₂)
public struct Mat2: Equatable, Hashable, Sendable {
    public var a: Float
    public var b: Float
    public var c: Float
    public var d: Float

    public init(_ a: Float, _ b: Float, _ c: Float, _ d: Float) {
        self.a = a; self.b = b; self.c = c; self.d = d
    }

    /// Constructs a matrix from its transformed basis columns [col1 | col2].
    public init(columns col1: Vec2, _ col2: Vec2) {
        self.a = col1.x; self.b = col2.x
        self.c = col1.y; self.d = col2.y
    }

    /// Constructs from a MatrixKit `Matrix<2, 2>`.
    public init(_ m: Matrix<2, 2>) {
        self.a = m[0, 0]; self.b = m[0, 1]
        self.c = m[1, 0]; self.d = m[1, 1]
    }

    /// Converts to a MatrixKit `Matrix<2, 2>` for hardware-accelerated multiplication.
    public var matrixKit: Matrix<2, 2> {
        Matrix<2, 2>([a, b, c, d])
    }

    public static let identity = Mat2(1, 0, 0, 1)
    public static let zero = Mat2(0, 0, 0, 0)

    /// Rotation counterclockwise by `radians` using SIMDKit.Maths.
    public static func rotation(radians: Float) -> Mat2 {
        let sc = Maths.sineAndCosine(Double(radians))
        let s = Float(sc.sine), cs = Float(sc.cosine)
        return Mat2(cs, -s, s, cs)
    }

    public static func rotation(degrees: Float) -> Mat2 {
        rotation(radians: degrees * (Float.pi / 180))
    }

    public var col1: Vec2 {
        get { Vec2(a, c) }
        set { a = newValue.x; c = newValue.y }
    }

    public var col2: Vec2 {
        get { Vec2(b, d) }
        set { b = newValue.x; d = newValue.y }
    }

    public var row1: Vec2 { Vec2(a, b) }
    public var row2: Vec2 { Vec2(c, d) }

    public var determinant: Float { a * d - b * c }
    public var trace: Float { a + d }
    public var frobeniusNorm: Float { (a * a + b * b + c * c + d * d).squareRoot() }
    public var transposed: Mat2 { Mat2(a, c, b, d) }

    public var isInvertible: Bool {
        let det = determinant
        return (det < 0 ? -det : det) > 1e-4
    }

    public var inverse: Mat2? {
        let det = determinant
        if (det < 0 ? -det : det) <= 1e-5 { return nil }
        let inv = 1 / det
        return Mat2(d * inv, -b * inv, -c * inv, a * inv)
    }

    public var rank: Int {
        if isInvertible { return 2 }
        return frobeniusNorm > 1e-4 ? 1 : 0
    }

    public var nullity: Int { 2 - rank }

    public var isSymmetric: Bool {
        let diff = b - c
        return (diff < 0 ? -diff : diff) < 1e-3
    }

    public var isOrthogonal: Bool {
        let prod = self.transposed * self
        let err = Mat2(prod.a - 1, prod.b, prod.c, prod.d - 1).frobeniusNorm
        return err < 1e-2
    }

    /// Applies the linear transformation T(v) = A·v.
    public func apply(_ v: Vec2) -> Vec2 {
        Vec2(a * v.x + b * v.y, c * v.x + d * v.y)
    }

    /// Matrix multiplication powered by `MatrixKit.Matrix<2, 2>`.
    public static func * (lhs: Mat2, rhs: Mat2) -> Mat2 {
        Mat2(lhs.matrixKit * rhs.matrixKit)
    }

    public static func + (lhs: Mat2, rhs: Mat2) -> Mat2 {
        Mat2(lhs.matrixKit + rhs.matrixKit)
    }

    public static func lerp(_ m0: Mat2, _ m1: Mat2, t: Float) -> Mat2 {
        let u = 1 - t
        return Mat2(
            m0.a * u + m1.a * t,
            m0.b * u + m1.b * t,
            m0.c * u + m1.c * t,
            m0.d * u + m1.d * t
        )
    }

    /// Interpolates smoothly from the identity matrix I to self.
    public func morphed(t: Float) -> Mat2 {
        Mat2.lerp(.identity, self, t: t)
    }
}

// MARK: - Eigenvalues & Eigenvectors

public enum EigenAnalysis: Equatable, Sendable {
    /// Two real eigenvalues with two linearly independent unit eigenvectors.
    case realDistinct(lambda1: Float, v1: Vec2, lambda2: Float, v2: Vec2)
    /// Scalar multiple of identity: every nonzero vector is an eigenvector.
    case scalarMultiple(lambda: Float)
    /// Repeated real eigenvalue with only a 1D eigenspace (non-diagonalizable / defective, e.g. shear).
    case defective(lambda: Float, v: Vec2)
    /// Complex conjugate pair α ± βi: represents rotation by ±θ with radial scaling r.
    case complexConjugate(real: Float, imag: Float, scale: Float, rotationDegrees: Float)

    public var summary: String {
        switch self {
        case .realDistinct(let l1, _, let l2, _):
            "Real distinct: λ₁ = \(fmt(l1)), λ₂ = \(fmt(l2))"
        case .scalarMultiple(let l):
            "Isotropic scaling: λ = \(fmt(l)) (every line is invariant)"
        case .defective(let l, _):
            "Repeated defective: λ = \(fmt(l)) (1D eigenspace)"
        case .complexConjugate(let r, let i, let s, let deg):
            "Complex: \(fmt(r)) ± \(fmt(i))i (rotates \(fmt(deg, decimals: 1))°, scale \(fmt(s)))"
        }
    }

    public var realEigenpairs: [(lambda: Float, vector: Vec2)] {
        switch self {
        case .realDistinct(let l1, let v1, let l2, let v2): [(l1, v1), (l2, v2)]
        case .scalarMultiple(let l): [(l, .e1), (l, .e2)]
        case .defective(let l, let v): [(l, v)]
        case .complexConjugate: []
        }
    }

    public var eigenvalueMagnitudes: (Float, Float) {
        switch self {
        case .realDistinct(let l1, _, let l2, _):
            return (l1 < 0 ? -l1 : l1, l2 < 0 ? -l2 : l2)
        case .scalarMultiple(let l):
            let m = l < 0 ? -l : l; return (m, m)
        case .defective(let l, _):
            let m = l < 0 ? -l : l; return (m, m)
        case .complexConjugate(_, _, let s, _):
            return (s, s)
        }
    }
}

extension Mat2 {
    /// Analytic closed-form eigenanalysis for any 2×2 real matrix.
    public var eigen: EigenAnalysis {
        let tr = Double(trace)
        let det = Double(determinant)
        let halfTr = tr * 0.5
        let disc = halfTr * halfTr - det

        if disc < -1e-6 {
            let imag = (-disc).squareRoot()
            let scale = (halfTr * halfTr + imag * imag).squareRoot()
            let deg = Maths.angle(y: imag, x: halfTr) * (180.0 / Double.pi)
            return .complexConjugate(
                real: Float(halfTr),
                imag: Float(imag),
                scale: Float(scale),
                rotationDegrees: Float(deg)
            )
        }

        if disc <= 1e-6 {
            let lambda = Float(halfTr)
            let offDiag = (b < 0 ? -b : b) + (c < 0 ? -c : c)
            let diagDiff = a - d
            if offDiag < 1e-4 && (diagDiff < 0 ? -diagDiff : diagDiff) < 1e-4 {
                return .scalarMultiple(lambda: lambda)
            }
            let v = eigenvector(for: lambda)
            return .defective(lambda: lambda, v: v)
        }

        let root = disc.squareRoot()
        let l1 = Float(halfTr + root)
        let l2 = Float(halfTr - root)
        return .realDistinct(
            lambda1: l1, v1: eigenvector(for: l1),
            lambda2: l2, v2: eigenvector(for: l2)
        )
    }

    private func eigenvector(for lambda: Float) -> Vec2 {
        // Nullspace of (A − λI) = [a-λ  b; c  d-λ]
        let r1 = Vec2(a - lambda, b)
        let r2 = Vec2(c, d - lambda)
        // Pick the row with larger norm for numerical stability, then take perpendicular.
        let row = r1.lengthSquared >= r2.lengthSquared ? r1 : r2
        if row.lengthSquared < 1e-10 { return .e1 }
        var v = Vec2(-row.y, row.x).normalized
        // Canonical sign: prefer positive x (or positive y if vertical).
        if v.x < -1e-5 || ((v.x < 0 ? -v.x : v.x) <= 1e-5 && v.y < 0) { v = -v }
        return v
    }
}

// MARK: - Analytic 2×2 Singular Value Decomposition (A = U Σ Vᵀ)

public struct SVD2: Equatable, Sendable {
    public let u: Mat2
    public let sigma1: Float
    public let sigma2: Float
    public let v: Mat2

    public var sigma: Mat2 { Mat2(sigma1, 0, 0, sigma2) }
    public var vTransposed: Mat2 { v.transposed }

    /// Left singular vectors (semi-axis directions of transformed unit circle).
    public var u1: Vec2 { u.col1 }
    public var u2: Vec2 { u.col2 }

    /// Right singular vectors (orthogonal input directions mapped to ellipse axes).
    public var v1: Vec2 { v.col1 }
    public var v2: Vec2 { v.col2 }

    /// Condition number κ(A) = σ₁ / σ₂ (or `.infinity` if singular).
    public var conditionNumber: Float {
        sigma2 > 1e-5 ? sigma1 / sigma2 : .infinity
    }

    /// Reconstructs U · Σ · Vᵀ using MatrixKit multiplication.
    public var reconstructed: Mat2 {
        u * sigma * v.transposed
    }

    /// Frobenius norm residual ‖A − UΣVᵀ‖_F.
    public func residual(against original: Mat2) -> Float {
        let r = reconstructed
        return Mat2(original.a - r.a, original.b - r.b, original.c - r.c, original.d - r.d).frobeniusNorm
    }
}

extension Mat2 {
    /// Exact closed-form 2×2 SVD via symmetric eigendecomposition of AᵀA.
    public var svd: SVD2 {
        // Compute G = AᵀA = [p  q; q  r]
        let p = Double(a * a + c * c)
        let q = Double(a * b + c * d)
        let r = Double(b * b + d * d)

        // Rotation angle θ diagonalizing symmetric 2×2 matrix G:
        // tan(2θ) = 2q / (p − r)
        let phi = 0.5 * Maths.angle(y: 2.0 * q, x: p - r)
        let sc = Maths.sineAndCosine(phi)
        let c1 = Float(sc.cosine), s1 = Float(sc.sine)

        var v1 = Vec2(c1, s1)
        var v2 = Vec2(-s1, c1)

        var av1 = apply(v1)
        var av2 = apply(v2)
        var sig1 = av1.length
        var sig2 = av2.length

        // Ensure σ₁ ≥ σ₂.
        if sig2 > sig1 {
            let tmpV = v1; v1 = v2; v2 = tmpV
            let tmpAV = av1; av1 = av2; av2 = tmpAV
            let tmpS = sig1; sig1 = sig2; sig2 = tmpS
        }

        let u1: Vec2
        let u2: Vec2
        if sig1 > 1e-6 {
            u1 = av1 / sig1
            if sig2 > 1e-6 {
                u2 = av2 / sig2
            } else {
                // Complete orthonormal basis matching orientation.
                u2 = determinant < 0 ? Vec2(u1.y, -u1.x) : Vec2(-u1.y, u1.x)
            }
        } else {
            u1 = .e1
            u2 = .e2
        }

        return SVD2(
            u: Mat2(columns: u1, u2),
            sigma1: sig1,
            sigma2: sig2,
            v: Mat2(columns: v1, v2)
        )
    }

    /// 2×2 QR decomposition A = Q·R via Gram-Schmidt.
    public var qr: (q: Mat2, r: Mat2) {
        let a1 = col1, a2 = col2
        let r11 = a1.length
        let q1 = r11 > 1e-6 ? a1 / r11 : .e1
        let r12 = q1.dot(a2)
        let w = a2 - q1 * r12
        let r22 = w.length
        let q2 = r22 > 1e-6 ? w / r22 : q1.perpendicular
        return (Mat2(columns: q1, q2), Mat2(r11, r12, 0, r22))
    }
}

// MARK: - Curated Linear Transformation Presets

public enum Mat2Preset: String, CaseIterable, Hashable, Sendable {
    case identity = "Identity"
    case rotate45 = "Rotate 45°"
    case shear = "Shear"
    case reflect = "Reflect y=x"
    case scale = "Stretch"
    case squeeze = "Squeeze"
    case project = "Project"
    case spiral = "Spiral"
    case collapse = "Collapse"

    public var matrix: Mat2 {
        switch self {
        case .identity: .identity
        case .rotate45: .rotation(degrees: 45)
        case .shear: Mat2(1, 1, 0, 1)
        case .reflect: Mat2(0, 1, 1, 0)
        case .scale: Mat2(1.8, 0, 0, 0.6)
        case .squeeze: Mat2(1.6, 0, 0, 0.625)
        case .project: Mat2(0.8, 0.4, 0.4, 0.2)
        case .spiral: Mat2(0.9, -0.7, 0.7, 0.9)
        case .collapse: Mat2(1.2, 0.6, 0.8, 0.4)
        }
    }

    public var insight: String {
        switch self {
        case .identity: "Every vector stays fixed. det = 1, λ = 1."
        case .rotate45: "Pure rotation preserves lengths and area (det = 1), with complex eigenvalues."
        case .shear: "Slides horizontal layers without changing area (det = 1). Defective: only the x-axis stays invariant."
        case .reflect: "Flips orientation across y = x (det = −1). Eigenvalues +1 (mirror line) and −1 (normal)."
        case .scale: "Stretches x by 1.8 and compresses y by 0.6. Axes are eigenvectors; det = 1.08."
        case .squeeze: "Hyperbolic squeeze preserves area (det = 1) while stretching one axis and squishing the other."
        case .project: "Idempotent orthogonal projection (A² = A) onto the line y = ½x. Singular: det = 0, rank = 1."
        case .spiral: "Combines rotation and uniform expansion (det > 1). Complex conjugate eigenvalues."
        case .collapse: "Columns are linearly dependent, squashing all of ℝ² onto a 1D line (det = 0, nullity = 1)."
        }
    }
}
