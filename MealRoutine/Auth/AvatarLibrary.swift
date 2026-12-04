import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Bytes the Photos picker hands back. HEIC, JPEG, and PNG all arrive as image data.
struct AvatarImageData: Transferable {
    var data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            AvatarImageData(data: data)
        }
    }
}

/// Square JPEG, about 512 px, kept under the server's 1 MB body limit.
enum AvatarImagePrep {
    static let edge: CGFloat = 512
    static let maxBytes = 1_048_576

    static func squareJPEG(from data: Data) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 1, image.size.height > 1 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: edge, height: edge), format: format)
        let rendered = renderer.image { _ in
            let side = min(image.size.width, image.size.height)
            let scale = edge / side
            let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let origin = CGPoint(x: (edge - drawSize.width) / 2, y: (edge - drawSize.height) / 2)
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
        var quality: CGFloat = 0.85
        var jpeg = rendered.jpegData(compressionQuality: quality)
        while let current = jpeg, current.count > maxBytes, quality > 0.45 {
            quality -= 0.1
            jpeg = rendered.jpegData(compressionQuality: quality)
        }
        guard let jpeg, jpeg.count >= 32, jpeg.count <= maxBytes else { return nil }
        return jpeg
    }
}

enum AvatarDiskCache {
    static func store(_ data: Data, accountId: String, version: Int) {
        guard let url = fileURL(accountId: accountId, version: version) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        purge(accountId: accountId, keeping: version)
    }

    static func load(accountId: String, version: Int) -> Data? {
        guard version > 0, let url = fileURL(accountId: accountId, version: version) else { return nil }
        return try? Data(contentsOf: url)
    }

    static func clear(accountId: String) {
        purge(accountId: accountId, keeping: -1)
    }

    private static func purge(accountId: String, keeping version: Int) {
        guard let folder = folderURL() else { return }
        let prefix = safe(accountId) + "-"
        let keep = "\(prefix)\(version).jpg"
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where name.hasPrefix(prefix) && name != keep {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    private static func fileURL(accountId: String, version: Int) -> URL? {
        folderURL()?.appendingPathComponent("\(safe(accountId))-\(version).jpg")
    }

    private static func folderURL() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("avatars", isDirectory: true)
    }

    private static func safe(_ accountId: String) -> String {
        let cleaned = accountId.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "-" }
        return cleaned.isEmpty ? "account" : cleaned
    }
}

/// Disk and memory cache of profile photos, keyed by account id and `avatarVersion`.
@MainActor
@Observable
final class AvatarLibrary {
    static let shared = AvatarLibrary()

    private(set) var token = 0
    private(set) var notice: String?
    private(set) var isUploading = false
    private var memory: [String: UIImage] = [:]
    private var pinnedVersion: [String: Int] = [:]
    private var loading: Set<String> = []

    private init() {}

    func cachedImage(accountId: String, version: Int) -> Image? {
        _ = token
        guard version > 0, let image = memory[cacheKey(accountId, version)] else { return nil }
        return Image(uiImage: image)
    }

    /// The version the profile header should draw. A refresh or upload pins it; otherwise the household payload wins.
    func profileVersion(accountId: String?, serverVersion: Int?) -> Int {
        _ = token
        guard let accountId else { return 0 }
        if let pinned = pinnedVersion[accountId.lowercased()] { return pinned }
        if let serverVersion, serverVersion > 0 { return serverVersion }
        if serverVersion == nil {
            return UserDefaults.standard.integer(forKey: versionKey(accountId))
        }
        return 0
    }

    func importItem(_ item: PhotosPickerItem, accountId: String, remote: Bool) async -> Int? {
        do {
            guard let transfer = try await item.loadTransferable(type: AvatarImageData.self) else {
                notice = "Fotoğraf okunamadı."
                token += 1
                return nil
            }
            return await importData(transfer.data, accountId: accountId, remote: remote)
        } catch {
            notice = "Fotoğraf okunamadı."
            token += 1
            return nil
        }
    }

    func remove(accountId: String, remote: Bool) async -> Int? {
        if remote {
            guard await deleteRemote() else {
                notice = "Fotoğraf kaldırılamadı."
                token += 1
                return nil
            }
        }
        clearLocal(accountId)
        pinnedVersion[accountId.lowercased()] = 0
        notice = nil
        token += 1
        return 0
    }

    func ensureLoaded(accountId: String, version: Int) async {
        guard version > 0 else { return }
        let key = cacheKey(accountId, version)
        if memory[key] != nil || loading.contains(key) { return }
        if let data = AvatarDiskCache.load(accountId: accountId, version: version), let image = UIImage(data: data) {
            memory[key] = image
            token += 1
            return
        }
        guard remoteEnabled else { return }
        loading.insert(key)
        defer { loading.remove(key) }
        guard let data = await download(accountId: accountId), let image = UIImage(data: data) else { return }
        AvatarDiskCache.store(data, accountId: accountId, version: version)
        memory[key] = image
        token += 1
    }

    /// Pulls this phone's own photo so a second device, or a home with no household row yet, still shows it.
    func refreshOwn(accountId: String) async {
        guard remoteEnabled else { return }
        let started = token
        guard let result = await downloadDetailed(accountId: accountId) else { return }
        // A pick that landed while this request was in flight already has the new photo.
        guard token == started else { return }
        if result.status == 404 {
            clearLocal(accountId)
            pinnedVersion[accountId.lowercased()] = 0
            token += 1
            return
        }
        guard (200..<300).contains(result.status), let data = result.data, let image = UIImage(data: data) else { return }
        let version = max(result.version, 1)
        remember(data, image: image, accountId: accountId, version: version)
        pinnedVersion[accountId.lowercased()] = version
        token += 1
    }

    private var remoteEnabled: Bool {
        !HouseholdTestMode.shared.isEnabled && MealRoutineConfig.apiBaseURL != nil
    }

    private func importData(_ data: Data, accountId: String, remote: Bool) async -> Int? {
        guard let jpeg = AvatarImagePrep.squareJPEG(from: data) else {
            notice = "Fotoğraf hazırlanamadı."
            token += 1
            return nil
        }
        isUploading = true
        token += 1
        defer {
            isUploading = false
            token += 1
        }
        let preview = max(1, (pinnedVersion[accountId.lowercased()] ?? UserDefaults.standard.integer(forKey: versionKey(accountId))) + 1)
        if let image = UIImage(data: jpeg) {
            remember(jpeg, image: image, accountId: accountId, version: preview)
            pinnedVersion[accountId.lowercased()] = preview
            token += 1
        }
        let version: Int
        if remote {
            guard let uploaded = await upload(jpeg) else {
                notice = "Fotoğraf yüklenemedi."
                return preview
            }
            version = uploaded
        } else {
            version = preview
        }
        if version != preview, let image = UIImage(data: jpeg) {
            remember(jpeg, image: image, accountId: accountId, version: version)
        }
        pinnedVersion[accountId.lowercased()] = version
        notice = nil
        return version
    }

    private func remember(_ data: Data, image: UIImage, accountId: String, version: Int) {
        AvatarDiskCache.store(data, accountId: accountId, version: version)
        memory[cacheKey(accountId, version)] = image
        UserDefaults.standard.set(version, forKey: versionKey(accountId))
    }

    private func clearLocal(_ accountId: String) {
        AvatarDiskCache.clear(accountId: accountId)
        let prefix = accountId.lowercased() + "-"
        memory = memory.filter { !$0.key.hasPrefix(prefix) }
        UserDefaults.standard.set(0, forKey: versionKey(accountId))
    }

    private func upload(_ jpeg: Data) async -> Int? {
        guard let client = makeClient() else { return nil }
        do {
            let (data, http) = try await client.request(
                method: "PUT",
                path: "/v1/me/avatar",
                body: jpeg,
                authenticated: true,
                headers: ["Content-Type": "image/jpeg", "Accept": "application/json"]
            )
            guard (200..<300).contains(http.statusCode),
                  let body = try? JSONDecoder().decode(AvatarVersionBody.self, from: data),
                  body.avatarVersion > 0 else { return nil }
            return body.avatarVersion
        } catch {
            return nil
        }
    }

    private func deleteRemote() async -> Bool {
        guard let client = makeClient() else { return false }
        do {
            let (data, http) = try await client.request(
                method: "DELETE",
                path: "/v1/me/avatar",
                body: nil,
                authenticated: true
            )
            return (200..<300).contains(http.statusCode) && !data.isEmpty
        } catch {
            return false
        }
    }

    private func download(accountId: String) async -> Data? {
        guard let result = await downloadDetailed(accountId: accountId),
              (200..<300).contains(result.status) else { return nil }
        return result.data
    }

    private func downloadDetailed(accountId: String) async -> (status: Int, data: Data?, version: Int)? {
        guard let client = makeClient() else { return nil }
        let encoded = accountId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? accountId
        do {
            let (data, http) = try await client.request(
                method: "GET",
                path: "/v1/accounts/\(encoded)/avatar",
                body: nil,
                authenticated: true,
                headers: ["Accept": "image/jpeg, image/png"]
            )
            let header = http.value(forHTTPHeaderField: "X-Avatar-Version").flatMap(Int.init) ?? 0
            return (http.statusCode, data.isEmpty ? nil : data, header)
        } catch {
            return nil
        }
    }

    private func makeClient() -> APIClient? {
        guard let base = MealRoutineConfig.apiBaseURL else { return nil }
        return APIClient(
            baseURL: base,
            tokens: AuthServices.sharedTokens,
            refreshGate: AuthServices.refreshGate,
            expiry: AuthServices.expiry
        )
    }

    private func cacheKey(_ accountId: String, _ version: Int) -> String {
        "\(accountId.lowercased())-\(version)"
    }

    private func versionKey(_ accountId: String) -> String {
        "mealroutine.avatar.version.\(accountId.lowercased())"
    }
}

private struct AvatarVersionBody: Decodable {
    var avatarVersion: Int
}

/// Profile header photo. Tap to choose or replace. Hold to remove.
struct ProfileAvatarControl: View {
    var name: String
    var accountId: String?
    var serverVersion: Int?
    var onVersion: (Int) -> Void

    @State private var library = AvatarLibrary.shared
    @State private var pickerItem: PhotosPickerItem?

    private var remote: Bool {
        !HouseholdTestMode.shared.isEnabled && MealRoutineConfig.apiBaseURL != nil
    }

    private var version: Int {
        library.profileVersion(accountId: accountId, serverVersion: serverVersion)
    }

    var body: some View {
        let photo = accountId.flatMap { library.cachedImage(accountId: $0, version: version) }
        PhotosPicker(selection: $pickerItem, matching: .images) {
            MemberAvatarView(
                name: name,
                photo: photo,
                badge: accountId == nil ? .none : .edit,
                size: 56,
                colorIndex: 1
            )
            .opacity(library.isUploading ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .disabled(accountId == nil || library.isUploading)
        .accessibilityIdentifier("profile.avatar")
        .accessibilityLabel("Profil fotoğrafı")
        .accessibilityHint(accountId == nil ? "Giriş yapınca fotoğraf eklenir" : "Fotoğraf seçmek veya değiştirmek için dokun")
        .contextMenu {
            if accountId != nil, version > 0 {
                Button("Fotoğrafı kaldır", role: .destructive) {
                    Task { await removePhoto() }
                }
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item, let accountId else { return }
            Task {
                if let uploaded = await library.importItem(item, accountId: accountId, remote: remote) {
                    onVersion(uploaded)
                }
                pickerItem = nil
            }
        }
        .task(id: accountId) {
            guard let accountId, remote else { return }
            await library.refreshOwn(accountId: accountId)
        }
        .task(id: "\(accountId ?? "")-\(version)") {
            guard let accountId else { return }
            await library.ensureLoaded(accountId: accountId, version: version)
        }
    }

    private func removePhoto() async {
        guard let accountId else { return }
        if let removed = await library.remove(accountId: accountId, remote: remote) {
            onVersion(removed)
        }
    }
}
