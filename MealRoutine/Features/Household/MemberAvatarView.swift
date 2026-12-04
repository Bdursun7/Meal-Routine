import SwiftUI

/// Round member avatar. Shows `photo` when there is one, otherwise the initials.
/// The corner badge says whether tapping edits (pencil, own row) or only views (eye, others).
struct MemberAvatarView: View {
    enum Badge: Equatable {
        case none
        case edit
        case view
    }

    var name: String
    var photo: Image?
    var isOwner = false
    var badge: Badge = .none
    var size: CGFloat = 56
    /// Precomputed label from `MemberInitials`, so two people who share a letter stay distinct.
    var initialsOverride: String? = nil
    /// Index into the household palette. Nil keeps the owner / member colors.
    var colorIndex: Int? = nil

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            face
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay {
                    Circle().strokeBorder(Theme.outlineVariant.opacity(0.6), lineWidth: 1)
                }
            if let symbol = badgeSymbol {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.2, weight: .semibold))
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: size * 0.38, height: size * 0.38)
                    .background(Theme.primary, in: Circle())
                    .overlay {
                        Circle().strokeBorder(Theme.background, lineWidth: 2)
                    }
                    .offset(x: 2, y: 2)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var face: some View {
        if let photo {
            photo
                .resizable()
                .scaledToFill()
        } else {
            Text(initialsOverride ?? Self.initials(name))
                .font(MealFont.sans(size: size * 0.34, relativeTo: .body, weight: .semibold))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(swatch.foreground)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(swatch.background)
        }
    }

    private var swatch: MemberAvatarPalette.Swatch {
        if let colorIndex {
            return MemberAvatarPalette.swatch(at: colorIndex)
        }
        return isOwner
            ? MemberAvatarPalette.Swatch(background: Theme.secondaryContainer, foreground: Theme.onSecondaryContainer)
            : MemberAvatarPalette.Swatch(background: Theme.primaryContainer, foreground: Theme.onPrimaryContainer)
    }

    private var badgeSymbol: String? {
        switch badge {
        case .none: nil
        case .edit: "pencil"
        case .view: "eye"
        }
    }

    static func initials(_ name: String) -> String {
        MemberInitials.labels(for: [name]).first ?? "?"
    }
}

/// Member face that loads a cached photo when `avatarVersion` is greater than zero.
struct HouseholdMemberAvatar: View {
    var accountId: String
    var avatarVersion: Int
    var name: String
    var isOwner = false
    var badge: MemberAvatarView.Badge = .none
    var size: CGFloat = 56
    var initialsOverride: String? = nil
    var colorIndex: Int? = nil

    @State private var library = AvatarLibrary.shared

    var body: some View {
        let resolved = library.profileVersion(accountId: accountId, serverVersion: avatarVersion)
        MemberAvatarView(
            name: name,
            photo: library.cachedImage(accountId: accountId, version: resolved),
            isOwner: isOwner,
            badge: badge,
            size: size,
            initialsOverride: initialsOverride,
            colorIndex: colorIndex
        )
        .task(id: "\(accountId.lowercased())-\(resolved)") {
            await library.ensureLoaded(accountId: accountId, version: resolved)
        }
    }
}

/// Cycles past two people. Index 0 is the green chip, index 1 the terracotta chip, then further tokens.
enum MemberAvatarPalette {
    struct Swatch {
        var background: Color
        var foreground: Color
    }

    static func swatch(at index: Int) -> Swatch {
        let palette = [
            Swatch(background: Theme.secondaryContainer, foreground: Theme.onSecondaryContainer),
            Swatch(background: Theme.primaryContainer, foreground: Theme.onPrimaryContainer),
            Swatch(background: Theme.tertiaryContainer, foreground: Theme.onTertiaryContainer),
            Swatch(background: Theme.successContainer, foreground: Theme.onSuccessContainer),
            Swatch(background: Theme.warningContainer, foreground: Theme.onWarningContainer),
            Swatch(background: Theme.surfaceContainerHigh, foreground: Theme.onSurface),
        ]
        let slot = ((index % palette.count) + palette.count) % palette.count
        return palette[slot]
    }
}
