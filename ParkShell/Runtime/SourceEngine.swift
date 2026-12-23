import Foundation

/// 内部统一接口：UI 只认这里，不区分 idj1 / Park 协议。
enum SourceEngine {

    private static func argJSON(_ dict: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    private static func decode<T: Decodable>(_ type: T.Type, from json: String) throws -> T {
        guard let data = json.data(using: .utf8) else {
            throw ShellError.message("源返回数据为空")
        }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ShellError.message("源返回数据无法解析")
        }
    }

    static func feeds(source: InstalledSource) async throws -> [Feed] {
        let json = try await JSRuntime.call(source: source, method: "feeds", argJSON: "{}")
        return try decode([Feed].self, from: json)
    }

    static func list(source: InstalledSource, feedID: String, page: Int) async throws -> ListResult {
        let json = try await JSRuntime.call(source: source, method: "list",
                                            argJSON: argJSON(["feedId": feedID, "page": page]))
        return try decode(ListResult.self, from: json)
    }

    static func search(source: InstalledSource, keyword: String, page: Int) async throws -> ListResult {
        let json = try await JSRuntime.call(source: source, method: "search",
                                            argJSON: argJSON(["keyword": keyword, "page": page]))
        return try decode(ListResult.self, from: json)
    }

    static func detail(source: InstalledSource, work: Work) async throws -> WorkDetail {
        let json = try await JSRuntime.call(source: source, method: "detail",
                                            argJSON: argJSON(["id": work.id, "title": work.title]))
        var detail = try decode(WorkDetail.self, from: json)
        if detail.work.cover == nil { detail.work.cover = work.cover }
        if detail.work.title.isEmpty { detail.work.title = work.title }
        return detail
    }

    static func pages(source: InstalledSource, workID: String, chapterID: String) async throws -> [PageImage] {
        let json = try await JSRuntime.call(source: source, method: "pages",
                                            argJSON: argJSON(["id": workID, "chapterId": chapterID]))
        return try decode([PageImage].self, from: json)
    }

    static func streams(source: InstalledSource, workID: String, chapterID: String) async throws -> [StreamItem] {
        let json = try await JSRuntime.call(source: source, method: "streams",
                                            argJSON: argJSON(["id": workID, "chapterId": chapterID]))
        return try decode([StreamItem].self, from: json)
    }
}
