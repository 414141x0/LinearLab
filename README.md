# LinearLab

An interactive Linear Algebra learning app for iOS (and iPadOS / macOS), written in **pure Embedded Swift** with **strict memory safety** and **zero Apple framework imports**.

Every layer of the app is built strictly from the local libraries in this workspace (`../loom`, `../swift-simd`, `../swift-curves`, `../swift-color`, `../swift-symbols`, `../swift-locale`, `../swift-font`, `../swift-ca`, `../swift-cg`, `../swift-gpu`, `../swift-media`, `../swift-parallel`).

## Features

1. **Transform Sandbox (`TransformLabView`)**
   - Live interactive GPU `Canvas` displaying both the Euclidean reference grid and the smoothly warped transformed grid $A(x, y)$.
   - Direct touch dragging of transformed basis vectors $\mathbf{e}_1, \mathbf{e}_2$ and probe vector $\mathbf{v}$ directly on the coordinate plane.
   - Smooth $I \to A$ morph animation slider and play/pause loop.
   - 9 curated transformation presets (*Identity, Rotate 45°, Shear, Reflect y=x, Stretch, Squeeze, Project, Spiral, Collapse*).
   - Toggleable overlays: **Signed-Area Unit Square** ($\det(A)$ orientation coloring), **Real Eigenspaces & Eigenvectors**, **SVD Ellipse** (unit circle mapped via `CurveKit` smooth curves + singular semi-axes $\sigma_1 \mathbf{u}_1, \sigma_2 \mathbf{u}_2$), and **Probe Vector** $\mathbf{v} \mapsto A\mathbf{v}$.
   - Live **Matrix Spectrum Bar Chart** (`LoomCharts`) and **Matrix Composition** ($B \cdot A$ vs $A \cdot B$) powered by `MatrixKit.Matrix<2, 2>`.

2. **Vector Lab (`VectorLabView`)**
   - Directly draggable vectors $\mathbf{u}$ and $\mathbf{v}$ on a live coordinate plane.
   - Toggleable geometric overlays: **Sum Parallelogram** ($\mathbf{u}+\mathbf{v}$), **Orthogonal Projection & Rejection** with right-angle indicator, **Span Grid** ($c_1\mathbf{u} + c_2\mathbf{v}$), and **Gram-Schmidt Orthonormal Basis** $(\mathbf{q}_1, \mathbf{q}_2)$.
   - Interactive linear combination sliders ($c_1, c_2$) and live inner-product / angle / signed-area readouts.

3. **Step-by-Step RREF & Subspaces Lab (`SolverLabView`)**
   - Full Gauss-Jordan row reduction engine recording every elementary row operation (`swap`, `scale`, `addMultiple`) with mathematical notation and explanations.
   - Interactive step player (*Reset, Prev, Next Step, RREF*) highlighting active rows and pivot cells in $[A \mid b]$.
   - Live 2D line-intersection `Canvas` for 2×2 systems (unique intersection, parallel conflict, or coincident infinite line).
   - Rank-Nullity verification ($\text{rank} + \text{nullity} = n$) and explicit bases for $\text{Col}(A)$, $\text{Row}(A)$, and $\text{Null}(A)$.

4. **Guided Curriculum (`LearnView`)**
   - 6 structured linear algebra chapters rendered natively with `LoomDocuments.DocumentView`.
   - One-tap **"Try in Interactive Lab"** deep links that configure the relevant lab preset and overlays, plus completion tracking.

5. **Practice & Mastery (`PracticeView`)**
   - 12 conceptual and computational quiz questions across all 6 topics with formulas, optional hints, instant animated feedback, streak tracking, and `LoomCharts.Shares` / `LoomViews.Gauge` mastery progress.

## Architecture

- `Sources/LinearAlgebraEngine` — Pure Embedded Swift linear algebra core (`Vec2`, `Mat2`, `EigenAnalysis`, `SVD2`, `QR2`, `RREFAnalysis`, `Curriculum`, pure-Swift numeric formatting). Uses only `SIMDKit`, `MatrixKit`, and `CurveKit`.
- `Sources/LinearLabUI` — Pure Embedded Swift adaptive iOS UI (`TabView` floating frosted-glass bar on iPhone, `NavigationSplitView` sidebar on iPad/Mac). Uses only `LinearAlgebraEngine` and local workspace libraries (`Loom`, `LoomViews`, `LoomCharts`, `LoomDocuments`, `VectorSymbols`, `CurveKit`, `SIMDKit`).
- `Sources/LinearLabApp` — Minimal app launcher using `LoomApple` (`Program.run`).
- `Sources/LinearLabEmbedded` — Pure Embedded Swift headless verification suite running all math checks and driving the full UI at both iPhone (`393×852 @3x`) and iPad (`1024×768 @2x`) sizes via `LoomAgents`.

## Verification & Pure Embedded Swift Audit

```zsh
# Audit zero Apple imports + zero unsafe code, build pure Embedded Swift for macOS & iOS (arm64-apple-ios27.0),
# and execute the Embedded Swift math + iPhone/iPad UI verification binary:
zsh Tools/audit.sh

# Or build/verify a single target:
zsh Tools/audit.sh macos
zsh Tools/audit.sh ios
```
