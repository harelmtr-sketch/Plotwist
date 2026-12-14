import SwiftUI

struct DestinationSummary: View {
    let activity: Activity
    let place: Place?

    static func historical(on date: Date) -> Self {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return Self(activity: Activity.wheel[day % Activity.wheel.count], place: nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Color.clear
                .aspectRatio(2.25, contentMode: .fit)
                .overlay {
                    Image("destination-\(activity.id.rawValue)")
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(.rect(cornerRadius: 18))
                .accessibilityHidden(true)
            Text(place?.name ?? activity.sampleDestination)
                .font(AppTheme.font(.title2, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text(activity.name)
                .font(AppTheme.font(.subheadline))
                .foregroundStyle(AppTheme.secondary)
            if let place {
                Label(place.formattedDistance, systemImage: "location")
                    .font(AppTheme.font(.subheadline))
            }
        }
    }
}
