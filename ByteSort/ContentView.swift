import Photos
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var library: PhotoLibraryViewModel

    var body: some View {
        NavigationStack {
            Group {
                switch library.authorizationStatus {
                case .authorized, .limited:
                    PhotoBrowserView()
                case .notDetermined:
                    PermissionView()
                default:
                    DeniedView()
                }
            }
        }
        .task {
            await library.requestAccessAndLoad()
        }
    }
}

struct PermissionView: View {
    @EnvironmentObject private var library: PhotoLibraryViewModel

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "photo.stack")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
            Text("按大小整理你的相册")
                .font(.title2.bold())
            Text("ByteSort 会读取相册中每张照片和视频的实际占用空间，并按大小排序，帮你快速找到最占空间的内容。所有处理均在本机完成。")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            Button {
                Task { await library.requestAccessAndLoad() }
            } label: {
                Text("允许访问相册")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 40)
        }
        .padding()
        .navigationTitle("ByteSort")
    }
}

struct DeniedView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.shield")
                .font(.system(size: 64))
                .foregroundStyle(.orange)
            Text("无法访问相册")
                .font(.title2.bold())
            Text("请前往“设置 > ByteSort > 照片”，选择“所有照片”后返回本应用。")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            Button("打开设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .navigationTitle("ByteSort")
    }
}
