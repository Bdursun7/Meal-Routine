import SwiftData
import SwiftUI
import UIKit

struct NotificationsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var pantryItems: [PantryItem]
    @State private var sync = NotificationSync.shared
    @State private var pantryPreferences = PantryNotificationPreferenceStore.load()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterXL) {
                if sync.permissionDenied {
                    permissionBanner
                }
                generalCard
                pantryCard
                householdCard
                if !sync.message.isEmpty {
                    Text(sync.message)
                        .themeText(.bodySm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Theme.pageMargin)
            .padding(.bottom, Theme.sectionSpacing)
        }
        .background(Theme.background.ignoresSafeArea())
        .mealDismissKeyboardOnScroll()
        .navigationTitle("Bildirimler & SKT")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Bildirimler & SKT")
                    .themeText(.headlineMd)
                    .foregroundStyle(Theme.onSurface)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .task {
            await sync.load()
            await sync.refreshPermission()
            pantryPreferences = PantryNotificationPreferenceStore.load()
        }
    }

    private var permissionBanner: some View {
        MRCard {
            VStack(alignment: .leading, spacing: Theme.gutterMD) {
                Text("Bildirim izni kapalı")
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Text("Evdekiler ve ev halkı hatırlatması gönderilmez. İzni telefondan açabilirsin.")
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Ayarları aç") {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    UIApplication.shared.open(url)
                }
                .buttonStyle(.mr(.primary, expands: true))
                .accessibilityIdentifier("notifications.openSettings")
            }
        }
    }

    private var generalCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Genel")
            MRCard {
                toggleRow(
                    title: "Bildirimler",
                    subtitle: "Kapalıyken ev halkı bildirimleri gitmez.",
                    isOn: toggle(\.masterEnabled, requestPermission: true),
                    identifier: "notifications.master"
                )
            }
        }
    }

    private var pantryCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Kiler ve son kullanma tarihi", subtitle: "Yalnızca tarih girdiğin satırlar hatırlatılır.")
            MRCard(padding: 0) {
                VStack(spacing: 0) {
                    toggleRow(
                        title: PantryCopy.dateReminderToggle,
                        subtitle: PantryCopy.dateReminderFooter,
                        isOn: pantryToggle(\.dateReminderEnabled),
                        identifier: "notifications.expiry"
                    )
                    divider
                    toggleRow(
                        title: PantryCopy.lowStockToggle,
                        subtitle: "Minimumun altına ilk inince bir kez uyarır.",
                        isOn: pantryToggle(\.lowStockNotificationsEnabled),
                        identifier: "notifications.lowStock"
                    )
                    divider
                    toggleRow(
                        title: PantryCopy.dateReminderScheduleToggle,
                        subtitle: "Tavsiye edilen tarih için 2 gün önce, son tüketim için 1 gün önce.",
                        isOn: scheduleBinding,
                        identifier: "notifications.expirySchedule"
                    )
                    .disabled(!pantryPreferences.dateReminderEnabled)
                    divider
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Hatırlatma saati")
                                .themeText(.titleMd)
                                .foregroundStyle(Theme.onSurface)
                            Text("Cihazının saat diliminde")
                                .themeText(.bodySm)
                                .foregroundStyle(Theme.onSurfaceVariant)
                        }
                        Spacer(minLength: 8)
                        DatePicker(
                            "Hatırlatma saati",
                            selection: reminderBinding,
                            displayedComponents: .hourAndMinute
                        )
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .accessibilityIdentifier("notifications.reminderTime")
                    }
                    .padding(Theme.gutterLG)
                }
            }
        }
    }

    private var householdCard: some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            sectionTitle("Ev halkı", subtitle: "Bu ayarlar hesaba yazılır. Giriş yoksa bu telefonda durur.")
            MRCard(padding: 0) {
                VStack(spacing: 0) {
                    toggleRow(
                        title: "Davet",
                        subtitle: "Eve davet geldiğinde",
                        isOn: toggle(\.invitesEnabled),
                        identifier: "notifications.invites"
                    )
                    divider
                    toggleRow(
                        title: "Haftalık plan",
                        subtitle: "Ortak hafta kurulduğunda",
                        isOn: toggle(\.weeklyPlanEnabled),
                        identifier: "notifications.weeklyPlan"
                    )
                    divider
                    toggleRow(
                        title: "Bu hafta olmaz",
                        subtitle: "Bir akşam bu hafta olmaz dendiğinde",
                        isOn: toggle(\.mealVetoEnabled),
                        identifier: "notifications.veto"
                    )
                    divider
                    toggleRow(
                        title: "Yemek değişikliği",
                        subtitle: "Ortak planda yemek değişince",
                        isOn: toggle(\.mealReplacementEnabled),
                        identifier: "notifications.replacement"
                    )
                    divider
                    toggleRow(
                        title: "Plan kesinleşti",
                        subtitle: "Hafta hazır sayıldığında",
                        isOn: toggle(\.planFinalizedEnabled),
                        identifier: "notifications.finalized"
                    )
                }
            }
        }
    }

    private var divider: some View {
        Divider().overlay(Theme.outlineVariant.opacity(0.5))
    }

    private var reminderBinding: Binding<Date> {
        Binding(
            get: {
                var parts = DateComponents()
                parts.hour = pantryPreferences.reminderHour
                parts.minute = pantryPreferences.reminderMinute
                return Calendar.current.date(from: parts) ?? Date()
            },
            set: { newValue in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                let hour = min(max(parts.hour ?? PantryDateReminders.fireHour, 0), 23)
                let minute = min(max(parts.minute ?? PantryDateReminders.fireMinute, 0), 59)
                guard hour != pantryPreferences.reminderHour || minute != pantryPreferences.reminderMinute else { return }
                pantryPreferences.reminderHour = hour
                pantryPreferences.reminderMinute = minute
                PantryNotificationPreferenceStore.save(pantryPreferences)
                rescheduleReminders()
            }
        )
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>, identifier: String) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .themeText(.titleMd)
                    .foregroundStyle(Theme.onSurface)
                Text(subtitle)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.primary)
        .padding(Theme.gutterLG)
        .accessibilityIdentifier(identifier)
    }

    private func sectionTitle(_ title: String, subtitle: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
            if let subtitle {
                Text(subtitle)
                    .themeText(.bodySm)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 4)
    }

    private func toggle(
        _ keyPath: WritableKeyPath<NotificationPreferences, Bool>,
        requestPermission: Bool = false
    ) -> Binding<Bool> {
        Binding(
            get: { sync.preferences[keyPath: keyPath] },
            set: { value in
                var next = sync.preferences
                next[keyPath: keyPath] = value
                Task { await sync.save(next, requestPermission: requestPermission && value) }
            }
        )
    }

    private func pantryToggle(_ keyPath: WritableKeyPath<PantryNotificationPreferences, Bool>) -> Binding<Bool> {
        Binding(
            get: { pantryPreferences[keyPath: keyPath] },
            set: { value in
                pantryPreferences[keyPath: keyPath] = value
                PantryNotificationPreferenceStore.save(pantryPreferences)
                if value { PantryLocalNotifications.requestAccess() }
                rescheduleReminders()
            }
        )
    }

    private var scheduleBinding: Binding<Bool> {
        Binding(
            get: { pantryPreferences.dateReminderSchedule.enabled },
            set: { value in
                pantryPreferences.dateReminderSchedule.enabled = value
                PantryNotificationPreferenceStore.save(pantryPreferences)
                if value { PantryLocalNotifications.requestAccess() }
                rescheduleReminders()
            }
        )
    }

    private func rescheduleReminders() {
        for item in pantryItems {
            PantryStockSideEffects.refreshReminders(for: item, preferences: pantryPreferences)
        }
    }
}
