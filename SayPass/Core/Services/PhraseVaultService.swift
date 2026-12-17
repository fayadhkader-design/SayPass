import Foundation
import Observation

public enum VaultFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case needsReview
    case favorites
    case mastered

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .all: "All"
        case .needsReview: "Fix Mistakes"
        case .favorites: "Saved"
        case .mastered: "Mastered"
        }
    }
}

/// Persistent phrase entry stored in the learner's personal Phrase Vault.
/// Mastery progresses cleanly across 3 stages: Seen (1/3) -> Recalled (2/3) -> Mastered (3/3).
public struct VaultPhraseEntry: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let language: TargetLanguage
    public let phrase: String
    public let meaning: String
    public let romanization: String?
    public let topicTag: String
    public var masteryLevel: Int
    public var isFavorite: Bool
    public var needsReview: Bool
    public var reviewCount: Int
    public var lastPracticedAt: Date

    public init(
        seed: VaultPhraseSeed,
        masteryLevel: Int = 1,
        isFavorite: Bool = false,
        needsReview: Bool = false,
        reviewCount: Int = 1,
        lastPracticedAt: Date = .now
    ) {
        self.id = seed.id
        self.language = seed.language
        self.phrase = seed.phrase
        self.meaning = seed.meaning
        self.romanization = seed.romanization
        self.topicTag = seed.topicTag
        self.masteryLevel = max(0, min(3, masteryLevel))
        self.isFavorite = isFavorite
        self.needsReview = needsReview
        self.reviewCount = reviewCount
        self.lastPracticedAt = lastPracticedAt
    }

    public var seed: VaultPhraseSeed {
        VaultPhraseSeed(
            language: language,
            phrase: phrase,
            meaning: meaning,
            romanization: romanization,
            topicTag: topicTag
        )
    }

    public var masteryLabel: String {
        if needsReview { return "Needs review" }
        switch masteryLevel {
        case 3: return "Mastered"
        case 2: return "Recalled"
        default: return "Seen"
        }
    }
}

/// Local-first personal Phrase Vault that automatically collects phrases encountered
/// during Speaking, Quick Quiz, and Phrase Builder unlocks and tracks 3-stage SRS mastery.
@MainActor
@Observable
public final class PhraseVaultService {
    public private(set) var entries: [VaultPhraseEntry] = []

    private let defaults: UserDefaults
    private let storageKey = "saypass.phraseVault.v1"

    public init(defaults: UserDefaults = AppConstants.sharedDefaults) {
        self.defaults = defaults
        load()
    }

    public func entries(for language: TargetLanguage, filter: VaultFilter = .all) -> [VaultPhraseEntry] {
        let langEntries = entries
            .filter { $0.language == language }
            .sorted { lhs, rhs in
                if lhs.needsReview != rhs.needsReview { return lhs.needsReview }
                return lhs.lastPracticedAt > rhs.lastPracticedAt
            }

        switch filter {
        case .all:
            return langEntries
        case .needsReview:
            return langEntries.filter { $0.needsReview }
        case .favorites:
            return langEntries.filter { $0.isFavorite }
        case .mastered:
            return langEntries.filter { $0.masteryLevel >= 3 }
        }
    }

    public func totalCount(for language: TargetLanguage) -> Int {
        entries.filter { $0.language == language }.count
    }

    public func masteredCount(for language: TargetLanguage) -> Int {
        entries.filter { $0.language == language && $0.masteryLevel >= 3 }.count
    }

    public func mistakesCount(for language: TargetLanguage) -> Int {
        entries.filter { $0.language == language && $0.needsReview }.count
    }

    public func reviewSeeds(for language: TargetLanguage, limit: Int = 5) -> [VaultPhraseSeed] {
        let prioritized = entries(for: language, filter: .needsReview)
            + entries(for: language, filter: .all).filter { !$0.needsReview }
        var seen: Set<String> = []
        var seeds: [VaultPhraseSeed] = []
        for entry in prioritized {
            if seeds.count >= limit { break }
            if seen.insert(entry.id).inserted {
                seeds.append(entry.seed)
            }
        }
        return seeds
    }

    /// Seeds starter phrases from the user's current language if their Vault is still empty.
    public func ensureStarterPhrases(for language: TargetLanguage, tier: FluencyTier) {
        guard totalCount(for: language) == 0 else { return }
        let starter = Array(ChallengeDeckBuilder.phrasePool(for: language, tier: tier).prefix(4))
        for seed in starter {
            entries.append(VaultPhraseEntry(seed: seed, masteryLevel: 1, reviewCount: 0))
        }
        persist()
    }

    public func recordChallengeResults(cleared: [VaultPhraseSeed], missed: [VaultPhraseSeed]) {
        let missedIDs = Set(missed.map(\.id))

        for seed in missed {
            upsert(seed: seed, delta: -1, markNeedsReview: true)
        }

        for seed in cleared {
            let wasAlsoMissed = missedIDs.contains(seed.id)
            upsert(seed: seed, delta: wasAlsoMissed ? 0 : 1, markNeedsReview: wasAlsoMissed)
        }
        persist()
    }

    public func recordSpeakingPrompt(_ prompt: SpeakingPrompt) {
        for hint in prompt.vocabularyHints {
            let seed = VaultPhraseSeed(
                language: prompt.language,
                phrase: hint.phrase,
                meaning: hint.meaning,
                romanization: hint.romanization,
                topicTag: prompt.settingTag
            )
            upsert(seed: seed, delta: 1, markNeedsReview: false)
        }
        persist()
    }

    public func recordFlashcardOutcome(id: String, remembered: Bool) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[idx].reviewCount += 1
        entries[idx].lastPracticedAt = .now
        if remembered {
            entries[idx].masteryLevel = min(3, entries[idx].masteryLevel + 1)
            entries[idx].needsReview = false
        } else {
            entries[idx].masteryLevel = max(0, entries[idx].masteryLevel - 1)
            entries[idx].needsReview = true
        }
        persist()
    }

    public func setFavorite(id: String, isFavorite: Bool) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[idx].isFavorite = isFavorite
        persist()
    }

    public func toggleFavorite(id: String) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[idx].isFavorite.toggle()
        persist()
    }

    // MARK: - Persistence

    private func upsert(seed: VaultPhraseSeed, delta: Int, markNeedsReview: Bool) {
        if let idx = entries.firstIndex(where: { $0.id == seed.id }) {
            entries[idx].masteryLevel = max(0, min(3, entries[idx].masteryLevel + delta))
            entries[idx].needsReview = markNeedsReview
            entries[idx].reviewCount += 1
            entries[idx].lastPracticedAt = .now
        } else {
            let initialMastery = markNeedsReview ? 0 : max(1, min(3, 1 + max(0, delta)))
            entries.append(VaultPhraseEntry(
                seed: seed,
                masteryLevel: initialMastery,
                needsReview: markNeedsReview,
                reviewCount: 1,
                lastPracticedAt: .now
            ))
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([VaultPhraseEntry].self, from: data)
        else {
            entries = []
            return
        }
        entries = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
