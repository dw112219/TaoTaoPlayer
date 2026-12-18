import Foundation

struct AudioTrack: Identifiable, Codable, Equatable, Hashable {
    let relativePath: String
    let fileName: String
    let folderName: String
    var duration: TimeInterval
    let fileSize: Int64

    var id: String { relativePath }

    var displayTitle: String {
        (fileName as NSString).deletingPathExtension
    }

    var fileExtension: String {
        (fileName as NSString).pathExtension.uppercased()
    }

    var folderDisplayName: String {
        folderName.isEmpty ? "根目录音频" : folderName
    }

    var fileURL: URL {
        LibraryManager.documentsURL.appendingPathComponent(relativePath)
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}
