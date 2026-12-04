import SwiftData
import SwiftUI

/// One member's household preferences. The signed-in member edits their own row; other rows are read-only.
struct HouseholdMemberPreferenceEditor: View {
    var memberId: String
    @Environment(\.modelContext) private var modelContext
    @Query private var prefs: [UserPrefs]
    @State private var session = HouseholdSession.shared
    @State private var avoided: Set<String> = []
    @State private var maxCookMinutes = HouseholdMemberPreferenceMerge.defaultMaxCookMinutes
    @State private var difficulty = HouseholdMemberPreferenceMerge.defaultDifficulty
    @State private var categories: Set<String> = []
    @State private var proteins: Set<String> = []
    @State private var didLoad = false
    @State private var isSaving = false
    @State private var notice: InlineSaveNotice?

    private var isSelf: Bool {
        HouseholdPermissions.canEditPreferences(of: memberId, userId: session.account?.id)
    }

    private var member: HouseholdMember? {
        session.snapshot.member(memberId)
    }

    private var memberName: String {
        let trimmed = member?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { return trimmed }
        return isSelf ? "Sen" : "Üye"
    }

    private var stored: HouseholdMemberPreference? {
        session.memberPreference(for: memberId)
    }

    private var personal: UserPrefs? {
        prefs.min { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
            MRSettingsSection {
                HStack(spacing: Theme.gutterMD) {
                    HouseholdMemberAvatar(
                        accountId: memberId,
                        avatarVersion: member?.avatarVersion ?? 0,
                        name: memberName,
                        isOwner: member?.role == .owner,
                        badge: isSelf ? .edit : .view,
                        size: 52
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isSelf ? "Senin ev tercihlerin" : "\(memberName) için ev tercihleri")
                            .themeText(.titleMd)
                            .foregroundStyle(Theme.onSurface)
                        Text(isSelf
                             ? "Bunu yalnızca sen değiştirirsin. Evdeki herkes görür."
                             : "Yalnızca görüntüleme. Bunu \(memberName) kendi telefonundan değiştirir.")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                }
                .accessibilityElement(children: .combine)
                if !isSelf, stored?.isSaved != true {
                    Text("\(memberName) henüz ev tercihlerini girmedi. Ortak hafta şimdilik onun için varsayılanlarla kurulur.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
            MRSettingsSection("Pişirme günleri") {
                let days = Set(session.snapshot.preference?.cookingDays ?? [])
                let canEditDays = HouseholdPermissions.canEditCookingDays(session.snapshot, userId: session.account?.id)
                Text("Pişirme günleri eve aittir. Ev sahibi belirler; herkes aynı günleri görür.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(0..<7, id: \.self) { offset in
                            MRChip(
                                title: WeekCalendar.dayTitle(offset: offset),
                                isSelected: days.contains(offset),
                                hint: canEditDays ? "Bu günü ortak plana alır" : HouseholdPermissions.ownerOnlyDays
                            ) {
                                guard canEditDays else { return }
                                var next = days
                                if next.contains(offset) {
                                    next.remove(offset)
                                } else {
                                    next.insert(offset)
                                }
                                _ = session.updatePreference(
                                    cookingDays: next.sorted(),
                                    maxWeekdayMinutes: session.snapshot.preference?.maxWeekdayMinutes ?? HouseholdMemberPreferenceMerge.defaultMaxCookMinutes,
                                    preferredCategories: session.snapshot.preference?.preferredCategories ?? [],
                                    preferredProteins: session.snapshot.preference?.preferredProteins ?? [],
                                    avoidedIngredients: session.snapshot.preference?.avoidedIngredients ?? [],
                                    in: modelContext
                                )
                            }
                        }
                    }
                }
                if !canEditDays {
                    Text(HouseholdPermissions.ownerOnlyDays)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
            MRSettingsSection("Sevmediği malzemeler") {
                if isSelf {
                    IngredientChipPicker(
                        selectedIds: $avoided,
                        searchPrompt: "Malzeme ara",
                        searchIdentifier: "memberPreferences.avoided.search",
                        titleForID: { id in
                            DislikeChipMerge.group(containing: id)?.name ?? HouseholdPreferenceChoices.ingredientTitle(id)
                        }
                    )
                    if !missingPersonalDislikes.isEmpty {
                        Button("Tercihlerim'deki sevmediklerimi ekle (\(missingPersonalDislikes.count))") {
                            avoided.formUnion(missingPersonalDislikes)
                        }
                        .accessibilityIdentifier("memberPreferences.importPersonal")
                    }
                } else if avoided.isEmpty {
                    Text("Yok")
                        .foregroundStyle(Theme.onSurfaceVariant)
                } else {
                    readOnlyChips(avoided.sorted().map { HouseholdPreferenceChoices.ingredientTitle($0) })
                }
                Text("Ortak haftada evdeki herkesin sevmediği malzemeler birlikte elenir.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            MRSettingsSection("Süre") {
                if isSelf {
                    Picker("En fazla pişirme", selection: $maxCookMinutes) {
                        ForEach(CookTimeOptions.minutes, id: \.self) { minutes in
                            Text(CookTimeOptions.label(minutes)).tag(minutes)
                        }
                    }
                    .accessibilityIdentifier("memberPreferences.time")
                } else {
                    LabeledContent("En fazla pişirme", value: CookTimeOptions.label(maxCookMinutes))
                }
            }
            MRSettingsSection("Zorluk") {
                if isSelf {
                    Picker("Zorluk", selection: $difficulty) {
                        ForEach(DifficultyPreference.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    .accessibilityIdentifier("memberPreferences.difficulty")
                } else {
                    LabeledContent("Zorluk", value: difficulty.title)
                }
                Text("Süre ve zorlukta evdeki en sıkı seçim geçerli olur. Kimse eleyeceği bir yemekle karşılaşmaz.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            MRSettingsSection("Tercih edilen türler") {
                choiceChips(
                    keys: HouseholdPreferenceChoices.categories.map(\.rawValue),
                    title: { key in HouseholdPreferenceChoices.categories.first { $0.rawValue == key }?.title ?? key },
                    selection: $categories
                )
            }
            MRSettingsSection("Tercih edilen protein") {
                choiceChips(
                    keys: HouseholdPreferenceChoices.proteinKeys,
                    title: HouseholdPreferenceChoices.proteinTitle,
                    selection: $proteins
                )
            }
            if isSelf {
                MRSettingsSection {
                    Button(isSaving ? "Kaydediliyor…" : "Tercihlerimi kaydet") {
                        Task { await save() }
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .disabled(isSaving || !isDirty)
                    .accessibilityIdentifier("memberPreferences.save")
                    InlineSaveFeedback(notice: notice)
                    Text(session.isHouseholdOwner
                         ? "Kaydetmek bu haftanın planını değiştirmez. Haftayı yeniden kurduğunda uygulanır."
                         : "Kaydetmek bu haftanın planını değiştirmez. Ev yöneticisi haftayı yeniden kurduğunda uygulanır.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
            }
            .padding(Theme.pageMargin)
        }
        .mrLeadingTitle(isSelf ? "Ev tercihlerim" : memberName)
        .mealCanvas()
        .mealDismissKeyboardOnScroll()
        .onAppear(perform: loadIfNeeded)
        .onChange(of: stored) { _, _ in
            if !isSelf || !isDirty { load() }
        }
    }

    private func readOnlyChips(_ titles: [String]) -> some View {
        FlowLayout(spacing: Theme.gutterSM) {
            ForEach(titles, id: \.self) { title in
                Text(title)
                    .themeText(.labelLg)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.surfaceContainerLowest, in: Capsule())
                    .overlay { Capsule().strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1) }
            }
        }
    }

    @ViewBuilder
    private func choiceChips(keys: [String], title: @escaping (String) -> String, selection: Binding<Set<String>>) -> some View {
        if isSelf {
            FlowLayout(spacing: Theme.gutterSM) {
                ForEach(keys, id: \.self) { key in
                    MRChip(title: title(key), isSelected: selection.wrappedValue.contains(key), hint: "Ortak haftada bunu öne alır") {
                        if selection.wrappedValue.contains(key) {
                            selection.wrappedValue.remove(key)
                        } else {
                            selection.wrappedValue.insert(key)
                        }
                    }
                }
            }
        } else if selection.wrappedValue.isEmpty {
            Text("Yok")
                .foregroundStyle(Theme.onSurfaceVariant)
        } else {
            readOnlyChips(keys.filter { selection.wrappedValue.contains($0) }.map(title))
        }
    }

    private var missingPersonalDislikes: Set<String> {
        let personalIds = Set(HouseholdPreferenceChoices.avoidedIds(from: personal?.dislikedIngredientIds ?? []))
        return personalIds.subtracting(avoided)
    }

    private var draft: HouseholdMemberPreference {
        var row = stored ?? .unsaved(userId: memberId)
        row.avoidedIngredients = HouseholdPreferenceChoices.avoidedIds(from: avoided.sorted()).sorted()
        row.maxCookMinutes = maxCookMinutes
        row.difficulty = difficulty
        row.preferredCategories = HouseholdPreferenceChoices.categories(from: categories.sorted()).sorted()
        row.preferredProteins = HouseholdPreferenceChoices.proteins(from: proteins.sorted()).sorted()
        return row
    }

    /// An unsaved own row starts from the personal Tercihlerim values, so saving once carries them over.
    private var isDirty: Bool {
        guard let stored, stored.isSaved else { return true }
        let row = draft
        return Set(row.avoidedIngredients) != Set(stored.avoidedIngredients)
            || row.maxCookMinutes != stored.maxCookMinutes
            || row.difficulty != stored.difficulty
            || Set(row.preferredCategories) != Set(stored.preferredCategories)
            || Set(row.preferredProteins) != Set(stored.preferredProteins)
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        load()
    }

    private func load() {
        let row: HouseholdMemberPreference
        if let stored, stored.isSaved {
            row = stored
        } else if isSelf, let personal {
            row = MemberPreferenceSync.starter(
                userId: memberId,
                personalAvoided: HouseholdPreferenceChoices.avoidedIds(from: personal.dislikedIngredientIds),
                personalMaxCookMinutes: personal.maxCookMinutes,
                personalDifficulty: personal.difficultyPreference
            )
        } else {
            row = .unsaved(userId: memberId)
        }
        avoided = Set(row.avoidedIngredients)
        maxCookMinutes = isSelf ? CookTimeOptions.resolved(row.maxCookMinutes) : row.maxCookMinutes
        difficulty = row.difficulty
        categories = Set(row.preferredCategories)
        proteins = Set(row.preferredProteins)
    }

    private func save() async {
        guard isSelf, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        let saved = await session.saveOwnMemberPreference(draft, in: modelContext)
        let message = session.statusMessage ?? ""
        notice = saved ? .success(message.isEmpty ? "Kaydedildi." : message) : .failure(message.isEmpty ? "Kaydedilemedi." : message)
        if saved { load() }
    }
}
