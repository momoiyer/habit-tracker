import SwiftUI

struct SettingsView: View {
    @AppStorage("usesDarkMode") private var usesDarkMode = false
    @AppStorage("hasRequestedAppleHealth") private var hasRequestedAccess = false
    @State private var reader = AppleHealthReader()
    @State private var requestingAccess = false
    @State private var requestFailed = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Toggle(isOn: $usesDarkMode) {
                        Label("Dark mode", systemImage: "moon")
                    }
                    .accessibilityIdentifier("settings-theme")
                }

                Section("Apple Health") {
                    if AppleHealthReader.isAvailable {
                        Text("Health can contribute steps, sleep, and workouts to your goals.")
                            .foregroundStyle(.secondary)
                        if hasRequestedAccess {
                            Label("Access requested", systemImage: "heart")
                            Text("To review or change what you share, open Health, tap your profile, then go to Apps → HabitTracker.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else {
                            Button("Connect Apple Health") {
                                Task { await connect() }
                            }
                            .disabled(requestingAccess)
                        }
                    } else {
                        Text("Apple Health is unavailable on this device.")
                            .foregroundStyle(.secondary)
                    }

                    if requestFailed {
                        Text("Couldn’t request Apple Health access. Try again.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }

    private func connect() async {
        guard !requestingAccess else { return }
        requestingAccess = true
        requestFailed = false
        defer { requestingAccess = false }
        do {
            try await reader.requestReadAccess()
            hasRequestedAccess = true
        } catch {
            requestFailed = true
        }
    }
}
