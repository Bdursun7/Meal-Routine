import AudioToolbox
import SwiftUI
import UIKit
import UserNotifications

/// One cook step. `id` is the position in the recipe, not the stored sort index.
struct CookingModeStep: Identifiable, Equatable, Sendable {
    var id: Int
    var text: String
    var minutes: Int?
}

/// A scaled ingredient line shown in cooking mode.
struct CookingModeIngredient: Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var amount: String

    var mention: CookingIngredientMention {
        CookingIngredientMention(name: name, amount: amount)
    }
}

/// Full-screen, one-step cooking. The screen stays awake until this view goes away.
struct CookingModeView: View {
    var title: String
    var steps: [CookingModeStep]
    var ingredients: [CookingModeIngredient]
    /// Last step only. The parent dismisses this cover, then runs the cook rating flow.
    var onFinished: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var showsIngredients = false
    @State private var timerSeconds = 0
    @State private var selectedSeconds = 0
    @State private var timerRunning = false
    @State private var timerEnd: Date?
    @State private var runToken = 0
    @State private var didCompleteHaptic = false

    private var step: CookingModeStep? {
        steps.indices.contains(index) ? steps[index] : nil
    }

    private var isLast: Bool { index >= steps.count - 1 }

    private var displayedSeconds: Int {
        if timerRunning, let timerEnd {
            return max(0, Int(timerEnd.timeIntervalSinceNow.rounded(.up)))
        }
        return max(0, timerSeconds)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if steps.isEmpty {
                ContentUnavailableView(
                    "Adım yok",
                    systemImage: "list.number",
                    description: Text("Bu tarifte pişirme adımı yok.")
                )
            } else {
                stepWorkspace
                    .gesture(stepSwipe)
                timerCard
                    .padding(.horizontal, Theme.pageMargin)
                    .padding(.bottom, Theme.gutterMD)
                footer
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            loadTimer(for: 0, animated: false)
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            timerRunning = false
            timerEnd = nil
            CookingTimerAlert.cancel()
        }
        .onChange(of: index) { _, newIndex in
            loadTimer(for: newIndex, animated: true)
        }
        .onChange(of: showsIngredients) { _, isShown in
            if !isShown {
                UIApplication.shared.isIdleTimerDisabled = true
            }
        }
        .task(id: runToken) {
            await runTimer()
        }
        .sheet(isPresented: $showsIngredients) {
            ingredientSheet
                .mealAppearance()
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.background)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.gutterMD) {
            HStack(spacing: Theme.gutterSM) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .frame(width: 40, height: 40)
                        .background(Theme.surfaceContainerLowest, in: Circle())
                        .overlay { Circle().strokeBorder(Theme.outlineVariant, lineWidth: 1) }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pişirme modundan çık")
                VStack(spacing: 0) {
                    Text("Pişirme modu")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.primary)
                    Text(title)
                        .themeText(.titleMd)
                        .foregroundStyle(Theme.onSurface)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                Text(steps.isEmpty ? "Adım 0 / 0" : "Adım \(index + 1) / \(steps.count)")
                    .themeText(.monoSm)
                    .foregroundStyle(Theme.onPrimaryContainer)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.primaryContainer, in: Capsule())
                    .accessibilityLabel(steps.isEmpty ? "Adım yok" : "Adım \(index + 1) / \(steps.count)")
            }
            progressBar
        }
        .padding(.horizontal, Theme.pageMargin)
        .padding(.top, Theme.gutterMD)
        .padding(.bottom, Theme.gutterMD)
        .background(Theme.background.opacity(0.95))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.outlineVariant.opacity(0.6))
                .frame(height: 1)
        }
    }

    private var progressBar: some View {
        HStack(spacing: 6) {
            ForEach(steps) { item in
                Button {
                    guard item.id != index else { return }
                    move(to: item.id)
                } label: {
                    Capsule()
                        .fill(item.id <= index ? Theme.primary : Theme.surfaceContainer)
                        .frame(height: 6)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Adım \(item.id + 1)")
                .accessibilityAddTraits(item.id == index ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Adım ilerlemesi")
    }

    private var stepWorkspace: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gutterLG) {
                if let step {
                    stepCard(step)
                }
            }
            .padding(.horizontal, Theme.pageMargin)
            .padding(.vertical, Theme.gutterXL)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func stepCard(_ step: CookingModeStep) -> some View {
        let mentioned = CookingStepMentions.mentioned(
            in: step.text,
            ingredients: ingredients.map(\.mention)
        )
        return MRCard(padding: 20) {
            VStack(alignment: .leading, spacing: Theme.gutterLG) {
                HStack(alignment: .center) {
                    Text("Adım \(index + 1)")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onPrimaryContainer)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.primaryContainer, in: Capsule())
                    Spacer(minLength: 8)
                    Label("Ekran açık", systemImage: "lock.iphone")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                        .accessibilityLabel("Ekran açık kalır")
                }
                Text(step.text)
                    .themeText(.headlineLg)
                    .foregroundStyle(Theme.onSurface)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if !mentioned.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.gutterSM) {
                        Text("Bu adımda gerekenler")
                            .themeText(.labelSm)
                            .foregroundStyle(Theme.onSurfaceVariant)
                        FlowLayout(spacing: 8) {
                            ForEach(Array(mentioned.enumerated()), id: \.offset) { _, item in
                                Text(chipText(item))
                                    .themeText(.monoSm)
                                    .foregroundStyle(Theme.onSurface)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Theme.surfaceContainerLow, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                            }
                        }
                    }
                    .padding(.top, Theme.gutterSM)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(Theme.outlineVariant.opacity(0.5))
                            .frame(height: 1)
                    }
                }
                Button {
                    showsIngredients = true
                } label: {
                    Label("Malzemeler", systemImage: "list.bullet")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.mr(.outline, expands: true))
                .accessibilityHint("Ölçeklenmiş malzeme listesini açar")
            }
        }
    }

    private func chipText(_ item: CookingIngredientMention) -> String {
        if item.amount.isEmpty { return item.name }
        return "\(item.amount) \(item.name)"
    }

    private var timerCard: some View {
        let choices = step.map(timerChoices) ?? []
        return VStack(alignment: .leading, spacing: Theme.gutterMD) {
            if !choices.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(choices.enumerated()), id: \.offset) { _, duration in
                            Button {
                                arm(duration)
                            } label: {
                                Text(duration.chipTitle)
                                    .themeText(.monoSm)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .foregroundStyle(selectedSeconds == duration.seconds ? Theme.onPrimary : Theme.onPrimaryContainer)
                                    .background(
                                        selectedSeconds == duration.seconds ? Theme.primary : Theme.primaryContainer,
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Zamanlayıcı \(duration.chipTitle)")
                            .accessibilityHint("Bu süreyi başlatır")
                        }
                    }
                }
            }
            HStack(alignment: .center, spacing: Theme.gutterMD) {
                Image(systemName: "timer")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 44, height: 44)
                    .background(Theme.primaryContainer, in: RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayedSeconds == 0 && selectedSeconds > 0 && !timerRunning ? "Süre doldu" : "Zamanlayıcı")
                        .themeText(.labelSm)
                        .foregroundStyle(Theme.onSurfaceVariant)
                    Text(clock(displayedSeconds))
                        .font(MealFont.mono(size: 28, relativeTo: .title, weight: .medium))
                        .foregroundStyle(Theme.onSurface)
                        .accessibilityLabel(timerAccessibility)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 8) {
                    HStack(spacing: 8) {
                        Button("+1 dk", action: addMinute)
                            .buttonStyle(.mr(.outline, shape: .pill))
                            .accessibilityLabel("Bir dakika ekle")
                        Button(timerRunning ? "Duraklat" : "Başlat", action: toggleTimer)
                            .buttonStyle(.mr(.primary, shape: .pill))
                            .disabled(displayedSeconds == 0 && !timerRunning)
                            .accessibilityIdentifier(timerRunning ? "cooking.timer.pause" : "cooking.timer.start")
                    }
                    Button("Sıfırla", action: resetTimer)
                        .buttonStyle(.mr(.outline, shape: .pill))
                        .accessibilityIdentifier("cooking.timer.reset")
                }
            }
        }
        .padding(Theme.gutterLG)
        .background(Theme.surfaceContainerLow, in: RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusXl, style: .continuous)
                .strokeBorder(Theme.outlineVariant.opacity(0.8), lineWidth: 1)
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button(action: goBack) {
                Label("Önceki", systemImage: "chevron.left")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.mr(.outline, expands: true))
            .disabled(index == 0)
            Button(action: goForward) {
                HStack(spacing: 6) {
                    Text(isLast ? "Pişirdim ve bitir" : "Sonraki adım")
                    Image(systemName: isLast ? "checkmark.circle" : "chevron.right")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.mr(.primary, expands: true))
            .accessibilityIdentifier(isLast ? "cooking.finish" : "cooking.next")
        }
        .padding(.horizontal, Theme.pageMargin)
        .padding(.top, Theme.gutterMD)
        .padding(.bottom, Theme.gutterLG)
        .background(Theme.background.opacity(0.95))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.outlineVariant.opacity(0.6))
                .frame(height: 1)
        }
    }

    private var ingredientSheet: some View {
        let mentioned = step.map { current in
            CookingStepMentions.mentioned(in: current.text, ingredients: ingredients.map(\.mention))
        } ?? []
        let mentionedNames = Set(mentioned.map(\.name))
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gutterLG) {
                    if !mentioned.isEmpty {
                        ingredientGroup(title: "Bu adımda", rows: ingredients.filter { mentionedNames.contains($0.name) })
                    }
                    ingredientGroup(title: "Tüm malzemeler", rows: ingredients)
                }
                .padding(Theme.pageMargin)
            }
            .background(Theme.background)
            .mrLeadingTitle("Malzemeler")
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { showsIngredients = false }
                        .font(MealFont.sans(size: 17, relativeTo: .body, weight: .semibold))
                }
            }
        }
    }

    private func ingredientGroup(title: String, rows: [CookingModeIngredient]) -> some View {
        VStack(alignment: .leading, spacing: Theme.gutterSM) {
            Text(title)
                .themeText(.titleMd)
                .foregroundStyle(Theme.onSurface)
            MRCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.name)
                                .themeText(.bodyMd)
                                .foregroundStyle(Theme.onSurface)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(row.amount)
                                .themeText(.monoMd)
                                .foregroundStyle(Theme.onSurfaceVariant)
                        }
                        .padding(.horizontal, Theme.gutterLG)
                        .padding(.vertical, Theme.gutterMD)
                        .overlay(alignment: .bottom) {
                            if row.id != rows.last?.id {
                                Rectangle()
                                    .fill(Theme.outlineVariant.opacity(0.5))
                                    .frame(height: 1)
                                    .padding(.leading, Theme.gutterLG)
                            }
                        }
                    }
                }
            }
        }
    }

    private var stepSwipe: some Gesture {
        DragGesture(minimumDistance: 48)
            .onEnded { value in
                let horizontal = value.translation.width
                guard abs(horizontal) > abs(value.translation.height) else { return }
                if horizontal <= -48 {
                    guard !isLast else { return }
                    move(to: index + 1)
                } else if horizontal >= 48 {
                    goBack()
                }
            }
    }

    private func move(to newIndex: Int) {
        guard steps.indices.contains(newIndex), newIndex != index else { return }
        if reduceMotion {
            index = newIndex
        } else {
            withAnimation(Theme.surfaceEnter) { index = newIndex }
        }
    }

    private func goBack() {
        guard index > 0 else { return }
        move(to: index - 1)
    }

    private func goForward() {
        if isLast {
            onFinished()
            dismiss()
        } else {
            move(to: index + 1)
        }
    }

    private func timerChoices(for step: CookingModeStep) -> [StepDuration] {
        var found = StepDurationParser.durations(in: step.text)
        if let minutes = step.minutes, minutes > 0, !found.contains(where: { $0.seconds == minutes * 60 }) {
            found.append(StepDuration(seconds: minutes * 60, source: "\(minutes) dk"))
        }
        return found
    }

    private func loadTimer(for stepIndex: Int, animated: Bool) {
        timerRunning = false
        timerEnd = nil
        didCompleteHaptic = false
        CookingTimerAlert.cancel()
        let seconds = steps.indices.contains(stepIndex) ? (timerChoices(for: steps[stepIndex]).first?.seconds ?? 0) : 0
        selectedSeconds = seconds
        if animated && !reduceMotion {
            withAnimation(Theme.stateChange) { timerSeconds = seconds }
        } else {
            timerSeconds = seconds
        }
    }

    /// One tap loads the duration and starts it.
    private func arm(_ duration: StepDuration) {
        timerRunning = false
        timerEnd = nil
        didCompleteHaptic = false
        selectedSeconds = duration.seconds
        timerSeconds = duration.seconds
        startTimer()
    }

    private func toggleTimer() {
        if timerRunning {
            pauseTimer()
        } else {
            startTimer()
        }
    }

    private func startTimer() {
        let remaining = displayedSeconds
        guard remaining > 0 else { return }
        didCompleteHaptic = false
        timerSeconds = remaining
        let end = Date().addingTimeInterval(TimeInterval(remaining))
        timerEnd = end
        timerRunning = true
        runToken += 1
        CookingTimerAlert.schedule(recipeTitle: title, fireAt: end)
        UIImpactFeedbackGenerator(style: .soft).prepare()
    }

    private func pauseTimer() {
        timerSeconds = displayedSeconds
        timerRunning = false
        timerEnd = nil
        CookingTimerAlert.cancel()
    }

    private func resetTimer() {
        timerRunning = false
        timerEnd = nil
        didCompleteHaptic = false
        timerSeconds = selectedSeconds
        CookingTimerAlert.cancel()
    }

    private func addMinute() {
        if timerRunning, let timerEnd {
            let updated = timerEnd.addingTimeInterval(60)
            self.timerEnd = updated
            timerSeconds = max(0, Int(updated.timeIntervalSinceNow.rounded(.up)))
            CookingTimerAlert.schedule(recipeTitle: title, fireAt: updated)
        } else {
            timerSeconds = displayedSeconds + 60
            if selectedSeconds == 0 { selectedSeconds = timerSeconds }
        }
    }

    private func runTimer() async {
        guard timerRunning else { return }
        while !Task.isCancelled && timerRunning {
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, timerRunning, let timerEnd else { return }
            let left = max(0, Int(timerEnd.timeIntervalSinceNow.rounded(.up)))
            if left != timerSeconds { timerSeconds = left }
            if left == 0 {
                timerRunning = false
                self.timerEnd = nil
                timerSeconds = 0
                completeTimer(playChime: true)
                return
            }
        }
    }

    private func completeTimer(playChime: Bool) {
        guard !didCompleteHaptic else { return }
        didCompleteHaptic = true
        CookingTimerAlert.cancel()
        if playChime {
            CookingTimerAlert.playForegroundChime()
        }
    }

    private func clock(_ seconds: Int) -> String {
        let safe = max(0, seconds)
        let hours = safe / 3600
        let minutes = (safe % 3600) / 60
        let secs = safe % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    private var timerAccessibility: String {
        let safe = displayedSeconds
        if safe == 0 && selectedSeconds > 0 && !timerRunning { return "Süre doldu" }
        let minutes = safe / 60
        let secs = safe % 60
        return "Kalan süre \(minutes) dakika \(secs) saniye"
    }
}

/// The in-app timer sleeps with the app. A local notification carries the chime
/// into the background. In the foreground, the system alert sound follows the
/// silent switch: a tone when the ringer is on, a vibration when it is off.
enum CookingTimerAlert {
    static let notificationID = "cooking.timer.finished"

    static func content(recipeTitle: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Süre doldu"
        content.body = recipeTitle.isEmpty ? "Zamanlayıcı bitti." : "\(recipeTitle) için süre doldu."
        content.sound = .default
        return content
    }

    static func request(recipeTitle: String, fireAt date: Date, now: Date = .now) -> UNNotificationRequest? {
        let interval = date.timeIntervalSince(now)
        guard interval > 0.2 else { return nil }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        return UNNotificationRequest(
            identifier: notificationID,
            content: content(recipeTitle: recipeTitle),
            trigger: trigger
        )
    }

    @MainActor
    static func schedule(recipeTitle: String, fireAt date: Date) {
        guard let request = request(recipeTitle: recipeTitle, fireAt: date) else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        Task {
            let settings = await center.notificationSettings()
            if settings.authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
            try? await center.add(request)
        }
    }

    @MainActor
    static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        center.removeDeliveredNotifications(withIdentifiers: [notificationID])
    }

    static func playForegroundChime() {
        AudioServicesPlayAlertSound(SystemSoundID(1005))
    }
}
