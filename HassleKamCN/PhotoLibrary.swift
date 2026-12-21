import UIKit
import Photos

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

    static func save(image: UIImage, rawData: Data?, completion: @escaping (Result<Void, Error>) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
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

            var assetPlaceholder: PHObjectPlaceholder?
            let existing = fetchAlbum()

            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: jpeg, options: nil)
                if let r = rawURL {
                    req.addResource(with: .photo, fileURL: r, options: nil)
                }
                assetPlaceholder = req.placeholderForCreatedAsset
                if existing == nil {
                    let c = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
                    _ = c.placeholderForCreatedAssetCollection
                }
            }, completionHandler: { success, error in
                if let error = error {
                    DispatchQueue.main.async { completion(.failure(error)) }
                    return
                }
                guard success else {
                    DispatchQueue.main.async { completion(.failure(PhotoError.saveFailed)) }
                    return
                }
                if let placeholder = assetPlaceholder, let album = fetchAlbum() {
                    PHPhotoLibrary.shared().performChanges({
                        if let change = PHAssetCollectionChangeRequest(for: album) {
                            let assets = PHAsset.fetchAssets(withLocalIdentifiers: [placeholder.localIdentifier], options: nil)
                            change.addAssets(assets)
                        }
                    }, completionHandler: { _, _ in
                        DispatchQueue.main.async { completion(.success(())) }
                    })
                } else {
                    DispatchQueue.main.async { completion(.success(())) }
                }
            })
        }
    }

    static func saveMovie(url: URL, completion: @escaping (Result<Void, Error>) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(.failure(PhotoError.denied)) }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .video, fileURL: url, options: nil)
            }, completionHandler: { success, error in
                DispatchQueue.main.async {
                    if let error = error {
                        completion(.failure(error))
                    } else {
                        completion(.success(()))
                    }
                }
            })
        }
    }
}

// MARK: - 应用内相册（Documents/HassleKamCN 缩略图缓存）

enum LocalGallery {

    static var directory: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("HassleKamCN", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func save(image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.9) else { return }
        let url = directory.appendingPathComponent("HKCN_\(Int(Date().timeIntervalSince1970 * 1000)).jpg")
        try? data.write(to: url)
    }

    /// 返回按时间倒序排列的最近图片
    static func loadRecent(limit: Int = 24) -> [UIImage] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey]) else {
            return []
        }
        let sorted = files.filter { $0.pathExtension.lowercased() == "jpg" }.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast
            let db = (try? b.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast
            return da > db
        }
        return sorted.prefix(limit).compactMap { UIImage(contentsOfFile: $0.path) }
    }
}