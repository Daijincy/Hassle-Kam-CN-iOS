import UIKit
import Photos
import ImageIO

enum PhotoError: LocalizedError {
    case denied
    case noData
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .denied: return "需要相册权限才能保存照片，请在系统设置中允许访问"
        case .noData: return "无法生成照片数据"
        case .saveFailed: return "无法保存到相册"
        }
    }
}

// MARK: - 系统相册保存（自动归入 “Hassle Kam CN” 相簿）

enum PhotoSaver {

    static let albumName = "Hassle Kam CN"

    private static func fetchAlbum() -> PHAssetCollection? {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "title = %@", albumName)
        let result = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: options)
        return result.firstObject
    }

    /// 保存一张成片（JPEG），若带 RAW 数据则作为同一张照片的 alternatePhoto（.dng）写入。
    /// 注意：Photos 框架不允许同一个 PHAssetCreationRequest 里放两个 `.photo` 资源，
    /// RAW 必须用 `.alternatePhoto`，并且要在**同一次** performChanges 里直接挂进相簿。
    static func save(image: UIImage, rawData: Data?, completion: @escaping (Result<Void, Error>) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(.failure(PhotoError.denied)) }
                return
            }
            guard let jpeg = image.jpegData(compressionQuality: 0.95) else {
                DispatchQueue.main.async { completion(.failure(PhotoError.noData)) }
                return
            }
            var rawURL: URL?
            if let raw = rawData, !raw.isEmpty {
                let u = FileManager.default.temporaryDirectory.appendingPathComponent("HKCN_\(UUID().uuidString).dng")
                if (try? raw.write(to: u)) != nil {
                    rawURL = u
                }
            }

            let existing = fetchAlbum()
            var assetPlaceholder: PHObjectPlaceholder?
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: jpeg, options: nil)
                if let r = rawURL {
                    let opts = PHAssetResourceCreationOptions()
                    opts.uniformTypeIdentifier = "com.adobe.dng"
                    req.addResource(with: .alternatePhoto, fileURL: r, options: opts)
                }
                let ph = req.placeholderForCreatedAsset
                assetPlaceholder = ph
                if let ph = ph {
                    if let album = existing, let change = PHAssetCollectionChangeRequest(for: album) {
                        change.addAssets([ph] as NSArray)
                    } else {
                        let created = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
                        created.addAssets([ph] as NSArray)
                    }
                }
            }, completionHandler: { success, error in
                if let rawURL {
                    try? FileManager.default.removeItem(at: rawURL)
                }
                DispatchQueue.main.async {
                    if let error = error {
                        completion(.failure(error))
                    } else if success {
                        completion(.success(()))
                    } else {
                        completion(.failure(PhotoError.saveFailed))
                    }
                }
            })
        }
    }

    /// 保存 3 秒动态短片；保存结束后清理临时 .mov 文件
    static func saveMovie(url: URL, completion: @escaping (Result<Void, Error>) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(.failure(PhotoError.denied)) }
                return
            }
            let existing = fetchAlbum()
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                let opts = PHAssetResourceCreationOptions()
                opts.shouldMoveFile = false
                req.addResource(with: .video, fileURL: url, options: opts)
                if let ph = req.placeholderForCreatedAsset {
                    if let album = existing, let change = PHAssetCollectionChangeRequest(for: album) {
                        change.addAssets([ph] as NSArray)
                    } else {
                        let created = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
                        created.addAssets([ph] as NSArray)
                    }
                }
            }, completionHandler: { success, error in
                try? FileManager.default.removeItem(at: url)
                DispatchQueue.main.async {
                    if let error = error {
                        completion(.failure(error))
                    } else if success {
                        completion(.success(()))
                    } else {
                        completion(.failure(PhotoError.saveFailed))
                    }
                }
            })
        }
    }
}

// MARK: - 应用内相册（Documents/HassleKamCN 成片 + 降采样缩略图）

enum LocalGallery {

    static var directory: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("HassleKamCN", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    /// 应用内相册最多保留的成片张数，超出后自动删除最旧的（只删本应用写入的 HKCN_*.jpg）
    static let maxKeptFiles = 60

    @discardableResult
    static func save(image: UIImage) -> URL? {
        guard let data = image.jpegData(compressionQuality: 0.92) else { return nil }
        let name = "HKCN_\(Int(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString.prefix(6)).jpg"
        let url = directory.appendingPathComponent(name)
        do {
            try data.write(to: url)
            prune()
            return url
        } catch {
            return nil
        }
    }

    /// 清理超出上限的旧成片（按修改时间保留最新 maxCount 张）
    static func prune(maxCount: Int = maxKeptFiles) {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .creationDateKey]
        guard let files = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys)) else { return }
        let jpgs = files.filter { $0.lastPathComponent.hasPrefix("HKCN_") && $0.pathExtension.lowercased() == "jpg" }
        guard jpgs.count > maxCount else { return }
        let sorted = jpgs.sorted { a, b in
            let va = try? a.resourceValues(forKeys: keys)
            let vb = try? b.resourceValues(forKeys: keys)
            let da = va?.contentModificationDate ?? va?.creationDate ?? Date.distantPast
            let db = vb?.contentModificationDate ?? vb?.creationDate ?? Date.distantPast
            return da > db
        }
        for url in sorted.dropFirst(maxCount) {
            try? fm.removeItem(at: url)
        }
    }

    /// 成片文件 URL，按时间倒序（最新在前）
    static func recentURLs(limit: Int = 24) -> [URL] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey]) else {
            return []
        }
        let sorted = files.filter { $0.pathExtension.lowercased() == "jpg" }.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast
            let db = (try? b.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast
            return da > db
        }
        return Array(sorted.prefix(limit))
    }

    /// 用 ImageIO 生成降采样缩略图，避免把 1200 万像素原图整张解码进内存
    static func downsample(url: URL, maxPixel: CGFloat) -> UIImage? {
        let opts: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, opts as CFDictionary) else { return nil }
        let thumbOpts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOpts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// 相册网格用的缩略图列表（与 recentURLs 顺序一致）
    static func loadRecent(limit: Int = 24) -> [UIImage] {
        recentURLs(limit: limit).compactMap { downsample(url: $0, maxPixel: 480) }
    }

    /// 原尺寸成片（用于全屏查看）
    static func loadFull(url: URL) -> UIImage? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
}