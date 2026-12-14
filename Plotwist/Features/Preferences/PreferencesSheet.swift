import SwiftUI

struct PreferencesSheet: View {
    @Bindable var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Travel time", selection: $session.travelTime) {
                        ForEach(TravelTime.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    Picker("Budget", selection: $session.budget) {
                        ForEach(Budget.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    Picker("Transportation", selection: $session.transportation) {
                        ForEach(Transportation.allCases, id: \.self) { Text($0.rawValue) }
                    }
                } footer: {
                    VStack(alignment: .leading) {
                        Text("Any allows up to 30 minutes by car. Budget hints don’t filter places.")
                        if let hint = session.budget.hint {
                            let names = Activity.wheel.filter { $0.id.budgetHint == session.budget }.map(\.name)
                            Text("\(hint) · \(names.formatted(.list(type: .and)))")
                        }
                    }
                }

                Section {
                    Toggle("Wheel haptics", isOn: $session.haptics)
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
