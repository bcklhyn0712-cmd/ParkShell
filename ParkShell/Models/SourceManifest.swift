import Foundation

/// 类型硬过滤：只接受本子/漫画与里番/JAV/视频两类，其余导入时拒绝。
enum TypeFilter {
    static func kindForIdj1(type: String) -> WorkKind? {
        switch type.lowercased() {
        case "comic": return .comic
        case "video", "shortdrama": return .video
        default: return nil
        }
    }

    static func kindForPark(type: String, category: String) -> WorkKind? {
        let t = type.lowercased()
        let c = category.lowercased()
        if t == "comic" && c == "doujin" { return .comic }
        if t == "video" && ["anime", "jav", "adult"].contains(c) { return .video }
        return nil
    }
}

struct ParsedImport {
    var source: InstalledSource
}

/// 解析导入内容：支持 .idjplugin JSON 包、Park.register JS、idj1 JS（需手动补 manifest 字段）。
enum SourceImporter {

    static func parse(text: String,
                      manualName: String,
                      manualType: String,
                      manualDomains: String) throws -> ParsedImport {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ShellError.message("内容为空") }

        // 1) .idjplugin JSON 包：{"manifest": {...}, "files": {"main.js": "..."}}
        if trimmed.hasPrefix("{"),
           let data = trimmed.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let manifest = obj["manifest"] as? [String: Any] {
            return try parseIdj1Package(manifest: manifest, obj: obj)
        }

        // 2) Park 源：脚本里调用 Park.register
        if trimmed.contains("Park.register") {
            let info = try JSRuntime.probeParkManifest(script: trimmed)
            guard let kind = TypeFilter.kindForPark(type: info.type, category: info.category) else {
                throw ShellError.message("不支持的分类：\(info.type)/\(info.category)，只接受漫画(doujin)与视频(anime/jav/adult)")
            }
            let source = InstalledSource(
                key: info.key.isEmpty ? "park-" + String(UUID().uuidString.prefix(8)) : info.key,
                name: info.name.isEmpty ? "未命名源" : info.name,
                kind: kind,
                proto: .park,
                version: info.version,
                domains: info.domains,
                mediaDomains: info.mediaDomains,
                script: trimmed,
                enabled: true
            )
            return ParsedImport(source: source)
        }

        // 3) idj1 裸 JS：manifest 需手动填写
        guard let kind = TypeFilter.kindForIdj1(type: manualType) else {
            throw ShellError.message("不支持的分类：\(manualType)，只接受 comic / video / shortdrama")
        }
        let domains = manualDomains
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let name = manualName.isEmpty ? "未命名源" : manualName
        let source = InstalledSource(
            key: "idj1-" + String(UUID().uuidString.prefix(8)),
            name: name,
            kind: kind,
            proto: .idj1,
            version: "0.0.0",
            domains: domains,
            mediaDomains: [],
            script: trimmed,
            enabled: true
        )
        return ParsedImport(source: source)
    }

    private static func parseIdj1Package(manifest: [String: Any], obj: [String: Any]) throws -> ParsedImport {
        let type = manifest["type"] as? String ?? ""
        guard let kind = TypeFilter.kindForIdj1(type: type) else {
            throw ShellError.message("不支持的分类：\(type)，只接受 comic / video / shortdrama")
        }
        let files = obj["files"] as? [String: Any] ?? [:]
        let entry = manifest["entry"] as? String ?? "main.js"
        guard let script = files[entry] as? String ?? files.values.first as? String else {
            throw ShellError.message("插件包里没有入口脚本")
        }
        let permissions = manifest["permissions"] as? [String: Any] ?? [:]
        let http = permissions["http"] as? [String] ?? []
        let media = permissions["media"] as? [String] ?? []
        let source = InstalledSource(
            key: manifest["id"] as? String ?? "idj1-" + String(UUID().uuidString.prefix(8)),
            name: manifest["name"] as? String ?? "未命名源",
            kind: kind,
            proto: .idj1,
            version: manifest["version"] as? String ?? "0.0.0",
            domains: http,
            mediaDomains: media,
            script: script,
            enabled: true
        )
        return ParsedImport(source: source)
    }
}
