import SwiftUI

struct DestinationView: View {
    let activity: Activity
    let session: SessionStore

    var body: some View {
        VStack(spacing: 12) {
            Text(session.phase == .committed ? "Accepted demo destination" : "Sample destination")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(activity.sampleDestination)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text(activity.name)
                .foregroundStyle(.secondary)

            if session.phase == .revealed {
                ViewThatFits {
                    HStack { resultActions }
                    VStack { resultActions }
                }
            }

            Button("New session") { session.reset() }
                .buttonStyle(.borderless)
                .frame(minHeight: 44)
        }
        .multilineTextAlignment(.center)
    }

    private var resultActions: some View {
        Group {
            Button("Accept") { session.accept() }
                .buttonStyle(.glassProminent)
                .frame(minHeight: 44)

            if session.remaining > 0 {
                Button("Spin again") { session.beginSpin() }
                    .buttonStyle(.glass)
                    .frame(minHeight: 44)
                    .disabled(!session.canSpin)
            }
        }
    }
}
