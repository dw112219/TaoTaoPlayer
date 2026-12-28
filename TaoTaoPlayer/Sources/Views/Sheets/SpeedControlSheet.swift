import SwiftUI

struct SpeedControlSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            VStack(spacing: 28) {
                Spacer(minLength: 4)

                VStack(spacing: 6) {
                    Text(String(format: "%.1fx", player.playbackRate))
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(theme.accent)

                    Text("拖动滑轨调节 · 0.5x ~ 2.0x（变速不变调）")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                }

                VStack(spacing: 10) {
                    Slider(
                        value: Binding(
                            get: { Double(player.playbackRate) },
                            set: { player.playbackRate = Float(($0 * 10).rounded() / 10) }
                        ),
                        in: 0.5...2.0,
                        step: 0.1
                    )
                    .tint(theme.accent)

                    HStack {
                        Text("0.5x")
                        Spacer()
                        Text("1.0x")
                        Spacer()
                        Text("1.5x")
                        Spacer()
                        Text("2.0x")
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(theme.textSecondary)
                }
                .padding(16)
                .liquidGlass(theme: theme, cornerRadius: 16, elevated: true)

                Spacer()
            }
            .padding(20)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .navigationTitle("倍速播放")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("恢复 1.0x") {
                        player.playbackRate = 1.0
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }
}
