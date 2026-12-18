import Foundation

final class PersistenceStore {
    static let shared = PersistenceStore()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let playbackRate = "tt_playbackRate"
        static let playMode = "tt_playMode"
        static let skipSettings = "tt_skipSettings"
        static let eqSettings = "tt_eqSettings"
        static let trackPositions = "tt_trackPositions"
        static let queuePaths = "tt_queuePaths"
        static let currentTrackPath = "tt_currentTrackPath"
        static let customPlaylists = "tt_customPlaylists"
    }

    private init() {}

    var playbackRate: Float {
        get {
            let val = defaults.float(forKey: Keys.playbackRate)
            return val >= 0.5 && val <= 2.0 ? val : 1.0
        }
        set {
            defaults.set(min(2.0, max(0.5, newValue)), forKey: Keys.playbackRate)
        }
    }

    var playMode: PlayMode {
        get {
            guard let raw = defaults.string(forKey: Keys.playMode),
                  let mode = PlayMode(rawValue: raw) else {
                return .sequential
            }
            return mode
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.playMode)
        }
    }

    var skipSettings: SkipSettings {
        get { decode(Keys.skipSettings) ?? SkipSettings() }
        set { encode(newValue, forKey: Keys.skipSettings) }
    }

    var eqSettings: EQSettings {
        get { decode(Keys.eqSettings) ?? EQSettings() }
        set { encode(newValue, forKey: Keys.eqSettings) }
    }

    var trackPositions: [String: TimeInterval] {
        get { decode(Keys.trackPositions) ?? [:] }
        set { encode(newValue, forKey: Keys.trackPositions) }
    }

    func savedPosition(for relativePath: String) -> TimeInterval {
        trackPositions[relativePath] ?? 0
    }

    func savePosition(_ time: TimeInterval, for relativePath: String) {
        var dict = trackPositions
        if time <= 1.0 {
            dict.removeValue(forKey: relativePath)
        } else {
            dict[relativePath] = time
        }
        trackPositions = dict
    }

    var queuePaths: [String] {
        get { defaults.stringArray(forKey: Keys.queuePaths) ?? [] }
        set { defaults.set(newValue, forKey: Keys.queuePaths) }
    }

    var currentTrackPath: String? {
        get { defaults.string(forKey: Keys.currentTrackPath) }
        set { defaults.set(newValue, forKey: Keys.currentTrackPath) }
    }

    var customPlaylists: [CustomPlaylist] {
        get { decode(Keys.customPlaylists) ?? [] }
        set { encode(newValue, forKey: Keys.customPlaylists) }
    }

    private func encode<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private func decode<T: Decodable>(_ key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
