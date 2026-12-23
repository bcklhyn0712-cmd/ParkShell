import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: LibraryStore
    @State private var showImport = false

    var body: some View {
        NavigationStack {
            Group {
                if store.enabledSources.isEmpty {
                    VStack(spacing: 16) {
                        EmptyStateView(title: "还没有源",
                                       message: "空壳不内置任何站点。导入漫画或视频源后，对应板块会出现在这里。")
                        Button("导入源") { showImport = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach([WorkKind.comic, WorkKind.video], id: \.self) { kind in
                            let sources = store.enabledSources.filter { $0.kind == kind }
                            if !sources.isEmpty {
                                Section(kind.title) {
                                    ForEach(sources) { source in
                                        NavigationLink {
                                            SourceBrowseView(source: source)
                                        } label: {
                                            HStack {
                                                Image(systemName: kind == .comic ? "book" : "play.rectangle")
                                                VStack(alignment: .leading) {
                                                    Text(source.name)
                                                    Text("\(source.proto.rawValue) · v\(source.version)")
                                                        .font(.caption)
                                                        .foregroundColor(.secondary)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("空壳")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showImport = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showImport) {
                ImportSourceView()
            }
        }
    }
}

struct LibraryView: View {
    @EnvironmentObject private var store: LibraryStore

    var body: some View {
        NavigationStack {
            List {
                Section("收藏") {
                    if store.favorites.isEmpty {
                        Text("暂无收藏").foregroundColor(.secondary)
                    }
                    ForEach(store.favorites, id: \.uniqueID) { work in
                        workRow(work)
                    }
                }
                Section("历史") {
                    if store.history.isEmpty {
                        Text("暂无历史").foregroundColor(.secondary)
                    }
                    ForEach(store.history, id: \.uniqueID) { work in
                        workRow(work)
                    }
                }
            }
            .navigationTitle("书架")
        }
    }

    @ViewBuilder
    private func workRow(_ work: Work) -> some View {
        if let source = store.source(forKey: work.sourceKey) {
            NavigationLink {
                WorkDetailView(source: source, work: work)
            } label: {
                HStack(spacing: 12) {
                    CoverImage(urlString: work.cover)
                        .frame(width: 44, height: 58)
                        .cornerRadius(6)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(work.title).lineLimit(2)
                        if let record = store.progress[work.uniqueID] {
                            Text("看到：\(record.chapterTitle)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        } else {
            HStack {
                Text(work.title).foregroundColor(.secondary)
                Spacer()
                Text("源已卸载").font(.caption).foregroundColor(.secondary)
            }
        }
    }
}
