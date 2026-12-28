import SwiftUI

struct EqualizerSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            List {
                Section {
                    Toggle("启用均衡器", isOn: Binding(
                        get: { player.eqSettings.isEnabled && player.eqSettings.preset != .original },
                        set: { enabled in
                            if !enabled {
                                player.applyEQPreset(.original)
                            } else if player.eqSettings.preset == .original {
                                player.applyEQPreset(.clearVoice)
                            } else {
                                player.eqSettings.isEnabled = true
                            }
                        }
                    ))
                } footer: {
                    Text("参考喜马拉雅听书 10 段音效参数设计（32Hz ~ 16kHz）；默认关闭均衡器，以原始最高音质直接输出。")
                }
                .listRowBackground(theme.glassFill)

                Section("听书音效预设") {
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
                                        .background(isSelected ? theme.accent : theme.glassFillElevated)
                                        .foregroundColor(isSelected ? theme.accentText : theme.textPrimary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowBackground(theme.glassFill)

                Section("频响曲线预览") {
                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(0..<EQSettings.frequencies.count, id: \.self) { index in
                            let gain = index < player.eqSettings.bandGains.count ? player.eqSettings.bandGains[index] : 0
                            let normalized = CGFloat((gain + 12) / 24)
                            VStack(spacing: 4) {
                                Text(formatDB(gain))
                                    .font(.system(size: 9).monospacedDigit())
                                    .foregroundColor(abs(gain) < 0.2 ? theme.textTertiary : theme.accent)
                                GeometryReader { geo in
                                    ZStack(alignment: .bottom) {
                                        Capsule()
                                            .fill(theme.glassFillElevated)
                                        Capsule()
                                            .fill(theme.accent.opacity(abs(gain) < 0.2 ? 0.35 : 0.92))
                                            .frame(height: max(6, geo.size.height * normalized))
                                    }
                                }
                                .frame(width: 12, height: 84)
                                Text(EQSettings.frequencyLabels[index])
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundColor(theme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .listRowBackground(theme.glassFill)

                Section("10 段精细微调 (-12 dB ~ +12 dB)") {
                    ForEach(0..<EQSettings.frequencies.count, id: \.self) { index in
                        let gain = index < player.eqSettings.bandGains.count ? player.eqSettings.bandGains[index] : 0
                        VStack(spacing: 6) {
                            HStack {
                                Text(EQSettings.frequencyLabels[index] + "Hz")
                                    .font(.subheadline.weight(.medium))
                                    .frame(width: 68, alignment: .leading)
                                Spacer()
                                Text(formatDB(gain) + " dB")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(abs(gain) < 0.2 ? theme.textSecondary : theme.accent)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(gain) },
                                    set: { player.setEQBandGain(Float(($0 * 2).rounded() / 2), at: index) }
                                ),
                                in: -12...12,
                                step: 0.5
                            )
                            .tint(theme.accent)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .listRowBackground(theme.glassFill)
            }
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .navigationTitle("10 段均衡器")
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

    private func formatDB(_ value: Float) -> String {
        if abs(value) < 0.05 { return "0" }
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%+.0f", value)
        }
        return String(format: "%+.1f", value)
    }
}
