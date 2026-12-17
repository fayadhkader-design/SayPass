import SwiftData
import SwiftUI
import UIKit

public struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \DailySessionLog.dateISO, order: .reverse) private var logs: [DailySessionLog]

    public init() {}

    public var body: some View {
        @Bindable var prefs = appState.preferences

        Form {
            Section("Profile") {
                HStack {
                    Text("Display name")
                    Spacer()
                    TextField("Your name", text: $prefs.displayName)
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.words)
                        .foregroundStyle(SayPassTheme.textSecondary)
                }
            }

            Section("Speaking Ritual") {
                Picker("Language", selection: $prefs.targetLanguage) {
                    ForEach(TargetLanguage.allCases) { lang in
                        Text("\(lang.displayName) (\(lang.nativeName))").tag(lang)
                    }
                }

                Picker("Fluency level", selection: $prefs.fluencyTier) {
                    ForEach(FluencyTier.allCases) { tier in
                        Text(tier.displayName).tag(tier)
                    }
                }

                Toggle("Morning reminder", isOn: $prefs.morningReminderEnabled)
                    .tint(SayPassTheme.accent)
            }

            Section {
                let voiceInfo = appState.pronunciationSpeaker.activeVoice(for: prefs.targetLanguage)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Active voice")
                        Text(voiceInfo.map { "\($0.name) (\($0.language))" } ?? "Default")
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.textSecondary)
                    }

                    Spacer()

                    if let voiceInfo {
                        Text(voiceInfo.tier.badgeLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(voiceInfo.needsUpgradeHint ? SayPassTheme.accent : SayPassTheme.sage)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill((voiceInfo.needsUpgradeHint ? SayPassTheme.accent : SayPassTheme.sage).opacity(0.14))
                            )
                    }
                }

                Button {
                    SayPassHaptics.tap()
                    let sample = prefs.targetLanguage.onboardingWarmUp.phrase
                    appState.pronunciationSpeaker.speak(
                        sample,
                        language: prefs.targetLanguage,
                        clipID: "warmup-\(prefs.targetLanguage.shortCode.lowercased())"
                    )
                } label: {
                    Label(
                        appState.pronunciationSpeaker.isSpeaking ? "Playing sample..." : "Preview \(prefs.targetLanguage.displayName) voice",
                        systemImage: "speaker.wave.2"
                    )
                }
                .foregroundStyle(SayPassTheme.accent)

                if voiceInfo?.needsUpgradeHint ?? true {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Want a more natural voice? In iOS Settings go to Accessibility → Read & Speak → Voices → \(prefs.targetLanguage.displayName) and download an Enhanced or Premium voice.")
                            .font(.caption)
                            .foregroundStyle(SayPassTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Button("Open iOS Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SayPassTheme.accent)
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Pronunciation Voice")
            }

            Section("Appearance") {
                Picker("Theme", selection: $prefs.appearance) {
                    ForEach(AppearancePreference.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Verification") {
                HStack {
                    Text("Speech grading")
                    Spacer()
                    Text(gradingModeLabel)
                        .foregroundStyle(SayPassTheme.textSecondary)
                }

                HStack {
                    Text("Circle sync")
                    Spacer()
                    Text(AppConstants.supabaseURL == nil ? "Local preview" : "Supabase")
                        .foregroundStyle(SayPassTheme.textSecondary)
                }
            }

            Section("Onboarding") {
                Button("Replay Setup Flow") {
                    SayPassHaptics.tap()
                    appState.preferences.resetOnboarding()
                    dismiss()
                }
                .foregroundStyle(SayPassTheme.accent)
            }
        }
        .scrollContentBackground(.hidden)
        .background(SayPassTheme.canvas)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    syncChangesAndDismiss()
                }
            }
        }
        .onChange(of: prefs.targetLanguage) { _, _ in
            appState.syncPromptMetadataToShield()
            Task { await appState.refreshSharedSurfaces(logs: logs) }
        }
        .onChange(of: prefs.fluencyTier) { _, _ in
            appState.syncPromptMetadataToShield()
            Task { await appState.refreshSharedSurfaces(logs: logs) }
        }
        .onChange(of: prefs.morningReminderEnabled) { _, enabled in
            if enabled {
                Task {
                    _ = await appState.notificationService.requestPermission()
                    appState.notificationService.scheduleMorningReminder(
                        hour: appState.shieldService.config.lockHour,
                        minute: appState.shieldService.config.lockMinute,
                        language: appState.preferences.targetLanguage,
                        targetSeconds: appState.preferences.fluencyTier.targetSpeakingSeconds
                    )
                }
            } else {
                appState.notificationService.cancelMorningReminder()
            }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                appState.pronunciationSpeaker.refreshAvailableVoices()
            }
        }
        .onDisappear {
            appState.pronunciationSpeaker.stop()
        }
    }

    private var gradingModeLabel: String {
        guard let key = AppConstants.llmAPIKey, !key.isEmpty else {
            return "On-device"
        }
        switch AppConstants.llmProvider {
        case "openai": return "OpenAI (\(AppConstants.llmModel))"
        case "gemini": return "Gemini"
        default: return "On-device"
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                appState.pronunciationSpeaker.refreshAvailableVoices()
            }
        }
        .onDisappear {
            appState.pronunciationSpeaker.stop()
        }
    }

    private func syncChangesAndDismiss() {
        let summaries = logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
        let streak = StreakCalculator.currentStreak(from: summaries)
        appState.circleService.syncCurrentUser(
            displayName: appState.preferences.displayName,
            language: appState.preferences.targetLanguage,
            status: appState.shieldService.todayStatus,
            streak: streak
        )
        Task {
            await appState.refreshSharedSurfaces(logs: logs)
        }
        dismiss()
    }
}
