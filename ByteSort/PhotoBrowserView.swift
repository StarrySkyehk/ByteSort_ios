import Photos
import SwiftUI

struct PhotoBrowserView: View {
    @EnvironmentObject private var library: PhotoLibraryViewModel
    @AppStorage("layoutMode") private var layoutMode: LayoutMode = .list

    @State private var isSelecting = false
    @State private var selection = Set<String>()
    @State private var showDeleteConfirm = false

    private let gridColumns = [GridItem(.adaptive(minimum: 105), spacing: 2)]

    var body: some View {
        let items = library.displayedItems
        let maxSize = items.map(\.fileSize).max() ?? 1

        ScrollView {
            VStack(spacing: 0) {
                SummaryHeader(items: items)
                    .padding(.horizontal)
                    .padding(.bottom, 8)

                if items.isEmpty && !library.isLoading {
                    emptyState
                } else if layoutMode == .list {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            cell(for: item) {
                                PhotoRow(
                                    item: item,
                                    rank: index + 1,
                                    maxSize: maxSize,
                                    isSelecting: isSelecting,
                                    isSelected: selection.contains(item.id)
                                )
                            }
                            Divider().padding(.leading, isSelecting ? 120 : 88)
                        }
                    }
                } else {
                    LazyVGrid(columns: gridColumns, spacing: 2) {
                        ForEach(items) { item in
                            cell(for: item) {
                                PhotoGridCell(
                                    item: item,
                                    isSelecting: isSelecting,
                                    isSelected: selection.contains(item.id)
                                )
                            }
                        }
                    }
                }
            }
            .padding(.bottom, isSelecting ? 80 : 0)
        }
        .refreshable { await library.reload() }
        .navigationTitle("ByteSort")
        .navigationDestination(for: PhotoItem.self) { item in
            PhotoDetailView(item: item)
        }
        .toolbar { toolbarContent(items: items) }
        .safeAreaInset(edge: .bottom) {
            if isSelecting { selectionBar(items: items) }
        }
        .confirmationDialog(
            "删除 \(selection.count) 项？",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) { deleteSelected() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后可在“照片 > 最近删除”中恢复（30 天内）。")
        }
        .alert(
            "操作失败",
            isPresented: Binding(
                get: { library.errorMessage != nil },
                set: { if !$0 { library.errorMessage = nil } }
            )
        ) {
            Button("好", role: .cancel) {}
        } message: {
            Text(library.errorMessage ?? "")
        }
        .onChange(of: library.filter) { _ in selection.removeAll() }
    }

    // MARK: - Cells

    @ViewBuilder
    private func cell<Content: View>(for item: PhotoItem, @ViewBuilder content: () -> Content) -> some View {
        if isSelecting {
            Button {
                toggle(item)
            } label: {
                content()
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: item) {
                content()
            }
            .buttonStyle(.plain)
        }
    }

    private func toggle(_ item: PhotoItem) {
        if selection.contains(item.id) {
            selection.remove(item.id)
        } else {
            selection.insert(item.id)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(library.items.isEmpty ? "相册中没有内容" : "没有符合筛选条件的内容")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private func toolbarContent(items: [PhotoItem]) -> some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Menu {
                Picker("排序方式", selection: $library.sortKey) {
                    ForEach(SortKey.allCases) { key in
                        Label(key.title, systemImage: key.systemImage).tag(key)
                    }
                }
                Picker("顺序", selection: $library.ascending) {
                    Label(library.sortKey.orderTitle(ascending: false), systemImage: "arrow.down")
                        .tag(false)
                    Label(library.sortKey.orderTitle(ascending: true), systemImage: "arrow.up")
                        .tag(true)
                }
                Menu {
                    Picker("大小筛选", selection: $library.minimumSize) {
                        ForEach(SizeThreshold.allCases) { threshold in
                            Text(threshold.title).tag(threshold)
                        }
                    }
                } label: {
                    Label("大小筛选：\(library.minimumSize.title)", systemImage: "line.3.horizontal.decrease.circle")
                }
                Picker("布局", selection: $layoutMode) {
                    ForEach(LayoutMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.systemImage).tag(mode)
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down.circle")
            }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button(isSelecting ? "完成" : "选择") {
                withAnimation {
                    isSelecting.toggle()
                    if !isSelecting { selection.removeAll() }
                }
            }
            .disabled(items.isEmpty && !isSelecting)
        }
    }

    // MARK: - Selection bar

    private func selectionBar(items: [PhotoItem]) -> some View {
        let selectedItems = items.filter { selection.contains($0.id) }
        let selectedSize = selectedItems.reduce(Int64(0)) { $0 + $1.fileSize }
        let allSelected = !items.isEmpty && selectedItems.count == items.count

        return HStack(spacing: 12) {
            Button(allSelected ? "取消全选" : "全选") {
                if allSelected {
                    selection.removeAll()
                } else {
                    selection = Set(items.map(\.id))
                }
            }
            Spacer()
            VStack(spacing: 2) {
                Text("已选 \(selectedItems.count) 项")
                    .font(.subheadline.bold())
                Text(ByteFormatter.string(selectedSize))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("删除", systemImage: "trash")
            }
            .disabled(selectedItems.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func deleteSelected() {
        let toDelete = library.items.filter { selection.contains($0.id) }
        Task {
            if await library.delete(toDelete) {
                selection.removeAll()
                isSelecting = false
            }
        }
    }
}

// MARK: - Summary header

struct SummaryHeader: View {
    @EnvironmentObject private var library: PhotoLibraryViewModel
    let items: [PhotoItem]

    var body: some View {
        let totalSize = items.reduce(Int64(0)) { $0 + $1.fileSize }

        VStack(alignment: .leading, spacing: 12) {
            Picker("类型", selection: $library.filter) {
                ForEach(MediaFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ByteFormatter.string(totalSize))
                        .font(.title.bold().monospacedDigit())
                    Text("共 \(items.count) 项 · 按\(library.sortKey.title)\(library.sortKey.orderTitle(ascending: library.ascending))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if library.minimumSize != .any {
                    Text(library.minimumSize.title)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                }
            }

            if library.isLoading {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: library.progress)
                    Text("正在计算文件大小… \(Int(library.progress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if library.isLimited {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("当前仅允许访问部分照片")
                        .font(.footnote)
                    Spacer()
                    Button("更改") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.footnote)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.12)))
            }
        }
        .padding(.top, 8)
    }
}

// MARK: - Rows & cells

struct PhotoRow: View {
    let item: PhotoItem
    let rank: Int
    let maxSize: Int64
    let isSelecting: Bool
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            if isSelecting {
                SelectionMark(isSelected: isSelected)
                    .font(.title2)
            }

            ThumbnailView(asset: item.asset)
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.formattedSize)
                        .font(.headline.monospacedDigit())
                    Spacer()
                    Text("#\(rank)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Text(item.fileName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(detailText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                SizeBar(fraction: Double(item.fileSize) / Double(max(maxSize, 1)))
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .background(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
    }

    private var detailText: String {
        var parts = [item.resolutionText]
        if item.isVideo {
            parts.append(DurationFormatter.string(item.asset.duration))
        }
        if let date = item.creationDate {
            parts.append(date.formatted(date: .abbreviated, time: .omitted))
        }
        return parts.joined(separator: " · ")
    }
}

struct SizeBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(.systemFill))
                Capsule()
                    .fill(color)
                    .frame(width: max(4, proxy.size.width * min(max(fraction, 0), 1)))
            }
        }
        .frame(height: 4)
    }

    private var color: Color {
        switch fraction {
        case 0.66...: return .red
        case 0.33..<0.66: return .orange
        default: return .green
        }
    }
}

struct PhotoGridCell: View {
    let item: PhotoItem
    let isSelecting: Bool
    let isSelected: Bool

    var body: some View {
        ThumbnailView(asset: item.asset, targetPixels: 300)
            .aspectRatio(1, contentMode: .fit)
            .overlay(alignment: .bottomLeading) {
                Text(item.formattedSize)
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.black.opacity(0.55)))
                    .padding(4)
            }
            .overlay(alignment: .topTrailing) {
                if isSelecting {
                    SelectionMark(isSelected: isSelected)
                        .font(.title3)
                        .background(Circle().fill(.white.opacity(isSelected ? 1 : 0.6)))
                        .padding(5)
                }
            }
            .overlay {
                if isSelected {
                    Rectangle().stroke(Color.accentColor, lineWidth: 3)
                }
            }
            .contentShape(Rectangle())
    }
}

struct SelectionMark: View {
    let isSelected: Bool

    var body: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
    }
}

struct ThumbnailView: View {
    let asset: PHAsset
    var targetPixels: CGFloat = 200

    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(Color(.secondarySystemBackground))
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .overlay(alignment: .topLeading) {
                if asset.mediaType == .video {
                    Image(systemName: "video.fill")
                        .font(.caption2)
                        .foregroundStyle(.white)
                        .shadow(radius: 2)
                        .padding(4)
                }
            }
            .clipped()
            .task(id: asset.localIdentifier) {
                image = await ImageLoader.shared.image(
                    for: asset,
                    targetSize: CGSize(width: targetPixels, height: targetPixels)
                )
            }
    }
}

enum DurationFormatter {
    static func string(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%d:%02d", m, s)
    }
}
