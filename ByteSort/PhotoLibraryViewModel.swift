import Photos
import SwiftUI

@MainActor
final class PhotoLibraryViewModel: ObservableObject {
    @Published private(set) var authorizationStatus: PHAuthorizationStatus =
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published private(set) var items: [PhotoItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var progress: Double = 0
    @Published var errorMessage: String?

    @Published var sortKey: SortKey = .fileSize {
        didSet { if oldValue != sortKey { applySort() } }
    }
    @Published var ascending = false {
        didSet { if oldValue != ascending { applySort() } }
    }
    @Published var filter: MediaFilter = .photos {
        didSet { if oldValue != filter { Task { await reload() } } }
    }
    @Published var minimumSize: SizeThreshold = .any

    private var loadGeneration = 0

    var hasAccess: Bool {
        authorizationStatus == .authorized || authorizationStatus == .limited
    }

    var isLimited: Bool { authorizationStatus == .limited }

    /// 应用大小筛选后要显示的列表（已排序）。
    var displayedItems: [PhotoItem] {
        guard minimumSize != .any else { return items }
        let threshold = minimumSize.rawValue
        return items.filter { $0.fileSize > threshold }
    }

    // MARK: - Authorization

    func requestAccessAndLoad() async {
        var status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .notDetermined {
            status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        }
        authorizationStatus = status
        if hasAccess && items.isEmpty && !isLoading {
            await reload()
        }
    }

    // MARK: - Loading

    func reload() async {
        guard hasAccess else { return }
        loadGeneration += 1
        let generation = loadGeneration
        let filter = self.filter
        isLoading = true
        progress = 0

        let loaded = await Task.detached(priority: .userInitiated) { [weak self] in
            PhotoLibraryViewModel.fetchItems(filter: filter) { value in
                Task { @MainActor in
                    guard let self, self.loadGeneration == generation else { return }
                    self.progress = value
                }
            }
        }.value

        guard generation == loadGeneration else { return }
        items = sorted(loaded)
        progress = 1
        isLoading = false
    }

    nonisolated static func fetchItems(
        filter: MediaFilter,
        progress: (Double) -> Void
    ) -> [PhotoItem] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]

        let result: PHFetchResult<PHAsset>
        switch filter {
        case .photos: result = PHAsset.fetchAssets(with: .image, options: options)
        case .videos: result = PHAsset.fetchAssets(with: .video, options: options)
        case .all: result = PHAsset.fetchAssets(with: options)
        }

        let total = result.count
        guard total > 0 else { return [] }

        var items: [PhotoItem] = []
        items.reserveCapacity(total)
        let step = max(1, total / 100)

        for index in 0..<total {
            let asset = result.object(at: index)
            let resources = PHAssetResource.assetResources(for: asset)

            var size: Int64 = 0
            for resource in resources {
                if let number = resource.value(forKey: "fileSize") as? NSNumber {
                    size += number.int64Value
                }
            }

            let primary = resources.first {
                $0.type == .photo || $0.type == .video
            } ?? resources.first

            items.append(PhotoItem(
                asset: asset,
                fileSize: size,
                fileName: primary?.originalFilename ?? "未知文件"
            ))

            if index % step == 0 || index == total - 1 {
                progress(Double(index + 1) / Double(total))
            }
        }
        return items
    }

    // MARK: - Sorting

    private func applySort() {
        items = sorted(items)
    }

    private func sorted(_ list: [PhotoItem]) -> [PhotoItem] {
        let asc = ascending
        switch sortKey {
        case .fileSize:
            return list.sorted { asc ? $0.fileSize < $1.fileSize : $0.fileSize > $1.fileSize }
        case .resolution:
            return list.sorted { asc ? $0.pixelCount < $1.pixelCount : $0.pixelCount > $1.pixelCount }
        case .date:
            return list.sorted {
                let a = $0.creationDate ?? .distantPast
                let b = $1.creationDate ?? .distantPast
                return asc ? a < b : a > b
            }
        }
    }

    // MARK: - Deleting

    /// 删除指定项目。系统会弹出确认框，删除的内容会进入“最近删除”。
    @discardableResult
    func delete(_ toDelete: [PhotoItem]) async -> Bool {
        guard !toDelete.isEmpty else { return false }
        let assets = toDelete.map(\.asset)
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }
            let ids = Set(toDelete.map(\.id))
            items.removeAll { ids.contains($0.id) }
            return true
        } catch {
            let nsError = error as NSError
            // 3072 = PHPhotosError.userCancelled，用户在系统弹框中点了取消
            if nsError.code != 3072 {
                errorMessage = error.localizedDescription
            }
            return false
        }
    }
}
