import SwiftUI
import AVKit

struct PlayerView: View {
    let source: InstalledSource
    let work: Work
    let chapter: Chapter

    @EnvironmentObject private var store: LibraryStore
    @AppStorage("incognito") private var incognito = false
    @State private var streams: [StreamItem] = []
    @State private var selectedStream: StreamItem?
    @State private var loading = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 16) {
            if loading {
                Spacer()
                ProgressView("解析播放地址…")
                Spacer()
            } else if let errorMessage = errorMessage {
                Spacer()
                ErrorStateView(message: errorMessage) {
                    Task { await load() }
                }
                Spacer()
            } else if let stream = selectedStream, let url = URL(string: stream.url) {
                VideoPlayerView(url: url, headers: stream.headers)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .background(Color.black)
                if streams.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(streams) { item in
                                Button(item.name ?? "线路") {
                                    selectedStream = item
                                }
                                .buttonStyle(.bordered)
                                .tint(item.id == stream.id ? .accentColor : .secondary)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                Spacer()
            } else {
                Spacer()
                EmptyStateView(title: "暂无播放地址", message: "该源没有返回可播放的流。")
                Spacer()
            }
        }
        .navigationTitle(chapter.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        loading = true
        errorMessage = nil
        do {
            streams = try await SourceEngine.streams(source: source, workID: work.id, chapterID: chapter.id)
            selectedStream = streams.first
            store.saveProgress(
                ProgressRecord(workUniqueID: work.uniqueID,
                               chapterID: chapter.id,
                               chapterTitle: chapter.title,
                               page: 0,
                               seconds: 0,
                               updatedAt: Date()),
                incognito: incognito
            )
        } catch {
            errorMessage = error.localizedDescription
        }
        loading = false
    }
}

/// AVPlayer 播放 HLS/MP4，支持自定义请求头（Referer/Cookie 等）。
struct VideoPlayerView: UIViewControllerRepresentable {
    let url: URL
    let headers: [String: String]

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let asset: AVURLAsset
        if headers.isEmpty {
            asset = AVURLAsset(url: url)
        } else {
            asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        }
        let item = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: item)
        let controller = AVPlayerViewController()
        controller.player = player
        player.play()
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        // 线路切换时由 SwiftUI 重建视图（url 变化触发 identity 变化需配合 .id 使用）
        if let current = uiViewController.player?.currentItem?.asset as? AVURLAsset,
           current.url != url {
            let asset = headers.isEmpty
                ? AVURLAsset(url: url)
                : AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
            uiViewController.player?.replaceCurrentItem(with: AVPlayerItem(asset: asset))
            uiViewController.player?.play()
        }
    }
}
