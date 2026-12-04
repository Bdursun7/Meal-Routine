import SwiftData
import SwiftUI

struct LocalMigrationView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var migration = LocalMigrationCenter.shared

    var body: some View {
        ScrollView {
            MRSettingsSection(padding: Theme.gutterLG) {
                if migration.record.phase == .uploading || migration.record.phase == .verifying {
                    HStack {
                        ProgressView()
                        Text(migration.record.headline)
                            .themeText(.bodyMd)
                    }
                } else {
                    Text(migration.record.headline)
                        .themeText(.bodyMd)
                }
                Text("Tarif: \(migration.record.recipes)")
                    .themeText(.bodyMd)
                Text("Yemek hafızası: \(migration.record.memories)")
                    .themeText(.bodyMd)
                Text("Geçmiş: \(migration.record.history)")
                    .themeText(.bodyMd)
                    .accessibilityIdentifier("migration.counts")
                if migration.record.phase == .failed {
                    Button("Yeniden dene") {
                        Task { await migration.runIfNeeded(in: modelContext) }
                    }
                    .buttonStyle(.mr(.primary, expands: true))
                    .accessibilityIdentifier("migration.retry")
                }
                if migration.record.phase == .done {
                    Text("Telefondaki tarifler ve hafıza silinmedi.")
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .padding(Theme.pageMargin)
            .accessibilityIdentifier("migration.progress")
        }
        .background(Theme.background)
        .mrLeadingTitle("Aktarım")
        .task {
            await migration.runIfNeeded(in: modelContext)
        }
    }
}
