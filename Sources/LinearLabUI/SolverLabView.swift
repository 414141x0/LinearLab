// Step-by-step Gaussian Elimination (RREF), Geometric Line Solver & Fundamental Subspaces.

import LinearAlgebraEngine
import Loom
import LoomViews
import SIMDKit
import VectorSymbols

struct SolverLabView: View {
    let model: LabModel
    @Environment({ $0.colorScheme }) private var colorScheme
    @Environment({ $0.isNarrow }) private var isNarrow

    var body: some View {
        let isDark = colorScheme == .dark
        let palette = LabPalette(isDark: isDark)
        let analysis = model.currentRREF
        let maxIdx = max(analysis.steps.count - 1, 0)
        let stepIdx = min(max(model.rrefStepIndex, 0), maxIdx)
        let step = analysis.steps[stepIdx]

        ScrollView("Solve") {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gaussian Elimination & RREF").font(.title)
                    Text("Step through elementary row operations and fundamental subspaces").font(.caption).secondary()
                }

                // Preset systems
                ScrollView(.horizontal, "Systems") {
                    HStack(spacing: 6) {
                        ForEach(SystemPreset.allCases, id: { $0 }) { preset in
                            Button(preset.rawValue) { model.selectSystem(preset) }
                                .buttonStyle(model.systemPreset == preset ? .prominent : .plain)
                                .font(.caption)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Text(model.systemPreset.description).font(.caption).secondary().padding(.horizontal, 4)

                // Interactive Stepper + Augmented Matrix Card
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Step \(stepIdx) of \(maxIdx)").font(TextLook.heading.tabular)
                        Spacer()
                        Text(stepIdx == maxIdx ? "RREF Complete" : "Reducing…")
                            .font(.caption)
                            .foregroundStyle(stepIdx == maxIdx ? palette.basisE1 : palette.vectorU)
                            .bold()
                    }

                    ProgressView("Reduction progress", value: Double(stepIdx), total: Double(max(maxIdx, 1)))

                    // Current elementary row operation callout
                    VStack(alignment: .leading, spacing: 4) {
                        Text(step.operation.notation).font(TextLook.heading.tabular).foregroundStyle(palette.vectorU)
                        Text(step.operation.explanation).font(.caption).secondary()
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glass(.hollow, radius: 12)

                    // Augmented matrix grid [A | b]
                    augmentedMatrixView(step: step, palette: palette)

                    // Playback controls
                    HStack(spacing: 8) {
                        Button("Reset", symbol: .refresh) { model.rrefStepIndex = 0 }
                            .disabled(stepIdx == 0)
                        Button("Prev", symbol: .chevronBack) { model.rrefStepIndex = max(stepIdx - 1, 0) }
                            .disabled(stepIdx == 0)
                        Spacer()
                        Button("Next Step", symbol: .chevronForward) { model.rrefStepIndex = min(stepIdx + 1, maxIdx) }
                            .buttonStyle(.prominent)
                            .disabled(stepIdx >= maxIdx)
                        Button("RREF") { model.rrefStepIndex = maxIdx }
                            .disabled(stepIdx >= maxIdx)
                    }
                }
                .padding(14)
                .glass(radius: 20)

                // 2D Geometric intersection canvas for 2x2 systems
                if model.systemPreset.is2D {
                    system2DCanvasCard(analysis: analysis, palette: palette, isDark: isDark)
                }

                // Solution & Fundamental Subspaces
                Grid(columnWidth: 310, spacing: 12) {
                    Section("Solution Set (Ax = b)") {
                        Text(analysis.solution.headline).font(.heading)
                        Text(analysis.solution.detail).font(TextLook.code.tabular)
                        Divider()
                        LabeledContent("Rank (pivots)", value: "\(analysis.rank)")
                        LabeledContent("Nullity (free vars)", value: "\(analysis.nullity)")
                        LabeledContent("Rank-Nullity Check", value: "\(analysis.rank) + \(analysis.nullity) = \(analysis.n)")
                    }

                    Section("Four Fundamental Subspaces") {
                        LabeledContent("Pivot columns", value: formatIndexList(analysis.pivotCols))
                        LabeledContent("Free columns", value: formatIndexList(analysis.freeCols))
                        Divider()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Col(A) basis (dim \(analysis.colSpaceBasis.count))").font(.caption).secondary().bold()
                            Text(formatBasis(analysis.colSpaceBasis)).font(TextLook.code.tabular)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Row(A) basis (dim \(analysis.rowSpaceBasis.count))").font(.caption).secondary().bold()
                            Text(formatBasis(analysis.rowSpaceBasis)).font(TextLook.code.tabular)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Null(A) basis (dim \(analysis.nullSpaceBasis.count))").font(.caption).secondary().bold()
                            Text(analysis.nullSpaceBasis.isEmpty ? "{ 0 } (trivial)" : formatBasis(analysis.nullSpaceBasis))
                                .font(TextLook.code.tabular)
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func augmentedMatrixView(step: ReductionStep, palette: LabPalette) -> some View {
        let nCols = max(step.cols - 1, 1)
        return VStack(spacing: 6) {
            // Column headers
            HStack(spacing: 6) {
                ForEach(0..<nCols) { c in
                    Text("x\(mathSubscript(c + 1))")
                        .font(.caption).secondary().bold()
                        .frame(maxWidth: .infinity)
                }
                Text("|").font(.caption).secondary()
                Text("b").font(.caption).secondary().bold().frame(maxWidth: .infinity)
            }

            // Matrix rows
            ForEach(0..<step.rows) { r in
                let isActiveRow = step.activeRow == r
                HStack(spacing: 6) {
                    ForEach(0..<nCols) { c in
                        let isPivot = step.pivotRow == r && step.pivotCol == c
                        matrixCell(
                            value: step.entries[r][c],
                            isPivot: isPivot,
                            isActiveRow: isActiveRow,
                            palette: palette
                        )
                    }
                    Text("|").font(.body).secondary()
                    matrixCell(
                        value: step.entries[r][nCols],
                        isPivot: false,
                        isActiveRow: isActiveRow,
                        palette: palette
                    )
                }
            }
        }
        .padding(10)
        .glass(.hollow, radius: 14)
    }

    private func matrixCell(value: Float, isPivot: Bool, isActiveRow: Bool, palette: LabPalette) -> some View {
        let bg: Color = isPivot
            ? palette.vectorU.opacity(0.28)
            : (isActiveRow ? palette.basisE1.opacity(0.14) : Color.clear)
        return Text(fmt(value, decimals: 2))
            .font(TextLook.body.bold.tabular)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(bg, radius: 8)
    }

    private func system2DCanvasCard(analysis: RREFAnalysis, palette: LabPalette, isDark: Bool) -> some View {
        let a = model.systemPreset.matrixA
        let b = model.systemPreset.vectorB
        let eq1 = fmtLinearEq2(a: a[0][0], b: a[0][1], c: b[0])
        let eq2 = fmtLinearEq2(a: a[1][0], b: a[1][1], c: b[1])

        return Section("Row Picture: Lines in ℝ²") {
            HStack(spacing: 12) {
                Text("L₁: \(eq1)").font(TextLook.caption.bold.tabular).foregroundStyle(palette.vectorU)
                Text("L₂: \(eq2)").font(TextLook.caption.bold.tabular).foregroundStyle(palette.vectorV)
            }
            ZStack {
                StaticReferenceGridView(halfRange: 4.5, extent: 5)
                Canvas(label: "2D linear system lines: \(eq1) and \(eq2)") { d in
                    let xf = PlotTransform(width: d.width, height: d.height, halfRange: 4.5)
                    d.drawLinearEquation(a: a[0][0], b: a[0][1], c: b[0], xf: xf, color: palette.vectorU, width: 2.8)
                    d.drawLinearEquation(a: a[1][0], b: a[1][1], c: b[1], xf: xf, color: palette.vectorV, width: 2.8)

                    if case .unique(let x) = analysis.solution, x.count == 2 {
                        let pt = xf.toScreen(Vec2(x[0], x[1]))
                        d.dot(pt, radius: 9, palette.basisE1.opacity(0.30))
                        d.dot(pt, radius: 4.5, palette.basisE1)
                    }
                }
            }
            .frame(height: isNarrow ? 210 : 250)
            .cornerRadius(14)
            .border(isDark ? Color(1, 1, 1, 0.10) : Color(0, 0, 0, 0.08), width: 1, radius: 14)
        }
    }

    private func formatIndexList(_ cols: [Int]) -> String {
        if cols.isEmpty { return "None" }
        var out = ""
        for (i, c) in cols.enumerated() {
            if i > 0 { out += ", " }
            out += "col \(c + 1)"
        }
        return out
    }

    private func formatBasis(_ basis: [[Float]]) -> String {
        if basis.isEmpty { return "{ }" }
        var out = ""
        for (i, v) in basis.enumerated() {
            if i > 0 { out += ",  " }
            out += fmtVector(v)
        }
        return out
    }
}
