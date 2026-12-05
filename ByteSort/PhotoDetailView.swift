import AVKit
import Photos
import SwiftUI

struct PhotoDetailView: View {
    @EnvironmentObject private var library: PhotoLibraryViewModel
    @Environment(\.dismiss) private var dismiss

    let item: PhotoItem

    @State private var image: UIImage?
    @State private var player: AVPlayer?
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                media
                    .frame(maxWidth: .infinity)
                    .frame(height: 420)
                    .background(Color(.secondarySystemBackground))

                VStack(spacing: 0) {
                    InfoRow(title: "文件名", value: item.fileName)
                    InfoRow(title: "占用空间", value: "\(item.formattedSize)（\(item.fileSize.formatted()) 字节）")
                    InfoRow(title: "分辨率", value: "\(item.resolutionText) · \(item.megapixelText)")
                    InfoRow(title: "类型", value: item.isVideo ? "视频" : "照片")
                    if item.isVideo {
                        InfoRow(title: "时长", value: DurationFormatter.string(item.asset.duration))
                    }
                    if let date = item.creationDate {
                        InfoRow(title: "拍摄时间", value: date.formatted(date: .long, time: .shortened))
                    }
                    if item.asset.isFavorite {
                        InfoRow(title: "收藏", value: "❤️ 已收藏")
                    }
                }
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
                .padding(.horizontal)
            }
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(item.formattedSize)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Image(systemName: "trash")
                }
            }
        }
        .confirmationDialog("删除此项目？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除（释放 \(item.formattedSize)）", role: .destructive) {
                Task {
                    if await library.delete([item]) {
                        dismiss()
                    }
                }
            }
            Button("取消", role: .cancel) {}
        }
        .task(id: item.id) {
            await loadMedia()
        }
        .onDisappear {
            player?.pause()
        }
    }

    @ViewBuilder
    private var media: some View {
        if let player {
            VideoPlayer(player: player)
        } else if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            ProgressView()
        }
    }

    private func loadMedia() async {
        let scale = UIScreen.main.scale
        let side = min(2048, max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) * scale)
        image = await ImageLoader.shared.image(
            for: item.asset,
            targetSize: CGSize(width: side, height: side),
            contentMode: .aspectFit,
            highQuality: true
        )
        if item.isVideo, let playerItem = await ImageLoader.shared.playerItem(for: item.asset) {
            player = AVPlayer(playerItem: playerItem)
        }
    }
}

private struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            Divider().padding(.leading, 16)
        }
    }
}
