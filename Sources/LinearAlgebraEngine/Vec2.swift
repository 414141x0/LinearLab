// 2D Vector algebra built strictly on Swift stdlib SIMD2 and local SIMDKit.

import SIMDKit

/// A 2D Euclidean vector in ℝ².
public struct Vec2: Equatable, Hashable, Sendable {
    public var x: Float
    public var y: Float

    public init(_ x: Float, _ y: Float) {
        self.x = x
        self.y = y
    }

    public init(_ v: SIMD2<Float>) {
        self.x = v.x
        self.y = v.y
    }

    public var simd: SIMD2<Float> { SIMD2(x, y) }

    public static let zero = Vec2(0, 0)
    public static let e1 = Vec2(1, 0)
    public static let e2 = Vec2(0, 1)

    public static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.simd + b.simd) }
    public static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.simd - b.simd) }
    public static prefix func - (a: Vec2) -> Vec2 { Vec2(-a.x, -a.y) }
    public static func * (s: Float, v: Vec2) -> Vec2 { Vec2(v.simd * s) }
    public static func * (v: Vec2, s: Float) -> Vec2 { Vec2(v.simd * s) }
    public static func / (v: Vec2, s: Float) -> Vec2 { Vec2(v.simd / s) }

    public var lengthSquared: Float { (simd * simd).sum() }
    public var length: Float { lengthSquared.squareRoot() }

    /// Unit vector in the same direction, or `.zero` if degenerate.
    public var normalized: Vec2 {
        let len = length
        return len > 1e-6 ? self / len : .zero
    }

    /// 90° counterclockwise perpendicular vector (−y, x).
    public var perpendicular: Vec2 { Vec2(-y, x) }

    /// Euclidean inner product u · v.
    public func dot(_ other: Vec2) -> Float {
        (simd * other.simd).sum()
    }

    /// 2D signed cross product (signed area of parallelogram spanned by self and other).
    public func cross(_ other: Vec2) -> Float {
        x * other.y - y * other.x
    }

    /// Signed angle in radians from `self` to `other` in (−π, π], via SIMDKit.Maths.
    public func signedAngle(to other: Vec2) -> Float {
        let c = Double(cross(other))
        let d = Double(dot(other))
        return Float(Maths.angle(y: c, x: d))
    }

    /// Unsigned angle in degrees in [0°, 180°].
    public func angleDegrees(to other: Vec2) -> Float {
        let la = length, lb = other.length
        if la < 1e-6 || lb < 1e-6 { return 0 }
        let rad = signedAngle(to: other)
        let mag = rad < 0 ? -rad : rad
        return mag * (180 / Float.pi)
    }

    /// Polar angle in radians from +x axis.
    public var heading: Float {
        Float(Maths.angle(y: Double(y), x: Double(x)))
    }

    /// Orthogonal projection of `self` onto `onto`: ((u·v)/(v·v)) v.
    public func projected(onto: Vec2) -> Vec2 {
        let denom = onto.lengthSquared
        if denom < 1e-6 { return .zero }
        return onto * (dot(onto) / denom)
    }

    /// Orthogonal rejection of `self` from `onto`: u − proj_v(u).
    public func rejected(from onto: Vec2) -> Vec2 {
        self - projected(onto: onto)
    }

    /// Scalar component along `onto`: (u · v) / ‖v‖.
    public func scalarComponent(along onto: Vec2) -> Float {
        let len = onto.length
        return len > 1e-6 ? dot(onto) / len : 0
    }

    /// Snaps components close to 0.25-grid increments when requested.
    public func snapped(step: Float = 0.25) -> Vec2 {
        Vec2((x / step).rounded() * step, (y / step).rounded() * step)
    }

    /// Clamps each coordinate to [-limit, limit].
    public func clamped(to limit: Float) -> Vec2 {
        Vec2(min(max(x, -limit), limit), min(max(y, -limit), limit))
    }

    /// Linear interpolation between two vectors.
    public static func lerp(_ a: Vec2, _ b: Vec2, t: Float) -> Vec2 {
        Vec2(a.simd + (b.simd - a.simd) * t)
    }
}

/// Complete geometric analysis of a pair of 2D vectors (u, v).
public struct VectorPairAnalysis: Equatable, Sendable {
    public let u: Vec2
    public let v: Vec2
    public let sum: Vec2
    public let difference: Vec2
    public let dot: Float
    public let signedArea: Float
    public let angleDegrees: Float
    public let projectionUontoV: Vec2
    public let rejectionUfromV: Vec2
    public let spanDimension: Int
    public let gramSchmidtQ1: Vec2
    public let gramSchmidtQ2: Vec2
    public let isOrthogonal: Bool

    public init(u: Vec2, v: Vec2) {
        self.u = u
        self.v = v
        self.sum = u + v
        self.difference = u - v
        self.dot = u.dot(v)
        self.signedArea = u.cross(v)
        self.angleDegrees = u.angleDegrees(to: v)
        self.projectionUontoV = u.projected(onto: v)
        self.rejectionUfromV = u.rejected(from: v)

        let uLen = u.length
        let vLen = v.length
        let areaMag = signedArea < 0 ? -signedArea : signedArea
        if uLen < 1e-4 && vLen < 1e-4 {
            self.spanDimension = 0
        } else if areaMag < 1e-3 * max(uLen * vLen, 1) {
            self.spanDimension = 1
        } else {
            self.spanDimension = 2
        }

        let q1 = uLen > 1e-5 ? u / uLen : (vLen > 1e-5 ? v / vLen : .zero)
        let w = v - q1 * v.dot(q1)
        let q2 = w.length > 1e-5 ? w / w.length : .zero
        self.gramSchmidtQ1 = q1
        self.gramSchmidtQ2 = q2
        self.isOrthogonal = uLen > 1e-4 && vLen > 1e-4 && (dot < 0 ? -dot : dot) < 1e-2 * uLen * vLen
    }

    public var spanDescription: String {
        switch spanDimension {
        case 0: "Origin {0} (dim 0)"
        case 1: "1D Line — linearly dependent (dim 1)"
        default: "All of ℝ² — linearly independent basis (dim 2)"
        }
    }
}
