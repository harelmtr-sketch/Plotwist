import SwiftUI

@main
struct PlotwistApp: App {
    init() { PilotServices.start() }
    var body: some Scene {
        WindowGroup {
            HostShell()
        }
    }
}
