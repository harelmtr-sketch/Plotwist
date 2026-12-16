import SwiftUI

@main
struct PlotwistApp: App {
    init() { PilotServices.start() }
    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(AppTheme.appearance)
                .font(AppTheme.font(.body))
                .foregroundStyle(AppTheme.ink)
                .tint(AppTheme.ink)
        }
    }
}
