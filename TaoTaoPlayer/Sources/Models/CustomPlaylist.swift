import Foundation

struct CustomPlaylist: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var trackRelativePaths: [String]
    var createdAt: Date

    init(id: UUID = UUID(), name: String, trackRelativePaths: [String] = [], createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.trackRelativePaths = trackRelativePaths
        self.createdAt = createdAt
    }
}
