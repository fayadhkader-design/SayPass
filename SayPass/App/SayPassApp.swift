import SwiftData
import SwiftUI

@main
struct SayPassApp: App {
    @State private var appState = AppState()

    private var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    var body: some Scene {
        WindowGroup {
            if isRunningUnitTests {
                Color.clear
            } else {
                RootTabView()
                    .environment(appState)
                    .onOpenURL { url in
                        appState.handleDeepLink(url)
                    }
            }
        }
        .modelContainer(for: DailySessionLog.self)
    }
}
