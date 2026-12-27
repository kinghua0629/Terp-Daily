import AppIntents
import SwiftUI
import WidgetKit

struct CampusControlIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Open UMD Events"

    @Parameter(title: "Screen", default: .events) var screen: CampusScreen
}

/// A button for Control Center, the Lock Screen and the Action button.
struct CampusControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: "CampusControl", intent: CampusControlIntent.self) { configuration in
            ControlWidgetButton(action: OpenScreenIntent(screen: configuration.screen)) {
                Label { Text(configuration.screen.title) } icon: { Image(systemName: configuration.screen.symbol) }
            }
        }
        .displayName("UMD Events")
        .description("Opens the screen you choose.")
    }
}
