import SwiftUI
import UIKit

struct WiFiTransferSheet: View {
    @EnvironmentObject var library: LibraryManager
    @EnvironmentObject var player: AudioEnginePlayer
    @EnvironmentObject var themeManager: ThemeManager
    @StateObject private var server = WiFiUploadServer()
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            VStack(spacing: 22) {
                Image(systemName: "wifi")
                    .font(.system(size: 54))
                    .foregroundColor(theme.accent)
                    .padding(.top, 12)

                VStack(spacing: 8) {
                    Text("Wi-Fi 无线传书")
                        .font(.title2.bold())
                        .foregroundColor(theme.textPrimary)

                    Text("请在电脑浏览器中打开下方地址，即可把转好的 .m4a / .mp3 文件夹直接拖入手机。")
                        .font(.subheadline)
                        .foregroundColor(theme.textSecondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 12) {
                    if let urlStr = server.serverURLString {
                        Text(urlStr)
                            .font(.title3.weight(.semibold).monospaced())
                            .foregroundColor(theme.accent)
                            .textSelection(.enabled)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity)
                            .liquidGlass(theme: theme, cornerRadius: 14, elevated: true)

                        if urlStr.hasPrefix("http://") {
                            Button {
                                UIPasteboard.general.string = urlStr
                                copied = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    copied = false
                                }
                            } label: {
                                Label(copied ? "已复制网址" : "复制网址", systemImage: copied ? "checkmark" : "doc.on.doc")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    } else if let error = server.errorMessage {
                        Text(error)
                            .font(.subheadline)
                            .foregroundColor(theme.accent)
                            .multilineTextAlignment(.center)
                    } else {
                        ProgressView("正在启动局域网服务...")
                    }
                }

                if server.uploadedCount > 0 {
                    VStack(spacing: 4) {
                        Text("本次已接收 \(server.uploadedCount) 个文件")
                            .font(.headline)
                            .foregroundColor(.green)
                        if let last = server.lastUploadedFileName {
                            Text("最新：\(last)")
                                .font(.caption)
                                .foregroundColor(theme.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.green.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("使用提示：")
                        .font(.footnote.bold())
                    Text("1. 手机与电脑必须连接同一个 Wi-Fi 路由器。")
                    Text("2. 传输过程中请保持本页面打开（手机会自动保持屏幕常亮）。")
                    Text("3. 支持 .m4a、.mp3、.flac、.wav、.aac、.m4b。")
                }
                .font(.caption)
                .foregroundColor(theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .liquidGlass(theme: theme, cornerRadius: 14, elevated: false)

                Spacer()
            }
            .padding(20)
            .background(LiquidGlassBackground(coverImage: player.currentArtwork, theme: theme))
            .navigationTitle("Wi-Fi 传书")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                server.start(libraryManager: library)
            }
            .onDisappear {
                server.stop()
            }
        }
    }
}
