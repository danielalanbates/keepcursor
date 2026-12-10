import Foundation
import CoreGraphics

typealias CursorVisibleFn = @convention(c) () -> boolean_t
let handle = dlopen(nil, RTLD_NOW)
let sym = dlsym(handle, "CGCursorIsVisible")
let cursorVisibleFn = unsafeBitCast(sym, to: CursorVisibleFn.self)

print("Before hide: \(cursorVisibleFn() != 0)")
CGDisplayHideCursor(CGMainDisplayID())
print("After hide: \(cursorVisibleFn() != 0)")
CGDisplayShowCursor(CGMainDisplayID())
