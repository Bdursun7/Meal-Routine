import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// One editor for Yeni tarif, Tarifi tamamla, and Düzenle. The cook types the recipe.
struct RecipeEditorView: View {
    var launch: RecipeEditorLaunch
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var recipes: [Recipe]
    @State private var form = RecipeForm.emptyManual()
    @State private var baseline = RecipeForm.emptyManual()
    @State private var issues: [RecipeValidationIssue] = []
    @State private var photoItem: PhotosPickerItem?
    @State private var showsDiscard = false
    @State private var duplicateSlug: String?
    @State private var allowDuplicate = false
    @State private var didSave = false
    @State private var startedCompletion = false
    @State private var errorMessage: String?
    @State private var didLoad = false
    @State private var focusToken = 0
    @FocusState private var focusedField: RecipeEditorField?
    @State private var ingredientDrag: EditorRowDrag?
    @State private var stepDrag: EditorRowDrag?
    @State private var ingredientHeights: [UUID: CGFloat] = [:]
    @State private var stepHeights: [UUID: CGFloat] = [:]

    private var existing: Recipe? {
        guard let slug = launch.slug else { return nil }
        return recipes.first { $0.slug == slug && !$0.isBundledCatalog }
    }

    private var title: String {
        guard let existing else { return "Yeni tarif" }
        return existing.collectionState == .savedToTry ? "Tarifi tamamla" : "Tarifi düzenle"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                editorHeader
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            if !issues.isEmpty {
                                issueCard
                            }
                            photoCard
                            infoCard
                            ingredientEditor
                            stepEditor
                            timeCard
                            detailCard
                            sourceCard
                        }
                        .padding(Theme.pageMargin)
                        .padding(.bottom, Theme.sectionSpacing)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: focusToken) { _, _ in
                        guard let field = RecipeValidationService.invalidFields(in: form).first else { return }
                        focusedField = field
                        withAnimation(Theme.surfaceEnter) {
                            proxy.scrollTo(field, anchor: .center)
                        }
                    }
                }
            }
            .background(Theme.background)
            .toolbar(.hidden, for: .navigationBar)
            .mealKeyboardDoneButton()
            .onAppear(perform: load)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { await importPhoto(item) }
            }
            .alert("Değişiklikler kaybolsun mu?", isPresented: $showsDiscard) {
                Button("Düzenlemeye devam", role: .cancel) {}
                Button("Vazgeç", role: .destructive) { closeWithoutSaving() }
            } message: {
                Text("Yazdıkların silinir.")
            }
            .alert("Bu kaynak zaten kayıtlı", isPresented: duplicateIsPresented) {
                Button("Tarifi aç") { openDuplicate() }
                Button("Yine de kaydet") {
                    allowDuplicate = true
                    save()
                }
                Button("Düzenlemeye devam", role: .cancel) {}
            } message: {
                Text("Aynı adres veya çok benzer bir ad sessizce üzerine yazılmaz.")
            }
            .alert("Kaydedilemedi", isPresented: errorIsPresented) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .mealAppearance()
    }

    private var editorHeader: some View {
        HStack(spacing: Theme.gutterSM) {
            Button("Vazgeç", action: requestDismiss)
                .buttonStyle(.mr(.outline, shape: .pill))
            Text(title)
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: Theme.gutterSM)
            Button("Kaydet", action: save)
                .buttonStyle(.mr(.primary, shape: .pill))
                .accessibilityIdentifier("editor.save")
        }
        .padding(.horizontal, Theme.pageMargin)
        .padding(.vertical, Theme.gutterMD)
        .background(Theme.background.opacity(0.95))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.outlineVariant.opacity(0.6))
                .frame(height: 1)
        }
    }

    private var issueCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Kaydetmeden önce")
                .themeText(.labelLg)
                .foregroundStyle(Theme.onErrorContainer)
            ForEach(issues) { issue in
                Text(issue.message)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onErrorContainer)
            }
        }
        .padding(Theme.gutterLG)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.errorContainer, in: RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
    }

    private var photoCard: some View {
        PhotosPicker(selection: $photoItem, matching: .images) {
            ZStack {
                if let image = localImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 144)
                        .clipped()
                    Text("Fotoğrafı değiştir")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.primary, in: Capsule())
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "camera.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.primary)
                            .frame(width: 40, height: 40)
                            .background(Theme.primaryContainer, in: Circle())
                        Text(form.sourceImagePath.isEmpty ? "Fotoğraf ekle" : "Fotoğrafı değiştir")
                            .themeText(.labelLg)
                            .foregroundStyle(Theme.primary)
                        Text("Galeriden seç veya çek")
                            .themeText(.bodySm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                    .frame(maxWidth: .infinity, minHeight: 144)
                    .background(Theme.surfaceContainerLow)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 144)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
            .overlay {
                if localImage == nil {
                    RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                        .strokeBorder(Theme.outlineVariant, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(form.sourceImagePath.isEmpty ? "Fotoğraf ekle" : "Fotoğrafı değiştir")
        .accessibilityIdentifier("editor.photo")
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tarif bilgileri")
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
                .padding(.horizontal, 4)
            MRCard {
                VStack(alignment: .leading, spacing: 14) {
                    validatedField(.name) {
                        MRTextField(
                            title: "Tarif adı",
                            prompt: "Örn. Fırında Sebzeli Tavuk",
                            text: limitedText(\.name, maxCharacters: RecipeFieldLimits.name),
                            capitalization: .words,
                            focus: $focusedField,
                            tag: RecipeEditorField.name
                        )
                    }
                    validatedField(.category) {
                        MRTextField(
                            title: "Kategori",
                            prompt: "Ana yemek",
                            text: limitedText(\.category, maxCharacters: RecipeFieldLimits.category),
                            focus: $focusedField,
                            tag: RecipeEditorField.category
                        )
                    }
                    HStack(alignment: .top, spacing: 12) {
                        validatedField(.prepMinutes) {
                            MRTextField(
                                title: "Hazırlık (dk)",
                                prompt: "35",
                                text: minutesText(\.prepMinutesText, \.prepMinutes),
                                keyboard: .numberPad,
                                monospaced: true,
                                focus: $focusedField,
                                tag: RecipeEditorField.prepMinutes
                            )
                        }
                        VStack(alignment: .leading, spacing: Theme.gutterXS) {
                            Text("Porsiyon")
                                .themeText(.labelSm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                            HStack {
                                Button { changeServings(by: -1) } label: {
                                    Image(systemName: "minus")
                                        .frame(width: 36, height: 36)
                                        .background(Theme.surfaceContainerLowest, in: Circle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Azalt")
                                Text(form.servings.map { "\($0) kişi" } ?? "—")
                                    .themeText(.monoMd)
                                    .foregroundStyle(Theme.onSurface)
                                    .frame(maxWidth: .infinity)
                                Button { changeServings(by: 1) } label: {
                                    Image(systemName: "plus")
                                        .frame(width: 36, height: 36)
                                        .background(Theme.surfaceContainerLowest, in: Circle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Artır")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Theme.surfaceContainerLow, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                                    .strokeBorder(Theme.outlineVariant, lineWidth: 1)
                            }
                        }
                        .id(RecipeEditorField.servings)
                    }
                }
            }
        }
    }

    private var ingredientEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Malzemeler")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Spacer()
                Button {
                    form.ingredients.append(RecipeFormIngredient())
                } label: {
                    Label("Malzeme ekle", systemImage: "plus")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.primary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("editor.ingredient.add")
            }
            .padding(.horizontal, 4)
            MRCard {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(form.ingredients) { ingredient in
                        ingredientEditorRow(ingredient.id)
                            .offset(y: rowShift(id: ingredient.id, drag: ingredientDrag, count: form.ingredients.count))
                            .zIndex(ingredientDrag?.id == ingredient.id ? 1 : 0)
                            .animation(ingredientDrag?.id == ingredient.id ? nil : .spring(duration: 0.22), value: rowShift(id: ingredient.id, drag: ingredientDrag, count: form.ingredients.count))
                    }
                }
            }
        }
    }

    /// Bindings resolve the row by id on every read and write, so a row SwiftUI is still
    /// tearing down after a delete reads a default instead of trapping on a stale index.
    private func ingredientEditorRow(_ id: UUID) -> some View {
        let index = form.ingredientIndex(id) ?? form.ingredients.count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                reorderHandle(label: "Malzeme sırası", move: { offset in
                    moveIngredient(id, by: offset)
                }, drag: ingredientDragGesture(id))
                validatedField(.ingredientName(index)) {
                    MRTextField(
                        title: "",
                        prompt: "Malzeme",
                        text: ingredientName(id),
                        identifier: "editor.ingredient.name.\(index)",
                        focus: $focusedField,
                        tag: RecipeEditorField.ingredientName(index)
                    )
                }
                validatedField(.ingredientQuantity(index)) {
                    MRTextField(
                        title: "",
                        prompt: "Miktar",
                        text: quantityText(id),
                        identifier: "editor.ingredient.quantity.\(index)",
                        keyboard: .decimalPad,
                        monospaced: true,
                        focus: $focusedField,
                        tag: RecipeEditorField.ingredientQuantity(index)
                    )
                }
                .frame(width: 72)
                validatedField(.ingredientUnit(index), bindsFocus: true) {
                    unitPicker(id)
                }
                .frame(maxWidth: 92)
                deleteButton(label: "Sil") {
                    deleteIngredient(id)
                }
                .accessibilityIdentifier("editor.ingredient.delete.\(index)")
            }
            validatedField(.ingredientNote(index)) {
                MRTextField(
                    title: "",
                    prompt: "Hazırlık notu",
                    text: preparationNote(id),
                    focus: $focusedField,
                    tag: RecipeEditorField.ingredientNote(index)
                )
            }
        }
        .padding(ingredientDrag?.id == id ? 4 : 0)
        .background(
            ingredientDrag?.id == id ? Theme.surfaceContainerLow : Color.clear,
            in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
        )
        .shadow(color: ingredientDrag?.id == id ? Theme.elevatedShadow : .clear, radius: 8, y: 3)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { ingredientHeights[id] = proxy.size.height }
                    .onChange(of: proxy.size.height) { _, height in
                        if ingredientDrag?.id != id { ingredientHeights[id] = height }
                    }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var stepEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Yapılış adımları")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Spacer()
                Button {
                    form.steps.append(RecipeFormStep())
                } label: {
                    Label("Adım ekle", systemImage: "plus")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.primary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)
            MRCard {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(form.steps) { step in
                        stepEditorRow(step.id)
                            .offset(y: rowShift(id: step.id, drag: stepDrag, count: form.steps.count))
                            .zIndex(stepDrag?.id == step.id ? 1 : 0)
                            .animation(stepDrag?.id == step.id ? nil : .spring(duration: 0.22), value: rowShift(id: step.id, drag: stepDrag, count: form.steps.count))
                    }
                }
            }
        }
    }

    private func stepEditorRow(_ id: UUID) -> some View {
        let index = form.stepIndex(id) ?? form.steps.count
        return HStack(alignment: .top, spacing: 8) {
            reorderHandle(label: "Adım sırası", move: { offset in
                moveStep(id, by: offset)
            }, drag: stepDragGesture(id))
            .padding(.top, 8)
            Text("\(index + 1)")
                .themeText(.monoSm)
                .foregroundStyle(Theme.onPrimaryContainer)
                .frame(width: 24, height: 24)
                .background(Theme.primaryContainer, in: Circle())
                .padding(.top, 10)
            validatedField(.step(index)) {
                MRTextField(
                    title: "",
                    prompt: "Adımı yazın...",
                    text: stepText(id),
                    axis: .vertical,
                    focus: $focusedField,
                    tag: RecipeEditorField.step(index)
                )
            }
            deleteButton(label: "Adımı sil") {
                deleteStep(id)
            }
            .accessibilityIdentifier("editor.step.delete.\(index)")
            .padding(.top, 6)
        }
        .padding(stepDrag?.id == id ? 4 : 0)
        .background(
            stepDrag?.id == id ? Theme.surfaceContainerLow : Color.clear,
            in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
        )
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { stepHeights[id] = proxy.size.height }
                    .onChange(of: proxy.size.height) { _, height in
                        if stepDrag?.id != id { stepHeights[id] = height }
                    }
            }
        }
    }

    private var timeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Süre")
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
                .padding(.horizontal, 4)
            MRCard {
                VStack(alignment: .leading, spacing: 12) {
                    validatedField(.cookMinutes) {
                        MRTextField(
                            title: "Pişirme (dk)",
                            prompt: "20",
                            text: minutesText(\.cookMinutesText, \.cookMinutes),
                            keyboard: .numberPad,
                            monospaced: true,
                            focus: $focusedField,
                            tag: RecipeEditorField.cookMinutes
                        )
                    }
                    validatedField(.totalMinutes) {
                        MRTextField(
                            title: "Toplam (dk)",
                            prompt: "45",
                            text: minutesText(\.totalMinutesText, \.totalMinutes),
                            keyboard: .numberPad,
                            monospaced: true,
                            focus: $focusedField,
                            tag: RecipeEditorField.totalMinutes
                        )
                    }
                    Text("Boş süre uydurulmaz. Bilinmeyen süre planda sayı olarak görünmez.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
        }
    }

    private var detailCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ayrıntı")
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
                .padding(.horizontal, 4)
            MRCard {
                VStack(alignment: .leading, spacing: 12) {
                    validatedField(.cuisine) {
                        MRTextField(
                            title: "Mutfak",
                            prompt: "Türkiye",
                            text: limitedText(\.cuisine, maxCharacters: RecipeFieldLimits.cuisine),
                            focus: $focusedField,
                            tag: RecipeEditorField.cuisine
                        )
                    }
                    Text("Zorluk")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    FlowLayout(spacing: 8) {
                        difficultyChip("Kolay", value: "easy")
                        difficultyChip("Orta", value: "medium")
                        difficultyChip("Zor", value: "hard")
                    }
                    validatedField(.notes) {
                        MRTextField(
                            title: "Not",
                            prompt: "Kendi notun",
                            text: limitedText(\.notes, maxCharacters: RecipeFieldLimits.notes),
                            axis: .vertical,
                            focus: $focusedField,
                            tag: RecipeEditorField.notes
                        )
                    }
                }
            }
        }
    }

    private func difficultyChip(_ title: String, value: String) -> some View {
        MRChip(title: title, isSelected: form.difficulty == value, hint: "Zorluğu seçer") {
            form.difficulty = form.difficulty == value ? "" : value
        }
    }

    private var sourceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Kaynak")
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
                .padding(.horizontal, 4)
            MRCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text(form.sourcePlatform.title)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    validatedField(.sourceURL) {
                        MRTextField(
                            title: "Kaynak adresi",
                            prompt: "https://",
                            text: limitedText(\.sourceURL, maxCharacters: RecipeFieldLimits.sourceURL),
                            capitalization: .never,
                            autocorrection: false,
                            keyboard: .URL,
                            focus: $focusedField,
                            tag: RecipeEditorField.sourceURL
                        )
                    }
                    validatedField(.sourceTitle) {
                        MRTextField(
                            title: "Kaynak başlığı",
                            prompt: "Başlık",
                            text: limitedText(\.sourceTitle, maxCharacters: RecipeFieldLimits.sourceTitle),
                            focus: $focusedField,
                            tag: RecipeEditorField.sourceTitle
                        )
                    }
                    if let url = RecipeSourceService.publicURL(form.sourceURL) {
                        Link("Orijinali aç", destination: url)
                    }
                }
            }
        }
    }

    private func reorderHandle(
        label: String,
        move: @escaping (Int) -> Void,
        drag: some Gesture
    ) -> some View {
        Image(systemName: "line.3.horizontal")
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.outline)
            .frame(width: 32, height: 44)
            .contentShape(Rectangle())
            .accessibilityLabel(label)
            .accessibilityHint("Basılı tutup yukarı veya aşağı sürükle")
            .accessibilityAction(named: "Yukarı") { move(-1) }
            .accessibilityAction(named: "Aşağı") { move(1) }
            .gesture(drag)
    }

    private func ingredientDragGesture(_ id: UUID) -> some Gesture {
        rowDragGesture(id, heights: ingredientHeights, drag: $ingredientDrag) { drag in
            commit(drag, count: form.ingredients.count) { offset in
                focusedField = nil
                form.moveIngredient(id: id, by: offset)
            }
        }
    }

    private func stepDragGesture(_ id: UUID) -> some Gesture {
        rowDragGesture(id, heights: stepHeights, drag: $stepDrag) { drag in
            commit(drag, count: form.steps.count) { offset in
                focusedField = nil
                form.moveStep(id: id, by: offset)
            }
        }
    }

    private func rowDragGesture(
        _ id: UUID,
        heights: [UUID: CGFloat],
        drag: Binding<EditorRowDrag?>,
        commit: @escaping (EditorRowDrag) -> Void
    ) -> some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                switch value {
                case .first(true):
                    guard drag.wrappedValue?.id != id else { return }
                    let origin = form.ingredientIndex(id) ?? form.stepIndex(id) ?? 0
                    drag.wrappedValue = EditorRowDrag(
                        id: id,
                        origin: origin,
                        translation: 0,
                        rowHeight: heights[id] ?? 56
                    )
                case .second(true, let update?):
                    guard drag.wrappedValue?.id == id else { return }
                    drag.wrappedValue?.translation = update.translation.height
                default:
                    break
                }
            }
            .onEnded { _ in
                guard let current = drag.wrappedValue, current.id == id else { return }
                commit(current)
            }
    }

    private func commit(_ drag: EditorRowDrag, count: Int, move: (Int) -> Void) {
        let offset = drag.target(count: count) - drag.origin
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if offset != 0 { move(offset) }
            if ingredientDrag?.id == drag.id { ingredientDrag = nil }
            if stepDrag?.id == drag.id { stepDrag = nil }
        }
    }

    private func rowShift(id: UUID, drag: EditorRowDrag?, count: Int) -> CGFloat {
        guard let drag else { return 0 }
        let target = drag.target(count: count)
        if id == drag.id { return drag.translation }
        guard let index = form.ingredientIndex(id) ?? form.stepIndex(id) else { return 0 }
        let height = drag.rowHeight
        if drag.origin < target, index > drag.origin, index <= target { return -height }
        if drag.origin > target, index < drag.origin, index >= target { return height }
        return 0
    }

    private func deleteButton(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.onSurfaceVariant)
                .frame(width: 32, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func changeServings(by delta: Int) {
        let current = form.servings ?? 0
        let next = min(99, max(1, current + delta))
        form.servings = next
        form.servingsText = String(next)
    }

    private var localImage: UIImage? {
        guard let url = RecipeCaptureStore.resolve(form.sourceImagePath) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    private func limitedText(
        _ keyPath: WritableKeyPath<RecipeForm, String>,
        maxCharacters: Int
    ) -> Binding<String> {
        Binding(
            get: { form[keyPath: keyPath] },
            set: { form[keyPath: keyPath] = RecipeTextLimit.clamp($0, maxCharacters: maxCharacters) }
        )
    }

    private func ingredientName(_ id: UUID) -> Binding<String> {
        Binding(
            get: { form.ingredientIndex(id).map { form.ingredients[$0].name } ?? "" },
            set: { text in
                guard let index = form.ingredientIndex(id) else { return }
                form.ingredients[index].name = RecipeTextLimit.clamp(text, maxCharacters: RecipeFieldLimits.ingredientName)
            }
        )
    }

    private func preparationNote(_ id: UUID) -> Binding<String> {
        Binding(
            get: { form.ingredientIndex(id).map { form.ingredients[$0].preparationNote } ?? "" },
            set: { text in
                guard let index = form.ingredientIndex(id) else { return }
                form.ingredients[index].preparationNote = RecipeTextLimit.clamp(
                    text,
                    maxCharacters: RecipeFieldLimits.preparationNote
                )
            }
        )
    }

    private func stepText(_ id: UUID) -> Binding<String> {
        Binding(
            get: { form.stepIndex(id).map { form.steps[$0].text } ?? "" },
            set: { text in
                guard let index = form.stepIndex(id) else { return }
                form.steps[index].text = RecipeTextLimit.clamp(text, maxCharacters: RecipeFieldLimits.step)
            }
        )
    }

    private var servingsText: Binding<String> {
        Binding(
            get: {
                if !form.servingsText.isEmpty { return form.servingsText }
                return form.servings.map(String.init) ?? ""
            },
            set: { raw in
                let clamped = RecipeTextLimit.clamp(raw, maxCharacters: RecipeFieldLimits.servingsDigits)
                form.servingsText = clamped
                switch RecipeNumericInput.whole(clamped, maxDigits: RecipeFieldLimits.servingsDigits) {
                case .value(let number):
                    form.servings = number
                case .empty:
                    form.servings = nil
                case .notANumber, .tooManyDigits:
                    form.servings = nil
                }
            }
        )
    }

    private func quantityText(_ id: UUID) -> Binding<String> {
        Binding(
            get: {
                guard let index = form.ingredientIndex(id) else { return "" }
                let line = form.ingredients[index]
                if !line.quantityText.isEmpty { return line.quantityText }
                return line.quantity.map(Self.quantityDisplay) ?? ""
            },
            set: { text in
                guard let index = form.ingredientIndex(id) else { return }
                let clamped = RecipeTextLimit.clamp(text, maxCharacters: RecipeFieldLimits.quantityCharacters)
                form.ingredients[index].quantityText = clamped
                switch RecipeNumericInput.decimal(clamped) {
                case .value(let number):
                    form.ingredients[index].quantity = number
                case .empty:
                    form.ingredients[index].quantity = nil
                case .notANumber, .tooLong:
                    form.ingredients[index].quantity = nil
                }
            }
        )
    }

    private func minutesText(
        _ textKey: WritableKeyPath<RecipeForm, String>,
        _ valueKey: WritableKeyPath<RecipeForm, Int?>
    ) -> Binding<String> {
        Binding(
            get: {
                let typed = form[keyPath: textKey]
                if !typed.isEmpty { return typed }
                return form[keyPath: valueKey].map(String.init) ?? ""
            },
            set: { raw in
                let clamped = RecipeTextLimit.clamp(raw, maxCharacters: RecipeFieldLimits.minutesDigits)
                form[keyPath: textKey] = clamped
                switch RecipeNumericInput.whole(clamped, maxDigits: RecipeFieldLimits.minutesDigits) {
                case .value(let number) where number > 0:
                    form[keyPath: valueKey] = number
                case .empty:
                    form[keyPath: valueKey] = nil
                case .value, .notANumber, .tooManyDigits:
                    form[keyPath: valueKey] = nil
                }
            }
        )
    }

    /// Plain digits and a dot, so a loaded quantity round-trips without locale grouping.
    private static func quantityDisplay(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        if value.rounded() == value, abs(value) < 1_000_000_000 {
            return String(Int(value))
        }
        let rounded = (value * 100).rounded() / 100
        return String(rounded)
    }

    /// Focus tags are positional, so focus is dropped before rows shift under it.
    private func moveIngredient(_ id: UUID, by offset: Int) {
        focusedField = nil
        form.moveIngredient(id: id, by: offset)
    }

    private func moveStep(_ id: UUID, by offset: Int) {
        focusedField = nil
        form.moveStep(id: id, by: offset)
    }

    private func deleteIngredient(_ id: UUID) {
        focusedField = nil
        withAnimation(Theme.surfaceEnter) {
            form.removeIngredient(id: id)
        }
    }

    private func deleteStep(_ id: UUID) {
        focusedField = nil
        withAnimation(Theme.surfaceEnter) {
            form.removeStep(id: id)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let existing {
            form = RecipeCollectionService.form(from: existing)
            canonicalizeUnits()
            if existing.collectionState == .savedToTry && !startedCompletion {
                startedCompletion = true
                Analytics.track(.recipeCompletionStarted, properties: [
                    "origin": existing.origin.rawValue,
                    "platform": existing.sourcePlatform?.rawValue ?? "unknown",
                    "state": existing.collectionState.rawValue,
                ])
            }
        } else {
            form = RecipeForm.emptyManual()
            canonicalizeUnits()
        }
        syncNumericDrafts()
        baseline = form
    }

    /// Copies stored numbers into the text drafts so Kaydet reads the same value the field shows.
    private func syncNumericDrafts() {
        if form.servingsText.isEmpty, let servings = form.servings, servings > 0 {
            form.servingsText = String(servings)
        }
        if form.prepMinutesText.isEmpty, let minutes = form.prepMinutes, minutes > 0 {
            form.prepMinutesText = String(minutes)
        }
        if form.cookMinutesText.isEmpty, let minutes = form.cookMinutes, minutes > 0 {
            form.cookMinutesText = String(minutes)
        }
        if form.totalMinutesText.isEmpty, let minutes = form.totalMinutes, minutes > 0 {
            form.totalMinutesText = String(minutes)
        }
        for index in form.ingredients.indices {
            guard form.ingredients[index].quantityText.isEmpty,
                  let quantity = form.ingredients[index].quantity,
                  quantity > 0 else { continue }
            form.ingredients[index].quantityText = Self.quantityDisplay(quantity)
        }
    }

    private func requestDismiss() {
        if form != baseline {
            showsDiscard = true
        } else {
            closeWithoutSaving()
        }
    }

    private func closeWithoutSaving() {
        if startedCompletion && !didSave, let existing {
            Analytics.track(.recipeCompletionAbandoned, properties: [
                "origin": existing.origin.rawValue,
                "platform": existing.sourcePlatform?.rawValue ?? "unknown",
                "state": existing.collectionState.rawValue,
            ])
        }
        dismiss()
    }

    private func save() {
        canonicalizeUnits()
        let result = RecipeValidationService.validate(form)
        issues = result.issues
        guard result == .valid else {
            focusToken += 1
            return
        }
        do {
            _ = try RecipeCollectionService.save(
                form,
                slug: existing?.slug,
                allowDuplicate: allowDuplicate,
                in: modelContext
            )
            didSave = true
            dismiss()
        } catch RecipeCollectionError.duplicateSource(let slug) {
            duplicateSlug = slug
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func openDuplicate() {
        if let duplicateSlug {
            CollectionRouter.shared.openSlug = duplicateSlug
        }
        didSave = true
        dismiss()
    }

    private func importPhoto(_ item: PhotosPickerItem) async {
        guard let payload = try? await item.loadTransferable(type: EditorImageFile.self),
              let image = UIImage(data: payload.data),
              let jpeg = image.jpegData(compressionQuality: 0.85),
              let path = try? RecipeCaptureStore.saveImage(jpeg, id: UUID()) else { return }
        form.sourceImagePath = path
    }

    private var duplicateIsPresented: Binding<Bool> {
        Binding(
            get: { duplicateSlug != nil },
            set: { if !$0 { duplicateSlug = nil } }
        )
    }

    private var showsFieldErrors: Bool {
        !issues.isEmpty
    }

    private func canonicalizeUnits() {
        for index in form.ingredients.indices {
            form.ingredients[index].unit = RecipeUnitChoices.canonical(form.ingredients[index].unit)
        }
    }

    private func unitSelection(_ id: UUID) -> Binding<String> {
        Binding(
            get: { form.ingredientIndex(id).map { RecipeUnitChoices.canonical(form.ingredients[$0].unit) } ?? "" },
            set: { newValue in
                guard let index = form.ingredientIndex(id) else { return }
                form.ingredients[index].unit = newValue
            }
        )
    }

    private func unitOptions(_ id: UUID) -> [String] {
        let current = form.ingredientIndex(id).map { RecipeUnitChoices.canonical(form.ingredients[$0].unit) } ?? ""
        if current.isEmpty || RecipeUnitChoices.codes.contains(current) {
            return RecipeUnitChoices.codes
        }
        return RecipeUnitChoices.codes + [current]
    }

    private func unitPicker(_ id: UUID) -> some View {
        Picker("Birim", selection: unitSelection(id)) {
            Text("Birim yok").tag("")
            ForEach(unitOptions(id), id: \.self) { code in
                Text(UnitLabels.turkish(code)).tag(code)
            }
        }
        .pickerStyle(.menu)
        .accessibilityLabel("Birim")
    }

    @ViewBuilder
    private func validatedField<Content: View>(
        _ field: RecipeEditorField,
        bindsFocus: Bool = false,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let invalid = showsFieldErrors && RecipeValidationService.invalidFields(in: form).contains(field)
        VStack(alignment: .leading, spacing: 4) {
            if bindsFocus {
                content()
                    .focused($focusedField, equals: field)
            } else {
                content()
            }
            if invalid {
                Text(RecipeValidationService.message(for: field, in: form))
                    .font(.caption)
                    .foregroundStyle(Theme.error)
            }
        }
        .id(field)
        .padding(invalid ? 6 : 0)
        .background(invalid ? Theme.errorContainer : Color.clear, in: RoundedRectangle(cornerRadius: Theme.radiusSm, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusSm, style: .continuous)
                .strokeBorder(invalid ? Theme.error : Color.clear, lineWidth: 1)
        }
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }
}

private struct EditorRowDrag: Equatable {
    var id: UUID
    var origin: Int
    var translation: CGFloat
    var rowHeight: CGFloat

    func target(count: Int) -> Int {
        let height = max(rowHeight, 1)
        let delta = Int((translation / height).rounded())
        return min(max(0, origin + delta), max(0, count - 1))
    }
}

/// Photo library bytes. The editor stores a local JPEG and does not keep a remote image URL.
private struct EditorImageFile: Transferable {
    var data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            EditorImageFile(data: data)
        }
    }
}
