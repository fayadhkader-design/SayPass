import SwiftData
import SwiftUI
import UIKit

public struct CircleView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \DailySessionLog.dateISO, order: .reverse) private var logs: [DailySessionLog]

    @State private var selectedCircleID: UUID?
    @State private var showCreateSheet = false
    @State private var showJoinSheet = false
    @State private var newCircleName = ""
    @State private var joinCodeInput = ""
    @State private var joinError: String?
    @State private var copiedCode = false
    @State private var circlePendingLeave: FriendCircle?

    public init() {}

    private var activeCircle: FriendCircle? {
        let circles = appState.circleService.circles
        if let selectedCircleID, let match = circles.first(where: { $0.id == selectedCircleID }) {
            return match
        }
        return circles.first
    }

    private var currentStreak: Int {
        let summaries = logs.map {
            SessionDaySummary(dateISO: $0.dateISO, status: $0.status, durationSeconds: $0.durationSeconds)
        }
        return StreakCalculator.currentStreak(from: summaries)
    }

    public var body: some View {
        ZStack {
            SayPassCanvas()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    if let notice = appState.circleService.lastActionNotice {
                        noticeBanner(notice)
                    }

                    if let circle = activeCircle {
                        if appState.circleService.circles.count > 1 {
                            circleSwitcher
                        }
                        circleSummarySection(circle)
                        pulseStripSection(circle)
                        memberLedgerSection(circle)
                    } else {
                        emptyCircleState
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
        }
        .navigationTitle("Circle")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        SayPassHaptics.tap()
                        newCircleName = ""
                        showCreateSheet = true
                    } label: {
                        Label("Create Circle", systemImage: "plus.circle")
                    }

                    Button {
                        SayPassHaptics.tap()
                        joinCodeInput = ""
                        joinError = nil
                        showJoinSheet = true
                    } label: {
                        Label("Join with Code", systemImage: "person.badge.key")
                    }

                    if let circle = activeCircle {
                        Divider()
                        Button(role: .destructive) {
                            circlePendingLeave = circle
                        } label: {
                            Label("Leave \(circle.name)", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.medium))
                }
                .accessibilityLabel("Circle actions")
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            createCircleSheet
                .preferredColorScheme(appState.preferredColorScheme)
        }
        .sheet(isPresented: $showJoinSheet) {
            joinCircleSheet
                .preferredColorScheme(appState.preferredColorScheme)
        }
        .alert(
            "Leave \(circlePendingLeave?.name ?? "Circle")?",
            isPresented: Binding(
                get: { circlePendingLeave != nil },
                set: { if !$0 { circlePendingLeave = nil } }
            )
        ) {
            Button("Leave Circle", role: .destructive) {
                if let target = circlePendingLeave {
                    circlePendingLeave = nil
                    appState.circleService.leaveCircle(target)
                    selectedCircleID = appState.circleService.circles.first?.id
                }
            }
            Button("Cancel", role: .cancel) {
                circlePendingLeave = nil
            }
        } message: {
            Text("You can rejoin anytime using the 6-character invite code.")
        }
        .onChange(of: appState.circleService.circles) { _, circles in
            if let current = selectedCircleID, !circles.contains(where: { $0.id == current }) {
                selectedCircleID = circles.first?.id
            } else if selectedCircleID == nil {
                selectedCircleID = circles.first?.id
            }
        }
    }

    // MARK: - Switcher & Notice

    private var circleSwitcher: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(appState.circleService.circles) { circle in
                    let isSelected = circle.id == activeCircle?.id
                    Button {
                        SayPassHaptics.tap()
                        selectedCircleID = circle.id
                    } label: {
                        Text(circle.name)
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? SayPassTheme.onAccent : SayPassTheme.textSecondary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 38)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? SayPassTheme.accent : SayPassTheme.surface)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func noticeBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(SayPassTheme.textPrimary)
            Spacer()
            Button {
                appState.circleService.clearNotice()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SayPassTheme.textTertiary)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(SayPassTheme.surfaceElevated)
        )
    }

    // MARK: - Circle Header & Stats

    private func circleSummarySection(_ circle: FriendCircle) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(circle.name)
                        .font(SayPassType.editorialPrompt)
                        .foregroundStyle(SayPassTheme.textPrimary)

                    Text(circle.isDemoCircle ? "Sample circle · mixed languages" : "Private circle · mixed languages")
                        .font(.caption)
                        .foregroundStyle(SayPassTheme.textSecondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(circle.groupStreak)d")
                        .font(SayPassType.statNumeral)
                        .foregroundStyle(SayPassTheme.sage)
                    Text("Group streak")
                        .font(.caption2)
                        .foregroundStyle(SayPassTheme.textTertiary)
                }
            }

            if !circle.bypassedMembers.isEmpty {
                let names = circle.bypassedMembers.map(\.displayName).joined(separator: ", ")
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.bypassTerracotta)
                    Text("\(names) used Emergency Bypass today.")
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.bypassTerracotta)
                }
            }

            Rectangle()
                .fill(SayPassTheme.separator)
                .frame(height: 0.5)

            HStack(spacing: 10) {
                Button {
                    SayPassHaptics.tap()
                    UIPasteboard.general.string = circle.inviteCode
                    copiedCode = true
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        copiedCode = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: copiedCode ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.semibold))
                        Text(copiedCode ? "Copied \(circle.inviteCode)" : "Code \(circle.inviteCode)")
                            .font(SayPassType.code)
                    }
                    .foregroundStyle(SayPassTheme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(SayPassTheme.surfaceElevated)
                    )
                }
                .buttonStyle(.plain)

                ShareLink(
                    item: "Join my SayPass circle \"\(circle.name)\" with code \(circle.inviteCode) — speak aloud each morning to unlock apps."
                ) {
                    Label("Invite", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SayPassTheme.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(SayPassTheme.accent)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    // MARK: - Circle Pulse Strip

    private func pulseStripSection(_ circle: FriendCircle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Morning Pulse")
                    .font(.headline)
                    .foregroundStyle(SayPassTheme.textPrimary)
                Spacer()
                Text("\(circle.unlockedCount) of \(circle.members.count) unlocked")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(SayPassTheme.textSecondary)
            }
            .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(circle.members) { member in
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(SayPassTheme.surface)
                                    .frame(width: 54, height: 54)

                                Circle()
                                    .stroke(SayPassTheme.color(for: member.status), lineWidth: 2)
                                    .frame(width: 54, height: 54)

                                Text(member.initials)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(SayPassTheme.textPrimary)
                            }

                            Text(member.displayName)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(SayPassTheme.textPrimary)
                                .lineLimit(1)

                            Text(member.language.shortCode)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(SayPassTheme.textTertiary)
                        }
                        .frame(width: 62)
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    // MARK: - Member Ledger + Opt-In Voice Clips

    private func memberLedgerSection(_ circle: FriendCircle) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(circle.members.enumerated()), id: \.element.id) { idx, member in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Image(systemName: statusSymbol(for: member.status))
                            .font(.body)
                            .foregroundStyle(SayPassTheme.color(for: member.status))
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(member.displayName)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(SayPassTheme.textPrimary)
                                if member.isCurrentUser && member.displayName.lowercased() != "you" {
                                    Text("You")
                                        .font(.caption)
                                        .foregroundStyle(SayPassTheme.textTertiary)
                                }
                            }
                            Text("\(member.language.displayName) · \(member.streak)d streak · \(member.status.label)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(SayPassTheme.textSecondary)
                        }

                        Spacer()

                        memberActionButton(member: member, circleID: circle.id)
                    }

                    if let clip = member.sharedClip {
                        inlineVoiceClipRow(clip: clip, ownerName: member.displayName)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                if idx < circle.members.count - 1 {
                    Rectangle()
                        .fill(SayPassTheme.separator)
                        .frame(height: 0.5)
                        .padding(.leading, 52)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    @ViewBuilder
    private func memberActionButton(member: FriendCircleMember, circleID: UUID) -> some View {
        if member.isCurrentUser {
            if member.status == .locked {
                Button("Speak") {
                    SayPassHaptics.medium()
                    appState.showSpeakingStudio = true
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(SayPassTheme.accent)
                .frame(minWidth: 44, minHeight: 44)
            }
        } else if member.status == .locked {
            Button {
                SayPassHaptics.tap()
                appState.circleService.sendNudge(to: member.id, in: circleID)
            } label: {
                Text(member.nudgedToday ? "Nudged" : "Nudge")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(member.nudgedToday ? SayPassTheme.textTertiary : SayPassTheme.accent)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(
                        Capsule(style: .continuous)
                            .fill(SayPassTheme.surfaceElevated)
                    )
            }
            .disabled(member.nudgedToday)
            .buttonStyle(.plain)
        } else if member.status == .unlocked {
            Button {
                SayPassHaptics.tap()
                appState.circleService.toggleKudos(for: member.id, in: circleID)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: member.hasSentKudos ? "hand.thumbsup.fill" : "hand.thumbsup")
                        .font(.caption)
                    if member.kudosCount > 0 {
                        Text("\(member.kudosCount)")
                            .font(.caption.monospacedDigit())
                    }
                }
                .foregroundStyle(member.hasSentKudos ? SayPassTheme.sage : SayPassTheme.textSecondary)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(
                    Capsule(style: .continuous)
                        .fill(SayPassTheme.surfaceElevated)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(member.hasSentKudos ? "Remove kudos for \(member.displayName)" : "Send kudos to \(member.displayName)")
        }
    }

    private func inlineVoiceClipRow(clip: SharedVoiceClip, ownerName: String) -> some View {
        let clipKey = clip.id.uuidString
        let isPlaying = appState.clipPlayer.playingIdentifier == clipKey

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    SayPassHaptics.tap()
                    appState.clipPlayer.togglePlay(
                        id: clipKey,
                        url: clip.localFileURL,
                        simulatedDuration: clip.durationSeconds
                    )
                } label: {
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.subheadline)
                        .foregroundStyle(SayPassTheme.onAccent)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(SayPassTheme.accent))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPlaying ? "Stop \(ownerName)'s clip" : "Play \(ownerName)'s voice clip")

                InlineClipWaveform(
                    progress: isPlaying ? appState.clipPlayer.progress : 0,
                    isPlaying: isPlaying,
                    tint: SayPassTheme.accent
                )

                Spacer()

                Text("\(clip.durationSeconds)s")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(SayPassTheme.textTertiary)
            }

            if !clip.transcriptSnippet.isEmpty {
                Text("\"\(clip.transcriptSnippet)\"")
                    .font(.caption)
                    .foregroundStyle(SayPassTheme.textSecondary)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(SayPassTheme.surfaceElevated.opacity(0.65))
        )
    }

    // MARK: - Empty State

    private var emptyCircleState: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Start a small speaking circle.")
                .font(SayPassType.editorialPrompt)
                .foregroundStyle(SayPassTheme.textPrimary)

            Text("Invite 2–6 friends learning any language. You will see who unlocked their morning, who needs a nudge, and optional daily voice clips.")
                .font(.body)
                .foregroundStyle(SayPassTheme.textSecondary)

            HStack(spacing: 10) {
                Button("Create Circle") {
                    SayPassHaptics.tap()
                    newCircleName = ""
                    showCreateSheet = true
                }
                .buttonStyle(SayPassPrimaryButtonStyle())

                Button("Join Code") {
                    SayPassHaptics.tap()
                    joinCodeInput = ""
                    joinError = nil
                    showJoinSheet = true
                }
                .buttonStyle(SayPassSecondaryButtonStyle())
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(SayPassTheme.surface)
        )
    }

    // MARK: - Create & Join Sheets

    private var createCircleSheet: some View {
        NavigationStack {
            Form {
                Section("Circle Name") {
                    TextField("e.g., 7 AM Polyglots", text: $newCircleName)
                        .textInputAutocapitalization(.words)
                }

                Section {
                    Text("A 6-character invite code will be generated automatically. Friends can speak different languages in the same circle.")
                        .font(.footnote)
                        .foregroundStyle(SayPassTheme.textSecondary)
                }
            }
            .navigationTitle("New Circle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showCreateSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        if let created = appState.circleService.createCircle(
                            name: newCircleName,
                            userName: appState.preferences.displayName,
                            language: appState.preferences.targetLanguage,
                            currentStatus: appState.shieldService.todayStatus,
                            currentStreak: currentStreak
                        ) {
                            selectedCircleID = created.id
                            showCreateSheet = false
                        }
                    }
                    .disabled(newCircleName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var joinCircleSheet: some View {
        NavigationStack {
            Form {
                Section("6-Character Invite Code") {
                    TextField("SAY72K", text: $joinCodeInput)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(SayPassType.code)
                }

                if let joinError {
                    Section {
                        Text(joinError)
                            .font(.footnote)
                            .foregroundStyle(SayPassTheme.bypassTerracotta)
                    }
                }
            }
            .navigationTitle("Join Circle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showJoinSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Join") {
                        let result = appState.circleService.joinCircle(
                            code: joinCodeInput,
                            userName: appState.preferences.displayName,
                            language: appState.preferences.targetLanguage,
                            currentStatus: appState.shieldService.todayStatus,
                            currentStreak: currentStreak
                        )
                        switch result {
                        case .success(let circle):
                            selectedCircleID = circle.id
                            showJoinSheet = false
                        case .failure(let error):
                            joinError = error.localizedDescription
                        }
                    }
                }
            }
        }
    }

    private func statusSymbol(for status: DailyUnlockStatus) -> String {
        switch status {
        case .unlocked: "checkmark.circle.fill"
        case .locked: "lock.shield"
        case .bypassed: "exclamationmark.triangle.fill"
        }
    }
}
