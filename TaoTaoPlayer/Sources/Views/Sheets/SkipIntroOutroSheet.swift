import SwiftUI

struct SkipIntroOutroSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss

    private let quickSeconds: [Double] = [1, 5, 10, 15, 20, 30]

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            Form {
                Section {
                    Toggle("启用跳过头尾", isOn: $player.skipSettings.isEnabled)
                } footer: {
                    Text("开启后，设置的片头与片尾秒数（1s ~ 30s，0.5s 步进）默认应用到每一集。")
                }
                .listRowBackground(theme.glassFill)

                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("跳过片头")
                                .font(.headline)
                            Spacer()
                            Text(TimeFormatter.formatSeconds(player.skipSettings.introSeconds))
                                .font(.headline.monospacedDigit())
                                .foregroundColor(theme.accent)
                        }

                        HStack(spacing: 12) {
                            Button {
                                adjustIntro(by: -0.5)
                            } label: {
                                Text("-0.5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(theme.glassFillElevated)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Slider(
                                value: $player.skipSettings.introSeconds,
                                in: 1.0...30.0,
                                step: 0.5
                            )
                            .tint(theme.accent)

                            Button {
                                adjustIntro(by: 0.5)
                            } label: {
                                Text("+0.5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(theme.glassFillElevated)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        quickRow(current: player.skipSettings.introSeconds, theme: theme) { sec in
                            player.skipSettings.introSeconds = sec
                            player.skipSettings.isEnabled = true
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("每集从头播放时，自动从片头 \(TimeFormatter.formatSeconds(player.skipSettings.introSeconds)) 处开始。")
                }
                .listRowBackground(theme.glassFill)

                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("跳过片尾")
                                .font(.headline)
                            Spacer()
                            Text(TimeFormatter.formatSeconds(player.skipSettings.outroSeconds))
                                .font(.headline.monospacedDigit())
                                .foregroundColor(theme.accent)
                        }

                        HStack(spacing: 12) {
                            Button {
                                adjustOutro(by: -0.5)
                            } label: {
                                Text("-0.5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(theme.glassFillElevated)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Slider(
                                value: $player.skipSettings.outroSeconds,
                                in: 1.0...30.0,
                                step: 0.5
                            )
                            .tint(theme.accent)

                            Button {
                                adjustOutro(by: 0.5)
                            } label: {
                                Text("+0.5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(theme.glassFillElevated)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        quickRow(current: player.skipSettings.outroSeconds, theme: theme) { sec in
                            player.skipSettings.outroSeconds = sec
                            player.skipSettings.isEnabled = true
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("距离结尾还剩 \(TimeFormatter.formatSeconds(player.skipSettings.outroSeconds)) 时，自动切换下一集。")
                }
                .listRowBackground(theme.glassFill)
            }
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .navigationTitle("跳过头尾设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("恢复默认") {
                        player.skipSettings = SkipSettings(isEnabled: false, introSeconds: 10.0, outroSeconds: 10.0)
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

    private func adjustIntro(by delta: Double) {
        let next = min(30.0, max(1.0, ((player.skipSettings.introSeconds + delta) * 2).rounded() / 2))
        player.skipSettings.introSeconds = next
        player.skipSettings.isEnabled = true
    }

    private func adjustOutro(by delta: Double) {
        let next = min(30.0, max(1.0, ((player.skipSettings.outroSeconds + delta) * 2).rounded() / 2))
        player.skipSettings.outroSeconds = next
        player.skipSettings.isEnabled = true
    }

    private func quickRow(current: Double, theme: AppTheme, onSelect: @escaping (Double) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(quickSeconds, id: \.self) { sec in
                    let selected = abs(current - sec) < 0.25
                    Button {
                        onSelect(sec)
                    } label: {
                        Text("\(Int(sec))s")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(selected ? theme.accent : theme.glassFillElevated)
                            .foregroundColor(selected ? theme.accentText : theme.textPrimary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
