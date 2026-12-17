import Foundation

/// Unlock modalities available for lifting the morning Screen Time shield.
public enum UnlockChallengeMode: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case speak
    case quizSprint
    case phraseBuilder

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .speak: "Speak"
        case .quizSprint: "Quick Quiz"
        case .phraseBuilder: "Build Phrase"
        }
    }

    public var shortSubtitle: String {
        switch self {
        case .speak: "Voice · Full target"
        case .quizSprint: "5 cards · Silent-safe"
        case .phraseBuilder: "3 sentences · Silent-safe"
        }
    }

    public var symbolName: String {
        switch self {
        case .speak: "waveform"
        case .quizSprint: "rectangle.stack"
        case .phraseBuilder: "square.grid.2x2"
        }
    }

    public var isSilentSafe: Bool {
        self != .speak
    }
}

/// Lightweight phrase seed captured from prompts and challenges into the Phrase Vault.
public struct VaultPhraseSeed: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let language: TargetLanguage
    public let phrase: String
    public let meaning: String
    public let romanization: String?
    public let topicTag: String

    public init(
        language: TargetLanguage,
        phrase: String,
        meaning: String,
        romanization: String? = nil,
        topicTag: String = "Daily"
    ) {
        self.id = "\(language.rawValue)|\(phrase.lowercased())"
        self.language = language
        self.phrase = phrase
        self.meaning = meaning
        self.romanization = romanization
        self.topicTag = topicTag
    }
}

/// A 4-choice rapid recall card for Quiet Mode / Quick Quiz Sprint.
public struct QuizCard: Identifiable, Hashable, Sendable {
    public let id: String
    public let seed: VaultPhraseSeed
    public let options: [String]
    public let correctIndex: Int

    public init(id: String? = nil, seed: VaultPhraseSeed, options: [String], correctIndex: Int) {
        self.id = id ?? seed.id
        self.seed = seed
        self.options = options
        self.correctIndex = correctIndex
    }

    public var phrase: String { seed.phrase }
    public var meaning: String { seed.meaning }
    public var romanization: String? { seed.romanization }
    public var language: TargetLanguage { seed.language }
    public var topicTag: String { seed.topicTag }

    /// Returns a fresh copy of this card with shuffled option order (used on anti-cheese re-queue).
    public func reshuffled() -> QuizCard {
        let correctAnswer = options[correctIndex]
        var nextOptions = options.shuffled()
        if nextOptions == options, nextOptions.count > 1 {
            nextOptions.swapAt(0, nextOptions.count - 1)
        }
        let nextIndex = nextOptions.firstIndex(of: correctAnswer) ?? 0
        return QuizCard(id: id, seed: seed, options: nextOptions, correctIndex: nextIndex)
    }
}

public enum QuizAnswerOutcome: Equatable, Sendable {
    case correct(newCombo: Int, clearedCount: Int, targetCount: Int)
    case incorrect(correctAnswer: String, requeuedAt: Int)
}

/// Pure, deterministic anti-cheese state machine for Quick Quiz Sprint:
/// - Must clear `targetCount` (default 5) unique cards correctly.
/// - Wrong answers NEVER advance progress; the missed card is re-queued 2 slots later with reshuffled options.
public struct QuizSprintEngine: Sendable {
    public private(set) var queue: [QuizCard]
    public private(set) var clearedSeeds: [VaultPhraseSeed] = []
    public private(set) var missedSeeds: [VaultPhraseSeed] = []
    public private(set) var clearedIDs: Set<String> = []
    public private(set) var combo: Int = 0
    public private(set) var bestCombo: Int = 0
    public private(set) var totalAttempts: Int = 0
    public private(set) var correctAttempts: Int = 0
    public let targetCount: Int

    public init(cards: [QuizCard], targetCount: Int = 5) {
        self.queue = cards
        self.targetCount = min(targetCount, max(1, cards.count))
    }

    public var currentCard: QuizCard? {
        queue.first
    }

    public var clearedCount: Int {
        clearedIDs.count
    }

    public var isComplete: Bool {
        clearedIDs.count >= targetCount || queue.isEmpty
    }

    public var accuracyPercent: Int {
        guard totalAttempts > 0 else { return 100 }
        return Int((Double(correctAttempts) / Double(totalAttempts) * 100.0).rounded())
    }

    @discardableResult
    public mutating func submit(optionIndex: Int) -> QuizAnswerOutcome? {
        guard !queue.isEmpty else { return nil }
        let card = queue.removeFirst()
        totalAttempts += 1

        if optionIndex == card.correctIndex {
            correctAttempts += 1
            combo += 1
            bestCombo = max(bestCombo, combo)
            if clearedIDs.insert(card.id).inserted {
                clearedSeeds.append(card.seed)
            }
            return .correct(newCombo: combo, clearedCount: clearedIDs.count, targetCount: targetCount)
        } else {
            combo = 0
            if !missedSeeds.contains(where: { $0.id == card.seed.id }) {
                missedSeeds.append(card.seed)
            }
            let requeued = card.reshuffled()
            let insertIndex = min(2, queue.count)
            queue.insert(requeued, at: insertIndex)
            let correctText = card.options.indices.contains(card.correctIndex)
                ? card.options[card.correctIndex]
                : card.meaning
            return .incorrect(correctAnswer: correctText, requeuedAt: insertIndex)
        }
    }
}

/// Individual draggable/tappable word or syllable chip for Build the Phrase.
public struct PhraseTileToken: Identifiable, Hashable, Sendable {
    public let id: String
    public let text: String

    public init(id: String = UUID().uuidString, text: String) {
        self.id = id
        self.text = text
    }
}

/// A scrambled target-language sentence challenge (zero-cheese, keyboard-free).
public struct PhraseBuilderCard: Identifiable, Hashable, Sendable {
    public let id: String
    public let seed: VaultPhraseSeed
    public let orderedChunks: [String]
    public let scrambledTiles: [PhraseTileToken]

    public init(seed: VaultPhraseSeed, orderedChunks: [String], scrambledTiles: [PhraseTileToken]) {
        self.id = seed.id
        self.seed = seed
        self.orderedChunks = orderedChunks
        self.scrambledTiles = scrambledTiles
    }

    public func isCorrectOrder(_ placed: [PhraseTileToken]) -> Bool {
        placed.map(\.text) == orderedChunks
    }
}

/// Builds decks for Quick Quiz Sprint and Build the Phrase directly from `PromptLibrary` + `OnboardingModels`.
public enum ChallengeDeckBuilder {
    /// Collects all unique curated phrases for a given language (prioritizing the user's fluency tier).
    public static func phrasePool(for language: TargetLanguage, tier: FluencyTier) -> [VaultPhraseSeed] {
        var seen: Set<String> = []
        var seeds: [VaultPhraseSeed] = []

        func appendSeed(_ seed: VaultPhraseSeed) {
            if seen.insert(seed.id).inserted {
                seeds.append(seed)
            }
        }

        let orderedTiers: [FluencyTier] = [tier] + FluencyTier.allCases.filter { $0 != tier }
        for currentTier in orderedTiers {
            for prompt in PromptLibrary.prompts(for: language, tier: currentTier) {
                for hint in prompt.vocabularyHints {
                    appendSeed(VaultPhraseSeed(
                        language: language,
                        phrase: hint.phrase,
                        meaning: hint.meaning,
                        romanization: hint.romanization,
                        topicTag: prompt.settingTag
                    ))
                }
            }
        }

        let warmUp = language.onboardingWarmUp
        appendSeed(VaultPhraseSeed(
            language: language,
            phrase: warmUp.phrase,
            meaning: warmUp.meaning,
            romanization: warmUp.romanization,
            topicTag: "Essentials"
        ))

        return seeds
    }

    /// Generates `count` unique 4-choice `QuizCard`s with distinct same-language distractors.
    public static func makeQuizDeck(
        for language: TargetLanguage,
        tier: FluencyTier,
        count: Int = 5,
        prioritizing extraSeeds: [VaultPhraseSeed] = []
    ) -> [QuizCard] {
        let pool = phrasePool(for: language, tier: tier)
        guard !pool.isEmpty else { return [] }

        var chosen: [VaultPhraseSeed] = []
        var chosenIDs: Set<String> = []

        for seed in extraSeeds where seed.language == language {
            if chosen.count < count, chosenIDs.insert(seed.id).inserted {
                chosen.append(seed)
            }
        }

        for seed in pool.shuffled() {
            if chosen.count >= count { break }
            if chosenIDs.insert(seed.id).inserted {
                chosen.append(seed)
            }
        }

        let allMeanings = Array(Set(pool.map(\.meaning)))

        return chosen.map { seed in
            let distractors = allMeanings
                .filter { $0.caseInsensitiveCompare(seed.meaning) != .orderedSame }
                .shuffled()
                .prefix(3)
            let options = ([seed.meaning] + distractors).shuffled()
            let correctIdx = options.firstIndex(of: seed.meaning) ?? 0
            return QuizCard(seed: seed, options: options, correctIndex: correctIdx)
        }
    }

    /// Generates `count` scrambled phrase-assembly cards with 3–6 crisp chunks each.
    public static func makePhraseBuilderDeck(
        for language: TargetLanguage,
        tier: FluencyTier,
        count: Int = 3
    ) -> [PhraseBuilderCard] {
        let pool = phrasePool(for: language, tier: tier)
        let eligible = pool.compactMap { seed -> PhraseBuilderCard? in
            let chunks = splitIntoChunks(seed.phrase, language: language)
            guard chunks.count >= 3 else { return nil }
            let tokens = chunks.enumerated().map { idx, text in
                PhraseTileToken(id: "\(seed.id)#\(idx)", text: text)
            }
            var scrambled = tokens.shuffled()
            if scrambled.map(\.text) == chunks, scrambled.count >= 2 {
                scrambled.swapAt(0, scrambled.count - 1)
            }
            return PhraseBuilderCard(seed: seed, orderedChunks: chunks, scrambledTiles: scrambled)
        }

        return Array(eligible.shuffled().prefix(count))
    }

    /// Splits phrases cleanly into 3–6 learnable tiles for both Latin and Japanese/Korean scripts.
    public static func splitIntoChunks(_ phrase: String, language: TargetLanguage) -> [String] {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if language.usesCharacterBasedCounting {
            let spaceParts = trimmed.split(separator: " ").map(String.init).filter { !$0.isEmpty }
            if spaceParts.count >= 3 && spaceParts.count <= 6 {
                return spaceParts
            }
            let chars = Array(trimmed.filter { !$0.isWhitespace })
            guard chars.count >= 6 else { return spaceParts }
            let targetChunks = min(5, max(3, Int((Double(chars.count) / 3.0).rounded())))
            let baseSize = chars.count / targetChunks
            let remainder = chars.count % targetChunks
            var chunks: [String] = []
            var cursor = 0
            for idx in 0..<targetChunks {
                let len = baseSize + (idx < remainder ? 1 : 0)
                if len > 0, cursor + len <= chars.count {
                    chunks.append(String(chars[cursor..<(cursor + len)]))
                    cursor += len
                }
            }
            return chunks
        }

        let words = trimmed.split(separator: " ").map(String.init)
        if words.count <= 6 {
            return words
        }
        // Pair longer sentences cleanly into 4–5 readable 2-word chunks
        var grouped: [String] = []
        var i = 0
        while i < words.count {
            if i + 1 < words.count && grouped.count < 5 {
                grouped.append("\(words[i]) \(words[i + 1])")
                i += 2
            } else {
                grouped.append(words[i])
                i += 1
            }
        }
        return grouped
    }
}
