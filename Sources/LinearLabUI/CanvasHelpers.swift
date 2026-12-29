// Pure Embedded Swift geometric canvas drawing helpers built on Loom + CurveKit + SIMDKit.
// Uses batched multi-subpath Paths and a cached static background grid view for 120 Hz fluidity.

import CurveKit
public import LinearAlgebraEngine
public import Loom
public import LoomViews
import Raster
import SIMDKit

/// Accessible high-contrast math color palette adapted for light and dark schemes.
public struct LabPalette: Sendable {
    public let isDark: Bool
    public var gridMajor: Color { isDark ? Color(1, 1, 1, 0.14) : Color(0, 0, 0, 0.10) }
    public var gridMinor: Color { isDark ? Color(1, 1, 1, 0.06) : Color(0, 0, 0, 0.05) }
    public var axis: Color { isDark ? Color(1, 1, 1, 0.34) : Color(0, 0, 0, 0.30) }
    public var warpedGrid: Color { isDark ? Color(0x52A8FF).opacity(0.32) : Color(0x2F6FED).opacity(0.28) }
    public var basisE1: Color { isDark ? Color(0x30D158) : Color(0x0E9F6E) }       // Emerald (i-hat)
    public var basisE2: Color { isDark ? Color(0xFF6961) : Color(0xE03E3E) }       // Coral (j-hat)
    public var probe: Color { isDark ? Color(0xBF7AF0) : Color(0x7C3AED) }         // Violet
    public var vectorU: Color { isDark ? Color(0x4DA3FF) : Color(0x2563EB) }       // Cobalt
    public var vectorV: Color { isDark ? Color(0xFF7A59) : Color(0xEA580C) }       // Tangerine
    public var vectorSum: Color { isDark ? Color(0x34D399) : Color(0x059669) }     // Mint
    public var projection: Color { isDark ? Color(0xFBBF24) : Color(0xD97706) }    // Amber
    public var eigen1: Color { isDark ? Color(0xF59E0B) : Color(0xB45309) }        // Gold
    public var eigen2: Color { isDark ? Color(0x38BDF8) : Color(0x0284C7) }        // Sky
    public var svdEllipse: Color { isDark ? Color(0xF472B6) : Color(0xDB2777) }    // Magenta
    public var positiveArea: Color { isDark ? Color(0x2DD4BF).opacity(0.24) : Color(0x0D9488).opacity(0.20) }
    public var negativeArea: Color { isDark ? Color(0xFB7185).opacity(0.26) : Color(0xE11D48).opacity(0.20) }
    public var singularLine: Color { isDark ? Color(0xFBBF24) : Color(0xD97706) }

    public init(isDark: Bool) { self.isDark = isDark }
}

/// Maps 2D mathematical coordinates (x right, y up) to canvas pixel coordinates (x right, y down).
public struct PlotTransform: Sendable {
    public let width: Float
    public let height: Float
    public let scale: Float // pixels per mathematical unit
    public let origin: SIMD2<Float>

    public init(width: Float, height: Float, halfRange: Float = 3.6) {
        self.width = max(width, 1)
        self.height = max(height, 1)
        let dim = min(self.width, self.height)
        self.scale = dim / (2 * halfRange)
        self.origin = SIMD2(self.width * 0.5, self.height * 0.5)
    }

    /// Math coordinate -> Canvas pixel coordinate.
    public func toScreen(_ v: Vec2) -> SIMD2<Float> {
        SIMD2(origin.x + v.x * scale, origin.y - v.y * scale)
    }

    /// Canvas pixel coordinate -> Math coordinate.
    public func toMath(_ p: SIMD2<Float>) -> Vec2 {
        Vec2((p.x - origin.x) / scale, (origin.y - p.y) / scale)
    }

    /// Distance in screen points between a screen touch point and a math point.
    public func screenDistance(from screenPoint: SIMD2<Float>, to mathPoint: Vec2) -> Float {
        let d = screenPoint - toScreen(mathPoint)
        return (d * d).sum().squareRoot()
    }

    /// Approximate math-space half-diagonal for tight viewport clipping.
    public var visibleRadius: Float {
        let hx = (width * 0.5) / scale
        let hy = (height * 0.5) / scale
        return (hx * hx + hy * hy).squareRoot() + 0.5
    }
}

/// Continuous sub-pixel movement with only a gentle magnetic pull very close to exact integers/halves.
public func gentleMagneticSnap(_ v: Vec2, threshold: Float = 0.035) -> Vec2 {
    func snapAxis(_ val: Float) -> Float {
        let nearestHalf = (val * 2).rounded() * 0.5
        let diff = val - nearestHalf
        return (diff < 0 ? -diff : diff) < threshold ? nearestHalf : val
    }
    return Vec2(snapAxis(v.x), snapAxis(v.y))
}

/// Cached static Euclidean background grid & axes.
/// Depends ONLY on `colorScheme`, so Loom caches its rasterized texture once and never re-draws it during drags!
struct StaticReferenceGridView: View, Hashable {
    let halfRange: Float
    let extent: Int
    @Environment({ $0.colorScheme }) private var colorScheme

    var body: some View {
        let palette = LabPalette(isDark: colorScheme == .dark)
        Canvas(label: "") { d in
            let xf = PlotTransform(width: d.width, height: d.height, halfRange: halfRange)
            d.drawReferenceGrid(xf, palette: palette, extent: extent)
        }
    }
}

private func appendSegment(to path: inout Path, _ a: SIMD2<Float>, _ b: SIMD2<Float>) {
    path.moveTo(Point(x: a.x, y: a.y))
    path.lineTo(Point(x: b.x, y: b.y))
}

extension Drawing {
    /// Draws the static reference grid, axes, and ticks using only 2 batched stroke passes (instead of 34).
    mutating func drawReferenceGrid(_ xf: PlotTransform, palette: LabPalette, extent: Int = 5) {
        let f = Float(extent)
        var minor = Path()
        for i in -extent...extent where i != 0 {
            let fi = Float(i)
            appendSegment(to: &minor, xf.toScreen(Vec2(fi, -f)), xf.toScreen(Vec2(fi, f)))
            appendSegment(to: &minor, xf.toScreen(Vec2(-f, fi)), xf.toScreen(Vec2(f, fi)))
        }
        stroke(minor, palette.gridMinor, width: 1, isRound: false)

        var axes = Path()
        appendSegment(to: &axes, xf.toScreen(Vec2(-f, 0)), xf.toScreen(Vec2(f, 0)))
        appendSegment(to: &axes, xf.toScreen(Vec2(0, -f)), xf.toScreen(Vec2(0, f)))
        for i in -extent...extent where i != 0 {
            let fi = Float(i)
            let pX = xf.toScreen(Vec2(fi, 0))
            appendSegment(to: &axes, pX + SIMD2(0, -3), pX + SIMD2(0, 3))
            let pY = xf.toScreen(Vec2(0, fi))
            appendSegment(to: &axes, pY + SIMD2(-3, 0), pY + SIMD2(3, 0))
        }
        stroke(axes, palette.axis, width: 1.4, isRound: false)
    }

    /// Draws the warped coordinate grid using only 2 batched stroke passes (instead of 18).
    mutating func drawWarpedGrid(_ m: Mat2, xf: PlotTransform, palette: LabPalette, extent: Int = 4) {
        let f = Float(extent)
        var minor = Path()
        for i in -extent...extent where i != 0 {
            let fi = Float(i)
            appendSegment(to: &minor, xf.toScreen(m.apply(Vec2(fi, -f))), xf.toScreen(m.apply(Vec2(fi, f))))
            appendSegment(to: &minor, xf.toScreen(m.apply(Vec2(-f, fi))), xf.toScreen(m.apply(Vec2(f, fi))))
        }
        stroke(minor, palette.warpedGrid, width: 1.0, isRound: false)

        var mainAxes = Path()
        appendSegment(to: &mainAxes, xf.toScreen(m.apply(Vec2(0, -f))), xf.toScreen(m.apply(Vec2(0, f))))
        appendSegment(to: &mainAxes, xf.toScreen(m.apply(Vec2(-f, 0))), xf.toScreen(m.apply(Vec2(f, 0))))
        stroke(mainAxes, palette.warpedGrid.opacity(1.8), width: 1.8, isRound: false)
    }

    /// Draws a shaded parallelogram from `origin` spanned by `a` and `b`.
    mutating func drawParallelogram(origin: Vec2 = .zero, a: Vec2, b: Vec2, fill: Color, border: Color, xf: PlotTransform) {
        let p0 = xf.toScreen(origin)
        let p1 = xf.toScreen(origin + a)
        let p2 = xf.toScreen(origin + a + b)
        let p3 = xf.toScreen(origin + b)
        polygon([p0, p1, p2, p3], fill)
        line([p0, p1, p2, p3, p0], border, width: 1.5, isRound: false)
    }

    /// Draws a crisp vector arrow from `from` to `to`, with an optional draggable handle ring.
    mutating func drawArrow(
        from: Vec2 = .zero,
        to: Vec2,
        color: Color,
        xf: PlotTransform,
        width: Float = 2.8,
        dashed: Bool = false,
        handle: Bool = false,
        isHighlighted: Bool = false
    ) {
        let p0 = xf.toScreen(from)
        let p1 = xf.toScreen(to)
        let delta = p1 - p0
        let len = (delta * delta).sum().squareRoot()
        if len < 2 {
            dot(p0, radius: handle ? 6 : 3.5, color)
            return
        }
        let dir = delta / len
        let perp = SIMD2(-dir.y, dir.x)
        let headLen: Float = min(13, len * 0.4)
        let headWidth: Float = min(5.5, len * 0.22)
        let shaftEnd = p1 - dir * (headLen * 0.7)

        line([p0, shaftEnd], color, width: width, isRound: !dashed, dashes: dashed ? [6, 5] : [])
        polygon([p1, p1 - dir * headLen + perp * headWidth, p1 - dir * headLen - perp * headWidth], color)

        if handle {
            let r: Float = isHighlighted ? 12 : 9
            dot(p1, radius: r, color.opacity(isHighlighted ? 0.34 : 0.22))
            dot(p1, radius: isHighlighted ? 5.5 : 4.2, color)
        }
    }

    /// Draws the image of the unit circle under `m`.
    /// Uses a fast closed polyline during active drags and `CurveKit` smooth cubic splines at rest.
    mutating func drawTransformedUnitCircle(
        _ m: Mat2,
        xf: PlotTransform,
        color: Color,
        width: Float = 2.4,
        dashed: Bool = false,
        fast: Bool = false
    ) {
        let samples = fast ? 36 : 48
        var pts: [SIMD2<Float>] = []
        pts.reserveCapacity(samples + 1)
        for i in 0...samples {
            let theta = 2.0 * Double.pi * Double(i) / Double(samples)
            let sc = Maths.sineAndCosine(theta)
            let v = m.apply(Vec2(Float(sc.cosine), Float(sc.sine)))
            pts.append(xf.toScreen(v))
        }
        if fast {
            line(pts, color, width: width, isRound: false, dashes: dashed ? [5, 5] : [])
        } else {
            let smoothCurve = Curve(through: pts, .smooth)
            curve(smoothCurve, color, width: width, isRound: !dashed, dashes: dashed ? [5, 5] : [])
        }
    }

    /// Draws an infinite line through the origin clipped tightly to the visible viewport.
    mutating func drawSpanLine(direction: Vec2, xf: PlotTransform, color: Color, width: Float = 1.6, dashed: Bool = true) {
        let u = direction.normalized
        if u.length < 0.5 { return }
        let r = xf.visibleRadius
        let p0 = xf.toScreen(u * -r)
        let p1 = xf.toScreen(u * r)
        line([p0, p1], color, width: width, isRound: false, dashes: dashed ? [6, 6] : [])
    }

    /// Draws a small right-angle square at `corner` along unit directions `d1` and `d2`.
    mutating func drawRightAngle(at corner: Vec2, dir1: Vec2, dir2: Vec2, color: Color, xf: PlotTransform, size: Float = 0.24) {
        let u1 = dir1.normalized * size
        let u2 = dir2.normalized * size
        if u1.length < 1e-4 || u2.length < 1e-4 { return }
        let a = xf.toScreen(corner + u1)
        let b = xf.toScreen(corner + u1 + u2)
        let c = xf.toScreen(corner + u2)
        line([a, b, c], color, width: 1.5, isRound: false)
    }

    /// Draws the 2D line a*x + b*y = c across the visible viewport.
    mutating func drawLinearEquation(a: Float, b: Float, c: Float, xf: PlotTransform, color: Color, width: Float = 2.5) {
        let magA = a < 0 ? -a : a
        let magB = b < 0 ? -b : b
        if magA < 1e-5 && magB < 1e-5 { return }
        let span = xf.visibleRadius
        if magB >= magA {
            let p0 = Vec2(-span, (c - a * (-span)) / b)
            let p1 = Vec2(span, (c - a * span) / b)
            line([xf.toScreen(p0), xf.toScreen(p1)], color, width: width)
        } else {
            let p0 = Vec2((c - b * (-span)) / a, -span)
            let p1 = Vec2((c - b * span) / a, span)
            line([xf.toScreen(p0), xf.toScreen(p1)], color, width: width)
        }
    }
}
