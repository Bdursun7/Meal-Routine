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
            Text(Self.initials(name))
                .font(.system(size: size * 0.34, weight: .semibold, design: .rounded))
                .foregroundStyle(isOwner ? Theme.onSecondaryContainer : Theme.onPrimaryContainer)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isOwner ? Theme.secondaryContainer : Theme.primaryContainer)
        }
    }

    private var badgeSymbol: String? {
        switch badge {
        case .none: nil
        case .edit: "pencil"
        case .view: "eye"
        }
    }

    static func initials(_ name: String) -> String {
        let parts = name.split(whereSeparator: { $0.isWhitespace })
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty { return "?" }
        return String(letters).uppercased(with: Locale(identifier: "tr_TR"))
    }
}
