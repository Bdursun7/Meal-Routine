import SwiftUI

struct MealPatternCard: View {
    var pattern: MealPattern
    var onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(pattern.message)
                .themeText(.bodyMd)
                .foregroundStyle(Theme.onSurface)
                .fixedSize(horizontal: false, vertical: true)
            Button("Bunu gizle", action: onDismiss)
                .themeText(.labelSm)
                .foregroundStyle(Theme.primary)
                .accessibilityHint("Bu alışkanlığı gizler")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .mealCardSurface()
    }
}
