# ByteSort（iOS）

按 **文件大小** 给相册里的照片 / 视频排序的 iOS 应用，帮你快速找到最占空间的内容并清理。

## 功能

- 📊 按 **文件大小**（默认）、**分辨率**、**拍摄日期** 排序，支持升序 / 降序
- 🖼️ 照片 / 视频 / 全部 切换；按大小筛选（>1 MB、>5 MB、>10 MB、>50 MB、>100 MB）
- 📋 列表模式（排名、大小条、分辨率、日期）与网格模式切换
- ✅ 多选 / 全选，实时显示所选内容总大小，一键删除（进入“最近删除”，30 天内可恢复）
- 🔍 详情页：大图预览、视频播放、精确字节数、分辨率、拍摄时间
- 🔒 所有计算都在本机完成，不上传任何数据

> “文件大小”统计的是该项目的全部资源（原图、编辑后的版本、实况照片的视频部分等），也就是它在相册里实际占用的空间。

要求：iOS 16 及以上，iPhone / iPad。

## 用 GitHub Actions 构建 IPA

仓库自带 [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml)，在 macOS runner 上：

1. 用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 根据 `project.yml` 生成 `ByteSort.xcodeproj`
2. `xcodebuild` 以 Release、**不签名** 的方式编译
3. 打包成 `ByteSort.ipa`

触发方式：

- push 到 `main` / 提交 PR / 在 Actions 页面手动 **Run workflow** → 在该次运行的 **Artifacts** 中下载 `ByteSort-ipa`
- 推送 `v*` 标签（如 `git tag v1.0.0 && git push origin v1.0.0`）→ IPA 会自动附加到 **Releases**

## 安装到 iPhone

CI 生成的是 **未签名** IPA（没有 Apple 开发者证书无法在云端签名），需要用以下任一工具安装，工具会用你自己的 Apple ID 重新签名：

| 工具 | 说明 |
| --- | --- |
| [Sideloadly](https://sideloadly.io/) | Windows / macOS，连接数据线，输入 Apple ID 即可安装 |
| [AltStore](https://altstore.io/) | 免费 Apple ID 签名有效期 7 天，需定期刷新 |
| [TrollStore](https://github.com/opa334/TrollStore) | 仅支持特定 iOS 版本，永久安装无需重签 |
| 爱思助手等 | 使用 Apple ID 签名后安装 |

首次打开时请在“设置 > 通用 > VPN 与设备管理”中信任开发者证书，并允许 ByteSort 访问 **所有照片**。

## 本地开发（macOS）

```bash
brew install xcodegen
xcodegen generate
open ByteSort.xcodeproj
```

## 项目结构

```
ByteSort/
├── ByteSortApp.swift            # 入口
├── ContentView.swift            # 权限路由 / 授权页
├── PhotoBrowserView.swift       # 主界面：排序列表/网格、筛选、多选删除
├── PhotoDetailView.swift        # 详情页
├── PhotoLibraryViewModel.swift  # 读取相册、计算大小、排序、删除
├── ImageLoader.swift            # 缩略图 / 大图 / 视频加载
├── Models.swift                 # 数据模型与选项枚举
└── Assets.xcassets              # 图标与主题色
project.yml                      # XcodeGen 配置
```