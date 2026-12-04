import SwiftData
import SwiftUI

struct GroceryView: View {
    var isTabSelected: Bool
    @Environment(\.modelContext) private var modelContext
    @Query private var weeks: [PlanWeek]
    @Query private var pantryItems: [PantryItem]
    @State private var viewModel = GroceryViewModel()
    @State private var household = HouseholdSession.shared
    @State private var testMode = HouseholdTestMode.shared
    @State private var showsMarket = false
    @State private var showsPantry = false
    @State private var deletePulse = 0

    var body: some View {
        @Bindable var viewModel = self.viewModel
        NavigationStack {
            Group {
                if showsPantry && isTabSelected && showsMarket {
                    PantryView(embedded: true)
                } else if isTabSelected && showsMarket {
                    selectedMarket
                } else {
                    Theme.canvas
                }
            }
            .mrLeadingTitle(showsPantry ? "Kiler" : "Market")
            .toolbar {
                if !showsPantry {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            viewModel.isPresentingAdd = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("Elle malzeme ekle")
                        .disabled(!isTabSelected)
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if isTabSelected && showsMarket {
                    let marketCount = viewModel.presentation(weeks: weeks).totalCount
                    MRSegmentedControl(
                        items: [false, true],
                        selection: $showsPantry,
                        accessibilityLabel: "Market veya Kiler"
                    ) { isPantry in
                        isPantry ? "Kiler (\(pantryCount))" : "Market (\(marketCount))"
                    }
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.vertical, Theme.gutterSM)
                    .background(Theme.background)
                    .accessibilityIdentifier("market.pantry.switch")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isTabSelected && showsMarket && !showsPantry {
                    let checked = viewModel.presentation(weeks: weeks).checked
                    VStack(spacing: Theme.gutterSM) {
                        if !checked.isEmpty {
                            Button {
                                viewModel.showsPantryTransfer = true
                            } label: {
                                Label("Kilere aktar (\(checked.count))", systemImage: "cabinet")
                            }
                            .buttonStyle(.mr(.primary, expands: true))
                            .accessibilityIdentifier("grocery.transfer.open")
                            .accessibilityHint("Alınan ürünleri kiler, buzdolabı veya dondurucuya taşır")
                        }
                        Button {
                            viewModel.isPresentingAdd = true
                        } label: {
                            Label("Ürün ekle", systemImage: "plus")
                        }
                        .buttonStyle(.mr(checked.isEmpty ? .primary : .outline, shape: .pill, expands: true))
                        .accessibilityHint("Markete malzeme ekler")
                    }
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.vertical, Theme.gutterSM)
                    .background(Theme.background)
                }
            }
            .sensoryFeedback(.warning, trigger: deletePulse)
            .mealKeyboardDoneButton()
            .sheet(isPresented: $viewModel.isPresentingAdd) {
                addSheet
            }
            .sheet(isPresented: $viewModel.showsPantryTransfer) {
                GroceryToPantrySheet(rows: viewModel.presentation(weeks: weeks).checked) { drafts in
                    viewModel.transferToPantry(drafts, in: modelContext)
                }
            }
            .alert("Kilere aktarılamadı", isPresented: transferErrorIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.transferError ?? "")
            }
            .alert("Market listesi güncellenemedi", isPresented: alertIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .sheet(item: pickingIngredient) { prompt in
                NavigationStack {
                    PantryIngredientPicker(query: prompt.name, householdID: household.snapshot.household?.id) { entry, _ in
                        viewModel.pantryPrompt = nil
                        Task { @MainActor in
                            // A follow-up "separate row" alert cannot present while the sheet is still closing.
                            try? await Task.sleep(for: .milliseconds(400))
                            viewModel.addToPantry(
                                prompt.groceryID,
                                ingredient: entry,
                                location: prompt.location,
                                shelfDays: prompt.shelfDays,
                                in: modelContext
                            )
                        }
                    }
                    .navigationBarBackButtonHidden(true)
                }
            }
            .alert(
                PantryCopy.unitChoice,
                isPresented: separatePromptIsPresented,
                presenting: viewModel.pantryPrompt
            ) { prompt in
                Button(PantryCopy.separateUnit) {
                    viewModel.pantryPrompt = nil
                    viewModel.addToPantry(
                        prompt.groceryID,
                        confirmSeparate: true,
                        ingredient: prompt.ingredient,
                        location: prompt.location,
                        shelfDays: prompt.shelfDays,
                        in: modelContext
                    )
                }
                Button("Vazgeç", role: .cancel) { viewModel.pantryPrompt = nil }
            } message: { prompt in
                if case .confirmSeparate(let existing) = prompt.kind {
                    Text(PantryCopy.separateUnitMessage(existing: existing))
                }
            }
        }
        .task(id: isTabSelected) {
            if !isTabSelected {
                showsMarket = false
                return
            }
            await Task.yield()
            guard !Task.isCancelled else { return }
            showsMarket = true
            try? await Task.sleep(for: TabSwitchTiming.settle)
            guard !Task.isCancelled else { return }
            viewModel.rebuild(in: modelContext)
            if household.isHouseholdMode {
                do {
                    try HouseholdPlanBridge.applyGrocery(household.snapshot, in: modelContext)
                } catch {
                    viewModel.errorMessage = "Market listesi güncellenemedi."
                }
            }
            Analytics.track(.groceryOpened)
            if household.isHouseholdMode, !household.isTestMode {
                await household.refresh(in: modelContext)
                await household.drainPending(in: modelContext)
            }
        }
    }

    private var selectedMarket: some View {
        @Bindable var viewModel = self.viewModel
        let fullList = viewModel.presentation(weeks: weeks)
        let list = viewModel.applyingSearch(to: fullList)
        return List {
                if household.isHouseholdMode {
                    Section {
                        if HouseholdTestLaunch.showsTestModeControls, testMode.isEnabled {
                            HouseholdTestBadge()
                        }
                        Text("Ortak liste. Biri işaretleyince diğerinde de kapanır.")
                            .font(MealFont.text(.footnote))
                            .foregroundStyle(Theme.secondaryText)
                        if household.showsPartnerControls {
                            Button("Test Partner işaretlesin") {
                                Task { await household.partnerCheckNextGrocery(in: modelContext) }
                            }
                            .accessibilityIdentifier("household.partner.grocery")
                            .accessibilityHint("İlk işaretsiz malzemeyi partner adına kapatır")
                        }
                    }
                }
                if fullList.isEmpty {
                    Section {
                        WarmEmptyState(
                            title: "Market henüz dolmadı",
                            message: "Haftanın yemekleri hazır olunca malzemeler burada, reyona göre toplanır.",
                            symbolName: "cart",
                            accentSymbolName: "leaf.fill",
                            actionTitle: "Listeyi oluştur",
                            action: { viewModel.rebuild(in: modelContext) }
                        )
                        .listRowBackground(Theme.bgCream)
                    }
                } else if list.isEmpty {
                    Section {
                        MRSearchField(prompt: "Listede ara", text: $viewModel.searchText, identifier: "grocery.search")
                        WarmEmptyState(
                            title: "Sonuç yok",
                            message: "Bu aramayla eşleşen malzeme yok.",
                            symbolName: "magnifyingglass",
                            accentSymbolName: "cart",
                            isCompact: true
                        )
                        .listRowBackground(Theme.bgCream)
                    }
                } else {
                    marketSections(list, progress: fullList)
                }
            }
            .refreshable {
                viewModel.rebuild(in: modelContext)
                if household.isHouseholdMode {
                    await household.syncNow(in: modelContext)
                }
            }
            .mealCanvas()
            .mealDismissKeyboardOnScroll()
    }

    @ViewBuilder
    private func marketSections(_ list: GroceryListPresentation, progress: GroceryListPresentation) -> some View {
        @Bindable var viewModel = self.viewModel
        Section {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
            MRSearchField(prompt: "Listede ara", text: $viewModel.searchText, identifier: "grocery.search")
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "cart.fill")
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(
                        Theme.accent.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(household.isHouseholdMode ? "Ortak alışveriş ilerlemesi" : "Alışveriş ilerlemesi")
                            .themeText(.labelSm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                        Spacer()
                        Text("\(progress.checkedCount) / \(progress.totalCount) alındı")
                            .themeText(.monoSm)
                            .foregroundStyle(Theme.primary)
                    }
                    progressBar(done: progress.checkedCount, total: progress.totalCount)
                    if let note = viewModel.transferNotice {
                        Text(note)
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.success)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("grocery.transfer.notice")
                    }
                    Text(progressDetail(progress))
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(viewModel.usesPantryCoverage ? PantryCopy.showFullNeed : PantryCopy.computeMissing) {
                        viewModel.setPantryCoverage(!viewModel.usesPantryCoverage, in: modelContext)
                    }
                    .font(MealFont.text(.subheadline, weight: .semibold))
                    if let note = viewModel.pantryNote {
                        Text(note)
                            .font(MealFont.text(.footnote))
                            .foregroundStyle(.orange)
                    }
                }
            }
            }
            .padding(.vertical, 6)
            .listRowBackground(Theme.card)
        }
        if list.conflictCount > 0 {
            Section {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(.subheadline))
                    Text("Aynı malzeme uyumsuz birimlerde. Bu satırlar birbirine katılmadı.")
                        .font(MealFont.text(.subheadline))
                }
                .foregroundStyle(.orange)
            }
        }
        ForEach(list.openSections) { section in
            Section {
                aisleHeader(section, in: list)
                    .listRowInsets(EdgeInsets(top: 14, leading: 16, bottom: 6, trailing: 16))
                    .listRowBackground(Theme.bgCream)
                    .listRowSeparator(.hidden)
                ForEach(section.rows) { row in
                    groceryRow(row)
                        .listRowBackground(Theme.cardSurface)
                }
            }
        }
        if !list.checked.isEmpty {
            Section("Alındı") {
                ForEach(list.checked) { row in
                    groceryRow(row, showsAisle: true)
                        .listRowBackground(Theme.card)
                }
            }
        }
        Section {
            Text("Aynı sözlük kimliği toplanır. Domatesin iki katalog kimliği tek satırdır; görünür ad tek başına birleştirmez. Plan, evdekiler eksiği ve elle eklenen miktar aynı kartta ayrı ayrı durur, toplanmaz. Eş anlamlı birimler birleşir. Alınan ürünler listenin altına iner.")
                .font(MealFont.text(.footnote))
                .foregroundStyle(.secondary)
        }
    }

    private func aisleHeader(_ section: GrocerySectionPresentation, in list: GroceryListPresentation) -> some View {
        let done = list.checked.filter { $0.category == section.category }.count
        let total = section.rows.count + done
        let tint = section.category == .produce || section.category == .protein
            ? Theme.accent.opacity(0.15)
            : Theme.sage.opacity(0.22)
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: section.category.symbolName)
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(section.category == .produce || section.category == .protein ? Theme.accent : Theme.sage)
                .frame(width: 36, height: 36)
                .background(tint, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(section.category.title)
                        .font(MealFont.text(.headline))
                        .foregroundStyle(Theme.textCharcoal)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Text("\(done)/\(total)")
                        .font(MealFont.text(.footnote, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                }
                ThinSageProgress(value: Double(done), total: Double(max(total, 1)), height: 6)
            }
        }
        .textCase(nil)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(section.category.title). \(done) / \(total) alındı")
    }

    private func groceryAccessibilityLabel(_ row: GroceryRowPresentation) -> String {
        if row.isChecked { return "\(row.name) alındı" }
        if row.isMixed { return "\(row.name), bir kısmı alındı. \(row.detail)" }
        if let remaining = row.remainingDetail {
            return "\(row.name), \(remaining)"
        }
        if let caption = row.sourceCaption {
            return "\(row.name), \(caption), alınacak"
        }
        return "\(row.name) alınacak"
    }

    private var pantryCount: Int {
        let householdID = household.snapshot.household?.id
        return pantryItems.filter { $0.householdID == householdID }.count
    }

    private func progressBar(done: Int, total: Int) -> some View {
        GeometryReader { geo in
            let fraction = total > 0 ? min(1, Double(done) / Double(total)) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceContainer)
                Capsule()
                    .fill(Theme.primary)
                    .frame(width: max(0, geo.size.width * fraction))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    /// Household check attribution. Nil outside a household, or when nobody is recorded.
    private func buyerName(for row: GroceryRowPresentation) -> String? {
        guard household.isHouseholdMode, row.isChecked || row.isMixed else { return nil }
        let groceries = weeks.flatMap(\.groceries)
        let matched = groceries.filter { row.partIDs.contains($0.uuid) }
        let completions = household.snapshot.groceryCompletions.filter(\.isChecked)
        for item in matched {
            let key = HouseholdGroceryKey.make(
                ingredientId: item.ingredientId,
                unit: item.unit,
                isManual: item.isManual,
                uuid: item.uuid
            )
            guard let completion = completions.first(where: {
                $0.itemKey == key || HouseholdGroceryKey.samePlanIdentity($0.itemKey, key)
            }) else { continue }
            let name = household.snapshot.member(completion.updatedBy)?.displayName
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !name.isEmpty { return name }
        }
        return nil
    }

    private func progressDetail(_ list: GroceryListPresentation) -> String {
        let remaining = list.totalCount - list.checkedCount
        if remaining == 0 { return "Liste tamam" }
        return "\(remaining) ürün · \(list.openSections.count) grup kaldı"
    }

    private var transferErrorIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.transferError != nil },
            set: { isPresented in
                if !isPresented { viewModel.transferError = nil }
            }
        )
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.errorMessage = nil }
            }
        )
    }

    private var pickingIngredient: Binding<PantryRestockPrompt?> {
        Binding(
            get: { viewModel.pantryPrompt?.kind == .pickIngredient ? viewModel.pantryPrompt : nil },
            set: { if $0 == nil, viewModel.pantryPrompt?.kind == .pickIngredient { viewModel.pantryPrompt = nil } }
        )
    }

    private var separatePromptIsPresented: Binding<Bool> {
        Binding(
            get: { if case .confirmSeparate = viewModel.pantryPrompt?.kind { return true }; return false },
            set: { if !$0, case .confirmSeparate = viewModel.pantryPrompt?.kind { viewModel.pantryPrompt = nil } }
        )
    }

    private func groceryRow(_ row: GroceryRowPresentation, showsAisle: Bool = false) -> some View {
        @Bindable var viewModel = self.viewModel
        return HStack(alignment: .top, spacing: 12) {
            Button {
                viewModel.toggleCard(row, in: modelContext)
            }             label: {
                MealCheckBox(isChecked: row.isChecked, isMixed: row.isMixed)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .sensoryFeedback(.selection, trigger: row.isChecked)
            .accessibilityLabel(groceryAccessibilityLabel(row))
            .accessibilityHint(row.isChecked ? "İşareti kaldırır" : "Alındı olarak işaretler")

            VStack(alignment: .leading, spacing: 2) {
                Text(row.name)
                    .themeText(.bodyMd)
                    .strikethrough(row.isChecked)
                    .foregroundStyle(row.isChecked ? Theme.onSurfaceVariant : Theme.onSurface)
                    .fixedSize(horizontal: false, vertical: true)
                GroceryQuantityControl(row: row, viewModel: viewModel)
                if let remaining = row.remainingDetail, !row.isChecked {
                    Text(remaining)
                        .font(MealFont.text(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if row.hasUnitConflict {
                    Text("Birim çakışması")
                        .font(MealFont.text(.caption, weight: .semibold))
                        .foregroundStyle(.orange)
                }
                if let caption = row.sourceCaption {
                    Text(caption)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                if let buyer = buyerName(for: row) {
                    Text("\(buyer) aldı")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                if showsAisle {
                    Text(row.category.title)
                        .font(MealFont.text(.caption))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityIdentifier("grocery.card.\(row.id.replacingOccurrences(of: "|", with: "."))")
        .swipeActions {
            if let partID = row.primaryPartID {
                Button {
                    viewModel.consumeFromPantry(partID, in: modelContext)
                } label: {
                    Label(PantryCopy.consume, systemImage: "minus.circle")
                }
                .tint(Theme.sage)
                Button {
                    viewModel.addToPantry(partID, in: modelContext)
                } label: {
                    Label(PantryCopy.restock, systemImage: "plus.circle")
                }
            }
            if row.isManual {
                Button(role: .destructive) {
                    deletePulse += 1
                    viewModel.deleteCard(row, in: modelContext)
                } label: {
                    Label("Sil", systemImage: "trash")
                }
            }
        }
        .modifier(GroceryDeleteAction(enabled: row.isManual) {
            deletePulse += 1
            viewModel.deleteCard(row, in: modelContext)
        })
        .contextMenu {
            if let partID = row.primaryPartID {
                Button(PantryCopy.consume) { viewModel.consumeFromPantry(partID, in: modelContext) }
                Button(PantryCopy.restock) { viewModel.addToPantry(partID, in: modelContext) }
            }
        }
    }

    private func sheetField(_ title: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .themeText(.labelSm)
                .foregroundStyle(Theme.onSurfaceVariant)
            TextField(title, text: text)
                .keyboardType(keyboard)
                .themeText(.bodyMd)
                .padding(12)
                .background(Theme.surfaceContainerLow, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
        }
    }

    private var addSheet: some View {
        @Bindable var viewModel = self.viewModel
        return NavigationStack {
            ScrollView {
                MRCard {
                    VStack(alignment: .leading, spacing: Theme.gutterMD) {
                        sheetField("Malzeme", text: $viewModel.draftName, keyboard: .default)
                        sheetField("Miktar", text: $viewModel.draftQuantity, keyboard: .decimalPad)
                        Picker("Birim", selection: $viewModel.draftUnit) {
                            ForEach(GroceryViewModel.manualUnits, id: \.self) { unit in
                                Text(UnitLabels.turkish(unit)).tag(unit)
                            }
                        }
                        .pickerStyle(.menu)
                        Button("Ekle") { viewModel.addManual(in: modelContext) }
                            .buttonStyle(.mr(.primary, expands: true))
                            .disabled(viewModel.draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(Theme.pageMargin)
            }
            .background(Theme.background)
            .mrLeadingTitle("Malzeme ekle")
            .navigationBarBackButtonHidden(true)
            .mealKeyboardDoneButton()
            .mealDismissKeyboardOnScroll()
        }
        .presentationDetents([.medium])
        .presentationBackground(Theme.canvas)
        .mealAppearance()
    }
}

private struct GroceryQuantityControl: View {
    var row: GroceryRowPresentation
    @Bindable var viewModel: GroceryViewModel
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let partID = row.parts.first?.id, viewModel.editingID == partID {
            VStack(alignment: .leading, spacing: 8) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        amountField
                        Text(row.unitLabel)
                            .font(MealFont.text(.subheadline))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    HStack(spacing: 8) {
                        amountField
                        Text(row.unitLabel)
                            .font(MealFont.text(.subheadline))
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 12) {
                    Button("Kaydet") {
                        viewModel.commitQuantity(in: modelContext)
                    }
                    .font(MealFont.text(.subheadline, weight: .semibold))
                    .frame(minHeight: 44)
                    .accessibilityHint("Miktarı kaydeder. Birim aynı kalır.")
                    Button("Vazgeç") {
                        viewModel.cancelQuantityEdit()
                    }
                    .font(MealFont.text(.subheadline))
                    .frame(minHeight: 44)
                }
            }
        } else if row.canEditQuantity {
            Button {
                viewModel.beginQuantityEdit(row)
            } label: {
                Text(row.detail)
                    .font(MealFont.text(.subheadline))
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("\(row.name) miktarı \(row.detail)")
            .accessibilityHint("Miktarı düzenler, birim aynı kalır")
        } else {
            Text(row.detail)
                .font(MealFont.text(.subheadline))
                .foregroundStyle(.secondary)
        }
    }

    private var amountField: some View {
        TextField("Miktar", text: $viewModel.editingQuantity)
            .keyboardType(.decimalPad)
            .textFieldStyle(.roundedBorder)
            .frame(maxWidth: 140)
            .accessibilityLabel("Yeni miktar")
    }
}

/// Purchased market rows, with a place and an optional day count, before they enter the kiler.
private struct GroceryToPantrySheet: View {
    var rows: [GroceryRowPresentation]
    var onTransfer: ([GroceryTransferDraft]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var drafts: [GroceryTransferDraft] = []
    @State private var localError: String?

    private let places: [PantryLocation] = [.refrigerator, .pantry, .freezer]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gutterXL) {
                    HStack(spacing: Theme.gutterMD) {
                        Image(systemName: "cabinet.fill")
                            .font(.system(.body, weight: .semibold))
                            .foregroundStyle(Theme.success)
                            .frame(width: 40, height: 40)
                            .background(Theme.surfaceContainerLowest, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(summaryTitle)
                                .themeText(.titleMd)
                                .foregroundStyle(Theme.onSuccessContainer)
                            Text("Yerini ve günü değiştirebilirsin. Gün yazmazsan tarihsiz eklenir. Evde aynı birimle kayıt varsa miktar o satıra eklenir.")
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.onSuccessContainer)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(Theme.gutterLG)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.successContainer.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))

                    if drafts.isEmpty {
                        WarmEmptyState(
                            title: "Aktarılacak ürün yok",
                            message: "Önce markette alınan ürünleri işaretle.",
                            symbolName: "cart",
                            accentSymbolName: "cabinet",
                            isCompact: true
                        )
                    } else {
                        ForEach(places, id: \.self) { place in
                            placeSection(place)
                        }
                    }
                    if let localError {
                        Text(localError)
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.error)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Theme.pageMargin)
                .padding(.bottom, 88)
            }
            .background(Theme.background.ignoresSafeArea())
            .mrLeadingTitle("Alışverişi Kilere Aktar")
            .navigationBarBackButtonHidden(true)
            .safeAreaInset(edge: .bottom) {
                Button {
                    transfer()
                } label: {
                    Label(transferTitle, systemImage: "checkmark.circle")
                }
                .buttonStyle(.mr(.primary, expands: true))
                .disabled(includedCount == 0)
                .padding(Theme.pageMargin)
                .background(Theme.background)
                .accessibilityIdentifier("grocery.transfer.confirm")
            }
        }
        .mealAppearance()
        .onAppear(perform: loadDrafts)
    }

    private var includedCount: Int {
        drafts.filter(\.included).count
    }

    private var summaryTitle: String {
        let count = drafts.count
        if count == 1 { return "1 alınan ürün" }
        return "\(count) alınan ürün"
    }

    private var transferTitle: String {
        if includedCount == 1 { return "Kilere aktar" }
        return "\(includedCount) ürünü kilere aktar"
    }

    @ViewBuilder
    private func placeSection(_ place: PantryLocation) -> some View {
        let indexes = drafts.indices.filter { drafts[$0].location == place }
        if !indexes.isEmpty {
            VStack(alignment: .leading, spacing: Theme.gutterSM) {
                HStack {
                    Text(place.title)
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                    Spacer()
                    Text("\(indexes.count) ürün")
                        .themeText(.monoSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                .padding(.horizontal, 4)
                MRCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(indexes.enumerated()), id: \.element) { offset, index in
                            if offset > 0 {
                                Divider().overlay(Theme.outlineVariant.opacity(0.5))
                            }
                            draftRow(index)
                        }
                    }
                }
            }
        }
    }

    private func draftRow(_ index: Int) -> some View {
        let draft = drafts[index]
        return VStack(alignment: .leading, spacing: Theme.gutterSM) {
            HStack(alignment: .center, spacing: Theme.gutterMD) {
                Button {
                    drafts[index].included.toggle()
                } label: {
                    MealCheckBox(isChecked: draft.included)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(draft.included ? "\(draft.name) aktarılacak" : "\(draft.name) aktarılmayacak")
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.name)
                        .themeText(.bodyMd)
                        .foregroundStyle(Theme.onSurface)
                        .strikethrough(!draft.included)
                    Text(draft.detail)
                        .themeText(.monoSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                Spacer(minLength: 8)
                Text(draft.shelfDays > 0 ? "\(draft.shelfDays) gün" : "Tarih yok")
                    .themeText(.monoSm)
                    .foregroundStyle(draft.shelfDays > 0 ? Theme.onSuccessContainer : Theme.onSurfaceVariant)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(draft.shelfDays > 0 ? Theme.successContainer : Theme.surfaceContainer, in: Capsule())
                    .accessibilityLabel(draft.shelfDays > 0 ? "Tahmini \(draft.shelfDays) gün" : "Tarih yok")
            }
            HStack(spacing: Theme.gutterSM) {
                Menu {
                    ForEach(places, id: \.self) { place in
                        Button(place.title) {
                            drafts[index].location = place
                        }
                    }
                } label: {
                    Text(draft.location.title)
                        .themeText(.labelSm)
                        .frame(minHeight: Theme.touchCompact)
                }
                .accessibilityLabel("\(draft.name) yeri \(draft.location.title)")
                Stepper(value: $drafts[index].shelfDays, in: 0...365) {
                    Text("SKT günü")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                .accessibilityIdentifier("grocery.transfer.days.\(draft.id.uuidString)")
            }
        }
        .padding(.horizontal, Theme.gutterMD)
        .padding(.vertical, Theme.gutterSM)
    }

    private func loadDrafts() {
        guard drafts.isEmpty else { return }
        drafts = rows.compactMap { row in
            guard let id = row.primaryPartID else { return nil }
            return GroceryTransferDraft(
                id: id,
                name: row.name,
                detail: row.detail,
                included: true,
                location: GroceryPantryEstimate.location(for: row.category),
                shelfDays: GroceryPantryEstimate.suggestedShelfDays(for: row.category) ?? 0
            )
        }
    }

    private func transfer() {
        let chosen = drafts.filter(\.included)
        guard !chosen.isEmpty else {
            localError = "Aktarılacak ürün seç."
            return
        }
        localError = nil
        onTransfer(drafts)
        dismiss()
    }
}

private struct GroceryDeleteAction: ViewModifier {
    var enabled: Bool
    var action: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.accessibilityAction(named: "Sil", action)
        } else {
            content
        }
    }
}
