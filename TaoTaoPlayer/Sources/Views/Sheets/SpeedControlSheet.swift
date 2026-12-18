import SwiftUI

struct SpeedControlSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @Environment(\.dismiss) private var dismiss

    private let presets: [Float] = [0.5, 0.8, 1.0, 1.25, 1.5, 1.75, 2.0]

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                VStack(spacing: 6) {
                    Text(String(format: "%.2fx", player.playbackRate))
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.accentColor)

                    Text("变速不变调 · 支持 0.5x ~ 2.0x 精细调节")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 8)

                VStack(spacing: 10) {
                    HStack(spacing: 14) {
                        Button {
                            player.playbackRate = max(0.5, (player.playbackRate * 20 - 1).rounded() / 20)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.secondary)
                        }

                        Slider(
                            value: Binding(
                                get: { Double(player.playbackRate) },
                                set: { player.playbackRate = Float(($0 * 20).rounded() / 20) }
                            ),
                            in: 0.5...2.0,
                            step: 0.05
                        )
                        .tint(.accentColor)

                        Button {
                            player.playbackRate = min(2.0, (player.playbackRate * 20 + 1).rounded() / 20)
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.secondary)
                        }
                    }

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
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 36)
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(presets, id: \.self) { rate in
                        let isSelected = abs(player.playbackRate - rate) < 0.01
                        Button {
                            player.playbackRate = rate
                        } label: {
                            Text(String(format: "%.2gx", rate))
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.18))
                                .foregroundColor(isSelected ? .black : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                Spacer()
            }
            .padding(20)
            .navigationTitle("倍速播放")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("恢复默认") {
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
