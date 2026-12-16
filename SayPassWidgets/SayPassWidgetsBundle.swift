import SwiftUI
import WidgetKit

@main
struct SayPassWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SayPassStatusWidget()
        SayPassLiveActivity()
    }
}
