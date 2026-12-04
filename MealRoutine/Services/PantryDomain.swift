import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

enum PantryCopy {
    static let screenTitle = "Evdekiler"
    static let usesStock = "Evdeki malzemeleri kullanıyor"
    static let approachingExpiry = "Tarihi yaklaşan malzemeyi kullanıyor"
    static let conflict = "Bu malzeme başka bir cihazda güncellendi."
    static let offline = "Çevrimdışısın. Son kayıtlar gösteriliyor; değişiklikler bağlantı gelince gönderilecek."
    static let loadFailedTitle = "Evdekiler yüklenemedi"
    static let loadFailed = "Evdekiler yüklenemedi. Yeniden dene."
    static let refreshFailed = "Evdekiler yenilenemedi. Son kayıtlar gösteriliyor."
    static let retry = "Yeniden dene"
    static let loading = "Evdekiler yükleniyor"
    static let emptyTitle = "Evdekiler boş"
    static let empty = "Evdeki malzemelerini ekle. Planını ve marketini daha doğru hazırlayalım."
    static let addIngredient = "Malzeme ekle"
    static let addAccessibility = "Evdekilere malzeme ekle"
    static let saveFailedTitle = "Evdekiler güncellenemedi"
    static let saveFailed = "Sunucuya kaydedilemedi. Yerel kopya korunuyor; bağlantı gelince tekrar denenecek."
    static let rejected = "Sunucu bu değişikliği kabul etmedi. Değişiklik gönderilmedi."
    static let unitMismatch = "Bu birimler birbirine çevrilemiyor. Otomatik düşülmedi."
    static let unitChoice = "Bu malzeme başka bir birimle kayıtlı. Satırlar birleştirilmedi."
    static let unknownUnit = "Bu birim tanınmıyor. Listeden bilinen bir birim seç."
    static let duplicateRow = "Bu malzeme bu birimle zaten kayıtlı. O satırı düzenle."
    static let finishedTitle = "Bitti"
    static let finishedMessage = "Bitti, Düzenle ya da − değildir. Seçersen stok sıfırlanır. İptal edersen miktar aynı kalır."
    static let addToMarket = "Markete ekle"
    static let missingMinimum = "Eksik miktarı hesapla"
    static let deleteItem = "Öğeyi sil"
    static let noMinimum = "Minimum miktar yok. Eksik hesaplanamadı."
    static let personalBanner = "Kişisel evdekiler yalnız bu telefonda durur. Ev halkı kurarsan aktarıp aktarmayacağını sen seçersin."
    static let transferTitle = "Kişisel evdekiler ayrı duruyor"
    static let transferMessage = "Kişisel evdekiler otomatik olarak ortak veriye karışmaz. Aktar, kopyala veya ayrı tut."
    static let transferMove = "Aktar"
    static let transferCopy = "Kopyala"
    static let transferKeep = "Ayrı tut"
    static let covered = "Evde var"
    static let computeMissing = "Eksik miktarı hesapla"
    static let showFullNeed = "Tam ihtiyacı göster"
    static let consume = "Evdekilerden düş"
    static let restock = "Evdekilere ekle"
    static let useServer = "Sunucudaki hali kullan"
    static let reapplyMine = "Değişikliğimi yeniden uygula"
    static let separateUnit = "Ayrı satır olarak ekle"
    static let missingPantry = "Evdekilerde bu malzeme yok."
    static let incompatibleCount = "Bazı birimler uyuşmuyor. Onlar otomatik düşülmedi."
    static let pending = "Eşitlenmeyi bekliyor"
    static let failed = "Gönderilemedi"
    static let failedMessage = "Evdekilerdeki bazı değişiklikler gönderilemedi. Yeniden dene ya da vazgeç."
    static let discardFailed = "Değişikliklerden vazgeç"
    static let conflictBadge = "Başka cihazda güncellendi"
    static let unmatched = "Sözlükte eşleşmedi"
    static let lowStock = "Azaldı"
    static let outOfStock = "Tükendi"
    static let whichIngredient = "Hangi malzeme?"
    static let ingredientFooter = "Yazdıkça sözlük ve evin malzemeleri önerilir. Öneriye basmazsan ad tek bir malzemeyle birebir örtüşürse ona bağlanır; yoksa yeni malzeme olarak kaydedilir. Benzer adlar birleşmez."
    static let dateSection = "Tarih"
    static let dateFooter = "Pakette yazan tarih türünü seç ve tarihi aynen gir. Tarih girmezsen uygulama tarih uydurmaz."
    static let pastUseBy = "Girilen son tüketim tarihi geçti"
    static let pastBestBefore = "Girilen tavsiye edilen tüketim tarihi geçti"
    static let cookConfirmTitle = "Evdekilerden düş"
    static let cookConfirmMessage = "Vazgeçersen stok değişmez."
    static let cookConfirm = "Düş"
    static let cookDecline = "Vazgeç"
    static let cookSectionDeduct = "Düşülecek"
    static let cookSectionShort = "Yetersiz stok"
    static let cookSectionMissing = "Evdekilerde yok"
    static let cookSectionMismatch = "Birimi uyuşmuyor"
    static let cookAddAll = "Tüm eksikleri markete ekle"
    static let cookAdded = "Markete eklendi"
    static let cookUnchanged = "Evdekiler değişmedi"
    static let cookExcludeHint = "Kapatırsan bu malzeme düşülmez"
    static let cookCancelHint = "Stok değişmez"
    static let cookDeductHint = "Seçilen malzemeleri evdekilerden düşer"
    static let addMissingToMarket = "Eksik miktarı markete ekle"

    static func cookFull(deducted: String, remaining: String) -> String {
        "\(deducted) düşülür, \(remaining) kalır"
    }

    static func cookPartial(deducted: String, shortfall: String) -> String {
        "\(deducted) düşülür, \(shortfall) eksik"
    }

    /// Zero stock. Says what is not deducted and the shortfall. Never "Stok kadar düşülür".
    static func cookNotDeducted(shortfall: String) -> String {
        "Düşülmez. \(shortfall) eksik"
    }

    /// A matched or partial row the cook turned off. Does not say the amount will be deducted.
    static let cookLeftOut = "Bu onayda düşülmez"

    static func cookAddNamed(_ name: String) -> String {
        "\(name) eksiğini markete ekle"
    }

    static func cookConfirmed(_ count: Int) -> String {
        "\(count) malzeme Evdekiler'den düşüldü"
    }

    /// Grocery remainder still to buy. Not pantry stock left.
    static func stillToBuy(_ amount: String) -> String {
        "\(amount) daha alınacak"
    }
    static let cookLocationHint = "Nereden düşüleceğini değiştirebilirsin. Toplam, tarif ihtiyacını ve eldeki miktarı geçmez."
    static let cookDeferred = "Ev halkı kaydı sunucuya yazılınca düşülecek."
    static let cookAlready = "Bu yemek evde zaten düşüldü."

    /// Stock by place, in deduction order. The ingredient name is already the row title.
    /// Example: `Evdekiler: Kiler 10 · Buzdolabı 4 · Dondurucu 8`.
    static func locationInventory(_ parts: [(location: String, amount: String)]) -> String {
        let body = parts.map { "\($0.location) \($0.amount)" }.joined(separator: " · ")
        return "Evdekiler: \(body)"
    }

    /// Multi-location deduction. Each piece is already `Kiler'den 1 adet`.
    /// A shortfall is appended; an empty list falls back to the zero-stock sentence.
    static func cookFromLocations(_ pieces: [String], shortfall: String? = nil) -> String {
        let body = pieces.joined(separator: ", ")
        guard !body.isEmpty else {
            return shortfall.map { cookNotDeducted(shortfall: $0) } ?? ""
        }
        if let shortfall, !shortfall.isEmpty {
            return "\(body) düşülür, \(shortfall) eksik"
        }
        return "\(body) düşülür"
    }
    static let minimumFooter = "Minimum, bu malzeme ve birimin bütün konumlarındaki toplama bakılır. Altına inince “Azaldı” görünür."
    static let autoAddToggle = "Minimumun altına inince markete ekle"
    static let autoAddFooter = "Kapalıyken eşik, market listesine ürün eklemez. Açınca eksik miktar bir kez yazılır."
    static let lowStockToggle = "Düşük stok bildirimi"
    static let dateReminderToggle = "Tarih hatırlatması"
    static let dateReminderScheduleToggle = "Standart hatırlatma programı"
    static let dateReminderFooter = "Tavsiye edilen tarih için 2 gün önce ve o gün. Son tüketim tarihi için 1 gün önce ve o gün. Bu bir hatırlatmadır."
    static let notificationPermissionDenied = "Bildirim izni kapalı. Evdekiler çalışmaya devam eder; hatırlatma gönderilmez."
    static let lowStockNoticeTitle = "Evdekiler"

    static func lowStockNoticeBody(name: String) -> String {
        "\(name) minimum miktara ulaştı."
    }

    static func reminderBestBefore(name: String, day: String) -> String {
        "\(name): girdiğin tavsiye edilen tarih \(day)."
    }

    static func reminderUseBy(name: String, day: String) -> String {
        "\(name): girdiğin son tüketim tarihi \(day)."
    }

    static func separateUnitMessage(existing: String) -> String {
        "Evdekilerde \(existing) var. Birimler birbirine çevrilemiyor; ayrı satır olarak ekleyebilirsin."
    }

    /// Strings a person can read. Technical identifiers stay out of this list.
    static let userFacing: [String] = [
        screenTitle, usesStock, approachingExpiry, conflict, offline, loadFailedTitle, loadFailed, refreshFailed,
        retry, loading, emptyTitle, empty, addIngredient, addAccessibility, saveFailedTitle, saveFailed, rejected,
        unitMismatch, unitChoice, unknownUnit, duplicateRow, finishedTitle, finishedMessage, addToMarket,
        missingMinimum, deleteItem, noMinimum, personalBanner, transferTitle, transferMessage, transferMove,
        transferCopy, transferKeep, covered, computeMissing, showFullNeed, consume, restock, useServer, reapplyMine,
        separateUnit, missingPantry, incompatibleCount, pending, failed, failedMessage, discardFailed, conflictBadge,
        unmatched, lowStock, outOfStock, whichIngredient, ingredientFooter, dateSection, dateFooter,
        pastUseBy, pastBestBefore, cookConfirmTitle, cookConfirmMessage, cookConfirm, cookDecline,
        cookSectionDeduct, cookSectionShort, cookSectionMissing, cookSectionMismatch, cookAddAll, cookAdded,
        cookUnchanged, cookExcludeHint, cookCancelHint, cookDeductHint,
        cookFull(deducted: "200 g", remaining: "300 g"),
        cookPartial(deducted: "400 g", shortfall: "0,6 kg"),
        cookNotDeducted(shortfall: "2 adet"),
        cookLeftOut,
        cookAddNamed("Domates"), cookConfirmed(3), stillToBuy("1 adet"),
        cookLocationHint, cookDeferred, cookAlready,
        locationInventory([("Kiler", "10"), ("Buzdolabı", "4"), ("Dondurucu", "8")]),
        cookFromLocations(["Kiler'den 1 adet"]),
        cookFromLocations(["Kiler'den 3 adet", "Buzdolabı'ndan 1 adet"], shortfall: "1 adet"),
        PantryLocationTabs.emptyMessage(for: .refrigerator),
        addMissingToMarket, minimumFooter, autoAddToggle, autoAddFooter, lowStockToggle, dateReminderToggle,
        dateReminderScheduleToggle, dateReminderFooter, notificationPermissionDenied, lowStockNoticeTitle,
        lowStockNoticeBody(name: "Süt"), reminderBestBefore(name: "Süt", day: "9 Ekim 2026"),
        reminderUseBy(name: "Süt", day: "9 Ekim 2026"),
    ]
}

enum PantryLocation: String, CaseIterable, Codable, Identifiable, Sendable {
    case pantry, refrigerator, freezer, other
    var id: String { rawValue }
    var title: String {
        switch self { case .pantry: "Kiler"; case .refrigerator: "Buzdolabı"; case .freezer: "Dondurucu"; case .other: "Diğer" }
    }

    /// Ablative used in the cook sheet: "Kiler'den 1 adet düşülür".
    var ablative: String {
        switch self {
        case .pantry: "Kiler'den"
        case .refrigerator: "Buzdolabı'ndan"
        case .freezer: "Dondurucu'dan"
        case .other: "Diğer'den"
        }
    }

    /// Earlier in cook deduction when two rows share a calendar day.
    var consumptionRank: Int {
        switch self {
        case .pantry: 0
        case .refrigerator: 1
        case .freezer: 2
        case .other: 3
        }
    }
}

/// Evdekiler tabs. `all` is the unfiltered list. The others are `PantryLocation`.
enum PantryLocationFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case pantry
    case refrigerator
    case freezer
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "Tümü"
        case .pantry, .refrigerator, .freezer, .other:
            PantryLocation(rawValue: rawValue)?.title ?? rawValue
        }
    }

    var location: PantryLocation? {
        PantryLocation(rawValue: rawValue)
    }

    /// A location tab preselects that place. Tümü keeps the form default.
    var preselectedLocation: PantryLocation? { location }
}

struct PantryListedItem: Equatable, Sendable {
    var id: String
    var name: String
    var location: PantryLocation
}

/// Filters the pantry list. Market is not filtered by these tabs.
enum PantryLocationTabs {
    static func counts(_ items: [PantryListedItem]) -> [PantryLocationFilter: Int] {
        var result: [PantryLocationFilter: Int] = [.all: items.count]
        for location in PantryLocation.allCases {
            guard let tab = PantryLocationFilter(rawValue: location.rawValue) else { continue }
            result[tab] = items.filter { $0.location == location }.count
        }
        return result
    }

    static func visible(_ items: [PantryListedItem], tab: PantryLocationFilter, search: String) -> [PantryListedItem] {
        items.filter { item in
            let inTab = tab.location == nil || item.location == tab.location
            let matches = search.isEmpty || item.name.localizedCaseInsensitiveContains(search)
            return inTab && matches
        }
    }

    static func emptyMessage(for tab: PantryLocationFilter) -> String {
        if tab == .all { return PantryCopy.empty }
        return "\(tab.title) konumunda malzeme yok."
    }

    static func accessibilityLabel(tab: PantryLocationFilter, count: Int, selected: Bool) -> String {
        let selection = selected ? "seçili" : "seçili değil"
        return "\(tab.title), \(count) malzeme, \(selection)"
    }
}

/// Last Evdekiler tab for this process. Not written to disk and not a schema field.
enum PantryLocationTabSession {
    static var selected: PantryLocationFilter = .all
}

// MARK: - Dates

/// Date kind the user copied from the package. `useBy` and `bestBefore` stay distinct.
/// Neither kind is a food-safety verdict.
enum PantryDateType: String, Codable, CaseIterable, Identifiable, Sendable {
    case bestBefore
    case useBy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .useBy: "Son tüketim tarihi (STT)"
        case .bestBefore: "Tavsiye edilen tüketim tarihi (TETT)"
        }
    }

    var shortTitle: String {
        switch self {
        case .useBy: "Son tüketim"
        case .bestBefore: "Tavsiye edilen"
        }
    }
}

/// Calendar days as `YYYY-MM-DD`. The stored value is the string. A `Date` exists only
/// at the date-picker edge, and it is read back with the same calendar that built it.
enum PantryDay {
    /// Fixed calendar for comparing two calendar-day strings. Not the device zone.
    private static let comparison: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        if let zone = TimeZone(secondsFromGMT: 0) {
            calendar.timeZone = zone
        }
        return calendar
    }()

    /// `YYYY-MM-DD` when `text` is that day and a real Gregorian date. Otherwise nil.
    static func canonical(_ text: String?) -> String? {
        guard let text, text.count == 10 else { return nil }
        guard date(from: text, calendar: comparison) != nil else { return nil }
        return text
    }

    /// Day count used only to compare two canonical days. Nil when the text is not a day.
    static func ordinal(_ text: String) -> Int? {
        guard let date = date(from: text, calendar: comparison) else { return nil }
        return comparison.ordinality(of: .day, in: .era, for: date)
    }

    static func isBefore(_ lhs: String, _ rhs: String) -> Bool {
        guard let left = ordinal(lhs), let right = ordinal(rhs) else { return false }
        return left < right
    }

    /// Year-month-day of a picker `Date`, using `calendar`. Call this with the calendar
    /// that is showing the picker, then store the string. Do not store the `Date`.
    static func string(from date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Temporary picker value for a stored day. Built in `calendar` so the picker shows that day.
    static func date(from text: String, calendar: Calendar = .current) -> Date? {
        let pieces = text.split(separator: "-").compactMap { Int($0) }
        guard text.count == 10, pieces.count == 3 else { return nil }
        var parts = DateComponents()
        parts.year = pieces[0]
        parts.month = pieces[1]
        parts.day = pieces[2]
        guard let date = calendar.date(from: parts), string(from: date, calendar: calendar) == text else { return nil }
        return date
    }

    static func format(_ day: String, calendar: Calendar) -> String {
        guard let date = date(from: day, calendar: calendar) else { return day }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "d MMMM yyyy"
        return formatter.string(from: date)
    }
}

enum PantryDateStatus: Equatable, Sendable {
    case none
    case upcoming(daysLeft: Int)
    case approaching(daysLeft: Int)
    /// The entered use-by day is before today. Not a statement that the food is unsafe.
    case pastUseBy(daysAgo: Int)
    /// The entered best-before day is before today. Not a freshness or safety verdict.
    case pastBestBefore(daysAgo: Int)

    static let approachingWindowDays = 3

    /// `day` and `today` are `YYYY-MM-DD`. The device time zone does not change either string.
    static func evaluate(type: PantryDateType?, day: String?, today: String) -> PantryDateStatus {
        guard let day, let dayNumber = PantryDay.ordinal(day), let todayNumber = PantryDay.ordinal(today) else { return .none }
        let distance = dayNumber - todayNumber
        if distance < 0 {
            return (type ?? .bestBefore) == .useBy ? .pastUseBy(daysAgo: -distance) : .pastBestBefore(daysAgo: -distance)
        }
        return distance <= approachingWindowDays ? .approaching(daysLeft: distance) : .upcoming(daysLeft: distance)
    }

    var isPastUseBy: Bool { if case .pastUseBy = self { return true }; return false }
    var isApproaching: Bool { if case .approaching = self { return true }; return false }
}

/// What a household write may do with the date. A legacy instant is not turned into a day.
enum PantryOutboundDate: Equatable, Sendable {
    case send(type: PantryDateType?, day: String?)
    case omit

    var sendsDate: Bool {
        if case .omit = self { return false }
        return true
    }

    var dateType: PantryDateType? {
        if case .send(let type, _) = self { return type }
        return nil
    }

    var dateValue: String? {
        if case .send(_, let day) = self { return day }
        return nil
    }

    /// `calendarDay` is the stored `YYYY-MM-DD`. `hasLegacyInstant` means the old `Date` column is set.
    static func make(calendarDay: String?, dateType: PantryDateType?, hasLegacyInstant: Bool) -> PantryOutboundDate {
        if let day = PantryDay.canonical(calendarDay), let dateType {
            return .send(type: dateType, day: day)
        }
        if hasLegacyInstant {
            return .omit
        }
        return .send(type: nil, day: nil)
    }
}

/// Household cache dates come from the server string. The old local instant is not an input.
enum PantryHouseholdDate {
    static func canonicalDay(serverDateValue: String?) -> String? {
        PantryDay.canonical(serverDateValue)
    }
}

/// One personal row as the upgrade step sees it. No `Date`, so the step cannot guess a day.
struct LegacyPersonalPantryDateRow: Equatable, Sendable {
    var id: UUID
    var isPersonal: Bool
    var hasLegacyDateInstant: Bool
}

/// Deletes personal rows whose date is still the old `Date`. Dateless personal rows stay.
/// Household rows stay. A second call with `alreadyRan` deletes nothing.
enum LegacyPersonalPantryDatePolicy {
    static let markerKey = "mealroutine.pantry.v51.legacyPersonalDatedRowsRemoved"

    static func rowsToDelete(_ rows: [LegacyPersonalPantryDateRow], alreadyRan: Bool) -> Set<UUID> {
        guard !alreadyRan else { return [] }
        var ids = Set<UUID>()
        for row in rows where row.isPersonal && row.hasLegacyDateInstant {
            ids.insert(row.id)
        }
        return ids
    }
}

/// Date the form loaded. `.legacyInstant` is a household row not yet replaced by the server day.
enum PantryDateAuthority: Equatable, Sendable {
    case day(PantryDateType, String)
    case none
    case legacyInstant
}

/// What save does with the date. `.leave` does not clear and does not invent a day.
enum PantryDateEdit: Equatable, Sendable {
    case set(PantryDateType, String)
    case clear
    case leave

    var storedType: PantryDateType? {
        if case .set(let type, _) = self { return type }
        return nil
    }

    var storedDay: String? {
        if case .set(_, let day) = self { return day }
        return nil
    }
}

enum PantryDateForm {
    static func edit(authority: PantryDateAuthority, hasDate: Bool, type: PantryDateType, pickedDay: String?) -> PantryDateEdit {
        if hasDate, let day = PantryDay.canonical(pickedDay) {
            return .set(type, day)
        }
        if case .legacyInstant = authority {
            return .leave
        }
        return .clear
    }
}

// MARK: - Row presentation

enum PantryBadgeTone: String, Equatable, Sendable {
    case info
    case warning
    case critical
}

struct PantryBadge: Equatable, Hashable, Sendable {
    var text: String
    var symbol: String
    var tone: PantryBadgeTone
}

enum PantrySyncMark: Equatable, Sendable {
    case synced
    case pending
    case conflict
    case failed
}

/// Everything one pantry row shows and speaks. Pure, so the copy and the warnings are testable.
struct PantryRowPresentation: Equatable, Sendable {
    var title: String
    var amount: String
    var location: String
    var minimum: String?
    var date: String?
    var badges: [PantryBadge]
    var accessibilityLabel: String

    static func make(
        name: String,
        ingredientResolved: Bool,
        quantity: Double,
        unit: String,
        location: PantryLocation,
        minimumQuantity: Double?,
        dateType: PantryDateType?,
        dateValue: String?,
        sync: PantrySyncMark = .synced,
        today: String,
        lowStockQuantity: Double? = nil,
        calendar: Calendar = .current
    ) -> PantryRowPresentation {
        let amount = QuantityFormat.quantityAndUnit(quantity: quantity, unit: unit)
        let minimum = minimumQuantity.map { "Minimum \(QuantityFormat.quantityAndUnit(quantity: $0, unit: unit))" }
        let status = PantryDateStatus.evaluate(type: dateType, day: dateValue, today: today)
        let type = dateType ?? .bestBefore
        let dateText = dateValue.flatMap { day in
            PantryDay.canonical(day).map { "\(type.title): \(PantryDay.format($0, calendar: calendar))\(relativeSuffix(status))" }
        }

        var badges: [PantryBadge] = []
        switch status {
        case .pastUseBy:
            badges.append(PantryBadge(text: PantryCopy.pastUseBy, symbol: "exclamationmark.octagon.fill", tone: .critical))
        case .pastBestBefore:
            badges.append(PantryBadge(text: PantryCopy.pastBestBefore, symbol: "leaf", tone: .warning))
        case .approaching:
            badges.append(type == .useBy
                ? PantryBadge(text: "Son tüketim tarihi yaklaşıyor", symbol: "clock.badge.exclamationmark", tone: .warning)
                : PantryBadge(text: "Tavsiye edilen tarih yaklaşıyor", symbol: "clock", tone: .info))
        case .none, .upcoming:
            break
        }
        let compared = lowStockQuantity ?? quantity
        if quantity <= 0 {
            badges.append(PantryBadge(text: PantryCopy.outOfStock, symbol: "tray", tone: .warning))
        } else if let minimumQuantity, compared <= minimumQuantity {
            badges.append(PantryBadge(text: PantryCopy.lowStock, symbol: "arrow.down.circle", tone: .warning))
        }
        if !ingredientResolved {
            badges.append(PantryBadge(text: PantryCopy.unmatched, symbol: "questionmark.circle", tone: .info))
        }
        switch sync {
        case .synced: break
        case .pending: badges.append(PantryBadge(text: PantryCopy.pending, symbol: "arrow.triangle.2.circlepath", tone: .info))
        case .conflict: badges.append(PantryBadge(text: PantryCopy.conflictBadge, symbol: "exclamationmark.arrow.triangle.2.circlepath", tone: .warning))
        case .failed: badges.append(PantryBadge(text: PantryCopy.failed, symbol: "xmark.icloud", tone: .critical))
        }

        let spoken = [name, amount, location.title, minimum, dateText].compactMap { $0 } + badges.map { $0.text }
        return PantryRowPresentation(
            title: name,
            amount: amount,
            location: location.title,
            minimum: minimum,
            date: dateText,
            badges: badges,
            accessibilityLabel: spoken.joined(separator: ", ")
        )
    }

    private static func relativeSuffix(_ status: PantryDateStatus) -> String {
        switch status {
        case .approaching(let days):
            switch days {
            case 0: return " (bugün)"
            case 1: return " (yarın)"
            default: return " (\(days) gün kaldı)"
            }
        case .pastUseBy(let days), .pastBestBefore(let days):
            return days == 1 ? " (dün)" : " (\(days) gün önce)"
        case .none, .upcoming:
            return ""
        }
    }
}

// MARK: - Bitti

enum PantryFinishedChoice: String, Equatable, Sendable {
    case addToMarket
    case missingAgainstMinimum
    case deleteItem
}

enum PantryFinishedFlow {
    /// Cancel (`nil`) keeps the current stock. Choosing an option is what zeroes it.
    static func quantity(current: Double, choice: PantryFinishedChoice?) -> Double {
        choice == nil ? current : 0
    }
}

enum PantryFinishedMath {
    /// Missing amount against the optional minimum. Nil when the user never set one.
    /// `quantity` is the total still in every location after the chosen row is zeroed.
    static func shortage(quantity: Double, minimum: Double?) -> Double? {
        guard let minimum, minimum >= 0 else { return nil }
        return max(0, minimum - max(0, quantity))
    }
}

// MARK: - Location identity

/// Date rule when two rows become one. `kept` is the row that already occupies the place.
/// Both undated stays undated. One dated side keeps that pair.
/// The same date type keeps the earlier `YYYY-MM-DD`.
/// `bestBefore` and `useBy` are not converted: the kept type and day stay, and the other type is dropped.
enum PantryDateMerge {
    static func keeping(
        _ kept: (type: PantryDateType, day: String)?,
        incoming: (type: PantryDateType, day: String)?
    ) -> (type: PantryDateType, day: String)? {
        switch (kept, incoming) {
        case (nil, nil):
            return nil
        case (nil, let incoming?):
            return incoming
        case (let kept?, nil):
            return kept
        case (let kept?, let incoming?):
            guard kept.type == incoming.type else { return kept }
            return PantryDay.isBefore(incoming.day, kept.day) ? incoming : kept
        }
    }
}

struct PantryGroupRow: Equatable, Sendable {
    var id: String
    var ingredientId: String
    var quantity: Double
    var unit: String
    var location: PantryLocation
    var minimumQuantity: Double?
    var autoAddToGrocery: Bool
    var dateType: PantryDateType?
    var dateValue: String?
}

struct PantrySiblingUpdate: Equatable, Sendable {
    var id: String
    var minimumQuantity: Double?
    var autoAddToGrocery: Bool
}

enum PantrySiblingMode: Equatable, Sendable {
    /// Create: max minimum, OR the auto-add flag. Never lowers, never turns the flag off.
    case raise
    /// Edit: the saved values replace every sibling, including a lower minimum or a flag turned off.
    case replace
}

/// One ingredient and unit bucket, summed across locations.
/// Reads use the max minimum (converted) and the OR of auto-add when stored siblings still differ.
/// A create or an edit then writes that one value onto every sibling. No extra column.
enum PantryGroupStock {
    static func sameIngredient(_ lhs: String, _ rhs: String, dictionary: IngredientDictionary = .shared) -> Bool {
        let left = dictionary.canonicalId(lhs)
        let right = dictionary.canonicalId(rhs)
        if let left, let right { return left == right }
        return lhs == rhs
    }

    static func group(_ rows: [PantryGroupRow], ingredientId: String, unit: String, dictionary: IngredientDictionary = .shared) -> [PantryGroupRow] {
        rows.filter { sameIngredient($0.ingredientId, ingredientId, dictionary: dictionary) && PantryUnitPolicy.compatible($0.unit, unit) }
    }

    static func total(_ rows: [PantryGroupRow], unit: String) -> Double {
        PantryUnitPolicy.snap(rows.reduce(0) { sum, row in
            sum + (PantryUnitPolicy.converted(row.quantity, from: row.unit, to: unit) ?? 0)
        })
    }

    /// Highest stored minimum, converted into `unit`. Nil only when every sibling has none.
    static func effectiveMinimum(_ rows: [PantryGroupRow], unit: String) -> Double? {
        rows.reduce(nil) { best, row in
            raisedMinimum(current: best, incoming: row.minimumQuantity.flatMap { PantryUnitPolicy.converted($0, from: row.unit, to: unit) })
        }
    }

    static func effectiveAutoAdd(_ rows: [PantryGroupRow]) -> Bool {
        rows.contains { $0.autoAddToGrocery }
    }

    static func raisedMinimum(current: Double?, incoming: Double?) -> Double? {
        switch (current, incoming) {
        case (nil, nil): return nil
        case (nil, let incoming?): return incoming
        case (let current?, nil): return current
        case (let current?, let incoming?): return max(current, incoming)
        }
    }

    /// Notify-once key for the ingredient and bucket. Old per-row keys do not match, so one extra notice can fire after this upgrade.
    static func alertKey(ingredientId: String, unit: String, dictionary: IngredientDictionary = .shared) -> String {
        let id = GroceryMerger.shoppingIngredientId(ingredientId, dictionary: dictionary)
        return "\(id)|\(GroceryMerger.unitBucket(unit))"
    }

    static func prefill(_ rows: [PantryGroupRow], ingredientId: String, unit: String, dictionary: IngredientDictionary = .shared) -> (minimum: Double?, autoAdd: Bool) {
        let rows = group(rows, ingredientId: ingredientId, unit: unit, dictionary: dictionary)
        return (effectiveMinimum(rows, unit: unit), effectiveAutoAdd(rows))
    }

    static func updates(
        rows: [PantryGroupRow],
        ingredientId: String,
        unit: String,
        minimum: Double?,
        autoAdd: Bool,
        mode: PantrySiblingMode,
        dictionary: IngredientDictionary = .shared
    ) -> [PantrySiblingUpdate] {
        group(rows, ingredientId: ingredientId, unit: unit, dictionary: dictionary).map { row in
            let incoming = minimum.flatMap { PantryUnitPolicy.converted($0, from: unit, to: row.unit) }
            switch mode {
            case .raise:
                return PantrySiblingUpdate(
                    id: row.id,
                    minimumQuantity: raisedMinimum(current: row.minimumQuantity, incoming: incoming),
                    autoAddToGrocery: row.autoAddToGrocery || autoAdd
                )
            case .replace:
                return PantrySiblingUpdate(id: row.id, minimumQuantity: incoming, autoAddToGrocery: autoAdd)
            }
        }
    }
}

// MARK: - Personal → household

enum PantryTransferChoice: String, Equatable, Sendable {
    case move
    case copy
    case keepSeparate
}

enum PantryTransferPolicy {
    static let resolvedKey = "mealroutine.pantryTransfer.resolved"

    /// Test mode never offers: its household is fake and a reset wipes it, so moved rows would vanish.
    static func shouldOffer(personalCount: Int, householdId: UUID?, resolvedHouseholdId: String?, testMode: Bool = false) -> Bool {
        guard !testMode, personalCount > 0, let householdId else { return false }
        return resolvedHouseholdId != householdId.uuidString
    }
}

// MARK: - Units

enum PantryUnitDecision: Equatable, Sendable {
    case merge(quantity: Double, unit: String)
    case separate
    case choiceRequired(existingUnit: String)
    case invalid
}

enum PantryUnitPolicy {
    static let knownCodes: Set<String> = ["g", "kg", "ml", "l", "piece", "tbsp", "tsp", "clove", "pinch", "slice", "sprig", "toTaste"]
    /// Order of the unit picker. Every entry is a known code; there is no free-text unit.
    static let pickerUnits = ["piece", "g", "kg", "ml", "l", "tbsp", "tsp", "clove", "slice", "sprig", "pinch", "toTaste"]

    static func isKnown(_ unit: String) -> Bool {
        knownCodes.contains(UnitNormalization.parse(unit).code)
    }

    static func compatible(_ lhs: String, _ rhs: String) -> Bool {
        let left = UnitNormalization.parse(lhs)
        let right = UnitNormalization.parse(rhs)
        if left.code.isEmpty || right.code.isEmpty { return false }
        if let family = left.family, family == right.family { return true }
        return left.code == right.code
    }

    static func converted(_ value: Double, from: String, to: String) -> Double? {
        guard compatible(from, to) else { return nil }
        let source = UnitNormalization.parse(from)
        let target = UnitNormalization.parse(to)
        if let family = source.family, family == target.family, target.basePerUnit != 0 {
            return snap(value * source.basePerUnit / target.basePerUnit)
        }
        return snap(value)
    }

    /// Unknown units are rejected outright. `confirmSeparate` only means "keep a known but
    /// incompatible unit on its own row"; it never lets an unknown unit through.
    static func decision(
        existingUnit: String?,
        existingQuantity: Double,
        incomingUnit: String,
        incomingQuantity: Double,
        confirmSeparate: Bool
    ) -> PantryUnitDecision {
        guard isKnown(incomingUnit) else { return .invalid }
        guard let existingUnit else { return .separate }
        if compatible(existingUnit, incomingUnit) {
            let added = converted(incomingQuantity, from: incomingUnit, to: existingUnit) ?? incomingQuantity
            let code = UnitNormalization.parse(existingUnit).code
            return .merge(quantity: snap(existingQuantity + added), unit: code)
        }
        if confirmSeparate { return .separate }
        return .choiceRequired(existingUnit: UnitNormalization.parse(existingUnit).code)
    }

    static func consume(stockQuantity: Double, stockUnit: String, amount: Double, amountUnit: String) -> Double? {
        guard let taken = converted(amount, from: amountUnit, to: stockUnit) else { return nil }
        return snap(max(0, stockQuantity - taken))
    }

    static func restock(stockQuantity: Double, stockUnit: String, amount: Double, amountUnit: String) -> Double? {
        guard let added = converted(amount, from: amountUnit, to: stockUnit) else { return nil }
        return snap(stockQuantity + added)
    }

    /// Quantity to store after an edit. Switching g → kg without retyping keeps the same stock.
    static func editedQuantity(previousQuantity: Double, previousUnit: String, typedQuantity: Double, newUnit: String) -> Double {
        let canonical = UnitNormalization.parse(newUnit).code
        if compatible(previousUnit, canonical), UnitNormalization.parse(previousUnit).code != canonical,
           abs(typedQuantity - previousQuantity) < 0.001,
           let converted = converted(previousQuantity, from: previousUnit, to: canonical) {
            return converted
        }
        return typedQuantity
    }

    /// Thousandths, matching `GroceryMerger.roundedQuantity`.
    static func snap(_ value: Double) -> Double {
        (value * 1_000).rounded() / 1_000
    }
}

// MARK: - Market

struct PantryMarketLine: Equatable, Sendable {
    var ingredientId: String
    var quantity: Double?
    var unit: String
    var isChecked: Bool
    var preserve: Bool
}

struct PantryMarketAdjustment: Equatable, Sendable {
    var quantity: Double?
    var unit: String
    var incompatible: Bool
    var coveredByPantry: Bool
    var applied: Bool
}

/// Subtracts pantry stock from recipe needs. Checked and preserved rows stay as written.
/// Fully covered needs become zero instead of disappearing. A second call on the same
/// recipe needs returns the same remainder; it does not subtract again.
/// Lines meet only on a shared dictionary id; an id the dictionary cannot resolve matches nothing.
enum PantryMarketCoverage {
    static func adjust(
        _ lines: [PantryMarketLine],
        pantry: [PantryCoverageLine],
        dictionary: IngredientDictionary = .shared
    ) -> [PantryMarketAdjustment] {
        var stock = pantry
        let stockKeys = pantry.map { dictionary.canonicalId($0.ingredientId) }
        return lines.map { line in
            if line.preserve || line.isChecked {
                return PantryMarketAdjustment(quantity: line.quantity, unit: line.unit, incompatible: false, coveredByPantry: false, applied: false)
            }
            guard let required = line.quantity, let key = dictionary.canonicalId(line.ingredientId) else {
                return PantryMarketAdjustment(quantity: line.quantity, unit: line.unit, incompatible: false, coveredByPantry: false, applied: false)
            }
            let sameIngredient = stock.indices.filter { stockKeys[$0] == key }
            let indexes = sameIngredient.filter { PantryUnitPolicy.compatible(stock[$0].unit, line.unit) }
            guard !indexes.isEmpty else {
                return PantryMarketAdjustment(quantity: required, unit: line.unit, incompatible: !sameIngredient.isEmpty, coveredByPantry: false, applied: false)
            }
            let available = indexes.reduce(0.0) { sum, index in
                sum + (PantryUnitPolicy.converted(stock[index].quantity, from: stock[index].unit, to: line.unit) ?? 0)
            }
            if available + 0.000_1 >= required {
                var still = required
                for index in indexes {
                    if still <= 0.000_1 { break }
                    let have = PantryUnitPolicy.converted(stock[index].quantity, from: stock[index].unit, to: line.unit) ?? 0
                    let take = min(have, still)
                    let used = PantryUnitPolicy.converted(take, from: line.unit, to: stock[index].unit) ?? take
                    stock[index].quantity = PantryUnitPolicy.snap(max(0, stock[index].quantity - used))
                    still = PantryUnitPolicy.snap(max(0, still - take))
                }
                return PantryMarketAdjustment(quantity: 0, unit: line.unit, incompatible: false, coveredByPantry: true, applied: true)
            }
            for index in indexes { stock[index].quantity = 0 }
            return PantryMarketAdjustment(quantity: PantryUnitPolicy.snap(required - available), unit: line.unit, incompatible: false, coveredByPantry: false, applied: true)
        }
    }

    static func idempotencyKey(for needs: [PantryReconcileLine]) -> String {
        let raw = needs.map { "\($0.ingredientId)|\($0.quantity)|\($0.unit)|\($0.checked)" }.joined(separator: ";")
        #if canImport(CryptoKit)
        let digest = SHA256.hash(data: Data(raw.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
        #else
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in raw.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return String(format: "%016llx", hash)
        #endif
    }
}

struct PantryReconcileLine: Equatable, Codable, Sendable {
    var ingredientId: String
    var displayName: String
    var quantity: Double
    var unit: String
    var checked: Bool
}

struct PantryCoverageStamp: Equatable, Sendable {
    var applying: Bool
    var needs: [PantryReconcileLine]
    var incompatibleCount: Int

    static let idle = PantryCoverageStamp(applying: false, needs: [], incompatibleCount: 0)
}

// MARK: - Server clock

/// Pantry `createdAt` / `updatedAt` as the server actually sends them.
///
/// Node `Date.toISOString()` (what `server/` writes for every pantry row) is
/// `2026-10-08T07:12:03.123Z` — always three fractional digits, including `.000`.
/// The same instant without a fraction (`2026-10-08T07:12:03Z`) is also accepted,
/// because household routes strip milliseconds. A JSON number is Unix epoch
/// milliseconds, in case a payload is ever emitted that way. Numbers are never
/// what the server sends today.
///
/// A missing timestamp stays missing. Callers must not substitute `.now`: that
/// makes a server row look freshly written and scrambles last-write ordering.
enum PantryServerClock {
    /// Timestamp to store when a server row lands on a cache row that already exists.
    /// No server clock → keep `existing`.
    static func applying(_ server: Date?, keeping existing: Date) -> Date {
        server ?? existing
    }

    /// Timestamp for a cache row that did not exist yet. Unknown server time is the
    /// Unix epoch, not `.now`, so the new row cannot win a last-write comparison by accident.
    static func inserting(_ server: Date?, createdAt: Date?) -> Date {
        server ?? createdAt ?? Date(timeIntervalSince1970: 0)
    }

    /// ISO-8601 UTC with millisecond precision, matching Node `Date.toISOString()`.
    static func string(from date: Date) -> String {
        let millis = Int64((date.timeIntervalSince1970 * 1000).rounded())
        let instant = Date(timeIntervalSince1970: Double(millis) / 1000)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: instant)
        var fraction = Int(millis % 1000)
        if fraction < 0 { fraction += 1000 }
        return String(
            format: "%04d-%02d-%02dT%02d:%02d:%02d.%03dZ",
            parts.year ?? 0,
            parts.month ?? 0,
            parts.day ?? 0,
            parts.hour ?? 0,
            parts.minute ?? 0,
            parts.second ?? 0,
            fraction
        )
    }

    static func parse(_ text: String) -> Date? {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.count >= 20, let tIndex = raw.firstIndex(of: "T") else { return nil }
        let body: String
        let offsetSeconds: Int
        if raw.hasSuffix("Z") || raw.hasSuffix("z") {
            body = String(raw.dropLast())
            offsetSeconds = 0
        } else {
            let timePart = raw[raw.index(after: tIndex)...]
            guard let sign = timePart.lastIndex(where: { $0 == "+" || $0 == "-" }) else { return nil }
            guard let offset = timeZoneOffsetSeconds(String(raw[sign...])) else { return nil }
            body = String(raw[..<sign])
            offsetSeconds = offset
        }
        let halves = body.split(separator: "T", maxSplits: 1, omittingEmptySubsequences: false)
        guard halves.count == 2 else { return nil }
        let datePieces = halves[0].split(separator: "-", omittingEmptySubsequences: false)
        guard datePieces.count == 3,
              datePieces[0].count == 4, let year = Int(datePieces[0]),
              datePieces[1].count == 2, let month = Int(datePieces[1]),
              datePieces[2].count == 2, let day = Int(datePieces[2]) else { return nil }
        let timeAndFraction = halves[1].split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let clock = timeAndFraction[0].split(separator: ":", omittingEmptySubsequences: false)
        guard clock.count == 3,
              clock[0].count == 2, let hour = Int(clock[0]),
              clock[1].count == 2, let minute = Int(clock[1]),
              clock[2].count == 2, let second = Int(clock[2]) else { return nil }
        guard (1...12).contains(month), (1...31).contains(day),
              (0...23).contains(hour), (0...59).contains(minute), (0...59).contains(second) else { return nil }
        var fraction = 0.0
        if timeAndFraction.count == 2 {
            let digits = timeAndFraction[1]
            guard !digits.isEmpty, digits.allSatisfy({ $0.isNumber }) else { return nil }
            guard let value = Double("0." + digits) else { return nil }
            fraction = value
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        guard let utc = calendar.date(from: components) else { return nil }
        return utc.addingTimeInterval(fraction).addingTimeInterval(TimeInterval(-offsetSeconds))
    }

    static func parseEpochMilliseconds(_ value: Double) -> Date? {
        guard value.isFinite else { return nil }
        return Date(timeIntervalSince1970: value / 1000)
    }

    /// Absent or JSON null → nil. A present value that is not a timestamp throws,
    /// so the row is rejected instead of stored with a made-up clock.
    static func decodeIfPresent<Key: CodingKey>(_ container: KeyedDecodingContainer<Key>, forKey key: Key) throws -> Date? {
        guard container.contains(key) else { return nil }
        if try container.decodeNil(forKey: key) { return nil }
        if let text = try? container.decode(String.self, forKey: key) {
            guard let date = parse(text) else {
                throw DecodingError.dataCorruptedError(
                    forKey: key,
                    in: container,
                    debugDescription: "Unreadable pantry timestamp '\(text)'. Expected ISO-8601."
                )
            }
            return date
        }
        if let millis = try? container.decode(Double.self, forKey: key) {
            guard let date = parseEpochMilliseconds(millis) else {
                throw DecodingError.dataCorruptedError(
                    forKey: key,
                    in: container,
                    debugDescription: "Unreadable pantry epoch milliseconds."
                )
            }
            return date
        }
        throw DecodingError.dataCorruptedError(
            forKey: key,
            in: container,
            debugDescription: "Pantry timestamp must be an ISO-8601 string or epoch milliseconds."
        )
    }

    static func install(on decoder: JSONDecoder) {
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            if let text = try? container.decode(String.self) {
                guard let date = parse(text) else {
                    throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unreadable pantry timestamp '\(text)'.")
                }
                return date
            }
            if let millis = try? container.decode(Double.self), let date = parseEpochMilliseconds(millis) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Pantry timestamp must be ISO-8601 or epoch milliseconds.")
        }
    }

    private static func timeZoneOffsetSeconds(_ suffix: String) -> Int? {
        guard let signChar = suffix.first, signChar == "+" || signChar == "-" else { return nil }
        let sign = signChar == "+" ? 1 : -1
        let rest = suffix.dropFirst()
        if rest.contains(":") {
            let pieces = rest.split(separator: ":", omittingEmptySubsequences: false)
            guard pieces.count == 2, pieces[0].count == 2, pieces[1].count == 2,
                  let hour = Int(pieces[0]), let minute = Int(pieces[1]),
                  (0...23).contains(hour), (0...59).contains(minute) else { return nil }
            return sign * (hour * 3600 + minute * 60)
        }
        guard rest.count == 2 || rest.count == 4, rest.allSatisfy({ $0.isNumber }) else { return nil }
        guard let hour = Int(rest.prefix(2)), (0...23).contains(hour) else { return nil }
        var minute = 0
        if rest.count == 4 {
            guard let parsed = Int(rest.suffix(2)), (0...59).contains(parsed) else { return nil }
            minute = parsed
        }
        return sign * (hour * 3600 + minute * 60)
    }
}

// MARK: - Wire format

/// One household pantry row as `GET /v1/households/:id/pantry` returns it.
struct PantryRemoteItem: Codable, Equatable, Sendable {
    var id: UUID
    var householdId: UUID
    var ingredientId: String
    var displayName: String
    var quantity: Double
    var unit: String
    var location: PantryLocation
    var minimumQuantity: Double?
    /// Household flag from `0013`. Missing on an older payload means off.
    var autoAddToGrocery: Bool
    var dateType: PantryDateType?
    var dateValue: String?
    /// When false, the server body omits the date keys so a legacy instant is not written back.
    var sendsDate: Bool
    var version: Int
    var createdAt: Date?
    var updatedAt: Date?

    init(
        id: UUID,
        householdId: UUID,
        ingredientId: String,
        displayName: String,
        quantity: Double,
        unit: String,
        location: PantryLocation,
        minimumQuantity: Double?,
        autoAddToGrocery: Bool = false,
        dateType: PantryDateType?,
        dateValue: String?,
        version: Int,
        sendsDate: Bool = true,
        createdAt: Date? = nil,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.householdId = householdId
        self.ingredientId = ingredientId
        self.displayName = displayName
        self.quantity = quantity
        self.unit = unit
        self.location = location
        self.minimumQuantity = minimumQuantity
        self.autoAddToGrocery = autoAddToGrocery
        self.dateType = dateType
        self.dateValue = dateValue
        self.sendsDate = sendsDate
        self.version = version
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, householdId, ingredientId, displayName, quantity, unit, location, minimumQuantity
        case autoAddToGrocery, dateType, dateValue, sendsDate, version, createdAt, updatedAt
        case bestBefore, revision
    }

    /// Also reads payloads queued by the pre-gate build (`bestBefore`, `revision`) so nothing queued is lost.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        householdId = try container.decode(UUID.self, forKey: .householdId)
        ingredientId = try container.decode(String.self, forKey: .ingredientId)
        displayName = try container.decode(String.self, forKey: .displayName)
        quantity = try container.decode(Double.self, forKey: .quantity)
        unit = try container.decode(String.self, forKey: .unit)
        location = (try? container.decode(PantryLocation.self, forKey: .location)) ?? .other
        minimumQuantity = try container.decodeIfPresent(Double.self, forKey: .minimumQuantity)
        autoAddToGrocery = try container.decodeIfPresent(Bool.self, forKey: .autoAddToGrocery) ?? false
        if let value = try container.decodeIfPresent(String.self, forKey: .dateValue) {
            dateValue = value
            dateType = try container.decodeIfPresent(PantryDateType.self, forKey: .dateType) ?? .bestBefore
        } else if let legacy = try container.decodeIfPresent(String.self, forKey: .bestBefore) {
            dateValue = legacy
            dateType = .bestBefore
        } else {
            dateValue = nil
            dateType = nil
        }
        sendsDate = try container.decodeIfPresent(Bool.self, forKey: .sendsDate) ?? true
        version = try container.decodeIfPresent(Int.self, forKey: .version)
            ?? container.decodeIfPresent(Int.self, forKey: .revision)
            ?? 1
        // Not `decode(Date.self)`: `.iso8601` rejects fractional seconds, and `try?`
        // used to turn that into nil. A bad clock fails the row; a missing one stays nil.
        createdAt = try PantryServerClock.decodeIfPresent(container, forKey: .createdAt)
        updatedAt = try PantryServerClock.decodeIfPresent(container, forKey: .updatedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(householdId, forKey: .householdId)
        try container.encode(ingredientId, forKey: .ingredientId)
        try container.encode(displayName, forKey: .displayName)
        try container.encode(quantity, forKey: .quantity)
        try container.encode(unit, forKey: .unit)
        try container.encode(location, forKey: .location)
        try container.encodeIfPresent(minimumQuantity, forKey: .minimumQuantity)
        try container.encode(autoAddToGrocery, forKey: .autoAddToGrocery)
        try container.encodeIfPresent(dateType, forKey: .dateType)
        try container.encodeIfPresent(dateValue, forKey: .dateValue)
        if sendsDate == false { try container.encode(false, forKey: .sendsDate) }
        try container.encode(version, forKey: .version)
        if let createdAt { try container.encode(PantryServerClock.string(from: createdAt), forKey: .createdAt) }
        if let updatedAt { try container.encode(PantryServerClock.string(from: updatedAt), forKey: .updatedAt) }
    }
}

/// Body for `POST .../pantry/items` and `PATCH .../pantry/items/:id`. The server schema is strict:
/// `householdId`, `version` and timestamps are never sent, and a cleared date is sent as `null`.
/// `sendsDate == false` omits the date keys so a legacy instant is not written back.
struct PantryItemBody: Encodable, Equatable, Sendable {
    var id: UUID?
    var ingredientId: String
    var displayName: String
    var quantity: Double
    var unit: String
    var location: PantryLocation
    var minimumQuantity: Double?
    var autoAddToGrocery: Bool = false
    var dateType: PantryDateType?
    var dateValue: String?
    var confirmSeparate: Bool?
    /// Local only. Not a server field. False omits `dateType` and `dateValue` from the body.
    var sendsDate: Bool = true

    static func create(_ item: PantryRemoteItem, confirmSeparate: Bool) -> PantryItemBody {
        PantryItemBody(
            id: item.id,
            ingredientId: item.ingredientId,
            displayName: item.displayName,
            quantity: item.quantity,
            unit: item.unit,
            location: item.location,
            minimumQuantity: item.minimumQuantity,
            autoAddToGrocery: item.autoAddToGrocery,
            dateType: item.sendsDate && item.dateValue != nil ? item.dateType : nil,
            dateValue: item.sendsDate && item.dateType != nil ? item.dateValue : nil,
            confirmSeparate: confirmSeparate ? true : nil,
            sendsDate: item.sendsDate
        )
    }

    static func patch(_ item: PantryRemoteItem) -> PantryItemBody {
        var body = create(item, confirmSeparate: false)
        body.id = nil
        return body
    }

    private enum CodingKeys: String, CodingKey {
        case id, ingredientId, displayName, quantity, unit, location, minimumQuantity, autoAddToGrocery, dateType, dateValue, confirmSeparate
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(id?.uuidString.lowercased(), forKey: .id)
        try container.encode(ingredientId, forKey: .ingredientId)
        try container.encode(displayName, forKey: .displayName)
        try container.encode(quantity, forKey: .quantity)
        try container.encode(unit, forKey: .unit)
        try container.encode(location, forKey: .location)
        try container.encode(minimumQuantity, forKey: .minimumQuantity)
        try container.encode(autoAddToGrocery, forKey: .autoAddToGrocery)
        if sendsDate {
            try container.encode(dateType, forKey: .dateType)
            try container.encode(dateValue, forKey: .dateValue)
        }
        try container.encodeIfPresent(confirmSeparate, forKey: .confirmSeparate)
    }
}

/// Server error body on pantry routes: `{ error, recovery, current? }`.
struct PantryErrorBody: Decodable, Sendable {
    var error: String
    var recovery: String?
    var current: PantryRemoteItem?
}

enum PantrySyncError: Error, Equatable {
    /// Stale `baseVersion`. Carries the server row so the user can see what won.
    case conflict(current: PantryRemoteItem?)
    case unitChoice
    case notFound
    /// Validation or permission failure. Retrying the same request cannot succeed.
    case rejected(code: String)
    case failed

    /// Maps a pantry error response. Nil means "transient, retry later".
    static func classify(status: Int, body: PantryErrorBody?) -> PantrySyncError? {
        let code = body?.error ?? ""
        switch (status, code) {
        case (409, "conflict"): return .conflict(current: body?.current)
        case (409, "pantry_unit_choice"): return .unitChoice
        case (404, _): return .notFound
        case (429, _), (401, _), (500..., _): return nil
        default:
            switch body?.recovery {
            case "fix-input", "refresh-household", "new-key", "choose-unit": return .rejected(code: code.isEmpty ? "http_\(status)" : code)
            case "retry-later", "reauthenticate": return nil
            default: return (400..<500).contains(status) ? .rejected(code: code.isEmpty ? "http_\(status)" : code) : nil
            }
        }
    }
}

/// One queued pantry mutation. The work item's id is the Idempotency-Key and never changes.
struct PantryQueuedPayload: Codable, Equatable, Sendable {
    var action: String
    var householdID: UUID
    /// Values the user saved, as of the moment of the edit.
    var item: PantryRemoteItem?
    /// Server version this edit was made on. Nil for creates.
    var baseVersion: Int?
    var confirmSeparate: Bool
    /// Set when the send hit a stale version. The server row that won.
    var serverItem: PantryRemoteItem?
    var serverDeleted: Bool
    /// Last rejection code, so the UI can explain a failed row.
    var rejection: String?

    private enum CodingKeys: String, CodingKey {
        case action, householdID, item, baseVersion, confirmSeparate, serverItem, serverDeleted, rejection
    }

    init(
        action: String,
        householdID: UUID,
        item: PantryRemoteItem?,
        baseVersion: Int? = nil,
        confirmSeparate: Bool = false,
        serverItem: PantryRemoteItem? = nil,
        serverDeleted: Bool = false,
        rejection: String? = nil
    ) {
        self.action = action
        self.householdID = householdID
        self.item = item
        self.baseVersion = baseVersion
        self.confirmSeparate = confirmSeparate
        self.serverItem = serverItem
        self.serverDeleted = serverDeleted
        self.rejection = rejection
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        action = try container.decode(String.self, forKey: .action)
        householdID = try container.decode(UUID.self, forKey: .householdID)
        item = try container.decodeIfPresent(PantryRemoteItem.self, forKey: .item)
        confirmSeparate = try container.decodeIfPresent(Bool.self, forKey: .confirmSeparate) ?? false
        serverItem = try container.decodeIfPresent(PantryRemoteItem.self, forKey: .serverItem)
        serverDeleted = try container.decodeIfPresent(Bool.self, forKey: .serverDeleted) ?? false
        rejection = try container.decodeIfPresent(String.self, forKey: .rejection)
        // Pre-gate payloads stored the base as `item.revision`.
        baseVersion = try container.decodeIfPresent(Int.self, forKey: .baseVersion)
            ?? (action == "create" ? nil : item?.version)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action, forKey: .action)
        try container.encode(householdID, forKey: .householdID)
        try container.encodeIfPresent(item, forKey: .item)
        try container.encodeIfPresent(baseVersion, forKey: .baseVersion)
        try container.encode(confirmSeparate, forKey: .confirmSeparate)
        try container.encodeIfPresent(serverItem, forKey: .serverItem)
        try container.encode(serverDeleted, forKey: .serverDeleted)
        try container.encodeIfPresent(rejection, forKey: .rejection)
    }
}

/// One queued pantry mutation, as conflict resolution sees it.
/// `idempotencyKey` is the work item id. It stays the same when the user reapplies.
struct PantryConflictMutation: Equatable, Sendable {
    var idempotencyKey: UUID
    var action: String
    var householdID: UUID
    var item: PantryRemoteItem?
    var baseVersion: Int?
    var confirmSeparate: Bool
    var serverItem: PantryRemoteItem?
    var serverDeleted: Bool
    var rejection: String?
}

/// The single outbox item "Değişikliğimi yeniden uygula" puts back.
/// `displayQuantity == nil` means the local row is removed (the user was deleting it).
struct PantryReapplyResult: Equatable, Sendable {
    var idempotencyKey: UUID
    var action: String
    var householdID: UUID
    var item: PantryRemoteItem
    var baseVersion: Int?
    var confirmSeparate: Bool
    var displayQuantity: Double?
    var displayRevision: Int
}

/// What "Sunucudaki hali kullan" shows. A nil quantity means the local row goes away.
struct PantryAdoptedServer: Equatable, Sendable {
    var quantity: Double?
    var revision: Int?
}

/// Pure conflict choices for one pantry row. Both keep data: reapply resends the user's
/// latest values on the server version, with the same Idempotency-Key; adopt-server
/// shows the server row and drops the queued edits only because the user asked.
enum PantryConflictResolution {
    static func isConflict(_ mutation: PantryConflictMutation) -> Bool {
        mutation.serverItem != nil || mutation.serverDeleted || mutation.rejection == "pantry_unit_choice"
    }

    /// Nil when there is no user edit or no conflict. The caller must then leave the queue untouched.
    static func reapply(_ mutations: [PantryConflictMutation]) -> PantryReapplyResult? {
        guard let last = mutations.last else { return nil }
        guard let conflict = mutations.first(where: { isConflict($0) }) else { return nil }
        if last.action == "delete" {
            guard let server = conflict.serverItem else { return nil }
            return PantryReapplyResult(
                idempotencyKey: conflict.idempotencyKey,
                action: "delete",
                householdID: last.householdID,
                item: server,
                baseVersion: server.version,
                confirmSeparate: false,
                displayQuantity: nil,
                displayRevision: server.version
            )
        }
        guard var mine = last.item else { return nil }
        if conflict.serverDeleted || conflict.rejection == "pantry_unit_choice" {
            mine.version = 1
            return PantryReapplyResult(
                idempotencyKey: conflict.idempotencyKey,
                action: "create",
                householdID: last.householdID,
                item: mine,
                baseVersion: nil,
                confirmSeparate: true,
                displayQuantity: mine.quantity,
                displayRevision: 1
            )
        }
        guard let server = conflict.serverItem else { return nil }
        mine.version = server.version + 1
        return PantryReapplyResult(
            idempotencyKey: conflict.idempotencyKey,
            action: "update",
            householdID: last.householdID,
            item: mine,
            baseVersion: server.version,
            confirmSeparate: false,
            displayQuantity: mine.quantity,
            displayRevision: server.version + 1
        )
    }

    /// Nil when nothing in the queue is a conflict. The caller drops every queued edit for the row.
    static func adoptServer(_ mutations: [PantryConflictMutation]) -> PantryAdoptedServer? {
        guard let conflict = mutations.first(where: { isConflict($0) }) else { return nil }
        if let server = conflict.serverItem {
            return PantryAdoptedServer(quantity: server.quantity, revision: server.version)
        }
        if conflict.serverDeleted || conflict.rejection == "pantry_unit_choice" {
            return PantryAdoptedServer(quantity: nil, revision: nil)
        }
        return nil
    }
}

// MARK: - Typed ingredient

/// What saving a typed name means. Identity is still `ingredientId`.
/// A partial or similar name never links: "Domates" and "Cherry domates" stay apart.
enum PantryIngredientResolution: Equatable, Sendable {
    case linked(IngredientEntry)
    case createCustom(name: String)
}

enum PantryIngredientMatching {
    /// Suggestions while the field is non-empty. Blank text does not dump the dictionary.
    static func suggestions(
        matching query: String,
        dictionary: IngredientDictionary = .shared,
        customs: [IngredientEntry] = [],
        limit: Int = 8
    ) -> [IngredientEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return dictionary.search(trimmed, including: customs, limit: limit)
    }

    /// A pinned row wins while the text still belongs to it. Otherwise one exact
    /// name or synonym (case and diacritics ignored) links that entry. Zero or
    /// several exact hits become a new `custom:<uuid>` — the caller mints the id.
    static func resolve(
        typed raw: String,
        pinnedId: String? = nil,
        pinnedName: String = "",
        dictionary: IngredientDictionary = .shared,
        customs: [IngredientEntry] = []
    ) -> PantryIngredientResolution? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let folded = IngredientDictionary.fold(trimmed)
        if let pinnedId {
            let unchanged = !pinnedName.isEmpty && IngredientDictionary.fold(pinnedName) == folded
            if let entry = storedEntry(id: pinnedId, dictionary: dictionary, customs: customs) {
                if unchanged {
                    if matches(entry, folded: folded) { return .linked(entry) }
                    return .linked(IngredientEntry(id: entry.id, name: trimmed, synonyms: entry.synonyms, sourceIds: entry.sourceIds))
                }
                if matches(entry, folded: folded) { return .linked(entry) }
            } else if unchanged {
                return .linked(IngredientEntry(id: pinnedId, name: trimmed))
            }
        }
        let exact = exactEntries(named: trimmed, dictionary: dictionary, customs: customs)
        if exact.count == 1, let only = exact.first { return .linked(only) }
        return .createCustom(name: trimmed)
    }

    static func exactEntries(
        named raw: String,
        dictionary: IngredientDictionary,
        customs: [IngredientEntry]
    ) -> [IngredientEntry] {
        let folded = IngredientDictionary.fold(raw)
        guard !folded.isEmpty else { return [] }
        var found: [IngredientEntry] = []
        var seen = Set<String>()
        for entry in customs + dictionary.entries {
            guard seen.insert(entry.id.lowercased()).inserted else { continue }
            if matches(entry, folded: folded) { found.append(entry) }
        }
        return found
    }

    private static func storedEntry(
        id: String,
        dictionary: IngredientDictionary,
        customs: [IngredientEntry]
    ) -> IngredientEntry? {
        if let entry = dictionary.entry(id) { return entry }
        let lowered = id.lowercased()
        return customs.first { $0.id.lowercased() == lowered }
    }

    private static func matches(_ entry: IngredientEntry, folded: String) -> Bool {
        guard !folded.isEmpty else { return false }
        let names = [entry.name] + entry.synonyms
        return names.contains { IngredientDictionary.fold($0) == folded }
    }
}

// MARK: - Edit form

/// Values shown in the pantry sheet. Built from the item up front so a reused sheet
/// cannot open on an empty amount, and so opening the sheet never writes stock.
struct PantryFormDraft: Equatable {
    var ingredientId: String?
    var name: String
    /// Display name last tied to `ingredientId`: the loaded row, or a tapped suggestion.
    var anchorName: String
    var isNewCustom: Bool
    var quantityText: String
    var unit: String
    /// A stored unit the picker does not know. Shown so the user picks a real one; never saved.
    var legacyUnit: String?
    var location: PantryLocation
    var hasMinimum: Bool
    var minimumText: String
    var autoAddToGrocery: Bool
    var hasDate: Bool
    var dateType: PantryDateType
    /// Picker value only. The saved day is `pickedDay`, not this instant.
    var date: Date
    var dateAuthority: PantryDateAuthority

    static let empty = PantryFormDraft(
        ingredientId: nil,
        name: "",
        anchorName: "",
        isNewCustom: false,
        quantityText: "",
        unit: "piece",
        legacyUnit: nil,
        location: .pantry,
        hasMinimum: false,
        minimumText: "",
        autoAddToGrocery: false,
        hasDate: false,
        dateType: .bestBefore,
        date: Date(timeIntervalSince1970: 0),
        dateAuthority: .none
    )

    static func loaded(
        ingredientId: String? = nil,
        name: String,
        quantity: Double,
        unit: String,
        location: PantryLocation,
        minimumQuantity: Double?,
        autoAddToGrocery: Bool = false,
        dateType: PantryDateType? = nil,
        dateValue: String? = nil,
        dateAuthority: PantryDateAuthority = .none,
        dictionary: IngredientDictionary = .shared,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> PantryFormDraft {
        var draft = empty
        draft.date = now
        draft.dateAuthority = dateAuthority
        draft.ingredientId = ingredientId.flatMap { dictionary.canonicalId($0) }
        draft.name = name
        draft.anchorName = name
        draft.quantityText = QuantityFormat.string(quantity)
        draft.location = location
        let canonical = UnitNormalization.parse(unit).code
        if PantryUnitPolicy.isKnown(unit), PantryUnitPolicy.pickerUnits.contains(canonical) {
            draft.unit = canonical
        } else {
            draft.unit = ""
            draft.legacyUnit = unit
        }
        if let minimumQuantity {
            draft.hasMinimum = true
            draft.minimumText = QuantityFormat.string(minimumQuantity)
        }
        draft.autoAddToGrocery = autoAddToGrocery
        if let day = PantryDay.canonical(dateValue), let picked = PantryDay.date(from: day, calendar: calendar) {
            draft.hasDate = true
            draft.dateType = dateType ?? .bestBefore
            draft.date = picked
            draft.dateAuthority = .day(draft.dateType, day)
        }
        return draft
    }

    /// The calendar day the picker is showing, read with the same calendar the picker uses.
    func pickedDay(calendar: Calendar = .current) -> String? {
        guard hasDate else { return nil }
        return PantryDay.canonical(PantryDay.string(from: date, calendar: calendar))
    }

    func dateEdit(calendar: Calendar = .current) -> PantryDateEdit {
        PantryDateForm.edit(authority: dateAuthority, hasDate: hasDate, type: dateType, pickedDay: pickedDay(calendar: calendar))
    }

    mutating func choose(_ entry: IngredientEntry, isNewCustom: Bool) {
        ingredientId = entry.id
        name = entry.name
        anchorName = entry.name
        self.isNewCustom = isNewCustom
    }

    /// Nil when the name is blank. A tapped or loaded id is kept while the text still
    /// belongs to it; otherwise one exact match links and anything else is custom.
    func resolvedIngredient(
        dictionary: IngredientDictionary,
        customs: [IngredientEntry] = []
    ) -> PantryIngredientResolution? {
        PantryIngredientMatching.resolve(
            typed: name,
            pinnedId: ingredientId,
            pinnedName: anchorName,
            dictionary: dictionary,
            customs: customs
        )
    }

    /// Nil when the field is empty or not a finite, non-negative number. Never substitutes 0.
    var quantityToSave: Double? { Self.parseQuantity(quantityText) }

    var minimumToSave: Double? { hasMinimum ? Self.parseQuantity(minimumText) : nil }

    var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && quantityToSave != nil
            && PantryUnitPolicy.isKnown(unit)
            && (!hasMinimum || minimumToSave != nil)
    }

    static func parseQuantity(_ text: String) -> Double? {
        GroceryQuantityEdit.parse(text)
    }
}

// MARK: - Planner

extension PantryPlanningSignal {
    static let expiryWindowDays = PantryDateStatus.approachingWindowDays

    static func explanation(
        candidate: PickerCandidate,
        stock: [PantryPlanningStock],
        now: Date = .now,
        calendar: Calendar = .current,
        dictionary: IngredientDictionary = .shared
    ) -> String? {
        guard !stock.isEmpty else { return nil }
        let matches = usable(stock, now: now, calendar: calendar, dictionary: dictionary).filter { candidateKeys(candidate, dictionary).contains($0.key) }
        guard !matches.isEmpty else { return nil }
        if matches.contains(where: { $0.status.isApproaching }) {
            return PantryCopy.approachingExpiry
        }
        return PantryCopy.usesStock
    }

    static func annotated(
        _ explanation: String,
        candidates: [PickerCandidate],
        stock: [PantryPlanningStock],
        now: Date = .now,
        calendar: Calendar = .current,
        dictionary: IngredientDictionary = .shared
    ) -> String {
        guard !stock.isEmpty else { return explanation }
        let notes = candidates.compactMap { self.explanation(candidate: $0, stock: stock, now: now, calendar: calendar, dictionary: dictionary) }
        guard let note = notes.first(where: { $0 == PantryCopy.approachingExpiry }) ?? notes.first else { return explanation }
        if explanation.isEmpty { return note }
        return "\(explanation) \(note)"
    }
}

/// How a recipe lines up with stock already at home.
/// Hidden when the pantry has no usable quantity, so the UI never invents a match.
enum PantryCatalogMatch: Equatable, Sendable {
    case hidden
    case ready
    case missing(Int)

    var title: String? {
        switch self {
        case .hidden:
            nil
        case .ready:
            "Kilerde hazır"
        case .missing(let count):
            count == 1 ? "1 malzeme eksik" : "\(count) malzeme eksik"
        }
    }

    var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    static func make(
        needed: Set<String>,
        stock: [PantryPlanningStock],
        dictionary: IngredientDictionary = .shared
    ) -> PantryCatalogMatch {
        let usable = stock.filter { $0.quantity > 0 }
        guard !usable.isEmpty else { return .hidden }
        let onHand = onHandKeys(stock: usable, dictionary: dictionary)
        let required = Set(needed.compactMap { dictionary.canonicalId($0) })
        guard !required.isEmpty else { return .hidden }
        let missing = required.subtracting(onHand).count
        if missing == 0 { return .ready }
        return .missing(missing)
    }

    /// Canonical ids that currently have a usable quantity. Same key `make` counts.
    static func onHandKeys(
        stock: [PantryPlanningStock],
        dictionary: IngredientDictionary = .shared
    ) -> Set<String> {
        Set(stock.filter { $0.quantity > 0 }.compactMap { dictionary.canonicalId($0.ingredientId) })
    }

    /// True when this ingredient's canonical id is in `onHand`.
    /// An id the dictionary cannot resolve is not treated as stock.
    static func holds(
        _ ingredientId: String,
        onHand: Set<String>,
        dictionary: IngredientDictionary = .shared
    ) -> Bool {
        guard let key = dictionary.canonicalId(ingredientId) else { return false }
        return onHand.contains(key)
    }
}

// MARK: - V5.1 cook, threshold, reminders

/// Opening a plan, checking a line, completing a market row, or regenerating a plan
/// does not deduct. Deduction runs only after the user marks a meal cooked and confirms.
enum PantryStockEvent: String, Equatable, Sendable {
    case openPlanItem
    case checkPlanItem
    case completeMarketRow
    case regeneratePlan
    case markCooked

    static func deducts(_ event: PantryStockEvent, confirmed: Bool) -> Bool {
        event == .markCooked && confirmed
    }
}

/// Low means at or under the minimum, the same line as the "Azaldı" badge.
enum PantryThreshold {
    static func isLow(quantity: Double, minimum: Double?) -> Bool {
        guard let minimum else { return false }
        return quantity <= minimum + 0.000_1
    }

    static func crossedIntoLow(previous: Double, next: Double, minimum: Double?) -> Bool {
        guard let minimum else { return false }
        return previous > minimum + 0.000_1 && next <= minimum + 0.000_1
    }

    static func returnedAbove(previous: Double, next: Double, minimum: Double?) -> Bool {
        guard let minimum else { return false }
        return previous <= minimum + 0.000_1 && next > minimum + 0.000_1
    }

    static func shortfall(quantity: Double, minimum: Double?) -> Double {
        guard let minimum else { return 0 }
        return PantryUnitPolicy.snap(max(0, minimum - max(0, quantity)))
    }
}

struct PantryMarketRow: Equatable, Sendable {
    var itemKey: String
    var ingredientId: String
    var displayName: String
    var quantity: Double
    var unit: String
    var isChecked: Bool
    var revision: Int
}

struct PantryGroceryMutation: Equatable, Sendable {
    var itemKey: String
    var ingredientId: String
    var displayName: String
    var quantity: Double
    var unit: String
    /// 0 when the row does not exist yet.
    var baseRevision: Int
    var crossingKey: String
    var creates: Bool
    /// `GroceryLineSource` raw value. Cook-sheet and Bitti writes are shortfall.
    /// Threshold crossing is `threshold`. The plan row is never this mutation.
    var lineSource: String = GroceryLineSource.shortfall.rawValue
}

enum PantryAutoGrocery {
    /// One replenishment row per canonical ingredient and unit bucket.
    /// Meal-plan rows use `ingredientId|bucket` and are left alone, including when checked.
    /// `tomatoes` and `tomato` share this key. `cherry-tomato` does not.
    static func itemKey(
        ingredientId: String,
        unit: String,
        dictionary: IngredientDictionary = .shared
    ) -> String {
        GroceryMerger.pantryAutoKey(ingredientId: ingredientId, unit: unit, dictionary: dictionary)
    }

    /// Recipe gap written when auto-add is on. A different key from `itemKey`, so it
    /// cannot replace the threshold quantity. The Market card shows it in the same
    /// breakdown. Same meal, canonical id and bucket update this one key.
    static func cookGapKey(
        mealId: String,
        ingredientId: String,
        unit: String,
        dictionary: IngredientDictionary = .shared
    ) -> String {
        let id = GroceryMerger.shoppingIngredientId(ingredientId, dictionary: dictionary)
        return "pantry-cook:\(mealId):\(id)|\(GroceryMerger.unitBucket(unit))"
    }

    /// True when two stored keys are the same pantry-auto row, including a legacy
    /// `pantry-auto:tomatoes|piece` next to `pantry-auto:tomato|unit:piece`.
    /// A plan key and a `pantry-cook:` key never match.
    static func sameStoredRow(
        _ stored: String,
        _ incoming: String,
        dictionary: IngredientDictionary = .shared
    ) -> Bool {
        if stored == incoming { return true }
        let storedKind = rowKind(stored)
        let incomingKind = rowKind(incoming)
        guard storedKind == incomingKind, storedKind != .other else { return false }
        return GroceryMerger.rowIdentity(ingredientId: stored, unit: unitSuffix(stored), dictionary: dictionary)
            == GroceryMerger.rowIdentity(ingredientId: incoming, unit: unitSuffix(incoming), dictionary: dictionary)
            && mealId(stored) == mealId(incoming)
    }

    /// Cook sheet, “Tüm eksikleri”, and Bitti all set this one pantry-auto row.
    static func shortfallMutation(
        ingredientId: String,
        displayName: String,
        quantity: Double,
        unit: String,
        rows: [PantryMarketRow] = [],
        dictionary: IngredientDictionary = .shared
    ) -> PantryGroceryMutation {
        let key = itemKey(ingredientId: ingredientId, unit: unit, dictionary: dictionary)
        let existing = rows.first { sameStoredRow($0.itemKey, key, dictionary: dictionary) }
        let id = GroceryMerger.shoppingIngredientId(ingredientId, dictionary: dictionary)
        return PantryGroceryMutation(
            itemKey: key,
            ingredientId: id,
            displayName: displayName,
            quantity: quantity,
            unit: GroceryMerger.normalize(unit),
            baseRevision: existing?.revision ?? 0,
            crossingKey: "manual-missing:\(id)|\(GroceryMerger.unitBucket(unit))",
            creates: existing == nil,
            lineSource: GroceryLineSource.shortfall.rawValue
        )
    }

    private enum RowKind { case auto, cook, other }

    private static func rowKind(_ key: String) -> RowKind {
        if key.hasPrefix("pantry-auto:") { return .auto }
        if key.hasPrefix("pantry-cook:") { return .cook }
        return .other
    }

    private static func unitSuffix(_ key: String) -> String {
        guard let bar = key.lastIndex(of: "|") else { return "" }
        return String(key[key.index(after: bar)...])
    }

    /// Meal id embedded in a cook-gap key. Empty for pantry-auto, so two meals
    /// do not collapse onto each other.
    private static func mealId(_ key: String) -> String {
        guard key.hasPrefix("pantry-cook:") else { return "" }
        let rest = String(key.dropFirst("pantry-cook:".count))
        guard let colon = rest.firstIndex(of: ":") else { return rest }
        return String(rest[..<colon])
    }

    static func crossingKey(itemId: String, version: Int) -> String {
        "low:\(itemId)#\(version)"
    }

    /// Applies a set-quantity mutation. The same target twice does not grow the row.
    /// A checked row with this key is left unchanged and no second row is added.
    /// A legacy key for the same canonical id and bucket (`pantry-auto:tomatoes|piece`)
    /// collapses onto that one row. The check stays on the survivor.
    static func reduce(_ rows: [PantryMarketRow], _ mutation: PantryGroceryMutation) -> [PantryMarketRow] {
        guard mutation.quantity > 0 else { return rows }
        let matches = rows.indices.filter { sameStoredRow(rows[$0].itemKey, mutation.itemKey) }
        if let index = matches.first(where: { rows[$0].isChecked }) ?? matches.first {
            var copy = rows
            if !copy[index].isChecked {
                copy[index].itemKey = mutation.itemKey
                copy[index].ingredientId = mutation.ingredientId
                copy[index].quantity = PantryUnitPolicy.snap(mutation.quantity)
                copy[index].unit = GroceryMerger.normalize(mutation.unit)
                copy[index].displayName = mutation.displayName
            }
            return copy.enumerated().compactMap { offset, row in
                offset == index || !sameStoredRow(row.itemKey, mutation.itemKey) ? row : nil
            }
        }
        var copy = rows
        copy.append(PantryMarketRow(
            itemKey: mutation.itemKey,
            ingredientId: mutation.ingredientId,
            displayName: mutation.displayName,
            quantity: PantryUnitPolicy.snap(mutation.quantity),
            unit: GroceryMerger.normalize(mutation.unit),
            isChecked: false,
            revision: 0
        ))
        return copy
    }

    /// Plans the replenishment for one crossing. `applied` remembers crossings so a
    /// retry on this phone does not write again. Two phones that have not seen each
    /// other still propose the same key and the same absolute shortfall.
    static func plan(
        itemId: String,
        ingredientId: String,
        displayName: String,
        previousQuantity: Double,
        nextQuantity: Double,
        unit: String,
        minimum: Double?,
        autoAdd: Bool,
        version: Int,
        rows: [PantryMarketRow],
        applied: Set<String>,
        dictionary: IngredientDictionary = .shared
    ) -> (mutation: PantryGroceryMutation?, applied: Set<String>) {
        let crossing = crossingKey(itemId: itemId, version: version)
        guard autoAdd, PantryThreshold.crossedIntoLow(previous: previousQuantity, next: nextQuantity, minimum: minimum) else {
            return (nil, applied)
        }
        if applied.contains(crossing) { return (nil, applied) }
        var nextApplied = applied
        nextApplied.insert(crossing)
        let missing = PantryThreshold.shortfall(quantity: nextQuantity, minimum: minimum)
        guard missing > 0 else { return (nil, nextApplied) }
        let key = itemKey(ingredientId: ingredientId, unit: unit, dictionary: dictionary)
        if let existing = rows.first(where: { sameStoredRow($0.itemKey, key) }), existing.isChecked {
            return (nil, nextApplied)
        }
        let canonical = GroceryMerger.normalize(unit)
        let base = rows.first(where: { sameStoredRow($0.itemKey, key) })?.revision ?? 0
        let mutation = PantryGroceryMutation(
            itemKey: key,
            ingredientId: GroceryMerger.shoppingIngredientId(ingredientId, dictionary: dictionary),
            displayName: displayName,
            quantity: missing,
            unit: canonical,
            baseRevision: base,
            crossingKey: crossing,
            creates: rows.contains(where: { sameStoredRow($0.itemKey, key) }) == false,
            lineSource: GroceryLineSource.threshold.rawValue
        )
        return (mutation, nextApplied)
    }
}

struct LowStockNotice: Equatable, Sendable {
    var itemId: String
    var identifier: String
    var title: String
    var body: String
}

enum PantryLowStockNotifications {
    static func identifier(itemId: String) -> String { "pantry-low.\(itemId)" }

    /// `armed` holds items already notified for the current low episode.
    /// The episode is recorded even when notifications are off, so turning them on
    /// while the row is already low does not fire until it rises and falls again.
    static func step(
        itemId: String,
        name: String,
        previousQuantity: Double,
        nextQuantity: Double,
        minimum: Double?,
        enabled: Bool,
        armed: Set<String>
    ) -> (notice: LowStockNotice?, armed: Set<String>) {
        var nextArmed = armed
        if PantryThreshold.returnedAbove(previous: previousQuantity, next: nextQuantity, minimum: minimum) {
            nextArmed.remove(itemId)
            return (nil, nextArmed)
        }
        guard PantryThreshold.crossedIntoLow(previous: previousQuantity, next: nextQuantity, minimum: minimum) else {
            if PantryThreshold.isLow(quantity: nextQuantity, minimum: minimum) {
                nextArmed.insert(itemId)
            }
            return (nil, nextArmed)
        }
        let already = nextArmed.contains(itemId)
        nextArmed.insert(itemId)
        guard enabled, !already else { return (nil, nextArmed) }
        return (LowStockNotice(
            itemId: itemId,
            identifier: identifier(itemId: itemId),
            title: PantryCopy.lowStockNoticeTitle,
            body: PantryCopy.lowStockNoticeBody(name: name)
        ), nextArmed)
    }
}

struct PantryLowStockDeletion: Equatable, Sendable {
    var armed: Set<String>
    var notice: LowStockNotice?
}

/// Notify-once ledger after a pantry row is removed.
/// The armed key is `canonicalId|bucket`, not the row id. Deleting the row id alone leaves the group armed.
enum PantryLowStockLedger {
    static func afterDelete(
        deletedId: String,
        ingredientId: String,
        unit: String,
        displayName: String,
        previousTotal: Double,
        remaining: [PantryGroupRow],
        armed: Set<String>,
        notificationsEnabled: Bool,
        dictionary: IngredientDictionary = .shared
    ) -> PantryLowStockDeletion {
        var nextArmed = armed
        nextArmed.remove(deletedId)
        let key = PantryGroupStock.alertKey(ingredientId: ingredientId, unit: unit, dictionary: dictionary)
        let siblings = PantryGroupStock.group(remaining, ingredientId: ingredientId, unit: unit, dictionary: dictionary)
            .filter { $0.id != deletedId }
        let nextTotal = PantryGroupStock.total(siblings, unit: unit)
        let minimum = PantryGroupStock.effectiveMinimum(siblings, unit: unit)
        guard !siblings.isEmpty, PantryThreshold.isLow(quantity: nextTotal, minimum: minimum) else {
            nextArmed.remove(key)
            return PantryLowStockDeletion(armed: nextArmed, notice: nil)
        }
        let stepped = PantryLowStockNotifications.step(
            itemId: key,
            name: displayName,
            previousQuantity: previousTotal,
            nextQuantity: nextTotal,
            minimum: minimum,
            enabled: notificationsEnabled,
            armed: nextArmed
        )
        return PantryLowStockDeletion(armed: stepped.armed, notice: stepped.notice)
    }
}

/// Foreground banners are only for pantry low-stock and date reminders.
/// Household pushes keep the existing tap path and are not presented while the app is open.
enum PantryForegroundPresentation {
    static func includes(identifier: String) -> Bool {
        identifier.hasPrefix("pantry-low.") || identifier.hasPrefix("pantry-date.")
    }
}

struct PantryDateReminderSchedule: Equatable, Codable, Sendable {
    var enabled: Bool
    var bestBeforeDaysBefore: [Int]
    var useByDaysBefore: [Int]

    static let standard = PantryDateReminderSchedule(enabled: true, bestBeforeDaysBefore: [2, 0], useByDaysBefore: [1, 0])

    func days(for type: PantryDateType) -> [Int] {
        let raw = type == .useBy ? useByDaysBefore : bestBeforeDaysBefore
        return Array(Set(raw.filter { $0 >= 0 })).sorted(by: >)
    }
}

struct PantryNotificationPreferences: Equatable, Codable, Sendable {
    var lowStockNotificationsEnabled: Bool
    var dateReminderEnabled: Bool
    var dateReminderSchedule: PantryDateReminderSchedule
    /// Local clock for date reminders. Missing stored values stay 09:00.
    var reminderHour: Int = 9
    var reminderMinute: Int = 0

    static let off = PantryNotificationPreferences(
        lowStockNotificationsEnabled: false,
        dateReminderEnabled: false,
        dateReminderSchedule: .standard
    )
}

extension PantryNotificationPreferences {
    private enum CodingKeys: String, CodingKey {
        case lowStockNotificationsEnabled
        case dateReminderEnabled
        case dateReminderSchedule
        case reminderHour
        case reminderMinute
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        lowStockNotificationsEnabled = try container.decode(Bool.self, forKey: .lowStockNotificationsEnabled)
        dateReminderEnabled = try container.decode(Bool.self, forKey: .dateReminderEnabled)
        dateReminderSchedule = try container.decode(PantryDateReminderSchedule.self, forKey: .dateReminderSchedule)
        let hour = try container.decodeIfPresent(Int.self, forKey: .reminderHour) ?? 9
        let minute = try container.decodeIfPresent(Int.self, forKey: .reminderMinute) ?? 0
        reminderHour = min(max(hour, 0), 23)
        reminderMinute = min(max(minute, 0), 59)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(lowStockNotificationsEnabled, forKey: .lowStockNotificationsEnabled)
        try container.encode(dateReminderEnabled, forKey: .dateReminderEnabled)
        try container.encode(dateReminderSchedule, forKey: .dateReminderSchedule)
        try container.encode(reminderHour, forKey: .reminderHour)
        try container.encode(reminderMinute, forKey: .reminderMinute)
    }
}

enum PantryNotificationPreferenceStore {
    static let key = "mealroutine.pantry.notificationPreferences"

    static func load(_ defaults: UserDefaults = .standard) -> PantryNotificationPreferences {
        guard let data = defaults.data(forKey: key),
              let stored = try? JSONDecoder().decode(PantryNotificationPreferences.self, from: data) else { return .off }
        return stored
    }

    static func save(_ preferences: PantryNotificationPreferences, _ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(preferences) {
            defaults.set(data, forKey: key)
        }
    }
}

struct PantryReminderFire: Equatable, Sendable {
    var identifier: String
    var year: Int
    var month: Int
    var day: Int
    var hour: Int
    var minute: Int
    var timeZoneIdentifier: String
    var title: String
    var body: String
}

enum PantryDateReminders {
    static let fireHour = 9
    static let fireMinute = 0
    /// Household timezone is not stored. V5.1 fires on the calendar day in the device zone.
    /// `AUD-GLOB-001` keeps a household timezone for V7.

    static func identifier(itemId: String, type: PantryDateType, daysBefore: Int) -> String {
        "pantry-date.\(itemId).\(type.rawValue).\(daysBefore)"
    }

    static func allIdentifiers(itemId: String) -> [String] {
        PantryDateType.allCases.flatMap { type in
            [0, 1, 2].map { identifier(itemId: itemId, type: type, daysBefore: $0) }
        }
    }

    static func plan(
        itemId: String,
        displayName: String,
        dateType: PantryDateType?,
        dateValue: String?,
        quantity: Double,
        remindersEnabled: Bool,
        schedule: PantryDateReminderSchedule,
        timeZone: TimeZone,
        hour: Int = PantryDateReminders.fireHour,
        minute: Int = PantryDateReminders.fireMinute,
        now: Date = .now
    ) -> [PantryReminderFire] {
        guard remindersEnabled, schedule.enabled, quantity > 0, let dateType, let day = PantryDay.canonical(dateValue) else {
            return []
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let anchor = PantryDay.date(from: day, calendar: calendar) else { return [] }
        let zone = timeZone.identifier
        return schedule.days(for: dateType).compactMap { lead in
            guard let fire = calendar.date(byAdding: .day, value: -lead, to: anchor) else { return nil }
            let parts = calendar.dateComponents([.year, .month, .day], from: fire)
            guard let year = parts.year, let month = parts.month, let dayNumber = parts.day else { return nil }
            var clock = DateComponents()
            clock.calendar = calendar
            clock.timeZone = timeZone
            clock.year = year
            clock.month = month
            clock.day = dayNumber
            let clockHour = min(max(hour, 0), 23)
            let clockMinute = min(max(minute, 0), 59)
            clock.hour = clockHour
            clock.minute = clockMinute
            guard let fireDate = calendar.date(from: clock), fireDate >= now else { return nil }
            let when = lead == 0 ? "bugün" : (lead == 1 ? "yarın" : "\(lead) gün içinde")
            let body = dateType == .useBy
                ? PantryCopy.reminderUseBy(name: displayName, day: when)
                : PantryCopy.reminderBestBefore(name: displayName, day: when)
            return PantryReminderFire(
                identifier: identifier(itemId: itemId, type: dateType, daysBefore: lead),
                year: year, month: month, day: dayNumber,
                hour: clockHour, minute: clockMinute,
                timeZoneIdentifier: zone,
                title: PantryCopy.lowStockNoticeTitle,
                body: body
            )
        }
    }
}

struct PantryCookNeed: Equatable, Sendable, Codable {
    var ingredientId: String
    var displayName: String
    var quantity: Double
    var unit: String
}

struct PantryCookStock: Equatable, Sendable, Identifiable {
    var id: String
    var ingredientId: String
    var displayName: String
    var quantity: Double
    var unit: String
    var minimumQuantity: Double?
    var autoAddToGrocery: Bool
    var version: Int
    var dateType: PantryDateType? = nil
    var dateValue: String? = nil
    /// Where this row sits. Missing means `other`, after dated places.
    var location: PantryLocation = .other

    var identifier: String { id }
}

struct PantryCookLocationLine: Equatable, Sendable, Identifiable {
    var id: String
    var locationTitle: String
    var location: PantryLocation
    var dateValue: String?
    var available: Double
    var selected: Double
    var unit: String
    var availableText: String
}

/// How one cook confirmation splits a need across pantry rows.
///
/// Order: earliest calendar day first; a row with no date is last.
/// The same day uses location rank (kiler, buzdolabı, dondurucu, diğer), then id.
/// The default fills that order until the recipe need is met, never past a row's stock.
/// A user override is clamped the same way: each take stays inside that row, and the
/// total in the recipe unit never exceeds the need. `pinnedId` is the row the cook just
/// stepped; excess comes off the other rows first so the step is not immediately undone.
/// Shortfall is what the final takes leave.
enum PantryCookSplit {
    struct Result: Equatable, Sendable {
        var takes: [String: Double]
        var shortfall: Double
    }

    static func ordered(_ rows: [PantryCookStock]) -> [PantryCookStock] {
        rows.sorted { lhs, rhs in
            let leftDay = lhs.dateValue.flatMap(PantryDay.ordinal) ?? Int.max
            let rightDay = rhs.dateValue.flatMap(PantryDay.ordinal) ?? Int.max
            if leftDay != rightDay { return leftDay < rightDay }
            if lhs.location.consumptionRank != rhs.location.consumptionRank {
                return lhs.location.consumptionRank < rhs.location.consumptionRank
            }
            return lhs.id < rhs.id
        }
    }

    static func step(for unit: String) -> Double {
        switch GroceryMerger.normalize(unit) {
        case "kg", "l": 0.1
        default: 1
        }
    }

    static func allocate(
        need: PantryCookNeed,
        rows: [PantryCookStock],
        override: [String: Double]? = nil,
        pinnedId: String? = nil
    ) -> Result {
        let ordered = ordered(rows)
        if let override {
            return clamp(need: need, rows: ordered, requested: override, pinnedId: pinnedId)
        }
        var remaining = PantryUnitPolicy.snap(max(0, need.quantity))
        var takes: [String: Double] = [:]
        for row in ordered {
            if remaining <= 0.0005 {
                takes[row.id] = 0
                continue
            }
            let needed = PantryUnitPolicy.converted(remaining, from: need.unit, to: row.unit) ?? 0
            let raw = min(max(0, row.quantity), needed)
            let snapped = PantryUnitPolicy.snap(raw)
            takes[row.id] = snapped
            let covered = PantryUnitPolicy.converted(snapped, from: row.unit, to: need.unit) ?? 0
            remaining = PantryUnitPolicy.snap(max(0, remaining - covered))
        }
        return Result(takes: takes, shortfall: remaining)
    }

    private static func clamp(
        need: PantryCookNeed,
        rows: [PantryCookStock],
        requested: [String: Double],
        pinnedId: String? = nil
    ) -> Result {
        var takes: [String: Double] = [:]
        for row in rows {
            let asked = requested[row.id] ?? 0
            takes[row.id] = PantryUnitPolicy.snap(min(max(0, row.quantity), max(0, asked)))
        }
        var covered = coveredNeed(takes, rows: rows, need: need)
        if covered > need.quantity + 0.0005 {
            let reducible = rows.reversed().filter { $0.id != pinnedId } + rows.reversed().filter { $0.id == pinnedId }
            for row in reducible {
                let extra = covered - need.quantity
                guard extra > 0.0005, let take = takes[row.id], take > 0 else { continue }
                let extraInStock = PantryUnitPolicy.converted(extra, from: need.unit, to: row.unit) ?? extra
                takes[row.id] = PantryUnitPolicy.snap(max(0, take - extraInStock))
                covered = coveredNeed(takes, rows: rows, need: need)
            }
        }
        let shortfall = PantryUnitPolicy.snap(max(0, need.quantity - coveredNeed(takes, rows: rows, need: need)))
        return Result(takes: takes, shortfall: shortfall)
    }

    private static func coveredNeed(_ takes: [String: Double], rows: [PantryCookStock], need: PantryCookNeed) -> Double {
        var covered = 0.0
        for row in rows {
            let take = takes[row.id] ?? 0
            covered += PantryUnitPolicy.converted(take, from: row.unit, to: need.unit) ?? 0
        }
        return PantryUnitPolicy.snap(covered)
    }
}

/// One pantry write per item. The first `baseVersion` is the server version; the last quantity is what remains.
enum PantryCookOutbox {
    static func collapse(_ deductions: [PantryCookDeduction]) -> [PantryCookDeduction] {
        var order: [String] = []
        var byId: [String: PantryCookDeduction] = [:]
        for deduction in deductions {
            if var existing = byId[deduction.itemId] {
                existing.newQuantity = deduction.newQuantity
                existing.deducted = PantryUnitPolicy.snap(existing.deducted + deduction.deducted)
                existing.unit = deduction.unit
                byId[deduction.itemId] = existing
            } else {
                order.append(deduction.itemId)
                byId[deduction.itemId] = deduction
            }
        }
        return order.compactMap { byId[$0] }
    }
}

enum PantryCookClaim: String, Codable, Equatable, Sendable {
    case pending
    case accepted
    case rejected
}

enum PantryCookConfirmAction: Equatable, Sendable {
    case applyNow
    case hold
    case skip
}

/// Household stock moves only after this phone's meal-cook mutation is accepted.
/// A conflict means the other member already cooked that meal, so this phone does not deduct.
/// Personal pantry (no household sync) deducts immediately. No extra table: the server
/// already rejects a second cook when the meal revision moved, and Postgres locks the
/// household row so the two cooks cannot both commit.
enum PantryCookGate {
    static func decision(syncsHousehold: Bool, claim: PantryCookClaim?) -> PantryCookConfirmAction {
        guard syncsHousehold else { return .applyNow }
        switch claim {
        case .accepted: return .applyNow
        case .rejected: return .skip
        case .pending, .none: return .hold
        }
    }
}

enum PantryCookRowKind: String, Equatable, Sendable {
    /// Same ingredient, convertible unit, stock covers the recipe amount.
    case matched
    /// Same ingredient and unit, but stock is short or zero. Capped deduction, never below zero.
    case insufficient
    /// No pantry row for this ingredient.
    case missing
    /// Same ingredient, units that do not convert. Nothing is deducted.
    case unitMismatch
}

struct PantryCookSheetRow: Equatable, Sendable, Identifiable {
    var id: String
    var needIndex: Int
    var ingredientId: String
    var displayName: String
    var kind: PantryCookRowKind
    /// Recipe amount, formatted for display.
    var recipeAmount: String
    /// Stock amount when a convertible row exists. Nil for missing and unit mismatch.
    var stockAmount: String?
    /// What this confirmation will do to stock. Empty for a name-only missing row.
    var summary: String
    var reason: String?
    /// Amount that will be deducted in the stock unit. Zero when excluded, missing, mismatched, or stock is zero.
    var deductedQuantity: Double
    var remainingQuantity: Double?
    var shortfallQuantity: Double
    var shortfallUnit: String
    var offerAddMissing: Bool
    /// A full match, or a partial row that would still deduct some stock, can be left out.
    /// Zero stock has nothing to deduct.
    var canExclude: Bool
    var willDeduct: Bool
    /// More than one compatible pantry row. Empty when a single row covers the line.
    var locations: [PantryCookLocationLine] = []
    /// `Evdekiler: Kiler 10 · Buzdolabı 4 · Dondurucu 8` when several places hold the ingredient.
    var inventoryLine: String? = nil
}

struct PantryCookDeduction: Equatable, Sendable {
    var itemId: String
    var ingredientId: String
    var newQuantity: Double
    var unit: String
    var baseVersion: Int
    var deducted: Double
}

struct PantryCookSkip: Equatable, Sendable {
    var ingredientId: String
    var displayName: String
    var reason: String
}

struct PantryCookShortage: Equatable, Sendable, Identifiable {
    var ingredientId: String
    var displayName: String
    var missingQuantity: Double
    var unit: String
    var autoAddToGrocery: Bool
    var offerAddMissing: Bool
    var id: String { "\(ingredientId)|\(unit)|\(missingQuantity)" }
}

struct PantryCookOutcome: Equatable, Sendable {
    var deductions: [PantryCookDeduction]
    var skipped: [PantryCookSkip]
    var shortages: [PantryCookShortage]
    var groceryMutations: [PantryGroceryMutation]
    var stock: [PantryCookStock]
    var rows: [PantryMarketRow]
    var appliedMeals: Set<String>
    var appliedCrossings: Set<String>
    var armedLow: Set<String>
    var notices: [LowStockNotice]
    /// This phone is waiting for its meal-cook mutation before it changes stock.
    var deferred: Bool = false
    /// The other member's cook was accepted, so this phone does not deduct again.
    var skippedByPartner: Bool = false
}

enum PantryCookConsumption {
    /// What the cook sheet says. The deducted number stays the exact scaled amount.
    static func formatAmount(_ quantity: Double, unit: String) -> String {
        KitchenQuantity.format(quantity: quantity, unit: unit, purpose: .cooking)
    }

    /// Groups recipe lines the way the cook sheet shows them.
    /// `excludedNeedIndexes` are full matches or partial rows the cook turned off. They do not reduce the stock the next line sees.
    /// The walk matches `apply`: the same ingredient and a convertible unit, capped at what is there, never below zero.
    static func classify(
        needs: [PantryCookNeed],
        stock: [PantryCookStock],
        excludedNeedIndexes: Set<Int> = [],
        splits: [Int: [String: Double]] = [:],
        dictionary: IngredientDictionary = .shared
    ) -> [PantryCookSheetRow] {
        var working = stock
        var rows: [PantryCookSheetRow] = []
        for (index, need) in needs.enumerated() where need.quantity > 0 {
            let recipeAmount = formatAmount(need.quantity, unit: need.unit)
            let excluded = excludedNeedIndexes.contains(index)
            let compatible = compatibleRows(for: need, in: working, dictionary: dictionary)
            if compatible.isEmpty {
                let same = working.contains { sameIngredient($0.ingredientId, need.ingredientId, dictionary: dictionary) }
                if same {
                    rows.append(row(
                        index: index, need: need, recipeAmount: recipeAmount, kind: .unitMismatch,
                        stockAmount: nil, summary: "", reason: PantryCopy.unitMismatch,
                        deducted: 0, remaining: nil, shortfall: PantryUnitPolicy.snap(need.quantity),
                        offerAddMissing: false, canExclude: false, willDeduct: false
                    ))
                } else {
                    rows.append(row(
                        index: index, need: need, recipeAmount: recipeAmount, kind: .missing,
                        stockAmount: nil, summary: "", reason: nil,
                        deducted: 0, remaining: nil, shortfall: PantryUnitPolicy.snap(need.quantity),
                        offerAddMissing: false, canExclude: false, willDeduct: false
                    ))
                }
                continue
            }
            let allocation = PantryCookSplit.allocate(need: need, rows: compatible, override: splits[index])
            let primary = compatible[0]
            let snappedTaken = allocation.takes[primary.id] ?? 0
            let remaining = PantryUnitPolicy.snap(max(0, primary.quantity - snappedTaken))
            let gap = allocation.shortfall
            let stockAmount = formatAmount(primary.quantity, unit: primary.unit)
            let anyTake = allocation.takes.values.contains { $0 > 0 }
            let consumes = !excluded && anyTake
            if consumes {
                for match in compatible {
                    let take = allocation.takes[match.id] ?? 0
                    guard take > 0, let matchIndex = working.firstIndex(where: { $0.id == match.id }) else { continue }
                    working[matchIndex].quantity = PantryUnitPolicy.snap(max(0, working[matchIndex].quantity - take))
                }
            }
            let kind: PantryCookRowKind = gap > 0 || !anyTake ? .insufficient : .matched
            let summary = excluded && anyTake
                ? PantryCopy.cookLeftOut
                : cookSummary(
                    taken: snappedTaken,
                    takenUnit: primary.unit,
                    remaining: remaining,
                    gap: gap,
                    needUnit: need.unit,
                    several: compatible.count > 1,
                    takes: allocation.takes,
                    rows: compatible
                )
            let lines = locationLines(compatible, takes: allocation.takes)
            rows.append(row(
                index: index, need: need, recipeAmount: recipeAmount, kind: kind,
                stockAmount: compatible.count > 1 ? nil : stockAmount,
                summary: summary, reason: nil,
                deducted: consumes ? snappedTaken : 0,
                remaining: compatible.count > 1 ? nil : remaining,
                shortfall: gap,
                offerAddMissing: gap > 0 && !compatible.contains(where: \.autoAddToGrocery),
                canExclude: anyTake,
                willDeduct: consumes,
                locations: compatible.count > 1 ? lines : [],
                inventoryLine: compatible.count > 1
                    ? PantryCopy.locationInventory(lines.map { ($0.locationTitle, inventoryAmount($0.available, unit: $0.unit)) })
                    : nil
            ))
        }
        return rows
    }

    private static func cookSummary(
        taken: Double,
        takenUnit: String,
        remaining: Double,
        gap: Double,
        needUnit: String,
        several: Bool,
        takes: [String: Double],
        rows: [PantryCookStock]
    ) -> String {
        if several {
            let pieces = rows.compactMap { row -> String? in
                let take = takes[row.id] ?? 0
                guard take > 0 else { return nil }
                return "\(row.location.ablative) \(formatAmount(take, unit: row.unit))"
            }
            let shortfall = gap > 0 ? formatAmount(gap, unit: needUnit) : nil
            return PantryCopy.cookFromLocations(pieces, shortfall: shortfall)
        }
        if taken <= 0 {
            return PantryCopy.cookNotDeducted(shortfall: formatAmount(gap, unit: needUnit))
        }
        if gap > 0 {
            return PantryCopy.cookPartial(
                deducted: formatAmount(taken, unit: takenUnit),
                shortfall: formatAmount(gap, unit: needUnit)
            )
        }
        return PantryCopy.cookFull(
            deducted: formatAmount(taken, unit: takenUnit),
            remaining: formatAmount(remaining, unit: takenUnit)
        )
    }

    /// Piece counts drop the word "adet" in the inventory line. Other units keep their label.
    private static func inventoryAmount(_ quantity: Double, unit: String) -> String {
        let formatted = formatAmount(quantity, unit: unit)
        let suffix = " \(UnitLabels.turkish("piece"))"
        if UnitNormalization.parse(unit).code == "piece", formatted.hasSuffix(suffix) {
            return String(formatted.dropLast(suffix.count))
        }
        return formatted
    }

    private static func locationLines(_ rows: [PantryCookStock], takes: [String: Double]) -> [PantryCookLocationLine] {
        rows.map { row in
            PantryCookLocationLine(
                id: row.id,
                locationTitle: row.location.title,
                location: row.location,
                dateValue: row.dateValue,
                available: row.quantity,
                selected: takes[row.id] ?? 0,
                unit: row.unit,
                availableText: formatAmount(row.quantity, unit: row.unit)
            )
        }
    }

    private static func compatibleRows(
        for need: PantryCookNeed,
        in stock: [PantryCookStock],
        dictionary: IngredientDictionary
    ) -> [PantryCookStock] {
        PantryCookSplit.ordered(stock.filter {
            sameIngredient($0.ingredientId, need.ingredientId, dictionary: dictionary)
                && PantryUnitPolicy.compatible($0.unit, need.unit)
        })
    }

    private static func row(
        index: Int,
        need: PantryCookNeed,
        recipeAmount: String,
        kind: PantryCookRowKind,
        stockAmount: String?,
        summary: String,
        reason: String?,
        deducted: Double,
        remaining: Double?,
        shortfall: Double,
        offerAddMissing: Bool,
        canExclude: Bool,
        willDeduct: Bool,
        locations: [PantryCookLocationLine] = [],
        inventoryLine: String? = nil
    ) -> PantryCookSheetRow {
        PantryCookSheetRow(
            id: "\(index)|\(need.ingredientId)|\(need.unit)",
            needIndex: index,
            ingredientId: need.ingredientId,
            displayName: need.displayName,
            kind: kind,
            recipeAmount: recipeAmount,
            stockAmount: stockAmount,
            summary: summary,
            reason: reason,
            deductedQuantity: deducted,
            remainingQuantity: remaining,
            shortfallQuantity: shortfall,
            shortfallUnit: GroceryMerger.normalize(need.unit),
            offerAddMissing: offerAddMissing,
            canExclude: canExclude,
            willDeduct: willDeduct,
            locations: locations,
            inventoryLine: inventoryLine
        )
    }

    static func apply(
        event: PantryStockEvent,
        confirmed: Bool,
        mealId: String,
        needs: [PantryCookNeed],
        stock: [PantryCookStock],
        rows: [PantryMarketRow],
        appliedMeals: Set<String>,
        appliedCrossings: Set<String>,
        armedLow: Set<String>,
        lowStockEnabled: Bool,
        excludedNeedIndexes: Set<Int> = [],
        splits: [Int: [String: Double]] = [:],
        dictionary: IngredientDictionary = .shared
    ) -> PantryCookOutcome {
        guard PantryStockEvent.deducts(event, confirmed: confirmed), !appliedMeals.contains(mealId) else {
            return PantryCookOutcome(
                deductions: [], skipped: [], shortages: [], groceryMutations: [],
                stock: stock, rows: rows, appliedMeals: appliedMeals, appliedCrossings: appliedCrossings,
                armedLow: armedLow, notices: []
            )
        }
        var working = stock
        var deductions: [PantryCookDeduction] = []
        var skipped: [PantryCookSkip] = []
        var shortages: [PantryCookShortage] = []
        var mutations: [PantryGroceryMutation] = []
        var crossings = appliedCrossings
        var rowsNow = rows
        var armed = armedLow
        var notices: [LowStockNotice] = []
        var meals = appliedMeals
        meals.insert(mealId)

        for (needIndex, need) in needs.enumerated() where need.quantity > 0 && !excludedNeedIndexes.contains(needIndex) {
            let compatible = compatibleRows(for: need, in: working, dictionary: dictionary)
            if compatible.isEmpty {
                let same = working.contains { sameIngredient($0.ingredientId, need.ingredientId, dictionary: dictionary) }
                skipped.append(PantryCookSkip(
                    ingredientId: need.ingredientId,
                    displayName: need.displayName,
                    reason: same ? PantryCopy.unitMismatch : PantryCopy.missingPantry
                ))
                shortages.append(PantryCookShortage(
                    ingredientId: need.ingredientId,
                    displayName: need.displayName,
                    missingQuantity: PantryUnitPolicy.snap(need.quantity),
                    unit: GroceryMerger.normalize(need.unit),
                    autoAddToGrocery: false,
                    offerAddMissing: true
                ))
                continue
            }
            let allocation = PantryCookSplit.allocate(need: need, rows: compatible, override: splits[needIndex])
            var touched = compatible[0]
            for match in compatible {
                let take = allocation.takes[match.id] ?? 0
                guard take > 0, let index = working.firstIndex(where: { $0.id == match.id }) else { continue }
                let row = working[index]
                let remaining = PantryUnitPolicy.snap(max(0, row.quantity - take))
                deductions.append(PantryCookDeduction(
                    itemId: row.id,
                    ingredientId: row.ingredientId,
                    newQuantity: remaining,
                    unit: row.unit,
                    baseVersion: row.version,
                    deducted: take
                ))
                let previous = row.quantity
                working[index].quantity = remaining
                working[index].version = row.version + 1
                touched = working[index]
                let low = PantryLowStockNotifications.step(
                    itemId: row.id, name: row.displayName, previousQuantity: previous, nextQuantity: remaining,
                    minimum: row.minimumQuantity, enabled: lowStockEnabled, armed: armed
                )
                armed = low.armed
                if let notice = low.notice { notices.append(notice) }
                let replenish = PantryAutoGrocery.plan(
                    itemId: row.id, ingredientId: row.ingredientId, displayName: row.displayName,
                    previousQuantity: previous, nextQuantity: remaining, unit: row.unit,
                    minimum: row.minimumQuantity, autoAdd: row.autoAddToGrocery, version: working[index].version,
                    rows: rowsNow, applied: crossings, dictionary: dictionary
                )
                crossings = replenish.applied
                if let mutation = replenish.mutation {
                    mutations.append(mutation)
                    rowsNow = PantryAutoGrocery.reduce(rowsNow, mutation)
                }
            }
            let gap = allocation.shortfall
            if gap > 0 {
                let auto = compatible.contains(where: \.autoAddToGrocery)
                shortages.append(PantryCookShortage(
                    ingredientId: need.ingredientId,
                    displayName: need.displayName,
                    missingQuantity: gap,
                    unit: GroceryMerger.normalize(need.unit),
                    autoAddToGrocery: auto,
                    offerAddMissing: !auto
                ))
                if auto {
                    let cookKey = "cook:\(mealId):\(GroceryMerger.shoppingIngredientId(touched.ingredientId, dictionary: dictionary))|\(GroceryMerger.unitBucket(need.unit))"
                    if !crossings.contains(cookKey) {
                        crossings.insert(cookKey)
                        let itemKey = PantryAutoGrocery.cookGapKey(
                            mealId: mealId,
                            ingredientId: touched.ingredientId,
                            unit: need.unit,
                            dictionary: dictionary
                        )
                        if rowsNow.first(where: { PantryAutoGrocery.sameStoredRow($0.itemKey, itemKey) })?.isChecked != true {
                            let mutation = PantryGroceryMutation(
                                itemKey: itemKey,
                                ingredientId: GroceryMerger.shoppingIngredientId(touched.ingredientId, dictionary: dictionary),
                                displayName: need.displayName,
                                quantity: gap,
                                unit: GroceryMerger.normalize(need.unit),
                                baseRevision: rowsNow.first(where: { PantryAutoGrocery.sameStoredRow($0.itemKey, itemKey) })?.revision ?? 0,
                                crossingKey: cookKey,
                                creates: rowsNow.contains(where: { PantryAutoGrocery.sameStoredRow($0.itemKey, itemKey) }) == false,
                                lineSource: GroceryLineSource.cookGap.rawValue
                            )
                            mutations.append(mutation)
                            rowsNow = PantryAutoGrocery.reduce(rowsNow, mutation)
                        }
                    }
                }
            }
        }
        return PantryCookOutcome(
            deductions: deductions, skipped: skipped, shortages: shortages, groceryMutations: mutations,
            stock: working, rows: rowsNow, appliedMeals: meals, appliedCrossings: crossings,
            armedLow: armed, notices: notices
        )
    }

    private static func match(_ need: PantryCookNeed, in stock: [PantryCookStock], dictionary: IngredientDictionary) -> PantryCookStock? {
        stock.first { sameIngredient($0.ingredientId, need.ingredientId, dictionary: dictionary) && PantryUnitPolicy.compatible($0.unit, need.unit) }
    }

    private static func sameIngredient(_ lhs: String, _ rhs: String, dictionary: IngredientDictionary) -> Bool {
        let left = dictionary.canonicalId(lhs) ?? lhs
        let right = dictionary.canonicalId(rhs) ?? rhs
        return left == right
    }
}

enum PantryStableUUID {
    /// Same name always yields the same id, so a cook retry keeps one Idempotency-Key.
    static func make(_ name: String) -> UUID {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        var hash2: UInt64 = 0x8422_2325_cbf2_9ce4
        for byte in name.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
            hash2 ^= UInt64(byte)
            hash2 = hash2 &* 0x0000_0100_0000_01b3 &+ 0x9e37
        }
        var bytes = [UInt8](repeating: 0, count: 16)
        for index in 0..<8 {
            bytes[index] = UInt8((hash >> (index * 8)) & 0xff)
            bytes[index + 8] = UInt8((hash2 >> (index * 8)) & 0xff)
        }
        bytes[6] = (bytes[6] & 0x0f) | 0x40
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
}
