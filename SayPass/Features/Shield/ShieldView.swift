import FamilyControls
import SwiftData
import SwiftUI

public struct ShieldView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showActivityPicker = false
    @State private var showPreviewAppsSheet = false
    @State private var lockTimeDate: Date = .now
    @State private var holdProgress: Double = 0
    @State private var isHoldingBypass = false
    @State private var holdTimer: Timer?

    public init() {}

    private var status: DailyUnlockStatus {
        appState.shieldService.todayStatus
    }

    public var body: some View {
        ZStack {
            SayPassCanvas()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    shieldStatusSection
                    appsAndScheduleSection
                    emergencyBypassSection

                    if status != .locked {
                        testingRelockSection
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
        }
        .navigationTitle("Shield")
        .navigationBarTitleDisplayMode(.large)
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
            appState.shieldService.refreshState()
            syncDateFromConfig()
        }
        .onDisappear {
            cancelBypassHold()
        }
    }

    // MARK: - Status Section

    private var shieldStatusSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: status == .locked ? "lock.shield.fill" : (status == .unlocked ? "checkmark.shield.fill" : "exclamationmark.shield"))
                    .font(.title3)
                    .foregroundStyle(SayPassTheme.color(for: status))

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle)
                        .font(.headline)
                        .foregroundStyle(SayPassTheme.textPrimary)
                    Text(statusDetail)
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.textSecondary)
                }

                Spacer()
            }

            if status == .locked {
                Button {
                    SayPassHaptics.medium()
                    appState.showSpeakingStudio = true
                } label: {
                    Label("Speak to Unlock", systemImage: "waveform")
                }
                .buttonStyle(SayPassPrimaryButtonStyle())
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    // MARK: - Apps & Schedule

    private var appsAndScheduleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Morning Lock")
                .font(.headline)
                .foregroundStyle(SayPassTheme.textPrimary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                if !appState.shieldService.isAuthorized {
                    Button {
                        SayPassHaptics.tap()
                        Task { _ = await appState.shieldService.requestAuthorization() }
                    } label: {
                        HStack {
                            Label("Allow Screen Time", systemImage: "checkmark.shield")
                                .font(.body)
                                .foregroundStyle(SayPassTheme.accent)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(SayPassTheme.textTertiary)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    hairlineDivider
                }

                Button {
                    SayPassHaptics.tap()
                    if appState.shieldService.isPreviewMode {
                        showPreviewAppsSheet = true
                    } else {
                        showActivityPicker = true
                    }
                } label: {
                    HStack {
                        Text("Blocked apps")
                            .font(.body)
                            .foregroundStyle(SayPassTheme.textPrimary)
                        Spacer()
                        Text(blockedAppsLabel)
                            .font(.subheadline)
                            .foregroundStyle(SayPassTheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SayPassTheme.textTertiary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                hairlineDivider

                Toggle(
                    "Auto-lock every morning",
                    isOn: Binding(
                        get: { appState.shieldService.config.isMorningLockEnabled },
                        set: { enabled in
                            var cfg = appState.shieldService.config
                            cfg.isMorningLockEnabled = enabled
                            appState.shieldService.config = cfg
                            appState.shieldService.syncMorningSchedule()
                        }
                    )
                )
                .tint(SayPassTheme.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 54)

                if appState.shieldService.config.isMorningLockEnabled {
                    hairlineDivider

                    HStack {
                        Text("Reset time")
                            .font(.body)
                            .foregroundStyle(SayPassTheme.textPrimary)
                        Spacer()
                        DatePicker(
                            "Reset time",
                            selection: $lockTimeDate,
                            displayedComponents: .hourAndMinute
                        )
                        .labelsHidden()
                        .onChange(of: lockTimeDate) { _, newValue in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                            var cfg = appState.shieldService.config
                            cfg.lockHour = comps.hour ?? 5
                            cfg.lockMinute = comps.minute ?? 0
                            appState.shieldService.config = cfg
                            appState.shieldService.syncMorningSchedule()
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 54)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(SayPassTheme.surface)
            )

            Text("Selected apps stay on your device. Friends never see which apps you block.")
                .font(.caption)
                .foregroundStyle(SayPassTheme.textTertiary)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - Weekly Emergency Bypass (10s Hold)

    private var emergencyBypassSection: some View {
        let canBypass = appState.shieldService.canUseEmergencyBypass && status == .locked
        let remainingSeconds = max(1, Int(ceil((1.0 - holdProgress) * EmergencyBypassPolicy.holdDurationSeconds)))

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Emergency Bypass")
                    .font(.headline)
                    .foregroundStyle(SayPassTheme.textPrimary)
                Spacer()
                Text("\(appState.shieldService.remainingBypassesThisWeek) of 1 left this week")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(
                        appState.shieldService.canUseEmergencyBypass
                            ? SayPassTheme.textSecondary
                            : SayPassTheme.bypassTerracotta
                    )
            }

            Text("For quiet places when you cannot speak aloud. Unlocks apps immediately, skips today's streak, and notifies your Friend Circle.")
                .font(.subheadline)
                .foregroundStyle(SayPassTheme.textSecondary)

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SayPassTheme.surfaceElevated)

                GeometryReader { geo in
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(SayPassTheme.bypassTerracotta.opacity(0.28))
                        .frame(width: geo.size.width * holdProgress)
                        .animation(reduceMotion ? nil : .linear(duration: 0.05), value: holdProgress)
                }

                HStack(spacing: 8) {
                    Image(systemName: isHoldingBypass ? "hand.raised.fill" : "hand.raised")
                        .font(.subheadline.weight(.semibold))
                    Text(bypassButtonLabel(canBypass: canBypass, remainingSeconds: remainingSeconds))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                }
                .foregroundStyle(canBypass ? SayPassTheme.bypassTerracotta : SayPassTheme.textTertiary)
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .frame(height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard canBypass, !isHoldingBypass else { return }
                        startBypassHold()
                    }
                    .onEnded { _ in
                        cancelBypassHold()
                    }
            )
            .accessibilityLabel(bypassButtonLabel(canBypass: canBypass, remainingSeconds: remainingSeconds))
            .accessibilityHint("Press and hold continuously for 10 seconds to use your weekly Emergency Bypass.")
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    // MARK: - Local Relock Control

    private var testingRelockSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                SayPassHaptics.tap()
                Task {
                    await appState.relockTodayForTesting(modelContext: modelContext)
                }
            } label: {
                Text("Re-engage Morning Lock")
            }
            .buttonStyle(SayPassSecondaryButtonStyle())

            Text("Useful for testing another morning unlock cycle today.")
                .font(.caption)
                .foregroundStyle(SayPassTheme.textTertiary)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - Helpers

    private var hairlineDivider: some View {
        Rectangle()
            .fill(SayPassTheme.separator)
            .frame(height: 0.5)
            .padding(.leading, 16)
    }

    private var statusTitle: String {
        switch status {
        case .locked: "Morning Shield Active"
        case .unlocked: "Unlocked for Today"
        case .bypassed: "Unlocked via Bypass"
        }
    }

    private var statusDetail: String {
        switch status {
        case .locked:
            return "Resets daily at \(appState.shieldService.config.formattedLockTime). Speak \(appState.preferences.fluencyTier.targetSpeakingSeconds)s of \(appState.preferences.targetLanguage.displayName) to lift."
        case .unlocked:
            return "You earned today's SayPass. Apps automatically re-lock at \(appState.shieldService.config.formattedLockTime)."
        case .bypassed:
            return "Weekly bypass used today. Apps re-lock at \(appState.shieldService.config.formattedLockTime)."
        }
    }

    private var blockedAppsLabel: String {
        if !appState.shieldService.selectionSummary.isEmpty {
            return appState.shieldService.selectionSummary.displaySummary
        }
        if appState.shieldService.isPreviewMode {
            let names = appState.shieldService.config.simulatedBlockedAppNames
            return names.isEmpty ? "None selected" : names.joined(separator: ", ")
        }
        return "None selected"
    }

    private func bypassButtonLabel(canBypass: Bool, remainingSeconds: Int) -> String {
        if status != .locked {
            return "Apps Already Unlocked"
        }
        if !appState.shieldService.canUseEmergencyBypass {
            return "Weekly Bypass Used"
        }
        if isHoldingBypass {
            return "Keep Holding · \(remainingSeconds)s"
        }
        return "Hold 10s to Emergency Bypass"
    }

    private func startBypassHold() {
        isHoldingBypass = true
        holdProgress = 0
        SayPassHaptics.medium()
        let start = Date.now
        let total = EmergencyBypassPolicy.holdDurationSeconds

        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            Task { @MainActor in
                guard isHoldingBypass else { return }
                let elapsed = Date.now.timeIntervalSince(start)
                holdProgress = min(1.0, elapsed / total)
                if elapsed >= total {
                    cancelBypassHold()
                    SayPassHaptics.warning()
                    _ = await appState.executeEmergencyBypass(modelContext: modelContext)
                }
            }
        }
    }

    private func cancelBypassHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        isHoldingBypass = false
        holdProgress = 0
    }

    private func syncDateFromConfig() {
        let cfg = appState.shieldService.config
        if let date = Calendar.current.date(from: DateComponents(hour: cfg.lockHour, minute: cfg.lockMinute)) {
            lockTimeDate = date
        }
    }
}

public struct PreviewBlockedAppsSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    private let candidates = ["TikTok", "Instagram", "YouTube", "X", "Reddit", "Snapchat", "Threads"]

    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(candidates, id: \.self) { appName in
                        let selected = appState.shieldService.config.simulatedBlockedAppNames.contains(appName)
                        Button {
                            SayPassHaptics.tap()
                            appState.shieldService.togglePreviewBlockedApp(appName)
                        } label: {
                            HStack {
                                Text(appName)
                                    .foregroundStyle(SayPassTheme.textPrimary)
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(SayPassTheme.accent)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Apps Waiting for Your SayPass")
                } footer: {
                    Text("TestFlight Build 1 runs in Shield Preview Mode while Apple reviews the Family Controls distribution entitlement for SayPass. Real Screen Time locking activates automatically in Build 2.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(SayPassTheme.canvas)
            .navigationTitle("Blocked Apps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
