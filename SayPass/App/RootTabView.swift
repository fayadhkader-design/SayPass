import SwiftData
import SwiftUI

public struct RootTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \DailySessionLog.dateISO, order: .reverse) private var logs: [DailySessionLog]

    public init() {}

    public var body: some View {
        @Bindable var bindableState = appState

        Group {
            if !appState.preferences.hasCompletedOnboarding {
                OnboardingView()
                    .transition(.opacity)
            } else {
                TabView(selection: $bindableState.selectedTab) {
                    Tab("Today", systemImage: "waveform", value: AppTab.today) {
                        NavigationStack {
                            TodayView()
                        }
                    }

                    Tab("Friends", systemImage: "person.2", value: AppTab.circle) {
                        NavigationStack {
                            CircleView()
                        }
                    }

                    Tab("Shield", systemImage: "lock.shield", value: AppTab.shield) {
                        NavigationStack {
                            ShieldView()
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.24),
            value: appState.preferences.hasCompletedOnboarding
        )
        .tint(SayPassTheme.accent)
        .preferredColorScheme(appState.preferredColorScheme)
        .fullScreenCover(isPresented: $bindableState.showSpeakingStudio) {
            SpeakingStudioView(prompt: appState.todayPrompt)
        }
        .sheet(isPresented: $bindableState.showSettingsSheet) {
            NavigationStack {
                SettingsView()
            }
            .preferredColorScheme(appState.preferredColorScheme)
        }
        .onChange(of: logs.count) { _, _ in
            Task { await appState.refreshSharedSurfaces(logs: logs) }
        }
        .onAppear {
            appState.shieldService.refreshState()
            Task { await appState.refreshSharedSurfaces(logs: logs) }
        }
    }
}
