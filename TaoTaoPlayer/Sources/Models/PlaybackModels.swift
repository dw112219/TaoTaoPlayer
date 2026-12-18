import Foundation

enum PlayMode: String, Codable, CaseIterable, Identifiable {
    case sequential
    case repeatAll
    case repeatOne
    case shuffle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sequential: return "顺序播放"
        case .repeatAll: return "列表循环"
        case .repeatOne: return "单曲循环"
        case .shuffle: return "随机播放"
        }
    }

    var systemImage: String {
        switch self {
        case .sequential: return "list.number"
        case .repeatAll: return "repeat"
        case .repeatOne: return "repeat.1"
        case .shuffle: return "shuffle"
        }
    }

    var next: PlayMode {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .sequential }
        return all[(idx + 1) % all.count]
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
    var introSeconds: Double = 0
    var outroSeconds: Double = 0
}

enum EQPreset: String, Codable, CaseIterable, Identifiable {
    case original = "原声直出"
    case vocal = "清晰人声"
    case bassBoost = "低音增强"
    case nightMode = "夜间柔和"
    case custom = "自定义"

    var id: String { rawValue }

    var defaultGains: [Float] {
        switch self {
        case .original: return [0, 0, 0, 0, 0]
        case .vocal: return [-2, 1, 4, 5, 2]
        case .bassBoost: return [6, 4, 0, 0, 1]
        case .nightMode: return [-4, 1, 2, 0, -4]
        case .custom: return [0, 0, 0, 0, 0]
        }
    }
}

struct EQSettings: Codable, Equatable {
    var isEnabled: Bool = false
    var preset: EQPreset = .original
    var bandGains: [Float] = [0, 0, 0, 0, 0]

    static let frequencies: [Float] = [60, 230, 910, 3600, 14000]
    static let frequencyLabels: [String] = ["60Hz", "230Hz", "910Hz", "3.6kHz", "14kHz"]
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
}
