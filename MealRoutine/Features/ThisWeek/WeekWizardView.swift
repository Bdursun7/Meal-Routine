import SwiftData
import SwiftUI

/// Two-step week setup. Step 1 chooses the count, tempo, and pantry priority.
/// Step 2 previews a draft and writes it only after "Haftayı onayla".
struct WeekWizardView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var recipes: [Recipe]
    @Query private var prefs: [UserPrefs]
    @Query private var pantryItems: [PantryItem]
    @State private var household = HouseholdSession.shared
    @State private var step = 1
    @State private var evenings = 5
    @State private var tempo: WeekTempo = .dengeli
    @State private var prioritizePantry = false
    @State private var didLoadDefaults = false
    @State private var draft = WeekDraft(slots: [], explanation: "")
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var swapNote: String?

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                if step == 1 {
                    stepSettings
                } else {
                    stepPreview
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer
        }
        .task {
            loadDefaultsIfNeeded()
        }
        .alert("Hafta kurulamadı", isPresented: errorIsPresented) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: Theme.gutterSM) {
            Button("Vazgeç") { dismiss() }
                .buttonStyle(.mr(.outline, shape: .pill))
                .accessibilityIdentifier("weekWizard.dismiss")
            Spacer(minLength: Theme.gutterSM)
            Text("Yeni Haftayı Kur")
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
                .lineLimit(1)
            Spacer(minLength: Theme.gutterSM)
            Text("\(step) / 2")
                .themeText(.monoSm)
                .foregroundStyle(Theme.onPrimaryContainer)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.primaryContainer, in: Capsule())
                .accessibilityIdentifier("weekWizard.step")
                .accessibilityLabel("Adım \(step) / 2")
        }
        .padding(.horizontal, Theme.pageMargin)
        .padding(.top, Theme.gutterLG)
        .padding(.bottom, Theme.gutterMD)
        .background(Theme.background.opacity(0.95))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.outlineVariant.opacity(0.6))
                .frame(height: 1)
        }
    }

    private var stepSettings: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !canBuild {
                Text(HouseholdPermissions.ownerOnlyBuild)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .accessibilityIdentifier("weekWizard.ownerOnly")
            }
            if let sharedDays {
                sharedDaysSection(sharedDays)
            } else {
                eveningSection
            }
            tempoSection
            pantrySection
        }
        .padding(Theme.pageMargin)
        .padding(.bottom, Theme.gutterXL)
    }

    private var eveningSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kaç akşam yemek planlansın?")
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                    Text("1 ile 7 akşam arasında seç")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                Spacer(minLength: Theme.gutterSM)
                Text(EveningCountOptions.label(evenings))
                    .themeText(.monoSm)
                    .foregroundStyle(Theme.primary)
                    .accessibilityIdentifier("weekWizard.evenings")
            }
            HStack(spacing: Theme.gutterSM) {
                stepperButton(systemImage: "minus", label: "Bir akşam azalt", enabled: evenings > 1) {
                    evenings = max(1, evenings - 1)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(EveningCountOptions.values, id: \.self) { count in
                        eveningPill(count)
                    }
                }
                stepperButton(systemImage: "plus", label: "Bir akşam artır", enabled: evenings < MealRecommender.eveningCap) {
                    evenings = min(MealRecommender.eveningCap, evenings + 1)
                }
            }
            .padding(Theme.gutterMD)
            .background(Theme.surfaceContainerLowest)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                    .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
            }
        }
    }

    /// Shared weeks cook on the household's days. Only the owner changes them, in Ev Halkı.
    private func sharedDaysSection(_ days: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pişirme günleri")
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
            Text(days.map { WeekCalendar.dayTitle(offset: $0) }.joined(separator: ", "))
                .themeText(.bodyMd)
                .foregroundStyle(Theme.primary)
                .accessibilityIdentifier("weekWizard.sharedDays")
            Text("Ortak hafta ev halkının pişirme günlerine kurulur. Günleri Ev Halkı > Ev tercihleri'nden yönetici değiştirir.")
                .themeText(.bodySm)
                .foregroundStyle(Theme.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.gutterMD)
        .background(Theme.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
        }
    }

    private func eveningPill(_ count: Int) -> some View {
        let selected = count <= evenings
        return Button {
            evenings = count
        } label: {
            Text("\(count)")
                .themeText(.labelSm)
                .frame(maxWidth: .infinity, minHeight: Theme.touchComfortable)
                .foregroundStyle(selected ? Theme.onPrimary : Theme.onSurfaceVariant)
                .background(selected ? Theme.primary : Theme.surfaceContainerLow)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                .overlay {
                    if !selected {
                        RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                            .strokeBorder(Theme.outlineVariant, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(count) akşam")
        .accessibilityAddTraits(count == evenings ? .isSelected : [])
    }

    private func stepperButton(systemImage: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: Theme.touchComfortable, height: Theme.touchComfortable)
                .foregroundStyle(enabled ? Theme.onSurface : Theme.onSurfaceVariant)
                .background(Theme.surfaceContainerLow)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private var tempoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Bu haftanın temposu")
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
            VStack(spacing: 10) {
                ForEach(WeekTempo.allCases) { item in
                    tempoCard(item)
                }
            }
        }
    }

    private func tempoCard(_ item: WeekTempo) -> some View {
        let selected = tempo == item
        return Button {
            tempo = item
        } label: {
            HStack(spacing: Theme.gutterMD) {
                Image(systemName: item.systemImage)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(selected ? Theme.primary : Theme.onSurfaceVariant)
                    .frame(width: 40, height: 40)
                    .background(selected ? Theme.primaryContainer : Theme.surfaceContainer)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                    Text(item.detail)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.gutterSM)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Theme.primary : Theme.outline)
            }
            .padding(14)
            .background(Theme.surfaceContainerLowest)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                    .strokeBorder(selected ? Theme.primary : Theme.outlineVariant.opacity(0.8), lineWidth: selected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("weekWizard.tempo.\(item.rawValue)")
        .accessibilityLabel("\(item.title). \(item.detail)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var pantrySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Kilerden önce erisin")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Text("Açıkken kilerdekiler, özellikle tarihi yaklaşanlar, menüde öne çıkar")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                Toggle(isOn: $prioritizePantry) {
                    Text(prioritizePantry ? "Öncelik açık" : "Öncelik kapalı")
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                }
                .tint(Theme.primary)
                .accessibilityIdentifier("weekWizard.pantry")
                if pantrySummary.availableCount > 0 {
                    Text(pantrySummary.detail)
                        .themeText(.bodySm)
                        .foregroundStyle(pantrySummary.expiringCount > 0 ? Theme.onWarningContainer : Theme.onSurfaceVariant)
                    if !pantryChips.isEmpty {
                        FlowLayout(spacing: Theme.gutterSM) {
                            ForEach(pantryChips, id: \.id) { chip in
                                pantryChip(chip)
                            }
                        }
                    }
                } else {
                    Text("Kiler boş. Bu seçenek açık olsa da sırayı değiştirmez.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
            .padding(14)
            .background(Theme.surfaceContainerLowest)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                    .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
            }
        }
    }

    private func pantryChip(_ chip: PantryWizardChip) -> some View {
        HStack(spacing: 6) {
            if chip.expiring || prioritizePantry {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
            }
            Text(chip.title)
                .themeText(.labelSm)
                .lineLimit(1)
        }
        .padding(.horizontal, Theme.gutterMD)
        .padding(.vertical, 6)
        .foregroundStyle(chip.expiring ? Theme.onWarningContainer : (prioritizePantry ? Theme.onPrimaryContainer : Theme.onSurfaceVariant))
        .background(chip.expiring ? Theme.warningContainer : (prioritizePantry ? Theme.primaryContainer : Theme.surfaceContainerLow))
        .clipShape(Capsule())
        .overlay {
            if chip.expiring {
                Capsule().strokeBorder(Theme.warning.opacity(0.3), lineWidth: 1)
            } else if !prioritizePantry {
                Capsule().strokeBorder(Theme.outlineVariant, lineWidth: 1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var stepPreview: some View {
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Önizleme ve onay")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Text("Beğenmediğin akşamı değiştir. Hafta, onaydan önce yazılmaz.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if draft.slots.isEmpty {
                Text(draft.explanation.isEmpty ? "Bu ayarlarla uygun tarif kalmadı. Geri dönüp süreyi veya akşam sayısını değiştir." : draft.explanation)
                    .themeText(.bodyMd)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(draft.slots) { slot in
                    previewRow(slot)
                }
            }
            if !draft.explanation.isEmpty, !draft.slots.isEmpty {
                Text(draft.explanation)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let swapNote {
                Text(swapNote)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onWarningContainer)
            }
        }
        .padding(Theme.pageMargin)
        .padding(.bottom, Theme.gutterXL)
    }

    private func previewRow(_ slot: WeekDraftSlot) -> some View {
        let recipe = recipes.first { $0.slug == slot.slug }
        let name = recipe?.displayName ?? slot.slug
        let minutes = recipe?.totalMinutes ?? 0
        return HStack(alignment: .center, spacing: Theme.gutterMD) {
            VStack(alignment: .leading, spacing: 2) {
                Text(WeekCalendar.dayTitle(offset: slot.dayOffset))
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                Text(name)
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                    .fixedSize(horizontal: false, vertical: true)
                if minutes > 0 {
                    Text("\(minutes) dk")
                        .themeText(.monoSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
            Spacer(minLength: Theme.gutterSM)
            if slot.isLocked {
                Text("Pişti")
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.surfaceContainer, in: Capsule())
            } else {
                Button("Başka öner") {
                    swap(slot)
                }
                .buttonStyle(.mr(.outline, shape: .pill))
                .disabled(isWorking)
                .accessibilityIdentifier("weekWizard.swap.\(slot.dayOffset)")
                .accessibilityLabel("\(WeekCalendar.dayTitle(offset: slot.dayOffset)) için başka öner")
            }
        }
        .padding(14)
        .background(Theme.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Theme.outlineVariant.opacity(0.7))
                .frame(height: 1)
            Group {
                if step == 1 {
                    Button {
                        buildPreview()
                    } label: {
                        Label("Taslağı oluştur (\(EveningCountOptions.label(options.evenings)))", systemImage: "sparkles")
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .disabled(isWorking || !canBuild)
                    .accessibilityIdentifier("weekWizard.generate")
                } else {
                    HStack(spacing: Theme.gutterSM) {
                        Button("Geri") {
                            swapNote = nil
                            step = 1
                        }
                        .buttonStyle(.mr(.outline, expands: true))
                        .disabled(isWorking)
                        .accessibilityIdentifier("weekWizard.back")
                        Button("Haftayı onayla") {
                            confirm()
                        }
                        .buttonStyle(.mr(.primary, expands: true))
                        .disabled(isWorking || draft.slots.isEmpty)
                        .accessibilityIdentifier("weekWizard.confirm")
                    }
                }
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.vertical, Theme.gutterMD)
        }
        .background(Theme.background.opacity(0.95))
    }

    private var options: WeekWizardOptions {
        WeekWizardOptions(evenings: sharedDays?.count ?? evenings, tempo: tempo, prioritizePantry: prioritizePantry)
    }

    private var canBuild: Bool {
        !household.isHouseholdMode || household.isHouseholdOwner
    }

    /// The household's cooking days when this is a shared week that has them.
    private var sharedDays: [Int]? {
        guard household.isHouseholdMode else { return nil }
        let days = household.snapshot.preference?.cookingDays ?? []
        guard SharedWeekRules.fixedEvenings(cookingDays: days) != nil else { return nil }
        return SharedWeekRules.dayOffsets(cookingDays: days, evenings: nil)
    }

    private var storedPrefs: UserPrefs? {
        prefs.min { $0.createdAt < $1.createdAt }
    }

    private var activePantry: [PantryItem] {
        let householdID = household.snapshot.household?.id
        return pantryItems.filter { $0.householdID == householdID && $0.quantity > 0 }
    }

    private var pantrySummary: PantryWizardStockSummary {
        PantryWizardStockSummary.make(stock: activePantry.map(\.planningStock))
    }

    private var pantryChips: [PantryWizardChip] {
        let calendar = Calendar.current
        let today = PantryDay.string(from: .now, calendar: calendar)
        var byKey: [String: PantryWizardChip] = [:]
        for item in activePantry {
            guard let key = IngredientDictionary.shared.canonicalId(item.ingredientID) else { continue }
            let status = PantryDateStatus.evaluate(type: item.dateType, day: item.dateValue, today: today)
            if status.isPastUseBy { continue }
            let chip = PantryWizardChip(
                id: key,
                title: PantryWizardStockSummary.chipTitle(name: item.displayName, status: status),
                expiring: status.isApproaching
            )
            if let existing = byKey[key] {
                if chip.expiring && !existing.expiring {
                    byKey[key] = chip
                }
            } else {
                byKey[key] = chip
            }
        }
        return byKey.values.sorted { lhs, rhs in
            if lhs.expiring != rhs.expiring { return lhs.expiring && !rhs.expiring }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
        .prefix(4)
        .map { $0 }
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { isPresented in
                if !isPresented { errorMessage = nil }
            }
        )
    }

    private func loadDefaultsIfNeeded() {
        guard !didLoadDefaults else { return }
        didLoadDefaults = true
        let saved = household.isHouseholdMode ? SharedWeekRules.defaultEvenings : (storedPrefs?.eveningsPerWeek ?? 5)
        let days = household.isHouseholdMode ? (household.snapshot.preference?.cookingDays ?? []) : []
        evenings = WeekWizardRanking.defaultEvenings(saved: saved, cookingDays: days)
        prioritizePantry = pantrySummary.availableCount > 0
    }

    private func planRequest() -> PlanRequest? {
        guard let storedPrefs else { return nil }
        var request = WeekPlanService.planRequest(from: storedPrefs)
        request.evenings = options.clampedEvenings
        if let avoided = household.snapshot.preference?.avoidedIngredients, household.hasHousehold {
            request.dislikedIngredientIds.formUnion(avoided.map { $0.lowercased() })
        }
        return request
    }

    private func buildPreview() {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        swapNote = nil
        let wizard = options
        if household.isHouseholdMode {
            Task { await buildSharedPreview() }
            return
        }
        guard let request = planRequest() else {
            errorMessage = WeekPlanError.missingPreferences.errorDescription
            return
        }
        do {
            draft = try WeekPlanService.previewDraft(in: modelContext, request: request, wizard: wizard)
            step = 2
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Fetches the canonical board first, so the draft starts from the server's week.
    private func buildSharedPreview() async {
        isWorking = true
        defer { isWorking = false }
        guard await household.prepareSharedBuild(in: modelContext) else {
            errorMessage = household.statusMessage ?? HouseholdPermissions.ownerOnlyBuild
            return
        }
        guard let preview = household.previewSharedWeek(wizard: options, in: modelContext) else {
            errorMessage = household.statusMessage ?? "Taslak oluşturulamadı."
            return
        }
        draft = preview
        step = 2
    }

    private func swap(_ slot: WeekDraftSlot) {
        guard !isWorking, !slot.isLocked else { return }
        isWorking = true
        defer { isWorking = false }
        let before = slot.slug
        let wizard = options
        if household.isHouseholdMode {
            draft = household.swappedSharedPreview(draft, dayOffset: slot.dayOffset, wizard: wizard, in: modelContext)
        } else if let request = planRequest() {
            do {
                draft = try WeekPlanService.swappedDraft(
                    draft,
                    dayOffset: slot.dayOffset,
                    in: modelContext,
                    request: request,
                    wizard: wizard
                )
            } catch {
                errorMessage = error.localizedDescription
                return
            }
        }
        let after = draft.slots.first { $0.dayOffset == slot.dayOffset }?.slug
        swapNote = after == before ? "Bu akşam için başka tarif kalmadı." : nil
    }

    private func confirm() {
        guard !isWorking, !draft.slots.isEmpty else { return }
        isWorking = true
        defer { isWorking = false }
        let wizard = options
        if household.isHouseholdMode {
            let before = household.snapshot.plan?.updatedAt
            let beforeID = household.snapshot.plan?.id
            household.generateSharedWeek(in: modelContext, wizard: wizard, draft: draft)
            let plan = household.snapshot.plan
            let changed = plan?.updatedAt != before || plan?.id != beforeID
            if changed, plan != nil {
                dismiss()
            } else {
                errorMessage = household.statusMessage ?? "Hafta kaydedilemedi."
            }
            return
        }
        guard let request = planRequest() else {
            errorMessage = WeekPlanError.missingPreferences.errorDescription
            return
        }
        do {
            _ = try WeekPlanService.applyDraft(draft, in: modelContext, request: request)
            try GroceryListService.rebuild(in: modelContext)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct PantryWizardChip: Identifiable, Equatable {
    var id: String
    var title: String
    var expiring: Bool
}
