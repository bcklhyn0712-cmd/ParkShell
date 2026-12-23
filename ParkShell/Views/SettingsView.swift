import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: LibraryStore
    @AppStorage("blurCovers") private var blurCovers = false
    @AppStorage("incognito") private var incognito = false
    @AppStorage("appLockEnabled") private var appLockEnabled = false
    @State private var showImport = false

    var body: some View {
        NavigationStack {
            Form {
                Section("隐私") {
                    Toggle("模糊封面", isOn: $blurCovers)
                    Toggle("无痕模式（不记历史/进度）", isOn: $incognito)
                    Toggle("应用锁（启动时锁定）", isOn: $appLockEnabled)
                }

                Section("源管理") {
                    if store.sources.isEmpty {
                        Text("暂无源").foregroundColor(.secondary)
                    }
                    ForEach(store.sources) { source in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(source.name)
                                Text("\(source.kind.title) · \(source.proto.rawValue) · v\(source.version)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { source.enabled },
                                set: { store.setSourceEnabled(key: source.key, enabled: $0) }
                            ))
                            .labelsHidden()
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            store.removeSource(key: store.sources[index].key)
                        }
                    }
                    Button("导入源") { showImport = true }
                }

                Section("数据") {
                    Button("清空历史", role: .destructive) {
                        store.clearHistory()
                    }
                }

                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text("0.1.0").foregroundColor(.secondary)
                    }
                    Text("空壳框架：不内置任何站点与源，内容来自用户自行导入的源插件。只支持本子/漫画与里番/JAV/视频两类。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("设置")
            .sheet(isPresented: $showImport) {
                ImportSourceView()
            }
        }
    }
}
