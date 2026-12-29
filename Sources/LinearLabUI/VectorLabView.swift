// Interactive 2D Vector Operations, Dot Product, Projection, Span & Gram-Schmidt Lab.
// Uses isolated subviews, cached background grid, grab-offset tracking, and continuous motion.

import LinearAlgebraEngine
import Loom
import LoomViews
import SIMDKit
import VectorSymbols

private enum VecDragTarget: Equatable {
    case u, v
}

private enum VectorPreset: String, CaseIterable, Hashable {
    case acute = "Acute"
    case orthogonal = "Orthogonal"
    case obtuse = "Obtuse"
    case dependent = "Dependent"
    case unitBasis = "Standard Basis"

    var pair: (Vec2, Vec2) {
        switch self {
        case .acute: (Vec2(2.2, 1.4), Vec2(2.6, -0.4))
        case .orthogonal: (Vec2(2.0, 1.0), Vec2(-1.0, 2.0))
        case .obtuse: (Vec2(-1.6, 1.8), Vec2(2.4, 0.5))
        case .dependent: (Vec2(1.4, 0.7), Vec2(-2.2, -1.1))
        case .unitBasis: (Vec2(1.0, 0.0), Vec2(0.0, 1.0))
        }
    }
}

struct VectorLabView: View {
    let model: LabModel

    var body: some View {
        ScrollView("Vectors") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Vector Lab").font(.title)
                        Text("Drag u (blue) and v (orange) to inspect projections & span").font(.caption).secondary()
                    }
                    Spacer()
                }

                ScrollView(.horizontal, "Vector Presets") {
                    HStack(spacing: 6) {
                        ForEach(VectorPreset.allCases, id: { $0 }) { p in
                            Button(p.rawValue) {
                                let pair = p.pair
                                model.vecU = pair.0
                                model.vecV = pair.1
                            }
                            .font(.caption)
                        }
                    }
                }

                VectorCanvasCard(model: model)

                Grid(columnWidth: 310, spacing: 12) {
                    VectorLinearComboCard(model: model)
                    VectorMetricsCard(model: model)
                }
            }
            .padding(16)
        }
    }
}

private struct VectorCanvasCard: View {
    let model: LabModel
    @Environment({ $0.colorScheme }) private var colorScheme
    @Environment({ $0.isNarrow }) private var isNarrow

    var body: some View {
        let isDark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                StaticReferenceGridView(halfRange: 3.8, extent: 4)
                DynamicVectorCanvas(model: model)
            }
            .frame(height: isNarrow ? 290 : 350)
            .cornerRadius(16)
            .border(isDark ? Color(1, 1, 1, 0.10) : Color(0, 0, 0, 0.08), width: 1, radius: 16)

            VectorOverlayToggles(model: model)
        }
        .padding(14)
        .glass(radius: 20)
    }
}

private struct VectorOverlayToggles: View {
    let model: LabModel
    var body: some View {
        Flow(spacing: 8) {
            toggleChip("Sum u+v", isOn: model.showSum) { model.showSum.toggle() }
            toggleChip("Projection", isOn: model.showProjection) { model.showProjection.toggle() }
            toggleChip("Span Grid", isOn: model.showSpanGrid) { model.showSpanGrid.toggle() }
            toggleChip("Gram-Schmidt", isOn: model.showGramSchmidt) { model.showGramSchmidt.toggle() }
        }
    }

    private func toggleChip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(title, symbol: isOn ? .checkCircle : .circle, action: action)
            .buttonStyle(isOn ? .prominent : .plain)
            .font(.caption)
    }
}

private struct DynamicVectorCanvas: View {
    let model: LabModel
    @State private var dragged: VecDragTarget? = nil
    @State private var grabOffset: Vec2 = .zero
    @Environment({ $0.colorScheme }) private var colorScheme

    var body: some View {
        let palette = LabPalette(isDark: colorScheme == .dark)
        let analysis = VectorPairAnalysis(u: model.vecU, v: model.vecV)
        let combo = model.vecU * Float(model.scalarC1) + model.vecV * Float(model.scalarC2)

        Canvas(label: "2D vector lab: u = \(fmtVec(analysis.u)), v = \(fmtVec(analysis.v))") { d in
            let xf = PlotTransform(width: d.width, height: d.height, halfRange: 3.8)

            if model.showSpanGrid {
                if analysis.spanDimension == 2 {
                    let m = Mat2(columns: analysis.u, analysis.v)
                    d.drawWarpedGrid(m, xf: xf, palette: palette, extent: 3)
                } else if analysis.spanDimension == 1 {
                    let dir = analysis.u.length > 1e-4 ? analysis.u : analysis.v
                    d.drawSpanLine(direction: dir, xf: xf, color: palette.singularLine, width: 2.2, dashed: false)
                }
            }

            if model.showSum {
                d.drawParallelogram(
                    a: analysis.u,
                    b: analysis.v,
                    fill: palette.vectorSum.opacity(0.14),
                    border: palette.vectorSum.opacity(0.45),
                    xf: xf
                )
                d.drawArrow(to: analysis.sum, color: palette.vectorSum, xf: xf, width: 2.4, dashed: true)
            }

            if model.showProjection && analysis.v.length > 1e-4 {
                let p = analysis.projectionUontoV
                d.drawSpanLine(direction: analysis.v, xf: xf, color: palette.vectorV.opacity(0.28), width: 1.2, dashed: true)
                d.drawArrow(to: p, color: palette.projection, xf: xf, width: 3.0)
                d.line([xf.toScreen(p), xf.toScreen(analysis.u)], palette.projection.opacity(0.85), width: 1.8, isRound: false, dashes: [4, 4])
                if analysis.rejectionUfromV.length > 0.15 {
                    let alongV = p.length > 0.1 ? -p : analysis.v
                    d.drawRightAngle(at: p, dir1: alongV, dir2: analysis.rejectionUfromV, color: palette.projection, xf: xf)
                }
            }

            if model.showGramSchmidt {
                if analysis.gramSchmidtQ1.length > 0.5 {
                    d.drawArrow(to: analysis.gramSchmidtQ1, color: palette.eigen2, xf: xf, width: 2.6)
                }
                if analysis.gramSchmidtQ2.length > 0.5 {
                    d.drawArrow(to: analysis.gramSchmidtQ2, color: palette.svdEllipse, xf: xf, width: 2.6)
                    d.drawRightAngle(at: .zero, dir1: analysis.gramSchmidtQ1, dir2: analysis.gramSchmidtQ2, color: palette.svdEllipse, xf: xf, size: 0.22)
                }
            }

            d.drawArrow(to: combo, color: palette.probe, xf: xf, width: 2.2)
            d.drawArrow(to: analysis.u, color: palette.vectorU, xf: xf, width: 3.2, handle: true, isHighlighted: dragged == .u)
            d.drawArrow(to: analysis.v, color: palette.vectorV, xf: xf, width: 3.2, handle: true, isHighlighted: dragged == .v)
            d.dot(xf.toScreen(.zero), radius: 3.5, palette.axis)
        }
        .onDrag { drag in
            let xf = PlotTransform(width: drag.width, height: drag.height, halfRange: 3.8)
            let pt = SIMD2(drag.x, drag.y)
            let touchMath = xf.toMath(pt)

            if drag.phase == .began {
                let du = xf.screenDistance(from: pt, to: model.vecU)
                let dv = xf.screenDistance(from: pt, to: model.vecV)
                let threshold: Float = 48
                if du <= dv {
                    dragged = .u
                    grabOffset = du < threshold ? (model.vecU - touchMath) : .zero
                } else {
                    dragged = .v
                    grabOffset = dv < threshold ? (model.vecV - touchMath) : .zero
                }
            }

            if let target = dragged {
                let m = gentleMagneticSnap((touchMath + grabOffset).clamped(to: 3.4))
                if target == .u { model.vecU = m } else { model.vecV = m }
            }

            if drag.isOver {
                dragged = nil
                grabOffset = .zero
            }
        }
    }
}

private struct VectorLinearComboCard: View {
    let model: LabModel
    var body: some View {
        let c1 = Float(model.scalarC1)
        let c2 = Float(model.scalarC2)
        let combo = model.vecU * c1 + model.vecV * c2
        Section("Linear Combination w = c₁·u + c₂·v") {
            LabeledContent("u (blue)", value: fmtVec(model.vecU))
            LabeledContent("v (orange)", value: fmtVec(model.vecV))
            Divider()
            HStack {
                Text("c₁ = \(fmt(c1))").font(TextLook.body.bold.tabular).frame(width: 74, alignment: .leading)
                Slider("c1", value: model.$scalarC1, in: -2.0...2.0)
            }
            HStack {
                Text("c₂ = \(fmt(c2))").font(TextLook.body.bold.tabular).frame(width: 74, alignment: .leading)
                Slider("c2", value: model.$scalarC2, in: -2.0...2.0)
            }
            LabeledContent("Result w", value: fmtVec(combo))
        }
    }
}

private struct VectorMetricsCard: View {
    let model: LabModel
    var body: some View {
        let analysis = VectorPairAnalysis(u: model.vecU, v: model.vecV)
        Section("Inner Product & Geometry") {
            LabeledContent("‖u‖ / ‖v‖", value: "\(fmt(analysis.u.length)) / \(fmt(analysis.v.length))")
            LabeledContent("Dot product u · v", value: "\(fmt(analysis.dot))\(analysis.isOrthogonal ? " (⊥)" : "")")
            LabeledContent("Angle θ", value: "\(fmt(analysis.angleDegrees, decimals: 1))°")
            LabeledContent("Signed area u × v", value: fmt(analysis.signedArea))
            LabeledContent("proj_v(u)", value: fmtVec(analysis.projectionUontoV))
            LabeledContent("Span", value: analysis.spanDescription)
            if model.showGramSchmidt {
                Divider()
                LabeledContent("q₁ = u / ‖u‖", value: fmtVec(analysis.gramSchmidtQ1))
                LabeledContent("q₂ (orthogonal)", value: fmtVec(analysis.gramSchmidtQ2))
            }
        }
    }
}
