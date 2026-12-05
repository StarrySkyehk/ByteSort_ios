import Foundation
import Photos

/// 相册中的一个媒体项，以及预先计算好的文件大小。
struct PhotoItem: Identifiable, Hashable, @unchecked Sendable {
    let asset: PHAsset
    /// 该资源在设备/iCloud 上占用的总字节数（包含原图、编辑版本、实况视频等全部资源）。
    let fileSize: Int64
    let fileName: String

    var id: String { asset.localIdentifier }
    var pixelWidth: Int { asset.pixelWidth }
    var pixelHeight: Int { asset.pixelHeight }
    var pixelCount: Int { pixelWidth * pixelHeight }
    var creationDate: Date? { asset.creationDate }
    var isVideo: Bool { asset.mediaType == .video }

    var formattedSize: String { ByteFormatter.string(fileSize) }
    var resolutionText: String { "\(pixelWidth) × \(pixelHeight)" }
    var megapixelText: String {
        String(format: "%.1f MP", Double(pixelCount) / 1_000_000)
    }
}

enum ByteFormatter {
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

enum SortKey: String, CaseIterable, Identifiable {
    case fileSize
    case resolution
    case date

    var id: Self { self }

    var title: String {
        switch self {
        case .fileSize: return "文件大小"
        case .resolution: return "分辨率"
        case .date: return "拍摄日期"
        }
    }

    var systemImage: String {
        switch self {
        case .fileSize: return "internaldrive"
        case .resolution: return "aspectratio"
        case .date: return "calendar"
        }
    }

    func orderTitle(ascending: Bool) -> String {
        switch self {
        case .fileSize, .resolution: return ascending ? "从小到大" : "从大到小"
        case .date: return ascending ? "从旧到新" : "从新到旧"
        }
    }
}

enum MediaFilter: String, CaseIterable, Identifiable {
    case photos
    case videos
    case all

    var id: Self { self }

    var title: String {
        switch self {
        case .photos: return "照片"
        case .videos: return "视频"
        case .all: return "全部"
        }
    }
}

enum SizeThreshold: Int64, CaseIterable, Identifiable {
    case any = 0
    case mb1 = 1_000_000
    case mb5 = 5_000_000
    case mb10 = 10_000_000
    case mb50 = 50_000_000
    case mb100 = 100_000_000

    var id: Self { self }

    var title: String {
        self == .any ? "不限大小" : "大于 \(ByteFormatter.string(rawValue))"
    }
}

enum LayoutMode: String, CaseIterable, Identifiable {
    case list
    case grid

    var id: Self { self }

    var title: String { self == .list ? "列表" : "网格" }
    var systemImage: String { self == .list ? "list.bullet" : "square.grid.3x3" }
}
