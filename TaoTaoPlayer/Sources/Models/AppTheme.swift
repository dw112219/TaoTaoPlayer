import SwiftUI
import UIKit

enum AppThemeID: String, Codable, CaseIterable, Identifiable {
    case appleMusicDark = "appleMusicDark"
    case appleMusicLight = "appleMusicLight"

    var id: String { rawValue }
}

struct AppTheme: Equatable {
    let id: AppThemeID
    let name: String
    let subtitle: String
    let isDark: Bool

    let backgroundTop: Color
    let backgroundBottom: Color
    let ambientTint: Color
    let glassFill: Color
    let glassFillElevated: Color
    let glassBorderTop: Color
    let glassBorderBottom: Color

    let accent: Color
    let accentText: Color
    let secondaryPill: Color

    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color
    let borderSubtle: Color

    var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [backgroundTop, backgroundBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var glassStroke: LinearGradient {
        LinearGradient(
            colors: [glassBorderTop, glassBorderBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func palette(for id: AppThemeID) -> AppTheme {
        switch id {
        case .appleMusicDark:
            return AppTheme(
                id: .appleMusicDark,
                name: "Apple Music 液态玻璃",
                subtitle: "默认 · 动态封面磨砂玻璃",
                isDark: true,
                backgroundTop: Color(red: 0.06, green: 0.06, blue: 0.08),
                backgroundBottom: Color(red: 0.09, green: 0.08, blue: 0.11),
                ambientTint: Color.black.opacity(0.48),
                glassFill: Color.white.opacity(0.10),
                glassFillElevated: Color.white.opacity(0.16),
                glassBorderTop: Color.white.opacity(0.32),
                glassBorderBottom: Color.white.opacity(0.08),
                accent: Color(red: 0.980, green: 0.141, blue: 0.235),       // Apple Music #FA243C
                accentText: Color.white,
                secondaryPill: Color.white.opacity(0.88),
                textPrimary: Color.white,
                textSecondary: Color.white.opacity(0.68),
                textTertiary: Color.white.opacity(0.44),
                borderSubtle: Color.white.opacity(0.14)
            )

        case .appleMusicLight:
            return AppTheme(
                id: .appleMusicLight,
                name: "Apple Music 浅色玻璃",
                subtitle: "通透亮色 · 日间磨砂玻璃",
                isDark: false,
                backgroundTop: Color(red: 0.96, green: 0.96, blue: 0.98),
                backgroundBottom: Color(red: 0.92, green: 0.92, blue: 0.95),
                ambientTint: Color.white.opacity(0.68),
                glassFill: Color.white.opacity(0.62),
                glassFillElevated: Color.white.opacity(0.80),
                glassBorderTop: Color.white.opacity(0.95),
                glassBorderBottom: Color.black.opacity(0.08),
                accent: Color(red: 0.980, green: 0.141, blue: 0.235),       // Apple Music #FA243C
                accentText: Color.white,
                secondaryPill: Color(red: 0.12, green: 0.12, blue: 0.14),
                textPrimary: Color(red: 0.08, green: 0.08, blue: 0.10),
                textSecondary: Color(red: 0.08, green: 0.08, blue: 0.10).opacity(0.62),
                textTertiary: Color(red: 0.08, green: 0.08, blue: 0.10).opacity(0.40),
                borderSubtle: Color.black.opacity(0.09)
            )
        }
    }
}

struct LiquidGlassBackground: View {
    let coverImage: UIImage?
    let theme: AppTheme

    var body: some View {
        GeometryReader { geo in
            ZStack {
                theme.backgroundGradient

                Group {
                    if let coverImage {
                        Image(uiImage: coverImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image("BookCover")
                            .resizable()
                            .scaledToFill()
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
                .blur(radius: 68)
                .scaleEffect(1.3)
                .opacity(theme.isDark ? 0.45 : 0.28)
                .clipped()

                theme.ambientTint
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }
}

struct LiquidGlassSurfaceModifier: ViewModifier {
    let theme: AppTheme
    let cornerRadius: CGFloat
    let elevated: Bool

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(elevated ? theme.glassFillElevated : theme.glassFill)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(theme.glassStroke, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(theme.isDark ? 0.26 : 0.10), radius: 14, y: 6)
    }
}

extension View {
    func liquidGlass(theme: AppTheme, cornerRadius: CGFloat = 16, elevated: Bool = false) -> some View {
        modifier(LiquidGlassSurfaceModifier(theme: theme, cornerRadius: cornerRadius, elevated: elevated))
    }
}

@MainActor
final class ThemeManager: ObservableObject {
    @Published var currentID: AppThemeID {
        didSet {
            PersistenceStore.shared.themeID = currentID
        }
    }

    var theme: AppTheme {
        AppTheme.palette(for: currentID)
    }

    init() {
        self.currentID = PersistenceStore.shared.themeID
    }
}
