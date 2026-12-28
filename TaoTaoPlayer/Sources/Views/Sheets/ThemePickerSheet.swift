import SwiftUI

struct ThemePickerSheet: View {
    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let theme = themeManager.theme
        NavigationStack {
            List {
                Section {
                    ForEach(AppThemeID.allCases) { id in
                        let candidate = AppTheme.palette(for: id)
                        let isSelected = themeManager.currentID == id
                        Button {
                            themeManager.currentID = id
                        } label: {
                            HStack(spacing: 14) {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(candidate.backgroundBottom)
                                        .frame(width: 22, height: 22)
                                        .overlay(Circle().stroke(Color.gray.opacity(0.35), lineWidth: 1))
                                    Circle()
                                        .fill(candidate.accent)
                                        .frame(width: 22, height: 22)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(candidate.name)
                                        .font(.headline)
                                        .foregroundColor(theme.textPrimary)
                                    Text(candidate.subtitle)
                                        .font(.caption)
                                        .foregroundColor(theme.textSecondary)
                                }

                                Spacer()

                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .foregroundColor(theme.accent)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                        .listRowBackground(theme.glassFill)
                    }
                } footer: {
                    Text("已参考 Apple Music 液态玻璃质感统一全界面设计。")
                        .foregroundColor(theme.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(LiquidGlassBackground(coverImage: nil, theme: theme))
            .navigationTitle("界面色调")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .foregroundColor(theme.accent)
                }
            }
        }
    }
}
