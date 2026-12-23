import SwiftUI
import UniformTypeIdentifiers

struct ImportSourceView: View {
    @EnvironmentObject private var store: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var urlText = ""
    @State private var manualName = ""
    @State private var manualType = "comic"
    @State private var manualDomains = ""
    @State private var message: String?
    @State private var isError = false
    @State private var showFileImporter = false
    @State private var fetching = false

    var body: some View {
        NavigationStack {
            Form {
                Section("粘贴源代码 / 插件包") {
                    TextEditor(text: $text)
                        .frame(minHeight: 140)
                        .font(.system(.caption, design: .monospaced))
                    Button("从文件导入") { showFileImporter = true }
                }

                Section("或从 URL 获取") {
                    TextField("https://…/source.js", text: $urlText)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                    Button(fetching ? "获取中…" : "获取并填入") {
                        Task { await fetchURL() }
                    }
                    .disabled(fetching || urlText.isEmpty)
                }

                Section("idj1 裸 JS 需手动填写（Park 源与插件包不用）") {
                    TextField("源名称", text: $manualName)
                    Picker("类型", selection: $manualType) {
                        Text("漫画 comic").tag("comic")
                        Text("视频 video").tag("video")
                        Text("短剧 shortdrama").tag("shortdrama")
                    }
                    TextField("域名白名单，逗号分隔", text: $manualDomains)
                        .autocapitalization(.none)
                }

                if let message = message {
                    Section {
                        Text(message)
                            .foregroundColor(isError ? .red : .green)
                    }
                }

                Section {
                    Button("导入") { importSource() }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } footer: {
                    Text("只接受本子/漫画与里番/JAV/视频两类源，其余分类会被拒绝。导入前请确认源代码来源可信。")
                }
            }
            .navigationTitle("导入源")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .fileImporter(isPresented: $showFileImporter,
                          allowedContentTypes: [.text, .json, .data]) { result in
                switch result {
                case .success(let url):
                    if url.startAccessingSecurityScopedResource() {
                        defer { url.stopAccessingSecurityScopedResource() }
                        if let content = try? String(contentsOf: url, encoding: .utf8) {
                            text = content
                        } else {
                            show("文件读取失败", error: true)
                        }
                    }
                case .failure(let error):
                    show(error.localizedDescription, error: true)
                }
            }
        }
    }

    private func show(_ text: String, error: Bool) {
        message = text
        isError = error
    }

    private func fetchURL() async {
        guard let url = URL(string: urlText.trimmingCharacters(in: .whitespaces)) else {
            show("URL 无效", error: true)
            return
        }
        fetching = true
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            text = String(decoding: data, as: UTF8.self)
            show("已获取，点「导入」完成安装", error: false)
        } catch {
            show("获取失败：\(error.localizedDescription)", error: true)
        }
        fetching = false
    }

    private func importSource() {
        do {
            let parsed = try SourceImporter.parse(text: text,
                                                  manualName: manualName,
                                                  manualType: manualType,
                                                  manualDomains: manualDomains)
            store.install(parsed.source)
            show("已导入：\(parsed.source.name)（\(parsed.source.kind.title)）", error: false)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                dismiss()
            }
        } catch {
            show(error.localizedDescription, error: true)
        }
    }
}
