import SwiftUI

/// Slideshow image, or a placeholder
struct Artwork: View {
    let image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(.quaternary)
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.title)
                    .foregroundStyle(.secondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct PlayButton: View {
    @Environment(Player.self) private var player
    var size: CGFloat

    var body: some View {
        Button { player.toggle() } label: {
            ZStack {
                Circle().fill(.tint)
                if player.isActive && player.isBuffering {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: player.isActive ? "stop.fill" : "play.fill")
                        .font(.system(size: size * 0.4))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.isActive ? "Stop" : "Play")
    }
}

/// Bar at the bottom while a station is selected
struct MiniPlayer: View {
    @Environment(Player.self) private var player
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    Artwork(image: player.slide).frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.station?.label ?? "").font(.headline).lineLimit(1)
                        Text(player.statusText).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            PlayButton(size: 44)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

struct NowPlayingView: View {
    @Environment(Player.self) private var player

    var body: some View {
        VStack(spacing: 20) {
            Artwork(image: player.slide)
                .aspectRatio(4 / 3, contentMode: .fit)
                .padding(.top, 24)

            VStack(spacing: 6) {
                Text(player.nowPlaying.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text(player.nowPlaying.artist)
                    .foregroundStyle(.secondary)
                Text(player.statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 40) {
                Button { player.previous() } label: {
                    Image(systemName: "backward.fill").font(.title)
                }
                .accessibilityLabel("Previous service")

                PlayButton(size: 72)

                Button { player.next() } label: {
                    Image(systemName: "forward.fill").font(.title)
                }
                .accessibilityLabel("Next service")
            }

            Text(player.station?.format ?? "")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding()
        .presentationDragIndicator(.visible)
    }
}
