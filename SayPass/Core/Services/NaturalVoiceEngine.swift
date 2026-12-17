import AVFoundation
import CryptoKit
import Foundation
import Observation

/// Quality tier resolved from installed iOS `AVSpeechSynthesisVoice` assets.
public enum VoiceQualityTier: Int, Comparable, Sendable {
    case fallback = 0
    case compact = 1
    case enhanced = 2
    case premium = 3

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var badgeLabel: String {
        switch self {
        case .premium: "Premium"
        case .enhanced: "Enhanced"
        case .compact: "Compact"
        case .fallback: "System"
        }
    }
}

/// Snapshot describing the best available voice selected for a language.
public struct ResolvedSpeechVoice: Equatable, Sendable {
    public let identifier: String
    public let name: String
    public let language: String
    public let tier: VoiceQualityTier

    public init(identifier: String, name: String, language: String, tier: VoiceQualityTier) {
        self.identifier = identifier
        self.name = name
        self.language = language
        self.tier = tier
    }

    public var needsUpgradeHint: Bool {
        tier < .enhanced
    }
}

/// Pure, Swift 6 `Sendable` voice selector that ranks installed iOS voices
/// by neural quality (`.premium` > `.enhanced` > `.compact`), preferred dialect,
/// and natural persona while filtering out robotic Eloquence and novelty voices.
public enum VoiceCatalogRanker {
    public static func preferredLocales(for language: TargetLanguage) -> [String] {
        switch language {
        case .spanish:  ["es-MX", "es-ES", "es-US", "es-CO", "es-AR"]
        case .french:   ["fr-FR", "fr-CA", "fr-BE", "fr-CH"]
        case .japanese: ["ja-JP"]
        case .korean:   ["ko-KR"]
        case .german:   ["de-DE", "de-AT", "de-CH"]
        }
    }

    public static func preferredVoiceNames(for language: TargetLanguage) -> [String] {
        switch language {
        case .spanish:  ["Paulina", "Angélica", "Angelica", "Marisol", "Mónica", "Monica", "Juan", "Jorge"]
        case .french:   ["Audrey", "Aurélie", "Aurelie", "Thomas", "Amélie", "Amelie"]
        case .japanese: ["Kyoko", "Otoya"]
        case .korean:   ["Yuna", "Sora", "Jian", "Minsu", "Suhyun"]
        case .german:   ["Anna", "Petra", "Viktor", "Markus", "Yannick"]
        }
    }

    /// Natural human cadence calibrated per script (avoiding robotic slow stretch).
    public static func naturalRate(for language: TargetLanguage, slow: Bool = false) -> Float {
        if slow { return 0.41 }
        switch language {
        case .japanese, .korean:
            return 0.50
        case .spanish, .french, .german:
            return 0.48
        }
    }

    public static func bestVoice(
        for language: TargetLanguage,
        from voices: [AVSpeechSynthesisVoice] = AVSpeechSynthesisVoice.speechVoices()
    ) -> (voice: AVSpeechSynthesisVoice?, info: ResolvedSpeechVoice?) {
        let locales = preferredLocales(for: language)
        let prefix = locales.first?.split(separator: "-").first.map(String.init) ?? ""
        let preferredNames = preferredVoiceNames(for: language)

        let candidates = voices.filter { voice in
            guard voice.language.lowercased().hasPrefix(prefix.lowercased()) else { return false }
            if voice.voiceTraits.contains(.isNoveltyVoice) { return false }
            if voice.voiceTraits.contains(.isPersonalVoice) { return false }
            let id = voice.identifier.lowercased()
            if id.contains("eloquence") || id.contains("speech.synthesis.voice.") { return false }
            return true
        }

        if let best = candidates.max(by: {
            score($0, locales: locales, names: preferredNames) < score($1, locales: locales, names: preferredNames)
        }) {
            return (
                best,
                ResolvedSpeechVoice(
                    identifier: best.identifier,
                    name: best.name,
                    language: best.language,
                    tier: qualityTier(for: best)
                )
            )
        }

        let fallback = AVSpeechSynthesisVoice(language: language.speechLocaleIdentifier)
        let info = fallback.map {
            ResolvedSpeechVoice(
                identifier: $0.identifier,
                name: $0.name,
                language: $0.language,
                tier: .fallback
            )
        }
        return (fallback, info)
    }

    /// Pure scoring function exposed for deterministic unit tests.
    public static func scoreDescriptor(
        identifier: String,
        name: String,
        locale: String,
        tier: VoiceQualityTier,
        language: TargetLanguage
    ) -> Int {
        let locales = preferredLocales(for: language)
        let names = preferredVoiceNames(for: language)

        var points = 0
        switch tier {
        case .premium:  points += 3_000
        case .enhanced: points += 2_000
        case .compact:  points += 1_000
        case .fallback: points += 500
        }

        let lowerID = identifier.lowercased()
        if tier == .compact {
            if lowerID.contains(".compact.") && !lowerID.contains("super-compact") {
                points += 40
            } else if lowerID.contains("super-compact") {
                points += 20
            }
        }

        if let idx = locales.firstIndex(where: { $0.caseInsensitiveCompare(locale) == .orderedSame }) {
            points += max(0, 500 - idx * 100)
        }

        if let nameIdx = names.firstIndex(where: { name.localizedCaseInsensitiveContains($0) }) {
            points += max(0, 80 - nameIdx * 8)
        }

        return points
    }

    private static func qualityTier(for voice: AVSpeechSynthesisVoice) -> VoiceQualityTier {
        switch voice.quality {
        case .premium:  return .premium
        case .enhanced: return .enhanced
        default:        return .compact
        }
    }

    private static func score(_ voice: AVSpeechSynthesisVoice, locales: [String], names: [String]) -> Int {
        let tier = qualityTier(for: voice)
        var points = 0
        switch tier {
        case .premium:  points += 3_000
        case .enhanced: points += 2_000
        default:        points += 1_000
        }

        let id = voice.identifier.lowercased()
        if voice.quality == .default {
            if id.contains(".compact.") && !id.contains("super-compact") {
                points += 40
            } else if id.contains("super-compact") {
                points += 20
            }
        }

        if let idx = locales.firstIndex(where: { $0.caseInsensitiveCompare(voice.language) == .orderedSame }) {
            points += max(0, 500 - idx * 100)
        }

        if let nameIdx = names.firstIndex(where: { voice.name.localizedCaseInsensitiveContains($0) }) {
            points += max(0, 80 - nameIdx * 8)
        }

        return points
    }
}

/// 3-tier pronunciation audio player:
/// 1. Bundled studio neural `.m4a` clips (`Audio/{clipID}.m4a`) when present
/// 2. SHA-256 disk-cached `.m4a` clips in `Caches/PronunciationAudio/`
/// 3. Highest-ranked installed `AVSpeechSynthesisVoice` (`.premium` > `.enhanced` > `.compact`)
///    routed cleanly through `.playback` + `.spokenAudio` (never HFP telephony compression).
@MainActor
@Observable
public final class PronunciationSpeaker: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    public private(set) var isSpeaking = false
    public private(set) var speakingText: String?
    public private(set) var activeVoiceByLanguage: [TargetLanguage: ResolvedSpeechVoice] = [:]

    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var voicesObserver: NSObjectProtocol?
    private var sessionActive = false

    public override init() {
        super.init()
        synthesizer.delegate = self
        synthesizer.usesApplicationAudioSession = true
        refreshAvailableVoices()

        voicesObserver = NotificationCenter.default.addObserver(
            forName: AVSpeechSynthesisVoice.availableVoicesDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAvailableVoices()
            }
        }
    }

    public func activeVoice(for language: TargetLanguage) -> ResolvedSpeechVoice? {
        activeVoiceByLanguage[language]
    }

    public func refreshAvailableVoices() {
        var map: [TargetLanguage: ResolvedSpeechVoice] = [:]
        for lang in TargetLanguage.allCases {
            if let info = VoiceCatalogRanker.bestVoice(for: lang).info {
                map[lang] = info
            }
        }
        activeVoiceByLanguage = map
    }

    /// Plays natural spoken audio for `text`.
    /// Callers should stop any active `.playAndRecord` recording session before invoking
    /// so playback uses full-bandwidth media audio instead of narrowband HFP.
    public func speak(
        _ text: String,
        language: TargetLanguage,
        clipID: String? = nil,
        slow: Bool = false
    ) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        stop()
        activatePlaybackAudioSession()

        // Tier 1: Bundled studio neural .m4a clip
        if let clipID,
           let bundledURL = Bundle.main.url(forResource: clipID, withExtension: "m4a", subdirectory: "Audio"),
           playAudioFile(at: bundledURL, rate: slow ? 0.80 : 1.0, label: cleaned) {
            return
        }

        // Tier 2: Disk-cached neural .m4a clip
        let cachedURL = Self.cacheURL(for: cleaned, language: language)
        if FileManager.default.fileExists(atPath: cachedURL.path),
           playAudioFile(at: cachedURL, rate: slow ? 0.80 : 1.0, label: cleaned) {
            return
        }

        // Tier 3: Highest-ranked on-device voice (Premium > Enhanced > Natural Compact)
        let resolved = VoiceCatalogRanker.bestVoice(for: language)
        if let info = resolved.info {
            activeVoiceByLanguage[language] = info
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = resolved.voice
        utterance.rate = VoiceCatalogRanker.naturalRate(for: language, slow: slow)
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        utterance.preUtteranceDelay = 0.04
        utterance.prefersAssistiveTechnologySettings = false

        isSpeaking = true
        speakingText = cleaned
        synthesizer.speak(utterance)
    }

    public func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        speakingText = nil
        deactivatePlaybackAudioSession()
    }

    // MARK: - Audio Session & Playback Helpers

    private func activatePlaybackAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
            sessionActive = true
            synthesizer.usesApplicationAudioSession = true
        } catch {
            // If session is temporarily busy, let AVSpeechSynthesizer manage its own clean route
            synthesizer.usesApplicationAudioSession = false
        }
    }

    private func deactivatePlaybackAudioSession() {
        synthesizer.usesApplicationAudioSession = true
        guard sessionActive else { return }
        sessionActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func playAudioFile(at url: URL, rate: Float, label: String) -> Bool {
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.enableRate = true
            player.rate = rate
            player.prepareToPlay()
            guard player.play() else { return false }
            self.audioPlayer = player
            self.isSpeaking = true
            self.speakingText = label
            return true
        } catch {
            return false
        }
    }

    public static func cacheURL(for text: String, language: TargetLanguage) -> URL {
        let digest = SHA256.hash(data: Data("\(language.rawValue)|\(text)".utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("PronunciationAudio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("\(digest).m4a")
    }

    // MARK: - Swift 6 Nonisolated Delegates

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.speakingText = nil
            self?.deactivatePlaybackAudioSession()
        }
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.speakingText = nil
            self?.deactivatePlaybackAudioSession()
        }
    }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.audioPlayer = nil
            self?.isSpeaking = false
            self?.speakingText = nil
            self?.deactivatePlaybackAudioSession()
        }
    }
}
