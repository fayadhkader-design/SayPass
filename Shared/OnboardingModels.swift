import Foundation

public struct WarmUpPhrase: Hashable, Sendable {
    public let phrase: String
    public let romanization: String?
    public let meaning: String
    public let matchTokens: [String]

    public init(phrase: String, romanization: String?, meaning: String, matchTokens: [String]) {
        self.phrase = phrase
        self.romanization = romanization
        self.meaning = meaning
        self.matchTokens = matchTokens
    }
}

public extension TargetLanguage {
    /// Low-friction 3-second warm-up utterance used for the live First Speaking Moment in onboarding.
    var onboardingWarmUp: WarmUpPhrase {
        switch self {
        case .spanish:
            WarmUpPhrase(
                phrase: "Buenos días, un café por favor.",
                romanization: "BWEH-nohs DEE-ahs, oon kah-FEH por fah-VOR",
                meaning: "Good morning, a coffee please.",
                matchTokens: ["buenos", "dias", "días", "cafe", "café", "favor", "hola"]
            )
        case .french:
            WarmUpPhrase(
                phrase: "Bonjour, un café s'il vous plaît.",
                romanization: "bohn-ZHOOR, uhn kah-FEH seel voo PLEH",
                meaning: "Hello, a coffee please.",
                matchTokens: ["bonjour", "cafe", "café", "plait", "plaît", "merci", "salut"]
            )
        case .japanese:
            WarmUpPhrase(
                phrase: "おはようございます。",
                romanization: "Ohayō gozaimasu",
                meaning: "Good morning.",
                matchTokens: ["おはよう", "ござい", "こんにちは", "お願い", "ありがとう"]
            )
        case .korean:
            WarmUpPhrase(
                phrase: "안녕하세요, 커피 한 잔 주세요.",
                romanization: "Annyeonghaseyo, keopi han jan juseyo",
                meaning: "Hello, one coffee please.",
                matchTokens: ["안녕", "커피", "주세요", "좋은", "아침"]
            )
        case .german:
            WarmUpPhrase(
                phrase: "Guten Morgen, einen Kaffee bitte.",
                romanization: "GOO-ten MOR-gen, EYE-nen KAH-feh BIT-teh",
                meaning: "Good morning, a coffee please.",
                matchTokens: ["guten", "morgen", "kaffee", "bitte", "hallo", "danke"]
            )
        }
    }
}

public enum MorningScrollOption: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case fifteen = 15
    case thirty = 30
    case sixty = 60
    case ninety = 90

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .fifteen: "15 min"
        case .thirty: "30 min"
        case .sixty: "1 hr"
        case .ninety: "90+ min"
        }
    }

    public var subtitle: String {
        switch self {
        case .fifteen: "A quick check in bed"
        case .thirty: "Half an hour before coffee"
        case .sixty: "An hour gone before standing up"
        case .ninety: "Lost in the morning feed"
        }
    }
}

/// Transparent arithmetic projection derived directly from the user's self-reported
/// morning scroll habit and chosen SayPass daily speaking duration.
public struct ScrollToFluencyProjection: Hashable, Sendable {
    public let morningScrollMinutes: Int
    public let yearlyScrollHours: Int
    public let yearlyScrollDays: Double
    public let yearlySpokenMinutes: Int
    public let yearlyConversations: Int
    public let estimatedSpokenWordsPerYear: Int

    public init(morningScrollMinutes: Int, targetSpeakingSeconds: Int) {
        let clampedMinutes = max(5, morningScrollMinutes)
        let clampedSeconds = max(15, targetSpeakingSeconds)
        self.morningScrollMinutes = clampedMinutes
        self.yearlyScrollHours = Int((Double(clampedMinutes * 365) / 60.0).rounded())
        self.yearlyScrollDays = (Double(clampedMinutes * 365) / 1440.0 * 10).rounded() / 10.0
        self.yearlyConversations = 365
        self.yearlySpokenMinutes = Int((Double(clampedSeconds * 365) / 60.0).rounded())
        // ~1.4 spoken words/second at relaxed learner cadence
        let wordsPerSession = Int((Double(clampedSeconds) * 1.4).rounded())
        self.estimatedSpokenWordsPerYear = wordsPerSession * 365
    }
}
