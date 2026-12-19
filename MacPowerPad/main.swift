// TouchPad Power – edge gestures + Scribble App Launcher + Radial Action Wheel for macOS
// Organized in MVVM: Models/, ViewModels/, Views/, Services/, App/

import Cocoa

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
