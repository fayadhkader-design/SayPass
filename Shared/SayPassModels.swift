import Foundation

public enum TargetLanguage: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case spanish
    case french
    case japanese
    case korean
    case german

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .spanish: "Spanish"
        case .french: "French"
        case .japanese: "Japanese"
        case .korean: "Korean"
        case .german: "German"
        }
    }

    public var nativeName: String {
        switch self {
        case .spanish: "Español"
        case .french: "Français"
        case .japanese: "日本語"
        case .korean: "한국어"
        case .german: "Deutsch"
        }
    }

    public var shortCode: String {
        switch self {
        case .spanish: "ES"
        case .french: "FR"
        case .japanese: "JA"
        case .korean: "KO"
        case .german: "DE"
        }
    }

    public var speechLocaleIdentifier: String {
        switch self {
        case .spanish: "es-ES"
        case .french: "fr-FR"
        case .japanese: "ja-JP"
        case .korean: "ko-KR"
        case .german: "de-DE"
        }
    }

    public var usesCharacterBasedCounting: Bool {
        switch self {
        case .japanese, .korean: true
        case .spanish, .french, .german: false
        }
    }

    public var morningGreeting: String {
        switch self {
        case .spanish: "Buenos días"
        case .french: "Bonjour"
        case .japanese: "おはようございます"
        case .korean: "좋은 아침이에요"
        case .german: "Guten Morgen"
        }
    }
}

public enum FluencyTier: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case beginner
    case intermediate
    case advanced

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .beginner: "Beginner"
        case .intermediate: "Intermediate"
        case .advanced: "Advanced"
        }
    }

    public var subtitle: String {
        switch self {
        case .beginner: "Everyday phrases, 20s target"
        case .intermediate: "Natural conversation, 30s target"
        case .advanced: "Nuanced opinions, 40s target"
        }
    }

    public var targetSpeakingSeconds: Int {
        switch self {
        case .beginner: 20
        case .intermediate: 30
        case .advanced: 40
        }
    }

    /// Minimum lexical units (words for Latin scripts; meaningful chars/syllables for JA/KO).
    public func minimumUnits(for language: TargetLanguage) -> Int {
        if language.usesCharacterBasedCounting {
            switch self {
            case .beginner: 16
            case .intermediate: 28
            case .advanced: 42
            }
        } else {
            switch self {
            case .beginner: 10
            case .intermediate: 18
            case .advanced: 26
            }
        }
    }
}

public struct PromptHint: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let phrase: String
    public let meaning: String
    public let romanization: String?

    public init(phrase: String, meaning: String, romanization: String? = nil) {
        self.id = "\(phrase)|\(meaning)"
        self.phrase = phrase
        self.meaning = meaning
        self.romanization = romanization
    }
}

public struct SpeakingPrompt: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let language: TargetLanguage
    public let tier: FluencyTier
    public let title: String
    public let scenario: String
    public let settingTag: String
    public let vocabularyHints: [PromptHint]
    public let expectedKeywords: [String]
    public let sampleResponse: String

    public init(
        id: String,
        language: TargetLanguage,
        tier: FluencyTier,
        title: String,
        scenario: String,
        settingTag: String,
        vocabularyHints: [PromptHint],
        expectedKeywords: [String],
        sampleResponse: String
    ) {
        self.id = id
        self.language = language
        self.tier = tier
        self.title = title
        self.scenario = scenario
        self.settingTag = settingTag
        self.vocabularyHints = vocabularyHints
        self.expectedKeywords = expectedKeywords
        self.sampleResponse = sampleResponse
    }
}

public enum DailyUnlockStatus: String, Codable, Hashable, Sendable {
    case locked
    case unlocked
    case bypassed

    public var label: String {
        switch self {
        case .locked: "Locked"
        case .unlocked: "Unlocked"
        case .bypassed: "Bypassed"
        }
    }
}

public enum EvaluatorSource: String, Codable, Hashable, Sendable {
    case onDevice
    case openAI
    case gemini
    case simulatorDemo

    public var label: String {
        switch self {
        case .onDevice: "On-device check"
        case .openAI: "AI fluency check"
        case .gemini: "AI fluency check"
        case .simulatorDemo: "Demo check"
        }
    }
}

public struct EvaluationResult: Codable, Hashable, Sendable {
    public let passed: Bool
    public let score: Int
    public let durationSeconds: Int
    public let unitCount: Int
    public let matchedKeywords: [String]
    public let transcript: String
    public let strengthNote: String
    public let improvementTip: String
    public let source: EvaluatorSource

    public init(
        passed: Bool,
        score: Int,
        durationSeconds: Int,
        unitCount: Int,
        matchedKeywords: [String],
        transcript: String,
        strengthNote: String,
        improvementTip: String,
        source: EvaluatorSource
    ) {
        self.passed = passed
        self.score = score
        self.durationSeconds = durationSeconds
        self.unitCount = unitCount
        self.matchedKeywords = matchedKeywords
        self.transcript = transcript
        self.strengthNote = strengthNote
        self.improvementTip = improvementTip
        self.source = source
    }
}

public enum AppearancePreference: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case dark
    case system
    case light

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .dark: "Dark Studio"
        case .system: "System"
        case .light: "Light"
        }
    }
}

public struct HeatmapDay: Identifiable, Hashable, Sendable {
    public let id: String
    public let dateISO: String
    public let date: Date
    public let status: DailyUnlockStatus
    public let durationSeconds: Int

    public init(dateISO: String, date: Date, status: DailyUnlockStatus, durationSeconds: Int) {
        self.id = dateISO
        self.dateISO = dateISO
        self.date = date
        self.status = status
        self.durationSeconds = durationSeconds
    }

    /// 0 = none/locked, 1...4 = unlocked duration intensity, -1 = bypassed
    public var intensityLevel: Int {
        switch status {
        case .locked:
            return 0
        case .bypassed:
            return -1
        case .unlocked:
            switch durationSeconds {
            case ..<20: return 1
            case 20..<32: return 2
            case 32..<48: return 3
            default: return 4
            }
        }
    }
}
