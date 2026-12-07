import SwiftUI

struct ContentView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(Player.self) private var player

    @State private var ensembles: [DirectoryEnsemble] = []
    @State private var loading = false
    @State private var error: String?
    @State private var showSettings = false
    @State private var showNowPlaying = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Ensembles")
                .navigationDestination(for: DirectoryEnsemble.self) { ServiceListView(ensemble: $0) }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showSettings = true } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("Server settings")
                    }
                }
        }
        .safeAreaInset(edge: .bottom) {
            if player.station != nil {
                MiniPlayer { showNowPlaying = true }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showNowPlaying) { NowPlayingView() }
        .task(id: settings.serverURL) {
            player.configure(api: settings.api)
            await load()
        }
        .onAppear {
            if settings.api == nil { showSettings = true }
        }
    }

    @ViewBuilder
    private var content: some View {
        if settings.api == nil {
            ContentUnavailableView {
                Label("No server", systemImage: "antenna.radiowaves.left.and.right")
            } description: {
                Text("Set the address of your EDInbark server.")
            } actions: {
                Button("Server settings") { showSettings = true }
            }
        } else if let error, ensembles.isEmpty {
            ContentUnavailableView {
                Label("Server not reachable", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await load() } }
                Button("Server settings") { showSettings = true }
            }
        } else {
            List(ensembles) { ensemble in
                NavigationLink(value: ensemble) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ensemble.displayLabel).font(.headline)
                        Text("\(ensemble.stations.count) services · \(ensemble.host):\(String(ensemble.port))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .refreshable { await load() }
            .overlay {
                if loading && ensembles.isEmpty { ProgressView() }
            }
        }
    }

    private func load() async {
        guard let api = settings.api else {
            ensembles = []
            return
        }
        loading = true
        defer { loading = false }
        do {
            ensembles = try await api.ensembles()
                .sorted { $0.displayLabel.localizedCaseInsensitiveCompare($1.displayLabel) == .orderedAscending }
            error = nil
        } catch is CancellationError {
            return
        } catch {
            self.error = error.localizedDescription
        }
    }
}
