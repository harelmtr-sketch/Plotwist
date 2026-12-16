import SwiftUI
import MapKit

struct FilterSheet: View {
    @State var filters: Filters
    @State private var failed = false
    @Environment(HostStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    NavigationLink {
                        AreaPicker(area: $filters.area)
                    } label: {
                        HStack {
                            Label("Where", systemImage: "location")
                            Spacer()
                            Text(filters.area?.name ?? "Current location").lineLimit(1)
                            Image(systemName: "chevron.right").font(.caption)
                        }.frame(minHeight: 44)
                    }
                    HStack {
                        Text("Travel time").fixedSize()
                        Picker("Travel time", selection: $filters.minutes) {
                            ForEach([15, 30, 60], id: \.self) { Text("\($0) min").tag($0) }
                        }.pickerStyle(.segmented)
                    }.frame(minHeight: 44)
                    Picker("Transport", selection: $filters.transport) {
                        ForEach(Transportation.allCases, id: \.self) { Text($0.rawValue) }
                    }.pickerStyle(.segmented).frame(minHeight: 44)
                    Stepper(value: Binding(get: { filters.headcount }, set: { filters.partySize = $0 }), in: 1...Int.max) {
                        Text("Party size · \(filters.headcount)").monospacedDigit()
                    }.frame(minHeight: 44)
                    NavigationLink {
                        AdditionalPreferences(filters: $filters)
                    } label: {
                        HStack {
                            Text("Activities and more")
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption)
                        }.frame(minHeight: 44).foregroundStyle(Color.mist)
                    }
                    if failed { Text(store.error ?? "Couldn’t save changes. Try again.").foregroundStyle(Color.negative) }
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Color.canvas.ignoresSafeArea())
            .navigationTitle("Preferences").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Task {
                            if await store.savePreferences(filters) { dismiss() }
                            else { failed = true }
                        }
                    }
                }
            }
        }
        .disabled(store.saving)
        .interactiveDismissDisabled(store.saving)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(380)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.canvas)
        .onAppear { if let size = store.journal.plan?.partySize { filters.partySize = size } }
    }
}

private struct AdditionalPreferences: View {
    @Binding var filters: Filters

    var body: some View {
        List {
            Section("Include activities") {
                ForEach(Activity.Kind.outings, id: \.self) { kind in
                    let included = !filters.excluded.contains(kind)
                    Button {
                        if included { filters.excluded.insert(kind) }
                        else { filters.excluded.remove(kind) }
                    } label: {
                        HStack {
                            Text(Activity.wheel.first { $0.id == kind }?.name ?? kind.rawValue.capitalized)
                            Spacer()
                            if included { Image(systemName: "checkmark") }
                        }
                    }
                    .accessibilityAddTraits(included ? .isSelected : [])
                    .disabled(included && filters.excluded.count == Activity.Kind.outings.count - 1)
                }
            }
            Section {
                Toggle("Prefer free activities", isOn: $filters.preferFree)
                Toggle("Haptics", isOn: $filters.haptics)
                Button("Reset preferences") { filters = Filters() }
                Link("Location settings", destination: URL(string: UIApplication.openSettingsURLString)!)
            } footer: {
                Text("Travel time estimates the search radius. Any uses driving distance. Free activities are a preference. Fees may apply.")
            }
            Section("Your data") {
                Text("Search starts from your chosen area or device location. Guests see the destination, time and quest. Only you see their replies.")
                Text("Drafts and keys stay on this device. Sharing uses an anonymous account. Reinstalling may lose access. Cancel an outing to stop replies or delete a finished outing from History.")
                ShareLink(item: "Plotwist feedback: ", label: { Label("Share feedback", systemImage: "square.and.arrow.up") })
            }
        }
        .navigationTitle("Activities and more").navigationBarTitleDisplayMode(.inline)
    }
}

private struct AreaPicker: View {
    @Binding var area: Area?
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [Area] = []
    @State private var message = ""

    var body: some View {
        List {
            TextField("Search city or area", text: $query).autocorrectionDisabled()
            Button {
                area = nil
                dismiss()
            } label: {
                Label("Current location", systemImage: area == nil ? "checkmark" : "location")
            }
            if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
            ForEach(results, id: \.self) { result in
                Button(result.name) { area = result; dismiss() }
            }
        }
        .navigationTitle("Where").navigationBarTitleDisplayMode(.inline)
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
