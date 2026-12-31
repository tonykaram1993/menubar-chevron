import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let chevron = Chevron()
app.delegate = chevron
app.run()
