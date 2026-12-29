// Interactive 2D Linear Transformation, Eigenvalue & SVD Sandbox.
// Fine-grained subviews isolate canvas drags from charts, presets, and sliders for 120 Hz fluidity.

import LinearAlgebraEngine
import Loom
import LoomCharts
import LoomViews
import SIMDKit
import VectorSymbols

private enum DragHandle: Equatable {
    case e1, e2, probe
}

private struct SpectralMetric {
    let name: String
    let value: Double
}

struct TransformLabView: View {
    let model: LabModel

    var body: some View {
        // Root view reads NO rapidly changing cells, so dragging never rebuilds the ScrollView or sibling cards.
        ScrollView("Transform") {
            VStack(alignment: .leading, spacing: 14) {
                TransformHeaderBar(model: model)
                TransformPresetStrip(model: model)
                TransformCanvasCard(model: model)
                TransformInsightBanner(model: model)
                Grid(columnWidth: 310, spacing: 12) {
                    TransformMatrixControlsCard(model: model)
                    TransformLiveMetricsCard(model: model)
                }
                TransformSpectralChartCard(model: model)
                TransformCompositionCard(model: model)
            }
            .padding(16)
        }
    }
}

private struct TransformHeaderBar: View {
    let model: LabModel
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("2D Transformations").font(.title)
                Text("Drag e₁ and e₂ to warp space in real time").font(.caption).secondary()
            }
            Spacer()
            Button("Reset", symbol: .refresh) {
                model.selectPreset(.identity)
                model.probe = Vec2(1, 1)
            }
            .font(.caption)
        }
    }
}

private struct TransformPresetStrip: View {
    let model: LabModel
    var body: some View {
        ScrollView(.horizontal, "Presets") {
            HStack(spacing: 6) {
                ForEach(Mat2Preset.allCases, id: { $0 }) { preset in
                    let isSelected = model.activePreset == preset
                    Button(preset.rawValue) { model.selectPreset(preset) }
                        .buttonStyle(isSelected ? .prominent : .plain)
                        .font(.caption)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

private struct TransformCanvasCard: View {
    let model: LabModel
    @Environment({ $0.colorScheme }) private var colorScheme
    @Environment({ $0.isNarrow }) private var isNarrow

    var body: some View {
        let isDark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                // Static reference grid is cached in ImageAtlas and never re-rasterized during drag.
                StaticReferenceGridView(halfRange: 3.4, extent: 4)
                DynamicTransformCanvas(model: model)
            }
            .frame(height: isNarrow ? 300 : 360)
            .cornerRadius(16)
            .border(isDark ? Color(1, 1, 1, 0.10) : Color(0, 0, 0, 0.08), width: 1, radius: 16)

            TransformMorphBar(model: model)
            TransformOverlayToggles(model: model)
        }
        .padding(14)
        .glass(radius: 20)
    }
}

private struct DynamicTransformCanvas: View {
    let model: LabModel
    @State private var activeHandle: DragHandle? = nil
    @State private var grabOffset: Vec2 = .zero
    @Environment({ $0.colorScheme }) private var colorScheme

    var body: some View {
        let palette = LabPalette(isDark: colorScheme == .dark)
        let target = model.matrix
        let t = Float(model.morphT)
        let current = target.morphed(t: t)
        let isDragging = activeHandle != nil

        Canvas(label: "Linear transformation grid, det = \(fmt(target.determinant))") { d in
            let xf = PlotTransform(width: d.width, height: d.height, halfRange: 3.4)
            d.drawWarpedGrid(current, xf: xf, palette: palette, extent: 4)

            if model.showUnitSquare {
                let det = current.determinant
                let absDet = det < 0 ? -det : det
                let fill = absDet < 0.03 ? palette.singularLine.opacity(0.28) : (det >= 0 ? palette.positiveArea : palette.negativeArea)
                let border = absDet < 0.03 ? palette.singularLine : (det >= 0 ? palette.basisE1 : palette.basisE2)
                d.drawParallelogram(a: current.col1, b: current.col2, fill: fill, border: border, xf: xf)
            }

            if model.showSVD {
                let svd = target.svd
                d.drawTransformedUnitCircle(.identity, xf: xf, color: palette.axis.opacity(0.45), width: 1.3, dashed: true, fast: isDragging)
                d.drawTransformedUnitCircle(current, xf: xf, color: palette.svdEllipse, width: 2.3, fast: isDragging)
                if model.morphT > 0.95 {
                    d.drawArrow(to: svd.u1 * svd.sigma1, color: palette.svdEllipse, xf: xf, width: 2.2)
                    d.drawArrow(to: svd.u2 * svd.sigma2, color: palette.svdEllipse.opacity(0.72), xf: xf, width: 2.0)
                }
            }

            if model.showEigen {
                let pairs = target.eigen.realEigenpairs
                for (idx, pair) in pairs.enumerated() {
                    let col = idx == 0 ? palette.eigen1 : palette.eigen2
                    d.drawSpanLine(direction: pair.vector, xf: xf, color: col.opacity(0.55), width: 1.5, dashed: true)
                    d.drawArrow(to: current.apply(pair.vector), color: col, xf: xf, width: 2.2)
                }
            }

            if model.showProbe {
                d.drawArrow(to: model.probe, color: palette.probe.opacity(0.42), xf: xf, width: 2.0, dashed: true, handle: true, isHighlighted: activeHandle == .probe)
                d.drawArrow(to: current.apply(model.probe), color: palette.probe, xf: xf, width: 2.8)
            }

            d.drawArrow(to: current.col1, color: palette.basisE1, xf: xf, width: 3.2, handle: true, isHighlighted: activeHandle == .e1)
            d.drawArrow(to: current.col2, color: palette.basisE2, xf: xf, width: 3.2, handle: true, isHighlighted: activeHandle == .e2)
            d.dot(xf.toScreen(.zero), radius: 3.5, palette.axis)
        }
        .onDrag { drag in
            let xf = PlotTransform(width: drag.width, height: drag.height, halfRange: 3.4)
            let pt = SIMD2(drag.x, drag.y)
            let touchMath = xf.toMath(pt)

            if drag.phase == .began {
                let cur = model.matrix.morphed(t: Float(model.morphT))
                let d1 = xf.screenDistance(from: pt, to: cur.col1)
                let d2 = xf.screenDistance(from: pt, to: cur.col2)
                let dp = model.showProbe ? xf.screenDistance(from: pt, to: model.probe) : Float.infinity
                let threshold: Float = 44
                if d1 <= d2 && d1 <= dp && d1 < threshold {
                    activeHandle = .e1
                    grabOffset = cur.col1 - touchMath
                } else if d2 <= dp && d2 < threshold {
                    activeHandle = .e2
                    grabOffset = cur.col2 - touchMath
                } else if dp < threshold {
                    activeHandle = .probe
                    grabOffset = model.probe - touchMath
                } else if d1 <= d2 {
                    activeHandle = .e1
                    grabOffset = .zero
                } else {
                    activeHandle = .e2
                    grabOffset = .zero
                }
            }

            if let handle = activeHandle {
                let rawMath = (touchMath + grabOffset).clamped(to: 3.0)
                let mathPt = gentleMagneticSnap(rawMath)
                var m = model.matrix
                switch handle {
                case .e1:
                    m.col1 = mathPt
                    model.updateMatrix(m, settle: drag.isOver)
                    model.morphT = 1.0
                case .e2:
                    m.col2 = mathPt
                    model.updateMatrix(m, settle: drag.isOver)
                    model.morphT = 1.0
                case .probe:
                    model.probe = mathPt
                }
            }

            if drag.isOver {
                activeHandle = nil
                grabOffset = .zero
                model.settleMatrix()
            }
        }
    }
}

private struct TransformMorphBar: View {
    let model: LabModel
    var body: some View {
        let t = Float(model.morphT)
        HStack(spacing: 10) {
            Button(model.isAnimatingMorph ? "Pause" : "Animate", symbol: model.isAnimatingMorph ? .pause : .play) {
                model.toggleMorphPlayback()
            }
            .buttonStyle(.prominent)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Morph I → A").font(.caption).secondary()
                    Spacer()
                    Text("t = \(fmt(t, decimals: 2))").font(TextLook.caption.bold.tabular)
                }
                Slider("Morph t", value: model.$morphT, in: 0.0...1.0)
            }
        }
        .after(model.isAnimatingMorph ? 0.016 : nil, id: Int((model.morphT * 1000).rounded())) {
            model.advanceMorphTick()
        }
    }
}

private struct TransformOverlayToggles: View {
    let model: LabModel
    var body: some View {
        Flow(spacing: 8) {
            toggleChip("Unit Square", isOn: model.showUnitSquare) { model.showUnitSquare.toggle() }
            toggleChip("Eigen", isOn: model.showEigen) { model.showEigen.toggle() }
            toggleChip("SVD Ellipse", isOn: model.showSVD) { model.showSVD.toggle() }
            toggleChip("Probe v", isOn: model.showProbe) { model.showProbe.toggle() }
        }
    }

    private func toggleChip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(title, symbol: isOn ? .checkCircle : .circle, action: action)
            .buttonStyle(isOn ? .prominent : .plain)
            .font(.caption)
    }
}

private struct TransformInsightBanner: View {
    let model: LabModel
    @Environment({ $0.colorScheme }) private var colorScheme
    var body: some View {
        let palette = LabPalette(isDark: colorScheme == .dark)
        if let preset = model.activePreset {
            HStack(spacing: 8) {
                Image(.info).foregroundStyle(palette.vectorU)
                Text(preset.insight).font(.caption).secondary()
            }
            .padding(.horizontal, 4)
        } else {
            HStack(spacing: 8) {
                Image(.wand).foregroundStyle(palette.basisE1)
                Text("Drag the green (e₁), coral (e₂), or violet (v) tips directly on the grid.").font(.caption).secondary()
            }
            .padding(.horizontal, 4)
        }
    }
}

private struct TransformMatrixControlsCard: View {
    let model: LabModel
    @Environment({ $0.colorScheme }) private var colorScheme

    var body: some View {
        let palette = LabPalette(isDark: colorScheme == .dark)
        let target = model.matrix
        let aBind = Binding<Double>(
            get: { Double(model.matrix.a) },
            set: { var m = model.matrix; m.a = Float($0); model.updateMatrix(m) }
        )
        let bBind = Binding<Double>(
            get: { Double(model.matrix.b) },
            set: { var m = model.matrix; m.b = Float($0); model.updateMatrix(m) }
        )
        let cBind = Binding<Double>(
            get: { Double(model.matrix.c) },
            set: { var m = model.matrix; m.c = Float($0); model.updateMatrix(m) }
        )
        let dBind = Binding<Double>(
            get: { Double(model.matrix.d) },
            set: { var m = model.matrix; m.d = Float($0); model.updateMatrix(m) }
        )

        Section("Matrix A = [ T(e₁)  T(e₂) ]") {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Col 1 · e₁").font(.caption).foregroundStyle(palette.basisE1).bold()
                    Text("a = \(fmt(target.a))").font(TextLook.body.bold.tabular)
                    Slider("a", value: aBind, in: -2.5...2.5)
                    Text("c = \(fmt(target.c))").font(TextLook.body.bold.tabular)
                    Slider("c", value: cBind, in: -2.5...2.5)
                }
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Col 2 · e₂").font(.caption).foregroundStyle(palette.basisE2).bold()
                    Text("b = \(fmt(target.b))").font(TextLook.body.bold.tabular)
                    Slider("b", value: bBind, in: -2.5...2.5)
                    Text("d = \(fmt(target.d))").font(TextLook.body.bold.tabular)
                    Slider("d", value: dBind, in: -2.5...2.5)
                }
            }
        }
    }
}

private struct TransformLiveMetricsCard: View {
    let model: LabModel
    @Environment({ $0.colorScheme }) private var colorScheme

    var body: some View {
        let palette = LabPalette(isDark: colorScheme == .dark)
        let target = model.matrix
        let eigen = target.eigen
        let svd = target.svd
        let det = target.determinant
        let orientationText = det > 1e-4 ? "Preserved (+)" : (det < -1e-4 ? "Flipped (−)" : "Collapsed (0)")
        let condText = svd.conditionNumber.isFinite ? fmt(svd.conditionNumber) : "∞ (Singular)"

        Section("Algebraic & Geometric Properties") {
            LabeledContent("Determinant (signed area)", value: "\(fmt(det)) · \(orientationText)")
            LabeledContent("Trace (a + d)", value: fmt(target.trace))
            LabeledContent("Rank / Nullity", value: "\(target.rank) / \(target.nullity)")
            LabeledContent("Singular values (σ₁, σ₂)", value: "\(fmt(svd.sigma1)), \(fmt(svd.sigma2))")
            LabeledContent("Condition number κ(A)", value: condText)
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                Text("Eigenstructure").font(.caption).secondary().bold()
                Text(eigen.summary).font(TextLook.body.tabular)
            }
            if model.showProbe {
                Divider()
                let av = target.apply(model.probe)
                LabeledContent("Probe A·v", value: "A\(fmtVec(model.probe, decimals: 1)) = \(fmtVec(av, decimals: 2))")
            }
            if let inv = target.inverse {
                Divider()
                Text("A⁻¹ = [ \(fmt(inv.a))  \(fmt(inv.b)) ;  \(fmt(inv.c))  \(fmt(inv.d)) ]")
                    .font(TextLook.code.tabular)
            } else {
                Divider()
                Text("A⁻¹ does not exist — det(A) = 0 (non-invertible)").font(.caption).foregroundStyle(palette.singularLine)
            }
        }
    }
}

private struct TransformSpectralChartCard: View {
    let model: LabModel

    var body: some View {
        // Reads `settledMatrix` so LoomCharts never re-renders on every pointer pixel during drag.
        let target = model.settledMatrix
        let eigen = target.eigen
        let svd = target.svd
        let eigMag = eigen.eigenvalueMagnitudes
        let absDet = target.determinant < 0 ? -target.determinant : target.determinant
        let rows: [SpectralMetric] = [
            SpectralMetric(name: "σ₁", value: Double(svd.sigma1)),
            SpectralMetric(name: "σ₂", value: Double(svd.sigma2)),
            SpectralMetric(name: "|λ₁|", value: Double(eigMag.0)),
            SpectralMetric(name: "|λ₂|", value: Double(eigMag.1)),
            SpectralMetric(name: "|det|", value: Double(absDet)),
        ]
        Section("Spectrum & Scaling Magnitudes") {
            Chart("Matrix Spectrum", rows, x: { $0.name }) {
                Bars("Magnitude") { $0.value }
                Limit("Unit scale", at: 1.0)
            }
            .summary("SVD semi-axes σ₁ = \(fmt(svd.sigma1)), σ₂ = \(fmt(svd.sigma2)); area scale |det| = \(fmt(absDet)).")
            .format { fmt(Float($0), decimals: 2) }
            .frame(height: 190)
        }
    }
}

private struct TransformCompositionCard: View {
    let model: LabModel
    @State private var showComposer = false

    var body: some View {
        let target = model.settledMatrix
        let b = model.composePreset.matrix
        let ba = b * target
        let ab = target * b
        let diff = Mat2(ba.a - ab.a, ba.b - ab.b, ba.c - ab.c, ba.d - ab.d).frobeniusNorm
        let commutes = diff < 1e-3

        Section("Composition (MatrixKit B · A vs A · B)") {
            DisclosureGroup("Compose with another transformation B", symbol: .sliders, isOpen: showComposer) {
                VStack(alignment: .leading, spacing: 10) {
                    ScrollView(.horizontal, "Compose presets") {
                        HStack(spacing: 6) {
                            ForEach(Mat2Preset.allCases, id: { $0 }) { p in
                                Button(p.rawValue) { model.composePreset = p }
                                    .buttonStyle(model.composePreset == p ? .prominent : .plain)
                                    .font(.caption)
                            }
                        }
                    }
                    LabeledContent("B · A (A then B)", value: "[\(fmt(ba.a)), \(fmt(ba.b)); \(fmt(ba.c)), \(fmt(ba.d))]")
                    LabeledContent("A · B (B then A)", value: "[\(fmt(ab.a)), \(fmt(ab.b)); \(fmt(ab.c)), \(fmt(ab.d))]")
                    Text(commutes ? "These two transformations commute (B·A = A·B)." : "Non-commutative! ‖B·A − A·B‖ = \(fmt(diff)) — order changes the result.")
                        .font(.caption).secondary()
                    Button("Replace A with B · A", symbol: .bolt) {
                        model.applyComposition()
                    }
                    .buttonStyle(.prominent)
                }
                .padding(.top, 6)
            }
        }
    }
}
