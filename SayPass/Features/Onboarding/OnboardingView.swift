import FamilyControls
import SwiftData
import SwiftUI

public struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var displayNameInput = ""
    @State private var selectedLanguage: TargetLanguage = .spanish
    @State private var selectedTier: FluencyTier = .beginner
    @State private var lockTimeDate: Date = {
        Calendar.current.date(from: DateComponents(hour: 5, minute: 0)) ?? .now
    }()
    @State private var morningReminder = true
    @State private var showActivityPicker = false
    @State private var showPreviewAppsSheet = false
    @State private var circleChoice: CircleOnboardingChoice = .demoCircle
    @State private var customCircleName = ""
    @State private var joinCodeInput = ""
    @State private var circleError: String?

    private enum CircleOnboardingChoice: String, CaseIterable, Identifiable {
        case demoCircle
        case createOwn
        case joinCode

        var id: String { rawValue }
    }

    private let totalSteps = 4

    public init() {}

    public var body: some View {
        ZStack {
            SayPassCanvas()

            VStack(spacing: 0) {
                topProgressBar
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        switch step {
                        case 0:
                            languageStep
                        case 1:
                            shieldStep
                        case 2:
                            scheduleStep
                        default:
                            circleStep
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }

                footerControls
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 20)
                    .background(SayPassTheme.canvas)
            }
        }
        .familyActivityPicker(
            isPresented: $showActivityPicker,
            selection: Binding(
                get: { appState.shieldService.selection },
                set: { appState.shieldService.updateSelection($0) }
            )
        )
        .sheet(isPresented: $showPreviewAppsSheet) {
            PreviewBlockedAppsSheet()
                .preferredColorScheme(appState.preferredColorScheme)
        }
        .onAppear {
            selectedLanguage = appState.preferences.targetLanguage
            selectedTier = appState.preferences.fluencyTier
            if appState.preferences.displayName != "You" {
                displayNameInput = appState.preferences.displayName
            }
            if let existing = Calendar.current.date(
                from: DateComponents(
                    hour: appState.shieldService.config.lockHour,
                    minute: appState.shieldService.config.lockMinute
                )
            ) {
                lockTimeDate = existing
            }
            morningReminder = appState.preferences.morningReminderEnabled
        }
    }

    // MARK: - Progress Bar

    private var topProgressBar: some View {
        HStack(spacing: 6) {
            ForEach(0..<totalSteps, id: \.self) { idx in
                Capsule(style: .continuous)
                    .fill(idx <= step ? SayPassTheme.accent : SayPassTheme.surfaceElevated)
                    .frame(height: 3)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: step)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step + 1) of \(totalSteps)")
    }

    // MARK: - Step 1: Language & Level

    private var languageStep: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Speak aloud to unlock your morning.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("Pick the language you want to actually speak—not just tap through.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Your name")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)

                TextField("First name for your circle", text: $displayNameInput)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(SayPassTheme.surface)
                    )
                    .foregroundStyle(SayPassTheme.textPrimary)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Language")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)

                VStack(spacing: 0) {
                    ForEach(Array(TargetLanguage.allCases.enumerated()), id: \.element.id) { idx, lang in
                        Button {
                            SayPassHaptics.tap()
                            selectedLanguage = lang
                        } label: {
                            HStack(spacing: 12) {
                                Text(lang.shortCode)
                                    .font(SayPassType.compactNumeral)
                                    .foregroundStyle(selectedLanguage == lang ? SayPassTheme.accent : SayPassTheme.textTertiary)
                                    .frame(width: 28, alignment: .leading)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lang.displayName)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(SayPassTheme.textPrimary)
                                    Text(lang.nativeName)
                                        .font(.caption)
                                        .foregroundStyle(SayPassTheme.textSecondary)
                                }

                                Spacer()

                                if selectedLanguage == lang {
                                    Image(systemName: "checkmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(SayPassTheme.accent)
                                }
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 54)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if idx < TargetLanguage.allCases.count - 1 {
                            Rectangle()
                                .fill(SayPassTheme.separator)
                                .frame(height: 0.5)
                                .padding(.leading, 56)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(SayPassTheme.surface)
                )
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Fluency level")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SayPassTheme.textSecondary)

                Picker("Fluency level", selection: $selectedTier) {
                    ForEach(FluencyTier.allCases) { tier in
                        Text(tier.displayName).tag(tier)
                    }
                }
                .pickerStyle(.segmented)

                Text(selectedTier.subtitle)
                    .font(.footnote)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }
        }
    }

    // MARK: - Step 2: Shield Apps

    private var shieldStep: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Choose what waits until you speak.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("Blocked apps stay quiet each morning until you finish one \(selectedTier.targetSpeakingSeconds)-second \(selectedLanguage.displayName) prompt. Your app choices never leave your iPhone.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: appState.shieldService.isAuthorized ? "checkmark.shield.fill" : "lock.shield")
                        .font(.title3)
                        .foregroundStyle(appState.shieldService.isAuthorized ? SayPassTheme.sage : SayPassTheme.shieldSlate)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.shieldService.isAuthorized ? "Screen Time connected" : "Screen Time permission")
                            .font(.body.weight(.medium))
                            .foregroundStyle(SayPassTheme.textPrimary)
                        Text(appState.shieldService.selectionSummary.isEmpty
                             ? "Required to shield distracting apps each morning."
                             : appState.shieldService.selectionSummary.displaySummary)
                            .font(.footnote)
                            .foregroundStyle(SayPassTheme.textSecondary)
                    }
                }

                if appState.shieldService.isPreviewMode {
                    Text("TestFlight Build 1 preview: \(appState.shieldService.config.simulatedBlockedAppNames.joined(separator: ", ")) are linked so you can try the live speaking unlock ritual immediately while Apple reviews Screen Time approval.")
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.textTertiary)
                }

                HStack(spacing: 10) {
                    if !appState.shieldService.isAuthorized {
                        Button("Allow Screen Time") {
                            SayPassHaptics.tap()
                            Task {
                                let granted = await appState.shieldService.requestAuthorization()
                                if granted && !appState.shieldService.isPreviewMode {
                                    showActivityPicker = true
                                }
                            }
                        }
                        .buttonStyle(SayPassSecondaryButtonStyle())
                    }

                    Button("Choose Apps") {
                        SayPassHaptics.tap()
                        if appState.shieldService.isPreviewMode {
                            showPreviewAppsSheet = true
                        } else {
                            showActivityPicker = true
                        }
                    }
                    .buttonStyle(SayPassSecondaryButtonStyle())
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.surface)
            )
        }
    }

    // MARK: - Step 3: Morning Reset Time

    private var scheduleStep: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 8) {
                Text("One ritual, once a morning.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("Pick when your morning shield resets. Earn your SayPass once at home and your apps stay unlocked all day.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(spacing: 0) {
                HStack {
                    Text("Daily lock reset")
                        .font(.body)
                        .foregroundStyle(SayPassTheme.textPrimary)
                    Spacer()
                    DatePicker(
                        "Daily lock reset",
                        selection: $lockTimeDate,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 54)

                Rectangle()
                    .fill(SayPassTheme.separator)
                    .frame(height: 0.5)
                    .padding(.leading, 16)

                Toggle("Morning reminder", isOn: $morningReminder)
                    .tint(SayPassTheme.accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 54)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.surface)
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "hand.raised")
                        .font(.body)
                        .foregroundStyle(SayPassTheme.bypassTerracotta)
                    Text("1 Emergency Bypass per week")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SayPassTheme.textPrimary)
                }

                Text("In a quiet library or commute? Hold for 10 seconds to unlock without speaking. Today marks as Bypassed and notifies your circle.")
                    .font(.footnote)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.surface)
            )
        }
    }

    // MARK: - Step 4: Friend Circle

    private var circleStep: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Keep a small circle honest.")
                    .font(SayPassType.editorialHero)
                    .foregroundStyle(SayPassTheme.textPrimary)

                Text("Friends can learn different languages in the same circle. Everyone sees who spoke, who is still locked, and who used their Emergency Bypass.")
                    .font(.body)
                    .foregroundStyle(SayPassTheme.textSecondary)
            }

            VStack(spacing: 0) {
                circleOptionRow(
                    choice: .demoCircle,
                    title: "Explore demo circle",
                    subtitle: "Morning Polyglots · Code SAY72K (3 friends)"
                )
                Rectangle()
                    .fill(SayPassTheme.separator)
                    .frame(height: 0.5)
                    .padding(.leading, 16)
                circleOptionRow(
                    choice: .createOwn,
                    title: "Create your own circle",
                    subtitle: "Get a 6-character invite code for 2–6 friends"
                )
                Rectangle()
                    .fill(SayPassTheme.separator)
                    .frame(height: 0.5)
                    .padding(.leading, 16)
                circleOptionRow(
                    choice: .joinCode,
                    title: "Join with a code",
                    subtitle: "Enter a friend's 6-character circle code"
                )
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.surface)
            )

            if circleChoice == .createOwn {
                TextField("Circle name (e.g., 7 AM Speakers)", text: $customCircleName)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(SayPassTheme.surface)
                    )
            } else if circleChoice == .joinCode {
                TextField("6-character code (e.g., SAY72K)", text: $joinCodeInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(SayPassType.code)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(SayPassTheme.surface)
                    )
            }

            if let circleError {
                Text(circleError)
                    .font(.footnote)
                    .foregroundStyle(SayPassTheme.bypassTerracotta)
            }
        }
    }

    private func circleOptionRow(choice: CircleOnboardingChoice, title: String, subtitle: String) -> some View {
        Button {
            SayPassHaptics.tap()
            circleChoice = choice
            circleError = nil
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(SayPassTheme.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(SayPassTheme.textSecondary)
                }
                Spacer()
                if circleChoice == choice {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(SayPassTheme.accent)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Footer

    private var footerControls: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button("Back") {
                    SayPassHaptics.tap()
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        step -= 1
                    }
                }
                .buttonStyle(SayPassSecondaryButtonStyle())
                .frame(width: 96)
            }

            Button(step == totalSteps - 1 ? "Begin" : "Continue") {
                advanceStep()
            }
            .buttonStyle(SayPassPrimaryButtonStyle())
        }
    }

    private func advanceStep() {
        SayPassHaptics.tap()
        if step < totalSteps - 1 {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                step += 1
            }
            return
        }

        let cleanedName = displayNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleanedName.isEmpty ? "You" : cleanedName

        if circleChoice == .createOwn {
            let trimmed = customCircleName.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                circleError = "Give your circle a short name, or choose the demo circle."
                return
            }
            appState.circleService.createCircle(
                name: trimmed,
                userName: finalName,
                language: selectedLanguage,
                currentStatus: .locked,
                currentStreak: 0
            )
        } else if circleChoice == .joinCode {
            let result = appState.circleService.joinCircle(
                code: joinCodeInput,
                userName: finalName,
                language: selectedLanguage,
                currentStatus: .locked,
                currentStreak: 0
            )
            if case .failure(let err) = result {
                circleError = err.localizedDescription
                return
            }
        }

        appState.preferences.displayName = finalName
        appState.preferences.targetLanguage = selectedLanguage
        appState.preferences.fluencyTier = selectedTier
        appState.preferences.morningReminderEnabled = morningReminder

        let comps = Calendar.current.dateComponents([.hour, .minute], from: lockTimeDate)
        var shieldCfg = appState.shieldService.config
        shieldCfg.lockHour = comps.hour ?? 5
        shieldCfg.lockMinute = comps.minute ?? 0
        appState.shieldService.config = shieldCfg

        appState.circleService.syncCurrentUser(
            displayName: finalName,
            language: selectedLanguage,
            status: .locked,
            streak: 0
        )

        Task {
            await appState.completeOnboarding(modelContext: modelContext)
        }
    }
}
