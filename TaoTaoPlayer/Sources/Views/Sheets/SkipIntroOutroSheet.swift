import SwiftUI

struct SkipIntroOutroSheet: View {
    @EnvironmentObject var player: AudioEnginePlayer
    @Environment(\.dismiss) private var dismiss

    private let quickSeconds: [Double] = [0, 10, 15, 30, 45, 60]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("启用跳过头尾", isOn: $player.skipSettings.isEnabled)
                } footer: {
                    Text("开启后，此处设置的片头与片尾秒数会默认应用到播放列表中的每一集。")
                }

                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("跳过片头")
                                .font(.headline)
                            Spacer()
                            Text("\(Int(player.skipSettings.introSeconds)) 秒")
                                .font(.headline.monospacedDigit())
                                .foregroundColor(.accentColor)
                        }

                        HStack(spacing: 12) {
                            Button {
                                adjustIntro(by: -5)
                            } label: {
                                Text("-5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.secondary.opacity(0.2))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Slider(
                                value: $player.skipSettings.introSeconds,
                                in: 0...180,
                                step: 1
                            )
                            .tint(.accentColor)

                            Button {
                                adjustIntro(by: 5)
                            } label: {
                                Text("+5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.secondary.opacity(0.2))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        quickRow(current: player.skipSettings.introSeconds) { sec in
                            player.skipSettings.introSeconds = sec
                            if sec > 0 { player.skipSettings.isEnabled = true }
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("每集从头播放时，自动从片头第 \(Int(player.skipSettings.introSeconds)) 秒处开始。")
                }

                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("跳过片尾")
                                .font(.headline)
                            Spacer()
                            Text("\(Int(player.skipSettings.outroSeconds)) 秒")
                                .font(.headline.monospacedDigit())
                                .foregroundColor(.accentColor)
                        }

                        HStack(spacing: 12) {
                            Button {
                                adjustOutro(by: -5)
                            } label: {
                                Text("-5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.secondary.opacity(0.2))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Slider(
                                value: $player.skipSettings.outroSeconds,
                                in: 0...180,
                                step: 1
                            )
                            .tint(.accentColor)

                            Button {
                                adjustOutro(by: 5)
                            } label: {
                                Text("+5s")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.secondary.opacity(0.2))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        quickRow(current: player.skipSettings.outroSeconds) { sec in
                            player.skipSettings.outroSeconds = sec
                            if sec > 0 { player.skipSettings.isEnabled = true }
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("距离结尾还剩 \(Int(player.skipSettings.outroSeconds)) 秒时，自动切换下一集。")
                }
            }
            .navigationTitle("跳过头尾设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("清零") {
                        player.skipSettings = SkipSettings(isEnabled: false, introSeconds: 0, outroSeconds: 0)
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
        let next = min(180, max(0, player.skipSettings.introSeconds + delta))
        player.skipSettings.introSeconds = next
        if next > 0 { player.skipSettings.isEnabled = true }
    }

    private func adjustOutro(by delta: Double) {
        let next = min(180, max(0, player.skipSettings.outroSeconds + delta))
        player.skipSettings.outroSeconds = next
        if next > 0 { player.skipSettings.isEnabled = true }
    }

    private func quickRow(current: Double, onSelect: @escaping (Double) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(quickSeconds, id: \.self) { sec in
                    let selected = Int(current) == Int(sec)
                    Button {
                        onSelect(sec)
                    } label: {
                        Text("\(Int(sec))s")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(selected ? Color.accentColor : Color.secondary.opacity(0.18))
                            .foregroundColor(selected ? .black : .primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
