import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Renders SayPass's Quiet Studio warm-obsidian shield over locked apps each morning.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    private let canvas = UIColor(red: 0.039, green: 0.039, blue: 0.047, alpha: 1.0)    // #0A0A0C
    private let amber = UIColor(red: 0.878, green: 0.643, blue: 0.345, alpha: 1.0)     // #E0A458
    private let ink = UIColor(red: 0.961, green: 0.949, blue: 0.925, alpha: 1.0)       // #F5F2EC
    private let mutedInk = UIColor(red: 0.643, green: 0.627, blue: 0.600, alpha: 1.0)  // #A4A099

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeShieldConfiguration(targetName: application.localizedDisplayName)
    }

    override func configuration(
        shielding application: Application,
        in category: ActivityCategory
    ) -> ShieldConfiguration {
        makeShieldConfiguration(targetName: application.localizedDisplayName ?? category.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeShieldConfiguration(targetName: webDomain.domain)
    }

    override func configuration(
        shielding webDomain: WebDomain,
        in category: ActivityCategory
    ) -> ShieldConfiguration {
        makeShieldConfiguration(targetName: webDomain.domain ?? category.localizedDisplayName)
    }

    private func makeShieldConfiguration(targetName: String?) -> ShieldConfiguration {
        let config = SayPassShieldStateStore.loadConfig()
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 42, weight: .regular)
        let icon = UIImage(systemName: "waveform", withConfiguration: iconConfig)?
            .withTintColor(amber, renderingMode: .alwaysOriginal)

        let seconds = config.tier.targetSpeakingSeconds
        let language = config.targetLanguage.displayName
        let prefix = targetName.flatMap { $0.isEmpty ? nil : "\($0) is locked. " } ?? ""
        let subtitle = "\(prefix)Speak \(seconds)s of \(language) in SayPass to unlock your apps for the day."

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: canvas,
            icon: icon,
            title: ShieldConfiguration.Label(text: "Speak to Unlock", color: ink),
            subtitle: ShieldConfiguration.Label(text: subtitle, color: mutedInk),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Stay Focused", color: canvas),
            primaryButtonBackgroundColor: amber,
            secondaryButtonLabel: ShieldConfiguration.Label(text: "Open SayPass", color: amber)
        )
    }
}
