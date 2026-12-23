import SwiftUI

struct CoverImage: View {
    let urlString: String?
    @AppStorage("blurCovers") private var blurCovers = false
    @State private var revealed = false

    var body: some View {
        ZStack {
            Color.secondary.opacity(0.15)
            if let urlString = urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .failure:
                        Image(systemName: "photo").foregroundColor(.secondary)
                    default:
                        ProgressView()
                    }
                }
            } else {
                Image(systemName: "photo").foregroundColor(.secondary)
            }
        }
        .clipped()
        .blur(radius: blurCovers && !revealed ? 18 : 0)
        .onTapGesture {
            if blurCovers { revealed.toggle() }
        }
    }
}

struct WorkCard: View {
    let work: Work

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CoverImage(urlString: work.cover)
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .cornerRadius(10)
            Text(work.title)
                .font(.subheadline)
                .lineLimit(2)
            if let author = work.author, !author.isEmpty {
                Text(author)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

struct ErrorStateView: View {
    let message: String
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            if let retry = retry {
                Button("重试", action: retry)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }
}

struct EmptyStateView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}
