// LinearLab iOS & macOS App Entry Point.
// Imports ONLY local workspace libraries from ../loom and LinearLabUI — zero Apple frameworks!

import LinearLabUI
import Loom
import LoomApple
import LoomViews

Program.run("LinearLab", agents: .allowed) { app in
    app.window("LinearLab", width: 430, height: 880) { ui in
        ui.setAccent(Color(0x2F6FED))
        ui.show { LinearLabRootView() }
    }
}
