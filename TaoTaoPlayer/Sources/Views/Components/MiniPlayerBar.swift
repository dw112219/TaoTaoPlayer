import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject var player: AudioEnginePlayer
    let onTapBar: () -> Void

    var body: some View {
        if let track = player.currentTrack {
            Button(action: onTapBar) {
                HStack(spacing: 12) {
                    artworkView
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.displayTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text(track.folderDisplayName)
                            Text("·")
                            Text("\(TimeFormatter.format(player.currentTime)) / \(TimeFormatter.format(player.duration))")
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                            .foregroundColor(.accentColor)
                            .frame(width: 38, height: 38)
                    }
                    .buttonStyle(.plain)

                    Button {
                        player.nextTrack()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.body)
                            .foregroundColor(.primary)
                            .frame(width: 32, height: 38)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
                .overlay(alignment: .top) {
                    GeometryReader { geo in
                        let ratio = player.duration > 0 ? min(1, max(0, player.currentTime / player.duration)) : 0
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color.secondary.opacity(0.2))
                            Rectangle()
                                .fill(Color.accentColor)
                                .frame(width: geo.size.width * ratio)
                        }
                    }
                    .frame(height: 2)
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var artworkView: some View {
        if let image = player.currentArtwork {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.14, green: 0.17, blue: 0.32), Color(red: 0.32, green: 0.27, blue: 0.56)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "waveform")
                    .font(.headline)
                    .foregroundColor(Color(red: 1.0, green: 0.84, blue: 0.47))
            }
        }
    }
}
