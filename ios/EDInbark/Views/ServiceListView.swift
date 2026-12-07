import SwiftUI

struct ServiceListView: View {
    let ensemble: DirectoryEnsemble

    @Environment(Player.self) private var player

    var body: some View {
        let stations = ensemble.stations
        List(stations) { station in
            Button {
                player.play(station, in: stations)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(station.label)
                            .font(.headline)
                            .foregroundStyle(station == player.station ? Color.accentColor : .primary)
                        Text(station.format)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if station == player.station && player.isPlaying {
                        Image(systemName: "waveform")
                            .symbolEffect(.variableColor.iterative)
                            .foregroundStyle(.tint)
                            .accessibilityLabel("Playing")
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .overlay {
            if stations.isEmpty {
                ContentUnavailableView("No audio services", systemImage: "radio")
            }
        }
        .navigationTitle(ensemble.displayLabel)
    }
}
