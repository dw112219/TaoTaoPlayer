import Foundation

enum PlayMode: String, Codable, CaseIterable, Identifiable {
    case forward
    case reverse

    var id: String { rawValue }

    var title: String {
        switch self {
        case .forward: return "顺序播放"
        case .reverse: return "逆序播放"
        }
    }

    var shortTitle: String {
        switch self {
        case .forward: return "顺序"
        case .reverse: return "逆序"
        }
    }

    var systemImage: String {
        switch self {
        case .forward: return "arrow.down.circle"
        case .reverse: return "arrow.up.circle"
        }
    }

    var next: PlayMode {
        self == .forward ? .reverse : .forward
    }
}

enum SleepTimerTarget: Equatable {
    case off
    case minutes(Int)
    case episodes(remaining: Int, total: Int)

    var isActive: Bool {
        if case .off = self { return false }
        return true
    }
}

struct SkipSettings: Codable, Equatable {
    var isEnabled: Bool = false
    var introSeconds: Double = 10.0
    var outroSeconds: Double = 10.0
}

enum EQPreset: String, Codable, CaseIterable, Identifiable {
    case original = "原声直出"
    case clearVoice = "清晰人声"
    case warmBaritone = "磁性男声"
    case earCare = "长效护耳"
    case sleepSoft = "深夜助眠"
    case theater = "剧场沉浸"
    case custom = "自定义"

    var id: String { rawValue }

    // 10-band Ximalaya-style audiobook frequencies: 32, 63, 125, 250, 500, 1k, 2k, 4k, 8k, 16k
    var defaultGains: [Float] {
        switch self {
        case .original:     return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        case .clearVoice:   return [-3, -2, 0, 1, 2, 4, 3.5, 2, -1, -3]
        case .warmBaritone: return [-2, 0, 2, 3, 1.5, 2, 1, 0, -2, -3]
        case .earCare:      return [-4, -2, 0, 1.5, 1, 2.5, 1.5, -1, -3.5, -5]
        case .sleepSoft:    return [-5, -3, -1, 1, 1.5, 2, 0, -2.5, -4, -6]
        case .theater:      return [2, 3, 1.5, 1, 0, 2, 2.5, 3, 1.5, 0]
        case .custom:       return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        }
    }
}

struct EQSettings: Codable, Equatable {
    var isEnabled: Bool = false
    var preset: EQPreset = .original
    var bandGains: [Float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    static let frequencies: [Float] = [32, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    static let frequencyLabels: [String] = ["32", "63", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
}

enum TimeFormatter {
    static func format(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "00:00" }
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%02d:%02d", minutes, secs)
        }
    }

    static func formatSeconds(_ seconds: Double) -> String {
        let rounded = (seconds * 2).rounded() / 2
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded))s"
        }
        return String(format: "%.1fs", rounded)
    }
}
