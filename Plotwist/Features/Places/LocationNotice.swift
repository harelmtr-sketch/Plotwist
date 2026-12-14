import SwiftUI

struct LocationNotice: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 4) {
            Text("Location unavailable. Using Netanya for this demo.")
                .foregroundStyle(AppTheme.secondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
        .font(AppTheme.font(.footnote))
    }
}
