import SwiftUI

struct WorkDetailView: View {
    let source: InstalledSource
    let work: Work

    @EnvironmentObject private var store: LibraryStore
    @AppStorage("incognito") private var incognito = false
    @State private var detail: WorkDetail?
    @State private var loading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    CoverImage(urlString: detail?.work.cover ?? work.cover)
                        .frame(width: 110, height: 146)
                        .cornerRadius(10)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(detail?.work.title ?? work.title)
                            .font(.headline)
                        if let author = detail?.work.author ?? work.author, !author.isEmpty {
                            Text(author).font(.subheadline).foregroundColor(.secondary)
                        }
                        Button {
                            store.toggleFavorite(detail?.work ?? work)
                        } label: {
                            Label(store.isFavorite(work) ? "已收藏" : "收藏",
                                  systemImage: store.isFavorite(work) ? "heart.fill" : "heart")
                        }
                        .buttonStyle(.bordered)
                    }
                    Spacer()
                }

                let tags = detail?.work.tags ?? work.tags
                if !tags.isEmpty {
                    Text(tags.joined(separator: " · "))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if let summary = detail?.summary, !summary.isEmpty {
                    Text(summary).font(.subheadline)
                }

                if loading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                } else if let errorMessage = errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await load() }
                    }
                } else if let detail = detail {
                    if detail.chapters.isEmpty {
                        // 无章节时，视频直接播放、漫画直接阅读（用作品 id 作为章节 id）
                        chapterLink(chapter: Chapter(id: work.id, title: source.kind == .comic ? "开始阅读" : "播放"),
                                    detail: detail)
                    } else {
                        Text(source.kind == .comic ? "章节" : "分集")
                            .font(.headline)
                        ForEach(detail.chapters) { chapter in
                            chapterLink(chapter: chapter, detail: detail)
                            Divider()
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(work.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder
    private func chapterLink(chapter: Chapter, detail: WorkDetail) -> some View {
        NavigationLink {
            if source.kind == .comic {
                ReaderView(source: source, work: detail.work, chapter: chapter)
            } else {
                PlayerView(source: source, work: detail.work, chapter: chapter)
            }
        } label: {
            HStack {
                Text(chapter.title)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer()
                Image(systemName: source.kind == .comic ? "book" : "play.circle")
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 6)
        }
    }

    private func load() async {
        loading = true
        errorMessage = nil
        store.recordHistory(work, incognito: incognito)
        do {
            detail = try await SourceEngine.detail(source: source, work: work)
        } catch {
            errorMessage = error.localizedDescription
        }
        loading = false
    }
}
