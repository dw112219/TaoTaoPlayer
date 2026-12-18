import SwiftUI

struct EqualizerSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("启用均衡器", isOn: Binding(
                        get: { player.eqSettings.isEnabled && player.eqSettings.preset != .original },
                        set: { enabled in
                            if !enabled {
                                player.applyEQPreset(.original)
                            } else if player.eqSettings.preset == .original {
                                player.applyEQPreset(.vocal)
                            } else {
                                player.eqSettings.isEnabled = true
                            }
                        }
                    ))
                } footer: {
                    Text("默认关闭均衡器，音频以原始采样率和最高音质直接输出。")
                }

                Section("预设模式") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(EQPreset.allCases) { preset in
                                let isSelected = player.eqSettings.preset == preset && (preset == .original ? !player.eqSettings.isEnabled || player.eqSettings.preset == .original : player.eqSettings.isEnabled)
                                Button {
                                    player.applyEQPreset(preset)
                                } label: {
                                    Text(preset.rawValue)
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.18))
                                        .foregroundColor(isSelected ? .black : .primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("5 段频率微调 (-12 dB ~ +12 dB)") {
                    ForEach(0..<5, id: \.self) { index in
                        let gain = index < player.eqSettings.bandGains.count ? player.eqSettings.bandGains[index] : 0
                        VStack(spacing: 6) {
                            HStack {
                                Text(EQSettings.frequencyLabels[index])
                                    .font(.subheadline.weight(.medium))
                                    .frame(width: 64, alignment: .leading)
                                Spacer()
                                Text(String(format: "%+.0f dB", gain))
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(abs(gain) < 0.5 ? .secondary : .accentColor)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(gain) },
                                    set: { player.setEQBandGain(Float($0.rounded()), at: index) }
                                ),
                                in: -12...12,
                                step: 1
                            )
                            .tint(.accentColor)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("简易均衡器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("原声直出") {
                        player.applyEQPreset(.original)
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
