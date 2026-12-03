import SwiftUI
import UIKit

/// Warm terracotta, cream, and sage tokens.
/// Light values follow the moodboard. Dark values are a lifted cream, not pure black.
/// Accent stays the existing terracotta in both modes.
enum Theme {
    /// Existing terracotta, #C4622D. Filled CTA, tab tint, Tonight fill, selected chip.
    static let accent = Color(red: 0.769, green: 0.384, blue: 0.176)
    static let primary = accent
    static let onAccent = Color.white

    /// Text links and text buttons. #A94E1F in light so it clears WCAG AA on cream.
    static let accentText = adaptive(
        light: ui(0xA94E1F),
        dark: ui(0xF0B08A)
    )

    /// Waiting and unsure states. Dark enough to read on cream.
    static let caution = adaptive(
        light: ui(0x8C4E12),
        dark: ui(0xE6C07A)
    )

    /// Success copy. Sage stays for tracks and icons; this is the readable text green.
    static let positiveText = adaptive(
        light: ui(0x2E6B3D),
        dark: ui(0x9DCA9A)
    )

    /// Screen background. #F8F4ED in light.
    static let bgCream = adaptive(
        light: ui(0xF8F4ED),
        dark: ui(0x1C1916)
    )
    static let canvas = bgCream
    static let cream = bgCream

    /// Slightly lighter than the cream canvas. #FFFCF7 in light.
    static let cardSurface = adaptive(
        light: ui(0xFFFCF7),
        dark: ui(0x2A2622)
    )
    static let card = cardSurface

    /// Title and body. #2C2A26 in light. Not pure black.
    static let textCharcoal = adaptive(
        light: ui(0x2C2A26),
        dark: ui(0xF7F3EC)
    )
    static let ink = textCharcoal

    /// Charcoal at 70% in light so secondary copy clears WCAG AA on cream. System secondary in dark.
    static let secondaryText = adaptive(
        light: ui(0x2C2A26, alpha: 0.70),
        dark: .secondaryLabel
    )

    /// Success and progress only. #8FA88A. Not a primary color.
    static let sage = Color(red: 143.0 / 255.0, green: 168.0 / 255.0, blue: 138.0 / 255.0)

    /// Soft lift for cards. Light is black at 10%. Dark is heavier so the edge still reads.
    static let cardShadow = adaptive(
        light: UIColor(white: 0, alpha: 0.10),
        dark: UIColor(white: 0, alpha: 0.42)
    )
    /// Tonight and other magazine cards. Light is black at 14%.
    static let elevatedShadow = adaptive(
        light: UIColor(white: 0, alpha: 0.14),
        dark: UIColor(white: 0, alpha: 0.50)
    )
    static let shadow = cardShadow

    /// Black at the top, clear by the middle. About 35% at the dark end.
    static let scrimTop = LinearGradient(
        colors: [Color.black.opacity(0.35), Color.clear],
        startPoint: .top,
        endPoint: .center
    )
    /// Clear through the photo, darkening to about 35% where a caption sits.
    static let scrimBottom = LinearGradient(
        colors: [Color.clear, Color.black.opacity(0.20), Color.black.opacity(0.55)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let cardRadius: CGFloat = 22
    static let chipRadius: CGFloat = 14
    static let buttonRadius: CGFloat = 16
    static let heroCorner: CGFloat = 24
    static let sheetCorner: CGFloat = 28
    static let screenPadding: CGFloat = 20
    static let cardGap: CGFloat = 16
    static let sectionGap: CGFloat = 28

    private static func ui(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

/// Persisted light, dark, or system appearance. Applied from the app root.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storageKey = "mealroutine.appearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Sistem"
        case .light: "Açık"
        case .dark: "Koyu"
        }
    }

    var preferredScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

private struct MealAppearanceModifier: ViewModifier {
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system

    func body(content: Content) -> some View {
        content.preferredColorScheme(appearance.preferredScheme)
    }
}

extension View {
    func mealDismissKeyboardOnScroll() -> some View {
        scrollDismissesKeyboard(.interactively)
    }

    func mealKeyboardDoneButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Bitti") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .accessibilityLabel("Bitti")
            }
        }
    }

    func mealCardSurface(fill: Color = Theme.cardSurface) -> some View {
        background(fill)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .shadow(color: Theme.cardShadow, radius: 8, y: 3)
    }

    func mealCanvas() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.bgCream.ignoresSafeArea())
    }

    /// Sheets do not always inherit the root color scheme, so presented screens apply it too.
    func mealAppearance() -> some View {
        modifier(MealAppearanceModifier())
    }
}

struct FilterChip: View {
    var title: String
    var isSelected: Bool
    var accessibilityTitle: String?
    var hint: String = "Filtreyi uygular"
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .background(isSelected ? Theme.accent : Theme.cardSurface)
                .foregroundStyle(isSelected ? Theme.onAccent : Theme.textCharcoal)
                .clipShape(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                        .strokeBorder(
                            isSelected ? Color.clear : Theme.textCharcoal.opacity(0.16),
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityTitle ?? title)
        .accessibilityHint(isSelected ? "Seçili. \(hint)" : hint)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Selected ingredient. The × is the remove affordance.
struct RemovableChip: View {
    var title: String
    var hint: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(Theme.accent)
            .foregroundStyle(Theme.onAccent)
            .clipShape(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), kaldır")
        .accessibilityHint(hint)
    }
}

/// Bordered field so a value reads as something you can edit.
struct LabeledTextField: View {
    var title: String
    var prompt: String
    @Binding var text: String
    var identifier: String?
    var capitalization: TextInputAutocapitalization = .words
    var autocorrection: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textCharcoal)
            TextField(prompt, text: $text)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled(!autocorrection)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(Theme.bgCream, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.textCharcoal.opacity(0.22), lineWidth: 1)
                }
                .accessibilityLabel(title)
                .accessibilityIdentifier(identifier ?? title)
        }
    }
}

/// Filled when the draft differs from what is saved. Muted while the draft is unchanged.
struct ProminentSaveButton: View {
    var title: String
    var isDirty: Bool
    var identifier: String?
    var action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!isDirty)
            .accessibilityIdentifier(identifier ?? title)
    }
}

/// Single-row chip scroller. Replaces wrapping `FlowLayout` for compact filter bars.
struct HorizontalChipRow<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: spacing) {
                content()
            }
        }
    }
}

enum InlineSaveNotice: Equatable {
    case success(String)
    case failure(String)

    var isFailure: Bool {
        if case .failure = self { return true }
        return false
    }
}

struct InlineSaveFeedback: View {
    var notice: InlineSaveNotice?

    var body: some View {
        if let notice {
            switch notice {
            case .success(let message):
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.positiveText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(message)
            case .failure(let message):
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(message)
            }
        }
    }
}

/// Search plus a single horizontal row of selected (and optional suggested) ingredient chips.
struct IngredientChipPicker: View {
    @Binding var selectedIds: Set<String>
    var searchPrompt: String = "Malzeme ara"
    var searchIdentifier: String?
    var removeHint: String = "Listeden çıkarır"
    var addHint: String = "Listeye ekler"
    var titleForID: (String) -> String
    var suggested: [IngredientChipSuggestion] = []

    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityHidden(true)
                TextField(searchPrompt, text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier(searchIdentifier ?? "ingredient.search")
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Aramayı temizle")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Theme.bgCream, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.textCharcoal.opacity(0.16), lineWidth: 1)
            }
            if !selectedItems.isEmpty {
                HorizontalChipRow {
                    ForEach(selectedItems) { item in
                        RemovableChip(title: item.title, hint: removeHint) {
                            toggle(item)
                        }
                    }
                }
                .accessibilityIdentifier("ingredient.selected")
            }
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                if !suggested.isEmpty {
                    HorizontalChipRow {
                        ForEach(suggested) { item in
                            FilterChip(
                                title: item.title,
                                isSelected: isSelected(item),
                                hint: isSelected(item) ? removeHint : addHint
                            ) {
                                toggle(item)
                            }
                        }
                    }
                }
            } else {
                let matches = IngredientDictionary.shared.search(trimmed, limit: 8)
                if matches.isEmpty {
                    Text("Eşleşen malzeme yok.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                } else {
                    ForEach(matches) { entry in
                        let item = IngredientChipSuggestion(id: entry.id, title: entry.name, memberIds: [entry.id])
                        Button {
                            toggle(item)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.name)
                                    if !entry.synonyms.isEmpty {
                                        Text(entry.synonyms.prefix(3).joined(separator: ", "))
                                            .font(.caption)
                                            .foregroundStyle(Theme.secondaryText)
                                    }
                                }
                                Spacer()
                                if isSelected(item) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                        }
                        .accessibilityIdentifier("ingredient.match.\(entry.id)")
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var selectedItems: [IngredientChipSuggestion] {
        var items: [IngredientChipSuggestion] = []
        var seen = Set<String>()
        for suggestion in suggested where isSelected(suggestion) {
            if seen.insert(suggestion.id).inserted {
                items.append(suggestion)
            }
        }
        let covered = Set(items.flatMap(\.memberIds))
        for id in selectedIds.sorted() where !covered.contains(id) {
            if seen.insert(id).inserted {
                items.append(IngredientChipSuggestion(id: id, title: titleForID(id), memberIds: [id]))
            }
        }
        return items
    }

    private func isSelected(_ item: IngredientChipSuggestion) -> Bool {
        Set(item.memberIds).isSubset(of: selectedIds)
    }

    private func toggle(_ item: IngredientChipSuggestion) {
        let ids = Set(item.memberIds)
        if ids.isSubset(of: selectedIds) {
            selectedIds.subtract(ids)
        } else {
            selectedIds.formUnion(ids)
        }
    }
}

struct IngredientChipSuggestion: Identifiable, Equatable {
    var id: String
    var title: String
    var memberIds: [String]
}

/// Four-point sage track for cooked and grocery progress. Not a primary control.
struct ThinSageProgress: View {
    var value: Double
    var total: Double
    var height: CGFloat = 4

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, value / total))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.sage.opacity(0.28))
                Capsule()
                    .fill(Theme.sage)
                    .frame(width: max(0, geo.size.width * fraction))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, 14)
            .background(
                isEnabled
                    ? Theme.accent.opacity(configuration.isPressed ? 0.82 : 1)
                    : Theme.textCharcoal.opacity(0.28)
            )
            .foregroundStyle(Theme.onAccent.opacity(isEnabled ? 1 : 0.85))
            .clipShape(RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
    }
}

/// Rounded-square check used on recipe ingredients and market rows.
struct MealCheckBox: View {
    var isChecked: Bool
    var isMixed: Bool = false

    var body: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(isChecked || isMixed ? Theme.accent.opacity(isMixed && !isChecked ? 0.45 : 1) : Color.clear)
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(isChecked || isMixed ? Theme.accent : Theme.secondaryText.opacity(0.85), lineWidth: 1.5)
            }
            .overlay {
                if isChecked {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.onAccent)
                } else if isMixed {
                    Image(systemName: "minus")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.onAccent)
                }
            }
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)
    }
}

/// Illustrated empty state. Symbols stay in SF Symbols; copy stays Turkish.
struct WarmEmptyState: View {
    var title: String
    var message: String
    var symbolName: String
    var accentSymbolName: String?
    var actionTitle: String?
    var action: (() -> Void)?
    var isCompact = false
    @ScaledMetric(relativeTo: .title) private var symbolPoint: CGFloat = 36
    @ScaledMetric(relativeTo: .body) private var accentPoint: CGFloat = 18

    var body: some View {
        VStack(spacing: isCompact ? 10 : 16) {
            ZStack {
                Circle()
                    .fill(Theme.cardSurface)
                    .frame(width: isCompact ? 72 : 132, height: isCompact ? 72 : 132)
                Circle()
                    .fill(Theme.sage.opacity(0.35))
                    .frame(width: isCompact ? 40 : 76, height: isCompact ? 40 : 76)
                    .offset(x: isCompact ? 18 : 30, y: isCompact ? 12 : 20)
                Image(systemName: symbolName)
                    .font(.system(size: isCompact ? symbolPoint * 0.72 : symbolPoint, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                if let accentSymbolName {
                    Image(systemName: accentSymbolName)
                        .font(.system(size: isCompact ? accentPoint * 0.78 : accentPoint, weight: .semibold))
                        .foregroundStyle(Theme.sage)
                        .offset(x: isCompact ? -22 : -34, y: isCompact ? -16 : -26)
                }
            }
            .accessibilityHidden(true)
            Text(title)
                .font(isCompact ? .headline : .title3.weight(.semibold))
                .foregroundStyle(Theme.textCharcoal)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(message)
                .font(isCompact ? .subheadline : .body)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(isCompact ? 8 : 28)
        .frame(
            maxWidth: .infinity,
            maxHeight: isCompact ? Optional<CGFloat>.none : Optional<CGFloat>.some(.infinity)
        )
        .background(isCompact ? Color.clear : Theme.bgCream)
        .accessibilityElement(children: .contain)
    }
}
