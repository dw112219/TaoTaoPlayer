import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    let onTapBar: () -> Void

    var body: some View {
        let theme = themeManager.theme
        if let track = player.currentTrack {
            Button(action: onTapBar) {
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        artworkView
                            .frame(width: 42, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(theme.borderSubtle, lineWidth: 0.5)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.displayTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(theme.textPrimary)
                                .lineLimit(1)

                            HStack(spacing: 5) {
                                if let idx = player.currentIndex {
                                    Text("第 \(idx + 1) 集")
                                    Text("·")
                                }
                                Text("\(TimeFormatter.format(player.currentTime)) / \(TimeFormatter.format(player.duration))")
                            }
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                            .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        Button {
                            player.togglePlayPause()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title3)
                                .foregroundColor(theme.accent)
                                .frame(width: 36, height: 36)
                        }
                        .buttonStyle(.plain)

                        Button {
                            player.nextTrack()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.body)
                                .foregroundColor(theme.textPrimary)
                                .frame(width: 30, height: 36)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    GeometryReader { geo in
                        let ratio = player.duration > 0 ? min(1, max(0, player.currentTime / player.duration)) : 0
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(theme.borderSubtle)
                            Rectangle()
                                .fill(theme.accent)
                                .frame(width: geo.size.width * ratio)
                        }
                    }
                    .frame(height: 2)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .liquidGlass(theme: theme, cornerRadius: 20, elevated: true)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
        }
    }

    @ViewBuilder
    private var artworkView: some View {
        if let image = player.currentArtwork {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Image("BookCover")
                .resizable()
                .scaledToFill()
        }
    }
}
