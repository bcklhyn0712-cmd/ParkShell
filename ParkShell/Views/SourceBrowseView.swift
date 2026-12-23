import SwiftUI

struct SourceBrowseView: View {
    let source: InstalledSource

    @State private var feeds: [Feed] = []
    @State private var selectedFeedID: String = ""
    @State private var items: [Work] = []
    @State private var page = 1
    @State private var hasMore = false
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var keyword = ""
    @State private var searching = false

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !feeds.isEmpty && !searching {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(feeds) { feed in
                                Button(feed.name) {
                                    selectedFeedID = feed.id
                                    Task { await reload() }
                                }
                                .buttonStyle(.bordered)
                                .tint(feed.id == selectedFeedID ? .accentColor : .secondary)
                            }
                        }
                        .padding(.horizontal)
                    }
                }

                if let errorMessage = errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await reload() }
                    }
                } else if items.isEmpty && !loading {
                    EmptyStateView(title: "暂无内容", message: "该板块没有返回作品。")
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(items, id: \.uniqueID) { work in
                            NavigationLink {
                                WorkDetailView(source: source, work: work)
                            } label: {
                                WorkCard(work: work)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }

                if loading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .padding()
                } else if hasMore {
                    Button("加载更多") {
                        Task { await loadMore() }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                }
            }
            .padding(.vertical)
        }
        .navigationTitle(source.name)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $keyword, prompt: "搜索作品")
        .onSubmit(of: .search) {
            searching = !keyword.trimmingCharacters(in: .whitespaces).isEmpty
            Task { await reload() }
        }
        .onChange(of: keyword) { newValue in
            if newValue.isEmpty && searching {
                searching = false
                Task { await reload() }
            }
        }
        .task {
            await loadFeeds()
            await reload()
        }
    }

    private func loadFeeds() async {
        do {
            feeds = try await SourceEngine.feeds(source: source)
            if selectedFeedID.isEmpty {
                selectedFeedID = feeds.first?.id ?? ""
            }
        } catch {
            feeds = []
        }
    }

    private func reload() async {
        page = 1
        items = []
        await fetch(page: 1, append: false)
    }

    private func loadMore() async {
        await fetch(page: page + 1, append: true)
    }

    private func fetch(page targetPage: Int, append: Bool) async {
        loading = true
        errorMessage = nil
        do {
            let result: ListResult
            if searching {
                result = try await SourceEngine.search(source: source, keyword: keyword, page: targetPage)
            } else {
                result = try await SourceEngine.list(source: source, feedID: selectedFeedID, page: targetPage)
            }
            page = targetPage
            hasMore = result.hasMore
            if append {
                let existing = Set(items.map { $0.uniqueID })
                items += result.items.filter { !existing.contains($0.uniqueID) }
            } else {
                items = result.items
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        loading = false
    }
}
