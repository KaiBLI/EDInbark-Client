import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    @State private var draft = ""

    private var isValid: Bool { APIClient(base: draft) != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("http://10.3.70.181:3001", text: $draft)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !draft.isEmpty && !isValid {
                        Text("Not an http(s) address").foregroundStyle(.red)
                    }
                } header: {
                    Text("EDInbark server")
                } footer: {
                    Text("The address of the EDInbark web UI. Use HTTP, or HTTPS with a trusted certificate: the server's self-signed certificate is not accepted.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        settings.serverURL = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
            .onAppear { draft = settings.serverURL }
        }
    }
}
