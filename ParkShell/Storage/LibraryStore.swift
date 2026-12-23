import Foundation
import SwiftUI

/// 本地 JSON 存储：源清单、收藏、进度、历史。状态分离，互不冒充。
@MainActor
final class LibraryStore: ObservableObject {
    @Published var sources: [InstalledSource] = []
    @Published var favorites: [Work] = []
    @Published var progress: [String: ProgressRecord] = [:]
    @Published var history: [Work] = []

    private struct Snapshot: Codable {
        var sources: [InstalledSource]
        var favorites: [Work]
        var progress: [String: ProgressRecord]
        var history: [Work]
    }

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("library.json")
    }

    init() { load() }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        sources = snap.sources
        favorites = snap.favorites
        progress = snap.progress
        history = snap.history
    }

    func save() {
        let snap = Snapshot(sources: sources, favorites: favorites, progress: progress, history: history)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: 源

    func install(_ source: InstalledSource) {
        if let idx = sources.firstIndex(where: { $0.key == source.key }) {
            sources[idx] = source
        } else {
            sources.append(source)
        }
        save()
    }

    func removeSource(key: String) {
        sources.removeAll { $0.key == key }
        save()
    }

    func setSourceEnabled(key: String, enabled: Bool) {
        if let idx = sources.firstIndex(where: { $0.key == key }) {
            sources[idx].enabled = enabled
            save()
        }
    }

    func source(forKey key: String) -> InstalledSource? {
        sources.first { $0.key == key }
    }

    var enabledSources: [InstalledSource] { sources.filter { $0.enabled } }

    // MARK: 收藏 / 历史 / 进度

    func isFavorite(_ work: Work) -> Bool {
        favorites.contains { $0.uniqueID == work.uniqueID }
    }

    func toggleFavorite(_ work: Work) {
        if isFavorite(work) {
            favorites.removeAll { $0.uniqueID == work.uniqueID }
        } else {
            favorites.insert(work, at: 0)
        }
        save()
    }

    func recordHistory(_ work: Work, incognito: Bool) {
        guard !incognito else { return }
        history.removeAll { $0.uniqueID == work.uniqueID }
        history.insert(work, at: 0)
        if history.count > 200 { history = Array(history.prefix(200)) }
        save()
    }

    func saveProgress(_ record: ProgressRecord, incognito: Bool) {
        guard !incognito else { return }
        progress[record.workUniqueID] = record
        save()
    }

    func clearHistory() {
        history = []
        save()
    }
}
