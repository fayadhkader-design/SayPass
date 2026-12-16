import SwiftData
import SwiftUI

@main
struct SayPassApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(appState)
                .onOpenURL { url in
                    appState.handleDeepLink(url)
                }
        }
        .modelContainer(for: DailySessionLog.self)
    }
}
