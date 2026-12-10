import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ note: Notification) {
        print("Listening for right mouse up...")
        NSEvent.addGlobalMonitorForEvents(matching: .rightMouseUp) { event in
            print("Right mouse up detected globally!")
            exit(0)
        }
        
        // Timeout after 5 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            print("Timeout")
            exit(0)
        }
    }
}
app.run()
