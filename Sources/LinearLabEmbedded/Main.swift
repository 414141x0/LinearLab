// Pure Embedded Swift headless verifier for LinearLab.
// Compiles with `-enable-experimental-feature Embedded -strict-memory-safety -warnings-as-errors`,
// uses ZERO Apple frameworks, verifies every linear algebra algorithm AND drives the full iOS UI
// (at iPhone 393x852 @3x and iPad 1024x768 @2x) via Loom + LoomAgents!

import FontLayout
import LinearAlgebraEngine
import LinearLabUI
import Loom
import LoomAgents
import LoomFlow
import LoomFoundation
import LoomSystem
import LoomViews

private func expect(_ condition: Bool, _ message: String) {
    if !condition {
        Process.fail("FAILED: \(message)")
    }
}

private func approx(_ a: Float, _ b: Float, tol: Float = 1e-3) -> Bool {
    let d = a - b
    return (d < 0 ? -d : d) <= tol
}

private func verifyLinearAlgebraEngine() {
    // 1. Vectors, dot, cross, angle, projection, Gram-Schmidt
    let u = Vec2(3, 4)
    let v = Vec2(4, -3)
    expect(approx(u.length, 5), "u length")
    expect(approx(u.dot(v), 0), "orthogonal dot")
    expect(approx(u.angleDegrees(to: v), 90, tol: 0.1), "orthogonal angle")
    let pair = VectorPairAnalysis(u: Vec2(2, 1), v: Vec2(4, 0))
    expect(approx(pair.projectionUontoV.x, 2) && approx(pair.projectionUontoV.y, 0), "projection")
    expect(approx(pair.rejectionUfromV.dot(pair.v), 0), "rejection orthogonal to v")
    expect(approx(pair.gramSchmidtQ1.dot(pair.gramSchmidtQ2), 0), "Gram-Schmidt orthonormal")
    expect(approx(pair.gramSchmidtQ1.length, 1) && approx(pair.gramSchmidtQ2.length, 1), "Gram-Schmidt unit length")

    // 2. Mat2 + MatrixKit multiplication + inverse + det
    let rot = Mat2.rotation(degrees: 45)
    expect(approx(rot.determinant, 1), "rotation det = 1")
    expect(rot.isOrthogonal, "rotation orthogonal")
    let rot90 = rot * rot
    expect(approx(rot90.a, 0) && approx(rot90.b, -1) && approx(rot90.c, 1) && approx(rot90.d, 0), "MatrixKit rot45^2 = rot90")

    let m = Mat2(2, 1, 1, 3)
    guard let inv = m.inverse else { Process.fail("m should be invertible") }
    let eye = m * inv
    expect(approx(eye.a, 1) && approx(eye.b, 0) && approx(eye.c, 0) && approx(eye.d, 1), "A * A^-1 = I")

    // 3. Eigenanalysis across all 4 regimes
    let diag = Mat2(4, 0, 0, -2)
    if case .realDistinct(let l1, let e1, let l2, let e2) = diag.eigen {
        expect(approx(l1, 4) && approx(l2, -2), "diag eigenvalues")
        expect(approx(diag.apply(e1).x, (e1 * l1).x) && approx(diag.apply(e2).y, (e2 * l2).y), "A*v = lambda*v")
    } else {
        Process.fail("diag should be realDistinct")
    }
    if case .defective(let l, _) = Mat2Preset.shear.matrix.eigen {
        expect(approx(l, 1), "shear eigenvalue = 1")
    } else {
        Process.fail("shear should be defective")
    }
    if case .complexConjugate(_, let imag, let scale, _) = rot.eigen {
        expect(imag > 0.7 && approx(scale, 1), "rot45 complex eigen")
    } else {
        Process.fail("rot45 should be complexConjugate")
    }

    // 4. SVD reconstruction residual across all 9 presets
    for preset in Mat2Preset.allCases {
        let a = preset.matrix
        let svd = a.svd
        let res = svd.residual(against: a)
        expect(res < 1e-3, "SVD residual for \(preset.rawValue) was \(fmt(res, decimals: 4))")
        let absDet = a.determinant < 0 ? -a.determinant : a.determinant
        expect(approx(svd.sigma1 * svd.sigma2, absDet, tol: 1e-2), "sigma1*sigma2 = |det| for \(preset.rawValue)")
    }

    // 5. QR decomposition
    let qr = m.qr
    let qrProd = qr.q * qr.r
    expect(approx(qrProd.a, m.a) && approx(qrProd.b, m.b) && approx(qrProd.c, m.c) && approx(qrProd.d, m.d), "QR = A")
    expect(qr.q.isOrthogonal, "Q orthogonal")

    // 6. Step-by-step RREF Gaussian Elimination
    let rref2 = RREFAnalysis.solve(a: SystemPreset.twoByTwoUnique.matrixA, b: SystemPreset.twoByTwoUnique.vectorB)
    expect(rref2.rank == 2 && rref2.nullity == 0, "2x2 unique rank/nullity")
    if case .unique(let sol) = rref2.solution {
        expect(approx(sol[0], 1) && approx(sol[1], 2), "2x2 unique solution (1, 2)")
    } else {
        Process.fail("2x2 unique failed")
    }

    let rref3 = RREFAnalysis.solve(a: SystemPreset.threeByThreeUnique.matrixA, b: SystemPreset.threeByThreeUnique.vectorB)
    if case .unique(let sol) = rref3.solution {
        expect(approx(sol[0], 2) && approx(sol[1], 3) && approx(sol[2], -1), "3x3 unique solution (2, 3, -1)")
    } else {
        Process.fail("3x3 unique failed")
    }

    let rrefFree = RREFAnalysis.solve(a: SystemPreset.threeByThreeFree.matrixA, b: SystemPreset.threeByThreeFree.vectorB)
    expect(rrefFree.rank == 2 && rrefFree.nullity == 1, "3x3 free rank/nullity")
    if case .infinite(_, let nullBasis) = rrefFree.solution {
        expect(nullBasis.count == 1, "1D null space")
    } else {
        Process.fail("3x3 free should be infinite")
    }

    let rrefBad = RREFAnalysis.solve(a: SystemPreset.twoByTwoParallel.matrixA, b: SystemPreset.twoByTwoParallel.vectorB)
    if case .inconsistent = rrefBad.solution {} else {
        Process.fail("2x2 parallel should be inconsistent")
    }

    print("LinearAlgebraEngine (pure Embedded Swift): all math checks passed!")
}

private func stepFrame(_ ui: inout UI, width: Float, height: Float, scale: Float, time: inout Double) {
    time += 0.25
    _ = ui.update(width: width, height: height, scale: scale, time: time)
}

private func pressControl(_ ui: inout UI, label: String, width: Float, height: Float, scale: Float, time: inout Double, deviceName: String) {
    guard let e = ui.outline().elements.last(where: { $0.label == label && !$0.actions.isEmpty }) else {
        print(Teller().tell(ui.outline(), depth: 20))
        Process.fail("[\(deviceName)] Missing control '\(label)'")
    }
    guard let r = try? Request("press \(e.id.text)"), ui.answer(r, by: Author(rawValue: 7), Teller()).hasPrefix("done") else {
        Process.fail("[\(deviceName)] Could not press '\(label)'")
    }
    stepFrame(&ui, width: width, height: height, scale: scale, time: &time)
}

private func outlineContains(_ ui: inout UI, _ needle: String) -> Bool {
    ui.outline().elements.contains { $0.label.contains(text: needle) || $0.value.contains(text: needle) }
}

private func verifyInteractiveUI(font: TextFont, width: Float, height: Float, scale: Float, deviceName: String) {
    var ui = UI(fonts: { _ in FontCascade(font) }) {
        $0.setAccent(Color(0x2F6FED))
        $0.show { LinearLabRootView() }
    }
    var time = 0.0

    stepFrame(&ui, width: width, height: height, scale: scale, time: &time)
    expect(ui.display.instances.count > 40, "[\(deviceName)] initial display list rendered")
    expect(outlineContains(&ui, "2D Transformations"), "[\(deviceName)] Transform tab visible")

    // Exercise Transform tab presets & SVD overlay
    pressControl(&ui, label: "Rotate 45°", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    pressControl(&ui, label: "SVD Ellipse", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    expect(outlineContains(&ui, "Determinant"), "[\(deviceName)] Transform metrics rendered")

    // Switch to Vectors tab
    pressControl(&ui, label: "Vectors", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    stepFrame(&ui, width: width, height: height, scale: scale, time: &time)
    expect(outlineContains(&ui, "Vector Lab"), "[\(deviceName)] Vectors tab visible")
    pressControl(&ui, label: "Gram-Schmidt", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    pressControl(&ui, label: "Orthogonal", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)

    // Switch to Solve tab and step through RREF
    pressControl(&ui, label: "Solve", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    stepFrame(&ui, width: width, height: height, scale: scale, time: &time)
    expect(outlineContains(&ui, "Gaussian Elimination"), "[\(deviceName)] Solve tab visible")
    pressControl(&ui, label: "Next Step", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    pressControl(&ui, label: "RREF", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    expect(outlineContains(&ui, "RREF Complete"), "[\(deviceName)] RREF completion reached")

    // Switch to Learn tab, open a lesson, mark complete, and verify DocumentView content
    pressControl(&ui, label: "Learn", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    stepFrame(&ui, width: width, height: height, scale: scale, time: &time)
    expect(outlineContains(&ui, "Linear Algebra"), "[\(deviceName)] Learn tab visible")
    pressControl(&ui, label: "Eigenvectors & Invariant Lines", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    stepFrame(&ui, width: width, height: height, scale: scale, time: &time)
    expect(outlineContains(&ui, "Characteristic Polynomial"), "[\(deviceName)] Lesson markdown rendered via LoomDocuments")
    pressControl(&ui, label: "Mark Complete", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    expect(outlineContains(&ui, "Completed"), "[\(deviceName)] Lesson completion persisted")

    // Switch to Practice tab & answer a question
    pressControl(&ui, label: "Practice", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    stepFrame(&ui, width: width, height: height, scale: scale, time: &time)
    expect(outlineContains(&ui, "Practice & Mastery"), "[\(deviceName)] Practice tab visible")
    pressControl(&ui, label: "0 (orthogonal)", width: width, height: height, scale: scale, time: &time, deviceName: deviceName)
    expect(outlineContains(&ui, "Correct!"), "[\(deviceName)] Quiz feedback rendered")

    print("LinearLabUI [\(deviceName) \(Int(width))x\(Int(height)) @\(Int(scale))x]: verified (\(ui.display.instances.count) GPU instances)")
}

@main struct LinearLabEmbeddedMain {
    static func main() {
        verifyLinearAlgebraEngine()

        guard let path = Process.arguments.last, let bytes = Files.read(path), let font = try? TextFont(data: bytes) else {
            Process.fail("Pass a .ttf font path as argument (e.g. /System/Library/Fonts/Supplemental/Arial.ttf)")
        }

        // Verify iPhone (narrow bottom TabView) AND iPad (wide NavigationSplitView) layouts!
        verifyInteractiveUI(font: font, width: 393, height: 852, scale: 3, deviceName: "iPhone")
        verifyInteractiveUI(font: font, width: 1024, height: 768, scale: 2, deviceName: "iPad")

        print("LinearLab pure Embedded Swift verification: ALL PASSED")
    }
}
