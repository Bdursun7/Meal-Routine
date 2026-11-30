import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Catalog photo credit, URL policy, and disk-cache checks. No SwiftData, no Xcode.
///
///   Tools/run_recipe_photo_checks.sh

private var failures = 0

private func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if condition() { return }
    failures += 1
    fputs("FAIL \(message)\n", stderr)
}

private func checkCatalog() throws {
    let data = try Data(contentsOf: URL(fileURLWithPath: "MealRoutine/Recipes/recipes.v1.json"))
    let file = try JSONDecoder().decode(RecipeCatalogFile.self, from: data)
    check(file.recipes.count == 325, "catalog recipe count \(file.recipes.count)")

    var bundled: [String] = []
    var remotePhotos: [String] = []
    var withoutPhoto: [String] = []
    for recipe in file.recipes {
        let stored = RecipePhoto.persisted(
            url: recipe.photo?.url,
            author: recipe.photo?.author,
            license: recipe.photo?.license,
            bundle: recipe.photo?.bundle
        )
        if recipe.photo == nil {
            withoutPhoto.append(recipe.id)
            check(stored.url.isEmpty && stored.author.isEmpty && stored.license.isEmpty, "\(recipe.id) nil photo stores empty strings")
            continue
        }
        check(!stored.url.isEmpty, "\(recipe.id) photo url empty")
        if let filename = RecipePhoto.bundledFileName(from: stored.url) {
            check(filename == "\(recipe.id).jpg", "\(recipe.id) bundle filename")
            check(recipe.photo?.bundle == filename, "\(recipe.id) catalog bundle field")
            check(recipe.photo?.url == nil || recipe.photo?.url?.isEmpty == true, "\(recipe.id) bundle row keeps no remote url")
            check(stored.author == "MealRoutine", "\(recipe.id) bundle author")
            check(
                RecipePhoto.visibleCredit(urlString: stored.url, author: stored.author, license: stored.license)
                    == RecipePhoto.bundledCredit,
                "\(recipe.id) bundled credit"
            )
            if let fileURL = RecipePhoto.bundledPhotoURL(from: stored.url) {
                check(FileManager.default.isReadableFile(atPath: fileURL.path), "\(recipe.id) bundle file exists")
            } else {
                check(false, "\(recipe.id) bundle file is missing")
            }
            bundled.append(recipe.id)
            continue
        }
        check(stored.author == recipe.photo?.author, "\(recipe.id) author not copied verbatim")
        check(stored.license == recipe.photo?.license, "\(recipe.id) license not copied verbatim")
        guard let remote = RecipePhoto.remoteURL(from: stored.url) else {
            check(false, "\(recipe.id) photo url is not https")
            continue
        }
        check(remote.scheme == "https", "\(recipe.id) scheme")
        let host = remote.host?.lowercased() ?? ""
        check(RecipePhoto.allowedHosts.contains(host), "\(recipe.id) host \(host)")
        let credit = RecipePhoto.creditLine(author: stored.author, license: stored.license)
        check(credit == "\(stored.author) · \(stored.license)", "\(recipe.id) credit rewrote catalog text")
        remotePhotos.append(recipe.id)
    }

    check(remotePhotos.count + bundled.count + withoutPhoto.count == 325, "photo buckets cover the catalog")
    check(Set(bundled).isDisjoint(with: Set(remotePhotos)), "a row cannot be both bundled and remote")
    if bundled.contains("menemen") {
        let menemen = file.recipes.first { $0.id == "menemen" }
        check(menemen?.photo?.bundle == "menemen.jpg", "menemen bundle name")
        check(menemen?.source.provider == "mealroutine", "menemen is a MealRoutine original")
        check(
            RecipePhoto.visibleCredit(urlString: "bundle:menemen.jpg", author: "MealRoutine", license: "") == RecipePhoto.bundledCredit,
            "menemen visible credit"
        )
    }

    let frango = file.recipes.first { $0.id == "frango-piri-piri" }
    let frangoAuthor = frango?.photo?.author ?? ""
    let frangoLicense = frango?.photo?.license ?? ""
    let frangoCredit = RecipePhoto.creditLine(author: frangoAuthor, license: frangoLicense)
    check(frangoAuthor.contains("Kolforn@gmail.com"), "frango author kept in catalog")
    check(frangoCredit == "\(frangoAuthor) · \(frangoLicense)", "frango credit is not shortened")
}

private func checkCreditPolicy() {
    check(RecipePhoto.bundledFileName(from: "bundle:menemen.jpg") == "menemen.jpg", "bundle filename")
    check(RecipePhoto.bundledFileName(from: "bundle:../secret.jpg") == nil, "bundle path escape")
    check(RecipePhoto.bundledFileName(from: "bundle:foo.png") == nil, "bundle rejects png")
    check(RecipePhoto.bundledFileName(from: "https://theunitools.com/recipes/menemen.jpg") == nil, "remote is not bundled")
    let bundled = RecipePhoto.persisted(
        url: "https://theunitools.com/recipes/menemen.jpg",
        author: "E4024",
        license: "CC BY-SA 4.0",
        bundle: "menemen.jpg"
    )
    check(bundled.url == "bundle:menemen.jpg", "bundle wins over a remote url")
    check(bundled.author == "MealRoutine", "bundle author stored")
    check(
        RecipePhoto.visibleCredit(urlString: bundled.url, author: bundled.author, license: bundled.license)
            == RecipePhoto.bundledCredit,
        "visible credit for bundle"
    )
    check(
        RecipePhoto.visibleCredit(urlString: "https://theunitools.com/recipes/menemen.jpg", author: "E4024", license: "CC BY-SA 4.0")
            == "Fotoğraf: E4024 · CC BY-SA 4.0",
        "visible credit for remote"
    )
    check(RecipePhoto.hasCardPhoto(urlString: "bundle:menemen.jpg", localImagePath: ""), "bundle counts as a card photo")
    check(RecipePhoto.creditLine(author: "", license: "") == nil, "empty credit")
    check(RecipePhoto.creditLine(author: "  ", license: "\n") == nil, "whitespace credit")
    check(RecipePhoto.creditLine(author: "E4024", license: "") == "E4024", "author only")
    check(RecipePhoto.creditLine(author: "", license: "CC0") == "CC0", "license only")
    check(RecipePhoto.creditLine(author: " Ada ", license: " CC0 ") == "Ada · CC0", "trimmed join")

    let verbatim = RecipePhoto.persisted(url: " https://x ", author: " A ", license: " L ")
    check(verbatim.url == " https://x ", "url stored verbatim")
    check(verbatim.author == " A ", "author stored verbatim")
    check(verbatim.license == " L ", "license stored verbatim")
    let missing = RecipePhoto.persisted(url: nil, author: nil, license: nil)
    check(missing.url.isEmpty && missing.author.isEmpty && missing.license.isEmpty, "nil fields")
}

private func checkURLPolicy() {
    check(RecipePhoto.remoteURL(from: "") == nil, "empty url")
    check(RecipePhoto.remoteURL(from: "   ") == nil, "blank url")
    check(RecipePhoto.remoteURL(from: "http://theunitools.com/recipes/menemen.jpg") == nil, "http rejected")
    check(RecipePhoto.remoteURL(from: "file:///tmp/menemen.jpg") == nil, "file url rejected")
    check(RecipePhoto.remoteURL(from: "not a url") == nil, "garbage rejected")
    check(
        RecipePhoto.remoteURL(from: "https://user:secret@theunitools.com/a.jpg") == nil,
        "credentials rejected"
    )
    let trimmed = RecipePhoto.remoteURL(from: " https://theunitools.com/recipes/menemen.jpg ")
    check(trimmed?.absoluteString == "https://theunitools.com/recipes/menemen.jpg", "trimmed https")
    let commons = RecipePhoto.remoteURL(
        from: "https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Example.jpg/960px-Example.jpg"
    )
    check(commons?.host == "upload.wikimedia.org", "wikimedia upload host allowed")
    check(RecipePhoto.remoteURL(from: "https://example.com/a.jpg") == nil, "unknown host rejected")
    check(RecipePhoto.remoteURL(from: "https://thumb.wikimedia.org/a.jpg") == nil, "thumb CDN host rejected")

    let uni = URL(string: "https://theunitools.com/recipes/menemen.jpg")!
    check(RecipePhoto.deliveryURL(for: uni, maxPixel: 320) == uni, "unitools url is not a commons rendition")

    let original = URL(string: "https://upload.wikimedia.org/wikipedia/commons/d/d6/Joojeh-kabab.JPG")!
    let hero = RecipePhoto.deliveryURL(for: original, maxPixel: RecipePhoto.heroMaxPixel)
    check(
        hero.absoluteString == "https://upload.wikimedia.org/wikipedia/commons/thumb/d/d6/Joojeh-kabab.JPG/960px-Joojeh-kabab.JPG",
        "commons original becomes a 960 thumbnail, got \(hero.absoluteString)"
    )
    let row = RecipePhoto.deliveryURL(for: original, maxPixel: RecipePhoto.thumbnailMaxPixel)
    check(
        row.absoluteString == "https://upload.wikimedia.org/wikipedia/commons/thumb/d/d6/Joojeh-kabab.JPG/320px-Joojeh-kabab.JPG",
        "list row asks for 320, got \(row.absoluteString)"
    )

    let encoded = URL(string: "https://upload.wikimedia.org/wikipedia/commons/5/5c/%C4%B0%C3%A7li_k%C3%B6fte.png")!
    let encodedThumb = RecipePhoto.deliveryURL(for: encoded, maxPixel: 320)
    check(
        encodedThumb.absoluteString.contains("/thumb/5/5c/")
            && encodedThumb.absoluteString.contains("320px-")
            && encodedThumb.absoluteString.contains("%C4%B0%C3%A7li_k%C3%B6fte.png"),
        "encoded commons filename survives the rendition, got \(encodedThumb.absoluteString)"
    )

    let wide = URL(string: "https://upload.wikimedia.org/wikipedia/commons/thumb/d/db/Ojja_merguez%2C_Tunisie%2C_avril_2019.jpg/960px-Ojja_merguez%2C_Tunisie%2C_avril_2019.jpg")!
    check(
        RecipePhoto.deliveryURL(for: wide, maxPixel: 960).absoluteString == wide.absoluteString,
        "960 thumbnail stays when 960 is enough"
    )
    let narrowed = RecipePhoto.deliveryURL(for: wide, maxPixel: 320)
    check(
        narrowed.absoluteString.hasSuffix("/320px-Ojja_merguez%2C_Tunisie%2C_avril_2019.jpg"),
        "wider thumbnail is narrowed, got \(narrowed.absoluteString)"
    )
    let odd = URL(string: "https://upload.wikimedia.org/wikipedia/commons/extra/d/d6/File.jpg")!
    check(
        RecipePhoto.deliveryURL(for: odd, maxPixel: 320).absoluteString == odd.absoluteString,
        "unrecognized commons path is left alone"
    )

    let catalog = "https://upload.wikimedia.org/wikipedia/commons/d/d6/Joojeh-kabab.JPG"
    check(RecipePhoto.hasCardPhoto(urlString: catalog, localImagePath: ""), "catalog url is a card photo")
    check(RecipePhoto.hasCardPhoto(urlString: "", localImagePath: "RecipeImages/m.jpg"), "local file is a card photo")
    check(!RecipePhoto.hasCardPhoto(urlString: "", localImagePath: "   "), "blank local path is not a card photo")
    check(!RecipePhoto.hasCardPhoto(urlString: "https://example.com/a.jpg", localImagePath: ""), "rejected host is not a card photo")
    check(
        RecipePhoto.hasCardPhoto(urlString: "https://example.com/a.jpg", localImagePath: "RecipeImages/m.jpg"),
        "local file still counts when the url is rejected"
    )
}

private func checkPhotoSlot() {
    check(
        RecipePhoto.isReadyPhotoSlot(
            width: 390,
            height: 220,
            minimumWidth: 220,
            minimumHeight: 220,
            widerThanTall: true
        ),
        "settled hero slot can draw"
    )
    check(
        !RecipePhoto.isReadyPhotoSlot(
            width: 220,
            height: 220,
            minimumWidth: 220,
            minimumHeight: 220,
            widerThanTall: true
        ),
        "square hero measurement is the cut-off frame"
    )
    check(
        !RecipePhoto.isReadyPhotoSlot(
            width: 390,
            height: 80,
            minimumWidth: 220,
            minimumHeight: 220,
            widerThanTall: true
        ),
        "short hero measurement is the cut-off frame"
    )
    check(
        !RecipePhoto.isReadyPhotoSlot(
            width: 0,
            height: 220,
            minimumWidth: 220,
            minimumHeight: 220,
            widerThanTall: true
        ),
        "zero-width slot is not drawable"
    )
    check(
        RecipePhoto.isReadyPhotoSlot(
            width: 64,
            height: 64,
            minimumWidth: 64,
            minimumHeight: 64,
            widerThanTall: false
        ),
        "thumbnail slot can draw"
    )
    check(
        RecipePhoto.isReadyPhotoSlot(
            width: 390,
            height: 420,
            minimumWidth: 180,
            minimumHeight: 180,
            widerThanTall: false
        ),
        "tall backdrop does not use the hero's wide-frame rule"
    )
    check(
        !RecipePhoto.isReadyPhotoSlot(
            width: 960,
            height: 720,
            minimumWidth: RecipePhoto.heroPointHeight,
            minimumHeight: RecipePhoto.heroPointHeight,
            widerThanTall: true
        ),
        "960 px rendition box is the clipped hero"
    )
    check(
        !RecipePhoto.isReadyPhotoSlot(
            width: 320,
            height: 240,
            minimumWidth: RecipePhoto.heroPointHeight,
            minimumHeight: RecipePhoto.heroPointHeight,
            widerThanTall: true
        ),
        "list thumbnail box is not the hero plate"
    )
    check(
        !RecipePhoto.isReadyPhotoSlot(
            width: 2560,
            height: 1920,
            minimumWidth: RecipePhoto.heroPointHeight,
            minimumHeight: RecipePhoto.heroPointHeight,
            widerThanTall: true
        ),
        "original upload box is not the hero plate"
    )
    check(
        !RecipePhoto.isReadyPhotoSlot(
            width: 300,
            height: 220,
            minimumWidth: RecipePhoto.heroPointHeight,
            minimumHeight: RecipePhoto.heroPointHeight,
            widerThanTall: true
        ),
        "narrow hero measurement is still cut off"
    )
    check(
        RecipePhoto.isReadyPhotoSlot(
            width: 375,
            height: 220,
            minimumWidth: RecipePhoto.heroPointHeight,
            minimumHeight: RecipePhoto.heroPointHeight,
            widerThanTall: true
        ),
        "narrowest phone plate can draw"
    )
    let sourceRow = RecipePhoto.heroDrawSize(measuredWidth: 305, measuredHeight: 220)
    check(sourceRow == nil, "Tarifler source-row width does not clear the hero spinner, got \(String(describing: sourceRow))")
    let bitmapBox = RecipePhoto.heroDrawSize(measuredWidth: 960, measuredHeight: 720)
    check(bitmapBox == nil, "960 px box does not clear the hero spinner, got \(String(describing: bitmapBox))")
    let plate = RecipePhoto.heroDrawSize(measuredWidth: 393, measuredHeight: 220)
    check(plate?.width == 393 && plate?.height == 220, "detail list width clears the hero spinner, got \(String(describing: plate))")
}

private func checkDetailVariant() {
    let hamsi = URL(string: "https://upload.wikimedia.org/wikipedia/commons/b/b3/Hamsi_tava.jpg")!
    let tariflerDetail = RecipePhoto.renditionURL(for: hamsi, role: .detailHero)
    let weekDetail = RecipePhoto.renditionURL(for: hamsi, role: .detailHero)
    let listRow = RecipePhoto.renditionURL(for: hamsi, role: .listThumbnail)
    check(tariflerDetail == weekDetail, "Tarifler and Bu Hafta detail share the hero rendition")
    check(
        tariflerDetail.absoluteString == "https://upload.wikimedia.org/wikipedia/commons/thumb/b/b3/Hamsi_tava.jpg/960px-Hamsi_tava.jpg",
        "detail hero is 960, got \(tariflerDetail.absoluteString)"
    )
    check(
        listRow.absoluteString == "https://upload.wikimedia.org/wikipedia/commons/thumb/b/b3/Hamsi_tava.jpg/320px-Hamsi_tava.jpg",
        "list row stays at 320, got \(listRow.absoluteString)"
    )
    check(tariflerDetail != listRow, "detail does not reuse the list rendition")
    check(
        RecipePhoto.cacheFileName(for: tariflerDetail) != RecipePhoto.cacheFileName(for: listRow),
        "hero and list thumbnail use different cache keys"
    )
    check(
        RecipePhoto.cacheFileName(for: tariflerDetail) != RecipePhoto.cacheFileName(for: hamsi),
        "hero cache key is not the original upload"
    )
    check(RecipePhoto.Role.detailHero.maxPixel == RecipePhoto.heroMaxPixel, "detail role asks for 960")
    check(RecipePhoto.Role.listThumbnail.maxPixel == RecipePhoto.thumbnailMaxPixel, "list role asks for 320")

    let fill = RecipePhoto.aspectFillRect(imageWidth: 960, imageHeight: 720, slotWidth: 390, slotHeight: 220)
    check(fill != nil, "hero crop rect exists")
    if let fill {
        check(abs(fill.x) < 0.01 && abs(fill.width - 390) < 0.01, "4:3 hero fills the plate width, got \(fill)")
        check(fill.height > 220 && fill.y < 0, "4:3 hero crops top and bottom instead of a raw slice, got \(fill)")
        check(abs(fill.width - 960) > 1 && abs(fill.height - 720) > 1, "crop is not the unscaled bitmap")
    }
}

private func checkImageSniff() {
    check(RecipePhoto.isSupportedImageData(Data([0xFF, 0xD8, 0xFF, 0xD9])), "jpeg")
    let png: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00]
    check(RecipePhoto.isSupportedImageData(Data(png)), "png")
    check(RecipePhoto.isSupportedImageData(Data("GIF89a".utf8)), "gif")
    var webp = Data("RIFF".utf8)
    webp.append(contentsOf: [0, 0, 0, 0])
    webp.append(Data("WEBP".utf8))
    check(RecipePhoto.isSupportedImageData(webp), "webp")
    check(!RecipePhoto.isSupportedImageData(Data("<html></html>".utf8)), "html is not an image")
    check(!RecipePhoto.isSupportedImageData(Data()), "empty is not an image")
}

private func checkDiskCache() {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("recipe-photo-checks-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let remote = URL(string: "https://theunitools.com/recipes/menemen.jpg")!
    let jpeg = Data([0xFF, 0xD8, 0xFF, 0xD9])
    RecipePhotoDiskCache.write(jpeg, remoteURL: remote, directory: directory)
    check(RecipePhotoDiskCache.read(remoteURL: remote, directory: directory) == jpeg, "cache roundtrip")

    let file = RecipePhotoDiskCache.fileURL(remoteURL: remote, directory: directory)
    check(file.lastPathComponent.hasSuffix(".img"), "cache suffix")
    check(!file.lastPathComponent.contains("menemen"), "cache name is not the remote path")
    check(
        file.deletingLastPathComponent().standardizedFileURL.path
            == directory.standardizedFileURL.path,
        "cache file stays in the directory"
    )

    let sneaky = URL(string: "https://theunitools.com/../../etc/passwd.jpg")!
    let sneakyFile = RecipePhotoDiskCache.fileURL(remoteURL: sneaky, directory: directory)
    check(
        sneakyFile.deletingLastPathComponent().standardizedFileURL.path
            == directory.standardizedFileURL.path,
        "cache path cannot escape"
    )
    check(!sneakyFile.lastPathComponent.contains("passwd"), "cache name ignores the url path")

    RecipePhotoDiskCache.remove(remoteURL: remote, directory: directory)
    check(RecipePhotoDiskCache.read(remoteURL: remote, directory: directory) == nil, "cache remove")
}

private final class StubPhotoProtocol: URLProtocol {
    struct Reply {
        var status: Int
        var body: Data
    }

    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var body = Data()
    /// When set, an exact URL uses this reply. Other URLs keep `status` and `body`.
    nonisolated(unsafe) static var replies: [String: Reply] = [:]
    nonisolated(unsafe) static var hits = 0
    nonisolated(unsafe) static var requested: [String] = []
    nonisolated(unsafe) static var lastAgent: String?
    nonisolated(unsafe) static var lastURL: URL?

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let key = request.url?.absoluteString ?? ""
        Self.hits += 1
        Self.requested.append(key)
        Self.lastAgent = request.value(forHTTPHeaderField: "User-Agent")
        Self.lastURL = request.url
        let reply = Self.replies[key]
        let url = request.url ?? URL(string: "https://theunitools.com/")!
        let response = HTTPURLResponse(
            url: url,
            statusCode: reply?.status ?? Self.status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "image/jpeg"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: reply?.body ?? Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private func stubSession() -> URLSession {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubPhotoProtocol.self]
    configuration.urlCache = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    return URLSession(configuration: configuration)
}

private func checkLoader() async {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("recipe-photo-loader-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let session = stubSession()
    let jpeg = Data([0xFF, 0xD8, 0xFF, 0xD9])
    let remote = URL(string: "https://theunitools.com/recipes/menemen.jpg")!

    StubPhotoProtocol.status = 200
    StubPhotoProtocol.body = jpeg
    StubPhotoProtocol.replies = [:]
    StubPhotoProtocol.requested = []
    StubPhotoProtocol.hits = 0
    let loaded = await RecipePhotoLoader.load(remoteURL: remote, session: session, directory: directory)
    check(loaded == jpeg, "loader returns jpeg")
    check(StubPhotoProtocol.hits == 1, "loader fetched once")
    check(StubPhotoProtocol.lastAgent == RecipePhotoLoader.userAgent, "loader user agent")
    check(RecipePhotoDiskCache.read(remoteURL: remote, directory: directory) == jpeg, "loader wrote cache")

    StubPhotoProtocol.hits = 0
    let cached = await RecipePhotoLoader.load(remoteURL: remote, session: session, directory: directory)
    check(cached == jpeg, "loader serves disk cache")
    check(StubPhotoProtocol.hits == 0, "cache hit does not use the network")

    let htmlURL = URL(string: "https://theunitools.com/recipes/not-a-photo.jpg")!
    StubPhotoProtocol.status = 200
    StubPhotoProtocol.body = Data("<html>nope</html>".utf8)
    StubPhotoProtocol.hits = 0
    let html = await RecipePhotoLoader.load(remoteURL: htmlURL, session: session, directory: directory)
    check(html == nil, "html body is not a photo")
    check(RecipePhotoDiskCache.read(remoteURL: htmlURL, directory: directory) == nil, "html was not cached")

    let missingURL = URL(string: "https://theunitools.com/recipes/missing.jpg")!
    StubPhotoProtocol.status = 404
    StubPhotoProtocol.body = jpeg
    StubPhotoProtocol.hits = 0
    let missing = await RecipePhotoLoader.load(remoteURL: missingURL, session: session, directory: directory)
    check(missing == nil, "404 is not a photo")
    check(StubPhotoProtocol.hits == 1, "an unrewritten url is not fetched twice")
    check(RecipePhotoDiskCache.read(remoteURL: missingURL, directory: directory) == nil, "404 was not cached")

    var oversized = Data(count: RecipePhotoLoader.maxBytes + 1)
    oversized[0] = 0xFF
    oversized[1] = 0xD8
    oversized[2] = 0xFF
    let hugeURL = URL(string: "https://theunitools.com/recipes/huge.jpg")!
    StubPhotoProtocol.status = 200
    StubPhotoProtocol.body = oversized
    let huge = await RecipePhotoLoader.load(remoteURL: hugeURL, session: session, directory: directory)
    check(huge == nil, "oversized body is refused")
    check(RecipePhotoDiskCache.read(remoteURL: hugeURL, directory: directory) == nil, "oversized body was not cached")

    let commons = URL(string: "https://upload.wikimedia.org/wikipedia/commons/d/d6/Joojeh-kabab.JPG")!
    let expectedThumb = RecipePhoto.deliveryURL(for: commons, maxPixel: RecipePhoto.thumbnailMaxPixel)
    StubPhotoProtocol.status = 200
    StubPhotoProtocol.body = jpeg
    StubPhotoProtocol.hits = 0
    StubPhotoProtocol.lastURL = nil
    let commonsLoaded = await RecipePhotoLoader.load(
        remoteURL: commons,
        maxPixel: RecipePhoto.thumbnailMaxPixel,
        session: session,
        directory: directory
    )
    check(commonsLoaded == jpeg, "commons rendition returns the body")
    check(StubPhotoProtocol.hits == 1, "commons rendition fetched once")
    check(StubPhotoProtocol.lastURL == expectedThumb, "loader fetches the thumbnail, got \(StubPhotoProtocol.lastURL?.absoluteString ?? "nil")")
    check(
        RecipePhotoDiskCache.read(remoteURL: expectedThumb, directory: directory) == jpeg,
        "thumbnail bytes are cached under the rendition url"
    )
    StubPhotoProtocol.hits = 0
    let commonsCached = await RecipePhotoLoader.load(
        remoteURL: commons,
        maxPixel: RecipePhoto.thumbnailMaxPixel,
        session: session,
        directory: directory
    )
    check(commonsCached == jpeg, "commons rendition is served from disk")
    check(StubPhotoProtocol.hits == 0, "cached rendition does not use the network")

    // Hamsi tava: 320px is HTTP 400, the original upload is a JPEG. Detail's 960px
    // rendition is a different URL and is not part of this fallback.
    let hamsi = URL(string: "https://upload.wikimedia.org/wikipedia/commons/b/b3/Hamsi_tava.jpg")!
    let hamsiThumb = RecipePhoto.deliveryURL(for: hamsi, maxPixel: RecipePhoto.thumbnailMaxPixel)
    let hamsiHero = RecipePhoto.deliveryURL(for: hamsi, maxPixel: RecipePhoto.heroMaxPixel)
    check(
        hamsiThumb.absoluteString == "https://upload.wikimedia.org/wikipedia/commons/thumb/b/b3/Hamsi_tava.jpg/320px-Hamsi_tava.jpg",
        "hamsi list row asks for 320, got \(hamsiThumb.absoluteString)"
    )
    check(
        hamsiHero.absoluteString == "https://upload.wikimedia.org/wikipedia/commons/thumb/b/b3/Hamsi_tava.jpg/960px-Hamsi_tava.jpg",
        "hamsi hero asks for 960, got \(hamsiHero.absoluteString)"
    )
    StubPhotoProtocol.replies = [
        hamsiThumb.absoluteString: .init(status: 400, body: Data("Thumbnail size rejected".utf8)),
        hamsi.absoluteString: .init(status: 200, body: jpeg),
    ]
    StubPhotoProtocol.status = 500
    StubPhotoProtocol.body = Data()
    StubPhotoProtocol.hits = 0
    StubPhotoProtocol.requested = []
    let hamsiLoaded = await RecipePhotoLoader.load(
        remoteURL: hamsi,
        maxPixel: RecipePhoto.thumbnailMaxPixel,
        session: session,
        directory: directory
    )
    check(hamsiLoaded == jpeg, "hamsi 320 failure falls back to the original upload")
    check(
        StubPhotoProtocol.requested == [hamsiThumb.absoluteString, hamsi.absoluteString],
        "hamsi requests the thumb, then the original, got \(StubPhotoProtocol.requested)"
    )
    check(
        RecipePhotoDiskCache.read(remoteURL: hamsi, directory: directory) == jpeg,
        "hamsi original is cached"
    )
    check(
        RecipePhotoDiskCache.read(remoteURL: hamsiThumb, directory: directory) == jpeg,
        "working hamsi bytes are remembered under the rejected rendition"
    )
    check(
        RecipePhotoDiskCache.read(remoteURL: hamsiHero, directory: directory) == nil,
        "hamsi fallback does not invent a hero cache entry"
    )
    StubPhotoProtocol.hits = 0
    StubPhotoProtocol.requested = []
    let hamsiCached = await RecipePhotoLoader.load(
        remoteURL: hamsi,
        maxPixel: RecipePhoto.thumbnailMaxPixel,
        session: session,
        directory: directory
    )
    check(hamsiCached == jpeg, "remembered hamsi rendition is served from disk")
    check(StubPhotoProtocol.hits == 0, "remembered hamsi rendition does not repeat the 400")

    // Detail asks for 960, which this file serves. That response is the hero.
    // Falling through to the original would swap a second bitmap in underneath it.
    let heroJPEG = Data([0xFF, 0xD8, 0xFF, 0xC0])
    StubPhotoProtocol.replies = [
        hamsiHero.absoluteString: .init(status: 200, body: heroJPEG),
        hamsi.absoluteString: .init(status: 200, body: jpeg),
    ]
    StubPhotoProtocol.hits = 0
    StubPhotoProtocol.requested = []
    let hamsiHeroLoaded = await RecipePhotoLoader.load(
        remoteURL: hamsi,
        maxPixel: RecipePhoto.heroMaxPixel,
        session: session,
        directory: directory
    )
    check(hamsiHeroLoaded == heroJPEG, "hamsi hero is the 960 rendition, not the original upload")
    check(
        StubPhotoProtocol.requested == [hamsiHero.absoluteString],
        "hamsi hero does not fetch the original after a 200, got \(StubPhotoProtocol.requested)"
    )
    check(
        RecipePhotoDiskCache.read(remoteURL: hamsiHero, directory: directory) == heroJPEG,
        "hamsi hero caches the 960 bytes"
    )

    let htmlThumbSource = URL(string: "https://upload.wikimedia.org/wikipedia/commons/1/1a/Bad_thumb.jpg")!
    let htmlThumb = RecipePhoto.deliveryURL(for: htmlThumbSource, maxPixel: RecipePhoto.thumbnailMaxPixel)
    StubPhotoProtocol.replies = [
        htmlThumb.absoluteString: .init(status: 200, body: Data("<html>not an image</html>".utf8)),
        htmlThumbSource.absoluteString: .init(status: 200, body: jpeg),
    ]
    StubPhotoProtocol.hits = 0
    StubPhotoProtocol.requested = []
    let htmlFallback = await RecipePhotoLoader.load(
        remoteURL: htmlThumbSource,
        maxPixel: RecipePhoto.thumbnailMaxPixel,
        session: session,
        directory: directory
    )
    check(htmlFallback == jpeg, "a non-image thumbnail body falls back to the original")
    check(
        StubPhotoProtocol.requested == [htmlThumb.absoluteString, htmlThumbSource.absoluteString],
        "bad thumbnail body is not kept, got \(StubPhotoProtocol.requested)"
    )
    check(
        RecipePhotoDiskCache.read(remoteURL: htmlThumb, directory: directory) == jpeg,
        "html thumbnail was replaced by the original bytes"
    )

    let gone = URL(string: "https://upload.wikimedia.org/wikipedia/commons/9/9a/Gone.jpg")!
    let goneThumb = RecipePhoto.deliveryURL(for: gone, maxPixel: RecipePhoto.thumbnailMaxPixel)
    StubPhotoProtocol.replies = [
        goneThumb.absoluteString: .init(status: 400, body: jpeg),
        gone.absoluteString: .init(status: 404, body: jpeg),
    ]
    StubPhotoProtocol.hits = 0
    let goneLoaded = await RecipePhotoLoader.load(
        remoteURL: gone,
        maxPixel: RecipePhoto.thumbnailMaxPixel,
        session: session,
        directory: directory
    )
    check(goneLoaded == nil, "fallback stays empty when the original is also missing")
    check(StubPhotoProtocol.hits == 2, "missing original is tried once")
    check(RecipePhotoDiskCache.read(remoteURL: goneThumb, directory: directory) == nil, "rejected thumb is not cached")
    check(RecipePhotoDiskCache.read(remoteURL: gone, directory: directory) == nil, "missing original is not cached")
    StubPhotoProtocol.replies = [:]
}

@main
struct RecipePhotoCheckMain {
    static func main() async {
        do {
            try checkCatalog()
        } catch {
            failures += 1
            fputs("FAIL catalog \(error)\n", stderr)
        }
        checkCreditPolicy()
        checkURLPolicy()
        checkPhotoSlot()
        checkDetailVariant()
        checkImageSniff()
        checkDiskCache()
        await checkLoader()
        if failures > 0 {
            fputs("\(failures) failed\n", stderr)
            exit(EXIT_FAILURE)
        }
        print("recipe photos: checks ok")
    }
}
