import SwiftUI

struct CurrentTrackJumpBanner: View {
    let activeIndex: Int
    let theme: AppTheme
    let onJumpToCurrent: () -> Void

    var body: some View {
        Button(action: onJumpToCurrent) {
            HStack(spacing: 8) {
                Image(systemName: "location.fill")
                    .font(.caption.weight(.bold))
                    .foregroundColor(theme.accent)
                Text("当前正在播放：第 \(activeIndex + 1) 集 · 点击立即定位")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(theme.textPrimary)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .liquidGlass(theme: theme, cornerRadius: 12, elevated: true)
        }
        .buttonStyle(.plain)
    }
}
