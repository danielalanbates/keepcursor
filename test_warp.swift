import AppKit
import CoreGraphics

let loc = NSEvent.mouseLocation
let screenHeight = NSScreen.screens.first?.frame.height ?? 0
let cgLoc = CGPoint(x: loc.x, y: screenHeight - loc.y)

print("Warping to current location")
CGWarpMouseCursorPosition(cgLoc)
