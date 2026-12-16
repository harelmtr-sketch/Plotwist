import SwiftUI
import MapKit

struct QuickPanel: View {
    @Binding var filters: Filters
    @State private var choosingArea = false

    var body: some View {
        VStack(spacing: 0) {
            Button { choosingArea = true } label: {
                HStack(spacing: 8) {
                    Text("Area")
                    Spacer()
                    Image(systemName: "location.fill").font(.caption).foregroundStyle(Color.twist)
                    Text(filters.area?.name ?? "Current location").lineLimit(1)
                    Image(systemName: "chevron.right").foregroundStyle(Color.mist).font(.caption.bold())
                }.frame(minHeight: 56).contentShape(Rectangle())
            }
            Divider()
            HStack {
                Text("Travel time")
                Spacer()
                Picker("Travel time", selection: $filters.minutes) {
                    ForEach([15, 30, 60], id: \.self) { Text($0 == 60 ? "60 min" : "\($0)").tag($0) }
                }.pickerStyle(.segmented).frame(maxWidth: 180)
            }.frame(minHeight: 56)
            Divider()
            HStack {
                Text("Budget")
                Spacer()
                Picker("Budget", selection: $filters.budget) {
                    ForEach(Budget.allCases, id: \.self) { Text($0.rawValue) }
                }.labelsHidden().tint(.twist)
            }.frame(minHeight: 56)
            Divider()
            HStack(spacing: 10) {
                Text("People")
                Spacer()
                adjust("minus", by: -1).disabled(filters.headcount <= 1)
                Text("\(filters.headcount)").fontWeight(.semibold).monospacedDigit()
                adjust("plus", by: 1)
            }.frame(minHeight: 56)
        }
        .foregroundStyle(Color.twist)
        .padding(.horizontal, 16)
        .background(Color.panel, in: .rect(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.18), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.48), radius: 22, y: 12)
        .sheet(isPresented: $choosingArea) {
            NavigationStack { AreaPicker(area: $filters.area) }.presentationDetents([.medium, .large])
        }
    }

    private func adjust(_ icon: String, by delta: Int) -> some View {
        Button { filters.partySize = filters.headcount + delta } label: {
            Image(systemName: icon).font(.body.bold()).frame(width: 36, height: 36)
                .background(Color.raised, in: Circle()).frame(width: 44, height: 44)
        }.accessibilityLabel(delta > 0 ? "Add person" : "Remove person")
    }
}

struct FilterSheet: View {
    @State var filters: Filters
    @State private var failed = false
    @Environment(HostStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if failed { Text(store.error ?? "Couldn’t save changes.").foregroundStyle(Color.negative) }
                Section {
                    Picker("Transport", selection: $filters.transport) {
                        ForEach(Transportation.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    if store.journal.plan != nil {
                        Stepper(value: Binding(get: { filters.headcount }, set: { filters.partySize = $0 }), in: 1...Int.max) {
                            Text("Party size · \(filters.headcount)")
                        }
                        NavigationLink("Area") { AreaPicker(area: $filters.area) }
                        Picker("Travel time", selection: $filters.minutes) {
                            ForEach([15, 30, 60], id: \.self) { Text("\($0) min").tag($0) }
                        }
                        Picker("Budget", selection: $filters.budget) {
                            ForEach(Budget.allCases, id: \.self) { Text($0.rawValue) }
                        }
                    }
                } footer: {
                    Text("Travel time estimates a radius. Any uses driving distance. Budget prioritizes activity types. Venue prices can vary.")
                }
                Section("Include activities") {
                    ForEach(Activity.Kind.outings, id: \.self) { kind in
                        let included = !filters.excluded.contains(kind)
                        Button {
                            if included { filters.excluded.insert(kind) }
                            else { filters.excluded.remove(kind) }
                        } label: {
                            HStack {
                                Text(kind.displayName)
                                Spacer()
                                if included { Image(systemName: "checkmark") }
                            }
                        }
                        .accessibilityAddTraits(included ? .isSelected : [])
                        .disabled(included && filters.excluded.count == Activity.Kind.outings.count - 1)
                    }
                }
                Section {
                    Toggle("Haptics", isOn: $filters.haptics)
                    Button("Reset preferences") { filters = Filters() }
                    Link("Location settings", destination: URL(string: UIApplication.openSettingsURLString)!)

                }
                Section("Your data") {
                    Text("Search starts from your chosen area or device location. Guests see the destination, time and quest. Only you see their replies.")
                    Text("Drafts and keys stay on this device. Sharing uses an anonymous account. Reinstalling may lose access. Cancel an outing to stop replies or delete a finished outing from History.")
                    ShareLink(item: "Plotwist feedback: ", label: { Label("Share feedback", systemImage: "square.and.arrow.up") })
                }
            }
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
        .onAppear { if let size = store.journal.plan?.partySize { filters.partySize = size } }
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
