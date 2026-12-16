import SwiftUI
import MapKit

struct FilterSheet: View {
    @State var filters: Filters
    @State private var query = ""
    @State private var results: [Area] = []
    @State private var message = ""
    @Environment(HostStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Search around") {
                    Button {
                        filters.area = nil; query = ""
                    } label: {
                        Label("Current location", systemImage: filters.area == nil ? "checkmark" : "location")
                    }
                    if let area = filters.area { Label(area.name, systemImage: "checkmark") }
                    TextField("Search city or area", text: $query).autocorrectionDisabled()
                    if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
                    ForEach(results, id: \.self) { area in
                        Button(area.name) {
                            filters.area = area; query = ""
                        }
                    }
                }
                Section {
                    Picker("Travel time", selection: $filters.minutes) {
                        ForEach([15, 30, 60], id: \.self) { Text("\($0) min").tag($0) }
                    }
                    Picker("Transport", selection: $filters.transport) {
                        ForEach(Transportation.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    Toggle("Prefer free activities", isOn: $filters.preferFree)
                } footer: {
                    Text(
                        "Travel time estimates the search radius. Any uses driving distance. Parks and beaches get priority when you prefer free activities. Fees may apply."
                    )
                }
                Section("Include activities") {
                    ForEach(Activity.wheel) { activity in
                        Toggle(
                            activity.name,
                            isOn: Binding(
                                get: { !filters.excluded.contains(activity.id) },
                                set: { include in
                                    if include {
                                        filters.excluded.remove(activity.id)
                                    } else {
                                        filters.excluded.insert(activity.id)
                                    }
                                })
                        )
                        .disabled(
                            filters.excluded.count == Activity.wheel.count - 1
                                && !filters.excluded.contains(activity.id))
                    }
                }
                Section {
                    Toggle("Haptics", isOn: $filters.haptics)
                    Button("Reset preferences") {
                        filters = Filters(); query = ""
                    }
                    Link("Location settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                }
                Section("Your data") {
                    Text(
                        "Search starts from your chosen area or device location. Guests see the destination, time and quest. Only you see their replies."
                    )
                    Text(
                        "Drafts and keys stay on this device. Sharing uses an anonymous account. Reinstalling may lose access. Cancel an outing to stop replies or delete a finished outing from History."
                    )
                    ShareLink(
                        item: "Plotwist feedback: ",
                        label: { Label("Share feedback", systemImage: "square.and.arrow.up") })
                }
            }
            .navigationTitle("Your preferences").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        store.journal.filters = filters; store.error = nil; store.needsLocation = false; dismiss()
                    }
                }
            }
            .task(id: query) {
                results = []
                message = ""
                guard query.count >= 2 else { return }
                do {
                    try await Task.sleep(for: .milliseconds(400))
                    let request = MKLocalSearch.Request()
                    request.resultTypes = .address
                    request.naturalLanguageQuery = query
                    let items = try await MKLocalSearch(request: request).start().mapItems
                    try Task.checkCancellation()
                    var seen = Set<Area>()
                    results = items.prefix(6).compactMap {
                        guard let name = $0.placemark.title ?? $0.name else { return nil }
                        let point = $0.placemark.coordinate
                        let area = Area(name: name, latitude: point.latitude, longitude: point.longitude)
                        return seen.insert(area).inserted ? area : nil
                    }
                    if results.isEmpty { message = "No matching areas." }
                } catch {
                    if !Task.isCancelled { message = "Couldn’t find that area. Try a city name." }
                }
            }
        }
    }
}
