import SwiftUI

struct DestinationSummary: View {
    let destination: MockDestination

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Color.clear
                .aspectRatio(2.25, contentMode: .fit)
                .overlay {
                    Image(destination.photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(.rect(cornerRadius: 18))
                .accessibilityHidden(true)
            Text(destination.activity.sampleDestination)
                .font(AppTheme.font(.title2, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text(destination.activity.name)
                .font(AppTheme.font(.subheadline))
                .foregroundStyle(AppTheme.secondary)
            HStack(spacing: 16) {
                Label("\(destination.travelMinutes) min", systemImage: "clock")
                Label(destination.price, systemImage: "tag")
            }
            .font(AppTheme.font(.subheadline))
            .accessibilityLabel("Illustrative travel time \(destination.travelMinutes) minutes, price \(destination.price)")
        }
    }
}
