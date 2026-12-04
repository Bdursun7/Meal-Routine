import SwiftUI
import UIKit

/// Filled and tonal actions from the redesign. Pill matches filter and header buttons.
/// Rounded matches the full-width sheet CTAs (`rounded-xl`, 20pt).
struct MRButtonStyle: ButtonStyle {
    enum Role {
        case primary
        case secondary
        case tertiary
        case destructive
        /// Lowest surface, hairline outline. Secondary actions such as "Adım adım".
        case outline
    }

    enum Shape {
        case pill
        case rounded
    }

    var role: Role
    var shape: Shape = .rounded
    var expands: Bool = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let colors = palette(isPressed: configuration.isPressed)
        configuration.label
            .font(Theme.labelLg)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Theme.gutterLG)
            .frame(maxWidth: expands ? .infinity : nil)
            .frame(minHeight: shape == .pill ? Theme.touchRegular : Theme.touchComfortable)
            .foregroundStyle(colors.foreground)
            .background(colors.background)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                if role == .outline {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Theme.outlineVariant, lineWidth: 1)
                }
            }
            .scaleEffect(configuration.isPressed && isEnabled && !reduceMotion ? 0.98 : 1)
            .animation(Theme.stateChange, value: configuration.isPressed)
    }

    private var cornerRadius: CGFloat {
        shape == .pill ? Theme.radiusPill : Theme.radiusXl
    }

    private func palette(isPressed: Bool) -> (background: Color, foreground: Color) {
        if role == .outline {
            let background: Color
            if !isEnabled {
                background = Theme.surfaceContainerLow
            } else if isPressed {
                background = Theme.surfaceContainer
            } else {
                background = Theme.surfaceContainerLowest
            }
            let foreground = isEnabled ? Theme.onSurface : Theme.onSurfaceVariant
            return (background, foreground)
        }
        let pair: (Color, Color)
        switch role {
        case .primary:
            pair = (Theme.primary, Theme.onPrimary)
        case .secondary:
            pair = (Theme.secondary, Theme.onSecondary)
        case .tertiary:
            pair = (Theme.tertiaryContainer, Theme.onTertiaryContainer)
        case .destructive:
            pair = (Theme.error, Theme.onError)
        case .outline:
            pair = (Theme.surfaceContainerLowest, Theme.onSurface)
        }
        let amount: Double
        if !isEnabled {
            amount = 0.38
        } else if isPressed {
            amount = 0.88
        } else {
            amount = 1
        }
        return (background: pair.0.opacity(amount), foreground: pair.1.opacity(isEnabled ? 1 : 0.85))
    }
}

extension ButtonStyle where Self == MRButtonStyle {
    static func mr(
        _ role: MRButtonStyle.Role,
        shape: MRButtonStyle.Shape = .rounded,
        expands: Bool = false
    ) -> MRButtonStyle {
        MRButtonStyle(role: role, shape: shape, expands: expands)
    }
}

/// A titled settings block: heading plus a borderless card.
struct MRSettingsSection<Content: View>: View {
    var title: String
    var padding: CGFloat
    var content: Content

    init(_ title: String = "", padding: CGFloat = Theme.gutterLG, @ViewBuilder content: () -> Content) {
        self.title = title
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            if !title.isEmpty {
                Text(title)
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                    .padding(.horizontal, 4)
            }
            MRCard(padding: padding) {
                VStack(alignment: .leading, spacing: Theme.gutterSM) {
                    content
                }
            }
        }
    }
}

/// White (or lowest) surface. Recipe cards use the 20pt radius.
struct MRCard<Content: View>: View {
    var padding: CGFloat
    var radius: CGFloat
    var content: Content

    init(padding: CGFloat = Theme.gutterLG, radius: CGFloat = Theme.radiusXl, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.radius = radius
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceContainerLowest)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Tanıdık, Yeni, kiler match, and status pills.
enum MRBadgeTone {
    /// Filled green. "Tanıdık".
    case familiar
    /// Primary container. "Yeni".
    case fresh
    /// Success container. "Kiler eşleşme" and pantry-ready lines.
    case pantryMatch
    /// Outlined status pill, optionally with a live dot. "Berkay + Berra · Taslak", or a shorter count when the home is larger.
    case status
    case warning
    case neutral
}

struct MRBadge: View {
    var title: String
    var tone: MRBadgeTone
    var systemImage: String?
    var showsStatusDot = false

    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 12

    var body: some View {
        HStack(spacing: Theme.gutterXS) {
            if showsStatusDot {
                Circle()
                    .fill(Theme.success)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
            }
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: iconSize, weight: .semibold))
                    .accessibilityHidden(true)
            }
            Text(title)
                .themeText(.labelSm)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .foregroundStyle(foreground)
        .background(background, in: Capsule())
        .overlay {
            if drawsBorder {
                Capsule().strokeBorder(Theme.outlineVariant, lineWidth: 1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }

    private var drawsBorder: Bool {
        tone == .status || tone == .neutral
    }

    private var background: Color {
        switch tone {
        case .familiar: Theme.secondary
        case .fresh: Theme.primaryContainer
        case .pantryMatch: Theme.successContainer
        case .status: Theme.surfaceContainerLowest
        case .warning: Theme.warningContainer
        case .neutral: Theme.surfaceContainer
        }
    }

    private var foreground: Color {
        switch tone {
        case .familiar: Theme.onSecondary
        case .fresh: Theme.onPrimaryContainer
        case .pantryMatch: Theme.onSuccessContainer
        case .status, .neutral: Theme.onSurfaceVariant
        case .warning: Theme.onWarningContainer
        }
    }
}

/// Bordered field on the low surface. Focus uses the primary outline.
/// `focus` and `tag` move the caret when Kaydet finds an invalid field.
struct MRTextField<Focus: Hashable>: View {
    var title: String
    var prompt: String
    @Binding var text: String
    var identifier: String?
    var capitalization: TextInputAutocapitalization
    var autocorrection: Bool
    var keyboard: UIKeyboardType
    var axis: Axis
    var monospaced: Bool
    var focus: FocusState<Focus?>.Binding
    var tag: Focus

    init(
        title: String,
        prompt: String,
        text: Binding<String>,
        identifier: String? = nil,
        capitalization: TextInputAutocapitalization = .sentences,
        autocorrection: Bool = true,
        keyboard: UIKeyboardType = .default,
        axis: Axis = .horizontal,
        monospaced: Bool = false,
        focus: FocusState<Focus?>.Binding,
        tag: Focus
    ) {
        self.title = title
        self.prompt = prompt
        _text = text
        self.identifier = identifier
        self.capitalization = capitalization
        self.autocorrection = autocorrection
        self.keyboard = keyboard
        self.axis = axis
        self.monospaced = monospaced
        self.focus = focus
        self.tag = tag
    }

    private var isFocused: Bool { focus.wrappedValue == tag }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.gutterXS) {
            if !title.isEmpty {
                Text(title)
                    .themeText(.labelSm)
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            TextField(prompt, text: $text, axis: axis)
                .themeText(monospaced ? .monoMd : .bodyMd)
                .foregroundStyle(Theme.onSurface)
                .lineLimit(axis == .vertical ? 2...6 : 1...1)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled(!autocorrection)
                .keyboardType(keyboard)
                .focused(focus, equals: tag)
                .padding(.horizontal, Theme.gutterMD)
                .padding(.vertical, Theme.gutterMD)
                .background(Theme.surfaceContainerLow, in: fieldShape)
                .overlay { fieldBorder }
                .accessibilityLabel(title.isEmpty ? prompt : title)
                .accessibilityIdentifier(identifier ?? (title.isEmpty ? prompt : title))
        }
    }

    private var fieldShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
    }

    private var fieldBorder: some View {
        fieldShape.strokeBorder(
            isFocused ? Theme.primary : Theme.outlineVariant,
            lineWidth: isFocused ? 1.5 : 1
        )
    }
}

/// Search row. Recipe search uses the lowest surface and a 20pt radius.
struct MRSearchField: View {
    var prompt: String
    @Binding var text: String
    var identifier: String?

    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 16

    var body: some View {
        HStack(spacing: Theme.gutterSM) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(Theme.onSurfaceVariant)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .themeText(.bodyMd)
                .foregroundStyle(Theme.onSurface)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isFocused)
                .accessibilityLabel(prompt)
                .accessibilityIdentifier(identifier ?? prompt)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aramayı temizle")
            }
        }
        .padding(.horizontal, Theme.gutterLG)
        .frame(minHeight: Theme.touchRegular)
        .background(Theme.surfaceContainerLowest, in: fieldShape)
        .overlay {
            fieldShape.strokeBorder(
                isFocused ? Theme.primary : Theme.outlineVariant.opacity(0.9),
                lineWidth: isFocused ? 1.5 : 1
            )
        }
    }

    private var fieldShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
    }
}

/// Selectable filter chip, or a removable chip when `isRemovable` is set.
struct MRChip: View {
    var title: String
    var isSelected = false
    var isRemovable = false
    var systemImage: String?
    var hint = "Filtreyi uygular"
    var action: () -> Void

    private var isFilled: Bool { isSelected || isRemovable }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .lineLimit(1)
                if isRemovable {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .accessibilityHidden(true)
                }
            }
            .themeText(.labelSm)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .frame(minHeight: Theme.touchCompact)
            .foregroundStyle(isFilled ? Theme.onPrimary : Theme.onSurfaceVariant)
            .background(isFilled ? Theme.primary : Theme.surfaceContainerLowest)
            .clipShape(Capsule())
            .overlay {
                if !isFilled {
                    Capsule().strokeBorder(Theme.outlineVariant, lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRemovable ? "\(title), kaldır" : title)
        .accessibilityHint(isRemovable ? hint : (isSelected ? "Seçili. \(hint)" : hint))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Pill segments such as `Market (8)` and `Kiler (6)`.
struct MRSegmentedControl<Item: Hashable>: View {
    var items: [Item]
    @Binding var selection: Item
    var accessibilityLabel = "Seçenekler"
    var title: (Item) -> String

    var body: some View {
        HStack(spacing: Theme.gutterXS) {
            ForEach(items, id: \.self) { item in
                segment(item)
            }
        }
        .padding(Theme.gutterXS)
        .background(Theme.surfaceContainer, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
    }

    private func segment(_ item: Item) -> some View {
        let isSelected = item == selection
        return Button {
            withAnimation(Theme.stateChange) {
                selection = item
            }
        } label: {
            Text(title(item))
                .themeText(.labelLg)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: Theme.touchRegular)
                .padding(.horizontal, Theme.gutterSM)
                .foregroundStyle(isSelected ? Theme.onSurface : Theme.onSurfaceVariant)
                .background(isSelected ? Theme.surfaceContainerLowest : Color.clear)
                .clipShape(Capsule())
                .shadow(color: isSelected ? Color.black.opacity(0.06) : .clear, radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title(item))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
