#if DEBUG
import CoreLocation
import SwiftUI

struct DebugCrewSheet: View {
    let session: SessionStore
    @State private var preset = "netanya"
    @State private var latitude = ""
    @State private var longitude = ""
    @State private var jitter = false
    @Environment(\.dismiss) private var dismiss

    private var coordinate: CLLocationCoordinate2D? {
        if let city = DebugCity.presets.first(where: { $0.id == preset }) { return city.coordinate }
        guard let lat = Double(latitude), let lon = Double(longitude) else { return nil }
        let point = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        return CLLocationCoordinate2DIsValid(point) ? point : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("City", selection: $preset) {
                        ForEach(DebugCity.presets) { city in Text(city.name).tag(city.id) }
                        Text("Custom coordinates").tag("custom")
                    }
                    if preset == "custom" {
                        TextField("Latitude", text: $latitude).keyboardType(.numbersAndPunctuation)
                        TextField("Longitude", text: $longitude).keyboardType(.numbersAndPunctuation)
                    }
                    Toggle("Random offset up to 3 km", isOn: $jitter)
                } footer: {
                    Text("The host uses the device location. Guests automatically get ready after joining.")
                }
                Button("Invite guest", systemImage: "person.badge.plus") {
                    guard let coordinate else { return }
                    session.addDebugFriend(at: jitter ? DebugCity.jitter(coordinate) : coordinate)
                    dismiss()
                }
                .disabled(coordinate == nil)
            }
            .scrollContentBackground(.hidden)
            .background { AppBackground() }
            .navigationTitle("Debug crew")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
#endif
