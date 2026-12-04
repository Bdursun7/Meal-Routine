import SwiftUI

/// One-line reason under a meal or a discovery row.
struct RecommendationReasonView: View {
    var text: String

    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(MealFont.text(.footnote))
                .foregroundStyle(Theme.accent)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct FamiliarityBadgeLabel: View {
    var title: String

    private var tone: MRBadgeTone {
        title == FamiliarityBadge.new.title ? .fresh : .familiar
    }

    var body: some View {
        MRBadge(
            title: title,
            tone: tone,
            systemImage: tone == .familiar ? "heart.fill" : nil
        )
    }
}
