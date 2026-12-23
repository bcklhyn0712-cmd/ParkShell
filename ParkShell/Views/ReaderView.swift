import SwiftUI

struct ReaderView: View {
    let source: InstalledSource
    let work: Work
    let chapter: Chapter

    @EnvironmentObject private var store: LibraryStore
    @AppStorage("incognito") private var incognito = false
    @State private var pages: [PageImage] = []
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var pagedMode = false
    @State private var currentPage = 0

    var body: some View {
        Group {
            if loading {
                ProgressView("加载中…")
            } else if let errorMessage = errorMessage {
                ErrorStateView(message: errorMessage) {
                    Task { await load() }
                }
            } else if pages.isEmpty {
                EmptyStateView(title: "暂无图片", message: "该章节没有返回图片。")
            } else if pagedMode {
                TabView(selection: $currentPage) {
                    ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                        pageImage(page)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .onChange(of: currentPage) { _ in saveProgress() }
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                            pageImage(page)
                                .onAppear {
                                    currentPage = index
                                    saveProgress()
                                }
                        }
                    }
                }
            }
        }
        .navigationTitle(chapter.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(pagedMode ? "条漫" : "分页") {
                    pagedMode.toggle()
                }
            }
        }
        .task { await load() }
    }

    @ViewBuilder
    private func pageImage(_ page: PageImage) -> some View {
        if let url = URL(string: page.url) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                case .failure:
                    VStack(spacing: 8) {
                        Image(systemName: "photo").foregroundColor(.secondary)
                        Text("图片加载失败").font(.caption).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                default:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                }
            }
        }
    }

    private func load() async {
        loading = true
        errorMessage = nil
        do {
            pages = try await SourceEngine.pages(source: source, workID: work.id, chapterID: chapter.id)
            if let record = store.progress[work.uniqueID], record.chapterID == chapter.id {
                currentPage = min(record.page, max(pages.count - 1, 0))
            }
            saveProgress()
        } catch {
            errorMessage = error.localizedDescription
        }
        loading = false
    }

    private func saveProgress() {
        store.saveProgress(
            ProgressRecord(workUniqueID: work.uniqueID,
                           chapterID: chapter.id,
                           chapterTitle: chapter.title,
                           page: currentPage,
                           seconds: 0,
                           updatedAt: Date()),
            incognito: incognito
        )
    }
}
