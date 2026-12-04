import SwiftUI
import UIKit

/// Cream, terracotta, and green tokens from the redesign palette.
/// Light values match the HTML design system. Dark values use that palette,
/// with success and warning darkened or lifted so text still clears WCAG AA.
/// Older names (`accent`, `bgCream`, `card`, …) are aliases of these tokens.
enum Theme {
    static let primary = adaptive(light: ui(0xA84312), dark: ui(0xF4A277))
    static let onPrimary = adaptive(light: ui(0xFFFFFF), dark: ui(0x5C2105))
    static let primaryContainer = adaptive(light: ui(0xF5E4D7), dark: ui(0x8C3B14))
    static let onPrimaryContainer = adaptive(light: ui(0x7A300D), dark: ui(0xFFDBCA))

    static let secondary = adaptive(light: ui(0x37683E), dark: ui(0x9CD1A3))
    static let onSecondary = adaptive(light: ui(0xFFFFFF), dark: ui(0x17381D))
    static let secondaryContainer = adaptive(light: ui(0xE1EFE3), dark: ui(0x2E5835))
    static let onSecondaryContainer = adaptive(light: ui(0x234728), dark: ui(0xD9F2DC))

    static let tertiary = adaptive(light: ui(0x8B383E), dark: ui(0xFFB3B5))
    static let onTertiary = adaptive(light: ui(0xFFFFFF), dark: ui(0x5D151E))
    static let tertiaryContainer = adaptive(light: ui(0xFFDADA), dark: ui(0xA94F55))
    static let onTertiaryContainer = adaptive(light: ui(0x5D151E), dark: ui(0xFFE8E7))

    static let error = adaptive(light: ui(0xBA1A1A), dark: ui(0xFFB4AB))
    static let onError = adaptive(light: ui(0xFFFFFF), dark: ui(0x690005))
    static let errorContainer = adaptive(light: ui(0xFFDAD6), dark: ui(0x93000A))
    static let onErrorContainer = adaptive(light: ui(0x93000A), dark: ui(0xFFDAD6))

    /// Dark success is lifted to #8FCB9A so it stays AA on #181411. The HTML file only specifies the light green.
    static let success = adaptive(light: ui(0x2E6642), dark: ui(0x8FCB9A))
    static let onSuccess = adaptive(light: ui(0xFFFFFF), dark: ui(0x0C2E16))
    static let successContainer = adaptive(light: ui(0xE0F0E5), dark: ui(0x1E4630))
    static let onSuccessContainer = adaptive(light: ui(0x1E462B), dark: ui(0xD4F5DE))

    /// Dark warning is lifted to #F6C07A. #B45309 on #181411 is below AA for body text.
    static let warning = adaptive(light: ui(0xB45309), dark: ui(0xF6C07A))
    static let onWarning = adaptive(light: ui(0xFFFFFF), dark: ui(0x4A2500))
    static let warningContainer = adaptive(light: ui(0xFEF3C7), dark: ui(0x5C3A10))
    static let onWarningContainer = adaptive(light: ui(0x78350F), dark: ui(0xFEF3C7))

    static let background = adaptive(light: ui(0xFAF6F0), dark: ui(0x181411))
    static let onBackground = adaptive(light: ui(0x1F1A17), dark: ui(0xEFE7DC))
    static let surface = background
    static let surfaceDim = adaptive(light: ui(0xEBE3D8), dark: ui(0x120F0D))
    static let surfaceBright = adaptive(light: ui(0xFFFDF9), dark: ui(0x352E29))
    static let surfaceContainerLowest = adaptive(light: ui(0xFFFFFF), dark: ui(0x100D0B))
    static let surfaceContainerLow = adaptive(light: ui(0xF5EFE6), dark: ui(0x201B18))
    static let surfaceContainer = adaptive(light: ui(0xEFE7DC), dark: ui(0x26201C))
    static let surfaceContainerHigh = adaptive(light: ui(0xE8DFD3), dark: ui(0x302924))
    static let surfaceContainerHighest = adaptive(light: ui(0xE0D6C8), dark: ui(0x3B332D))
    static let onSurface = adaptive(light: ui(0x1F1A17), dark: ui(0xEFE7DC))
    static let surfaceVariant = adaptive(light: ui(0xEFE7DC), dark: ui(0x3B332D))
    static let onSurfaceVariant = adaptive(light: ui(0x6B5E54), dark: ui(0xC7B8AC))
    static let outline = adaptive(light: ui(0x8A7B70), dark: ui(0x96877B))
    static let outlineVariant = adaptive(light: ui(0xE3D9CD), dark: ui(0x473D36))
    static let inverseSurface = adaptive(light: ui(0x2C2420), dark: ui(0xEFE7DC))
    static let inverseOnSurface = adaptive(light: ui(0xFAF6F0), dark: ui(0x26201C))
    static let inversePrimary = adaptive(light: ui(0xF4A277), dark: ui(0xC25621))

    /// Filled CTA, tab tint, selected chip. Follows `primary`.
    static let accent = primary
    static let onAccent = onPrimary
    /// Text links and text buttons. `primary` already clears AA on the cream background.
    static let accentText = primary
    /// Waiting and unsure states.
    static let caution = warning
    /// Success copy.
    static let positiveText = success

    /// Screen background.
    static let bgCream = background
    static let canvas = background
    static let cream = background

    /// Cards sit on the lowest surface, white in light mode.
    static let cardSurface = surfaceContainerLowest
    static let card = cardSurface

    /// Title and body.
    static let textCharcoal = onSurface
    static let ink = onSurface

    /// Secondary copy. #6B5E54 on cream and #C7B8AC on #181411 both clear AA.
    static let secondaryText = onSurfaceVariant

    /// Progress and success tracks. Follows `secondary`.
    static let sage = secondary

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

    /// Existing screen metrics. Later screen PRs adopt the scale below; these stay so current layouts do not reflow.
    static let cardRadius: CGFloat = 22
    static let chipRadius: CGFloat = 14
    static let buttonRadius: CGFloat = 16
    static let heroCorner: CGFloat = 24
    static let sheetCorner: CGFloat = 28
    static let screenPadding: CGFloat = 20
    static let cardGap: CGFloat = 12
    static let sectionGap: CGFloat = 20

    /// Redesign radii. `radiusDefault` is the HTML default (12). Pill is a full capsule corner.
    static let radiusSm: CGFloat = 8
    static let radiusDefault: CGFloat = 12
    static let radiusMd: CGFloat = 14
    static let radiusLg: CGFloat = 16
    static let radiusXl: CGFloat = 20
    static let radiusPill: CGFloat = 9999

    static let gutterXS: CGFloat = 4
    static let gutterSM: CGFloat = 8
    static let gutterMD: CGFloat = 12
    static let gutterLG: CGFloat = 16
    static let gutterXL: CGFloat = 16
    static let sectionSpacing: CGFloat = 24
    static let pageMargin: CGFloat = 16

    static let touchCompact: CGFloat = 36
    static let touchRegular: CGFloat = 40
    static let touchComfortable: CGFloat = 44

    /// State change 100ms ease-out, surface enter 220ms, surface exit 150ms.
    static let stateChangeDuration: Double = 0.10
    static let surfaceEnterDuration: Double = 0.22
    static let surfaceExitDuration: Double = 0.15
    static let stateChange = Animation.easeOut(duration: stateChangeDuration)
    static let surfaceEnter = Animation.timingCurve(0.2, 0, 0, 1, duration: surfaceEnterDuration)
    static let surfaceExit = Animation.timingCurve(0.3, 0, 1, 1, duration: surfaceExitDuration)

    static var displayLg: Font { ThemeTextRole.displayLg.font }
    static var displayLgMobile: Font { ThemeTextRole.displayLgMobile.font }
    static var headlineLg: Font { ThemeTextRole.headlineLg.font }
    static var headlineMd: Font { ThemeTextRole.headlineMd.font }
    static var titleMd: Font { ThemeTextRole.titleMd.font }
    static var bodyMd: Font { ThemeTextRole.bodyMd.font }
    static var bodySm: Font { ThemeTextRole.bodySm.font }
    static var labelLg: Font { ThemeTextRole.labelLg.font }
    static var labelSm: Font { ThemeTextRole.labelSm.font }
    static var monoMd: Font { ThemeTextRole.monoMd.font }
    static var monoSm: Font { ThemeTextRole.monoSm.font }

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

    /// Page titles share the toolbar's point size and Plus Jakarta Sans.
    static func installNavigationChrome() {
        let titleFont = UIFont(name: MealFont.jakartaSemibold, size: 22)
            ?? .systemFont(ofSize: 22, weight: .semibold)
        let titleColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? Self.ui(0xEFE7DC) : Self.ui(0x1F1A17)
        }
        let bar = UIColor { traits in
            traits.userInterfaceStyle == .dark ? Self.ui(0x181411) : Self.ui(0xFAF6F0)
        }
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = bar
        appearance.shadowColor = .clear
        appearance.titleTextAttributes = [.font: titleFont, .foregroundColor: titleColor]
        let navigationBar = UINavigationBar.appearance()
        navigationBar.standardAppearance = appearance
        navigationBar.scrollEdgeAppearance = appearance
        navigationBar.compactAppearance = appearance
        navigationBar.tintColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? Self.ui(0xF4A277) : Self.ui(0xA84312)
        }
    }
}

/// Type scale from the redesign. Sizes are points; line height is the target leading.
/// `font` scales with Dynamic Type. `.themeText` also scales the extra leading.
enum ThemeTextRole {
    case displayLg
    case displayLgMobile
    case headlineLg
    case headlineMd
    case titleMd
    case bodyMd
    case bodySm
    case labelLg
    case labelSm
    case monoMd
    case monoSm

    var size: CGFloat {
        switch self {
        case .displayLg: 36
        case .displayLgMobile: 28
        case .headlineLg: 24
        case .headlineMd: 20
        case .titleMd: 16
        case .bodyMd, .labelLg: 14
        case .bodySm, .monoMd: 13
        case .labelSm, .monoSm: 12
        }
    }

    var lineHeight: CGFloat {
        switch self {
        case .displayLg: 42
        case .displayLgMobile: 34
        case .headlineLg: 30
        case .headlineMd: 26
        case .titleMd: 22
        case .bodyMd: 20
        case .bodySm, .monoMd: 18
        case .labelLg: 18
        case .labelSm, .monoSm: 16
        }
    }

    var tracking: CGFloat {
        switch self {
        case .displayLg: -0.5
        case .displayLgMobile: -0.4
        case .headlineLg: -0.25
        case .headlineMd: -0.2
        case .labelLg: 0.1
        case .labelSm, .monoSm: 0.2
        case .titleMd, .bodyMd, .bodySm, .monoMd: 0
        }
    }

    var textStyle: Font.TextStyle {
        switch self {
        case .displayLg: .largeTitle
        case .displayLgMobile: .title
        case .headlineLg: .title2
        case .headlineMd: .title3
        case .titleMd: .headline
        case .bodyMd, .labelLg: .subheadline
        case .bodySm, .monoMd: .footnote
        case .labelSm, .monoSm: .caption
        }
    }

    var font: Font {
        switch self {
        case .displayLg, .displayLgMobile, .headlineLg, .headlineMd, .titleMd, .labelLg, .labelSm:
            MealFont.sans(size: size, relativeTo: textStyle, weight: .semibold)
        case .bodyMd, .bodySm:
            MealFont.sans(size: size, relativeTo: textStyle, weight: .regular)
        case .monoMd, .monoSm:
            MealFont.sans(size: size, relativeTo: textStyle, weight: .medium)
        }
    }

    /// Extra points above the font size. SwiftUI adds this on top of the font's own leading.
    var extraLeading: CGFloat { max(0, lineHeight - size) }
}

private struct ThemeTextModifier: ViewModifier {
    var role: ThemeTextRole
    @ScaledMetric private var extraLeading: CGFloat

    init(role: ThemeTextRole) {
        self.role = role
        _extraLeading = ScaledMetric(wrappedValue: role.extraLeading, relativeTo: role.textStyle)
    }

    func body(content: Content) -> some View {
        content
            .font(role.font)
            .lineSpacing(extraLeading)
            .tracking(role.tracking)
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

    /// Title on the leading edge of the bar, on the same row as trailing buttons.
    /// `navigationTitle` stays so UI tests can still find the bar by name.
    func mrLeadingTitle(_ title: String) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarRole(.editor)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .onAppear { Theme.installNavigationChrome() }
    }

    /// Sheets do not always inherit the root color scheme, so presented screens apply it too.
    func mealAppearance() -> some View {
        modifier(MealAppearanceModifier())
    }

    /// Applies a redesign text style, including Dynamic Type and the target line spacing.
    func themeText(_ role: ThemeTextRole) -> some View {
        modifier(ThemeTextModifier(role: role))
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
                .font(MealFont.text(.subheadline, weight: .semibold))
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
                    .font(.system(.caption, weight: .bold))
                    .accessibilityHidden(true)
            }
            .font(MealFont.text(.subheadline, weight: .semibold))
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
                .font(MealFont.text(.subheadline, weight: .semibold))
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
    var spacing: CGFloat
    var content: Content

    init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: spacing) {
                content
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
                    .font(MealFont.text(.footnote))
                    .foregroundStyle(Theme.positiveText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(message)
            case .failure(let message):
                Text(message)
                    .font(MealFont.text(.footnote))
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
                        .font(MealFont.text(.footnote))
                        .foregroundStyle(Theme.secondaryText)
                } else {
                    // A plain Button inside Form/List fires every row in the section.
                    // One tap then inserted the whole suggestion list and the list
                    // crashed with an index-out-of-range while it rebuilt.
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
                                            .font(MealFont.text(.caption))
                                            .foregroundStyle(Theme.secondaryText)
                                    }
                                }
                                Spacer()
                                if isSelected(item) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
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
        selectedIds = IngredientChipSelection.toggled(selectedIds, memberIds: item.memberIds)
    }
}

/// One suggestion changes only its own ids. The row action must not walk the list.
enum IngredientChipSelection {
    static func toggled(_ selected: Set<String>, memberIds: [String]) -> Set<String> {
        var next = selected
        let ids = Set(memberIds)
        if ids.isSubset(of: next) {
            next.subtract(ids)
        } else {
            next.formUnion(ids)
        }
        return next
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
            .font(MealFont.text(.headline))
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
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                } else if isMixed {
                    Image(systemName: "minus")
                        .font(.system(.caption, weight: .bold))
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
