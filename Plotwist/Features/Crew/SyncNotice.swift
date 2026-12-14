import SwiftUI

struct SyncNotice: View {
    let session: SessionStore

    var body: some View {
        if let message = session.errorMessage {
            HStack {
                Text(message).foregroundStyle(AppTheme.red)
                Button("Retry") { session.retry() }
            }
            .font(AppTheme.font(.subheadline))
        } else if session.saving {
            ProgressView().accessibilityLabel("Syncing crew")
        }
    }
}
