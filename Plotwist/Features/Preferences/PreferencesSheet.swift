import SwiftUI

struct PreferencesSheet: View {
    @Bindable var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Travel time", selection: $session.travelTime) {
                        ForEach(["Any", "15 minutes", "30 minutes"], id: \.self) { Text($0) }
                    }
                    Picker("Budget", selection: $session.budget) {
                        ForEach(["Any", "Free", "Low", "Flexible"], id: \.self) { Text($0) }
                    }
                    Picker("Transportation", selection: $session.transportation) {
                        ForEach(["Any", "Walk", "Transit", "Drive"], id: \.self) { Text($0) }
                    }
                } footer: {
                    Text("Illustrative preferences for the offline demo.")
                }

                Section {
                    Toggle("Wheel haptics", isOn: $session.haptics)
                }

                Section {
                    Picker("Wheel result", selection: $session.demoSelection) {
                        Text("Random").tag(nil as Int?)
                        ForEach(Activity.wheel.indices, id: \.self) { index in
                            Text(Activity.wheel[index].name).tag(index as Int?)
                        }
                    }
                } header: {
                    Text("Demo controls")
                } footer: {
                    Text("Pick a repeatable result for recording.")
                }
            }
            .scrollContentBackground(.hidden)
            .background { AppBackground() }
            .navigationTitle("Preferences")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
