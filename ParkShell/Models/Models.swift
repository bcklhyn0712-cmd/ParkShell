import Foundation

enum WorkKind: String, Codable, CaseIterable {
    case comic
    case video

    var title: String {
        switch self {
        case .comic: return "漫画"
        case .video: return "视频"
        }
    }
}

enum SourceProtocol: String, Codable {
    case idj1
    case park
}

struct InstalledSource: Identifiable, Codable, Hashable {
    var key: String
    var name: String
    var kind: WorkKind
    var proto: SourceProtocol
    var version: String
    var domains: [String]
    var mediaDomains: [String]
    var script: String
    var enabled: Bool

    var id: String { key }
    var allDomains: [String] { domains + mediaDomains }
}

struct Feed: Identifiable, Codable, Hashable {
    var id: String
    var name: String
}

struct Work: Identifiable, Codable, Hashable {
    var sourceKey: String
    var id: String
    var kind: WorkKind
    var title: String
    var cover: String?
    var author: String?
    var tags: [String]
    var remarks: String?

    var uniqueID: String { sourceKey + "|" + id }
}

struct Chapter: Identifiable, Codable, Hashable {
    var id: String
    var title: String
}

struct WorkDetail: Codable {
    var work: Work
    var summary: String?
    var chapters: [Chapter]
    var related: [Work]
}

struct PageImage: Identifiable, Codable, Hashable {
    var url: String
    var headers: [String: String]
    var id: String { url }
}

struct StreamItem: Identifiable, Codable, Hashable {
    var url: String
    var name: String?
    var headers: [String: String]
    var id: String { url }
}

struct ListResult: Codable {
    var items: [Work]
    var hasMore: Bool
}

struct ProgressRecord: Codable, Hashable {
    var workUniqueID: String
    var chapterID: String
    var chapterTitle: String
    var page: Int
    var seconds: Double
    var updatedAt: Date
}

enum ShellError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}
