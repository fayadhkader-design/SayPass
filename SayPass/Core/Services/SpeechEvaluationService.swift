import Foundation

public protocol SpeechEvaluating: Sendable {
    func evaluate(
        transcript: String,
        durationSeconds: Int,
        prompt: SpeakingPrompt,
        isSimulatorDemo: Bool
    ) async -> EvaluationResult
}

/// Deterministic on-device transcript evaluator supporting all 5 languages (including CJK scripts)
/// with zero API key requirement and instant feedback.
public struct OnDeviceSpeechEvaluator: SpeechEvaluating, Sendable {
    public init() {}

    public func evaluate(
        transcript: String,
        durationSeconds: Int,
        prompt: SpeakingPrompt,
        isSimulatorDemo: Bool = false
    ) async -> EvaluationResult {
        evaluateSync(
            transcript: transcript,
            durationSeconds: durationSeconds,
            prompt: prompt,
            source: isSimulatorDemo ? .simulatorDemo : .onDevice
        )
    }

    public func evaluateSync(
        transcript: String,
        durationSeconds: Int,
        prompt: SpeakingPrompt,
        source: EvaluatorSource = .onDevice
    ) -> EvaluationResult {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        let language = prompt.language
        let tier = prompt.tier
        let targetSeconds = tier.targetSpeakingSeconds
        let minUnits = tier.minimumUnits(for: language)

        guard !trimmed.isEmpty else {
            return EvaluationResult(
                passed: false,
                score: 0,
                durationSeconds: durationSeconds,
                unitCount: 0,
                matchedKeywords: [],
                transcript: "",
                strengthNote: "No speech detected yet.",
                improvementTip: "Hold your phone naturally and speak clearly in \(language.displayName).",
                source: source
            )
        }

        let unitCount = Self.countLexicalUnits(in: trimmed, language: language)
        let matchedKeywords = Self.matchKeywords(in: trimmed, prompt: prompt)
        let targetLanguageValid = Self.looksLikeTargetLanguage(
            trimmed,
            language: language,
            matchedKeywordCount: matchedKeywords.count
        )

        let durationFloor = max(8, Int((Double(targetSeconds) * 0.65).rounded()))
        let durationRatio = min(1.0, Double(durationSeconds) / Double(max(1, targetSeconds)))
        let lexicalRatio = min(1.0, Double(unitCount) / Double(max(1, minUnits)))
        let keywordTarget = max(1, min(3, prompt.expectedKeywords.count))
        let keywordRatio = min(1.0, Double(matchedKeywords.count) / Double(keywordTarget))

        var rawScore = Int((durationRatio * 35 + lexicalRatio * 40 + keywordRatio * 25).rounded())
        if !targetLanguageValid {
            rawScore = min(rawScore, 34)
        }
        let clampedScore = max(0, min(100, rawScore))

        let metLengthAndTime =
            (unitCount >= minUnits && durationSeconds >= durationFloor) ||
            (unitCount >= Int((Double(minUnits) * 1.35).rounded()) && durationSeconds >= 8)

        let passed = targetLanguageValid && metLengthAndTime && clampedScore >= 62

        let strengthNote: String
        let improvementTip: String

        if !targetLanguageValid {
            strengthNote = "Audio captured cleanly."
            improvementTip = "Switch fully into \(language.displayName) — tap Hints if you want an opener."
        } else if !passed {
            if durationSeconds < durationFloor {
                strengthNote = "Good start in \(language.displayName)."
                improvementTip = "Aim for at least \(durationFloor) seconds — add one extra detail to your answer."
            } else {
                strengthNote = "Steady pacing in \(language.displayName)."
                improvementTip = Self.suggestUnusedHint(for: prompt, transcript: trimmed)
                    ?? "Expand with one more complete sentence to lock in your pass."
            }
        } else {
            if matchedKeywords.count >= 2 && durationSeconds >= targetSeconds {
                strengthNote = "Clear, natural \(language.displayName) flow right on topic."
            } else if matchedKeywords.count >= 1 {
                strengthNote = "Strong scenario vocabulary and steady cadence."
            } else {
                strengthNote = "Confident spoken response in \(language.displayName)."
            }

            if let hintTip = Self.suggestUnusedHint(for: prompt, transcript: trimmed) {
                improvementTip = hintTip
            } else {
                improvementTip = "Next time, add a quick follow-up question to keep the conversation going."
            }
        }

        return EvaluationResult(
            passed: passed,
            score: clampedScore,
            durationSeconds: durationSeconds,
            unitCount: unitCount,
            matchedKeywords: matchedKeywords,
            transcript: trimmed,
            strengthNote: strengthNote,
            improvementTip: improvementTip,
            source: source
        )
    }

    // MARK: - Language & Unit Helpers

    public static func countLexicalUnits(in text: String, language: TargetLanguage) -> Int {
        switch language {
        case .japanese:
            return text.unicodeScalars.filter { scalar in
                (0x3040...0x30FF).contains(scalar.value) || // Hiragana & Katakana
                (0x4E00...0x9FFF).contains(scalar.value)    // Kanji
            }.count
        case .korean:
            return text.unicodeScalars.filter { scalar in
                (0xAC00...0xD7AF).contains(scalar.value) || // Hangul Syllables
                (0x1100...0x11FF).contains(scalar.value) ||
                (0x3130...0x318F).contains(scalar.value)
            }.count
        case .spanish, .french, .german:
            let tokens = text.components(separatedBy: CharacterSet.letters.inverted)
                .filter { !$0.isEmpty }
            return tokens.count
        }
    }

    public static func matchKeywords(in transcript: String, prompt: SpeakingPrompt) -> [String] {
        let normalizedTranscript = normalize(transcript, language: prompt.language)
        var matched: [String] = []
        for keyword in prompt.expectedKeywords {
            let normKey = normalize(keyword, language: prompt.language)
            if !normKey.isEmpty, normalizedTranscript.contains(normKey) {
                matched.append(keyword)
            }
        }
        return matched
    }

    public static func looksLikeTargetLanguage(
        _ text: String,
        language: TargetLanguage,
        matchedKeywordCount: Int
    ) -> Bool {
        let letterScalars = text.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        guard !letterScalars.isEmpty else { return false }

        switch language {
        case .japanese:
            let jpCount = countLexicalUnits(in: text, language: .japanese)
            return Double(jpCount) / Double(letterScalars.count) >= 0.45
        case .korean:
            let koCount = countLexicalUnits(in: text, language: .korean)
            return Double(koCount) / Double(letterScalars.count) >= 0.45
        case .spanish, .french, .german:
            if matchedKeywordCount >= 1 { return true }
            let words = Set(
                normalize(text, language: language)
                    .components(separatedBy: CharacterSet.letters.inverted)
                    .filter { !$0.isEmpty }
            )
            let targetMarkers = languageMarkers(for: language)
            let englishMarkers: Set<String> = [
                "the", "and", "with", "this", "that", "from", "have", "would", "could",
                "should", "about", "there", "their", "morning", "today", "please", "because"
            ]
            let targetHits = words.intersection(targetMarkers).count
            let englishHits = words.intersection(englishMarkers).count
            if targetHits >= 2 { return true }
            if englishHits >= 3 && targetHits == 0 { return false }
            return targetHits >= 1 || words.count <= 6
        }
    }

    private static func normalize(_ text: String, language: TargetLanguage) -> String {
        if language.usesCharacterBasedCounting {
            return text.lowercased()
        }
        return text
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: language.speechLocaleIdentifier))
            .lowercased()
    }

    private static func suggestUnusedHint(for prompt: SpeakingPrompt, transcript: String) -> String? {
        let normTranscript = normalize(transcript, language: prompt.language)
        for hint in prompt.vocabularyHints {
            let normPhrase = normalize(hint.phrase, language: prompt.language)
            let probe = String(normPhrase.prefix(min(10, normPhrase.count)))
            if !probe.isEmpty, !normTranscript.contains(probe) {
                return "Try weaving in \"\(hint.phrase)\" (\(hint.meaning.lowercased()))."
            }
        }
        return nil
    }

    private static func languageMarkers(for language: TargetLanguage) -> Set<String> {
        switch language {
        case .spanish:
            return ["el", "la", "los", "las", "un", "una", "de", "que", "en", "por", "para", "con", "hola", "buenos", "gracias", "quiero", "estoy", "voy", "muy", "pero", "hoy", "manana", "mi", "mis"]
        case .french:
            return ["le", "la", "les", "un", "une", "des", "de", "du", "je", "tu", "nous", "vous", "est", "avec", "pour", "dans", "bonjour", "merci", "tres", "mais", "aujourd", "matin", "pas", "suis"]
        case .german:
            return ["der", "die", "das", "ein", "eine", "und", "ich", "du", "wir", "ist", "mit", "fur", "nicht", "bitte", "danke", "hallo", "guten", "morgen", "heute", "aber", "sehr", "haben", "kann"]
        case .japanese, .korean:
            return []
        }
    }
}

/// Swappable cloud LLM evaluator supporting OpenAI (`gpt-4o-mini` etc.) and Google Gemini
/// via gitignored `Config/Secrets.xcconfig`, with automatic fallback to `OnDeviceSpeechEvaluator`.
public struct HybridSpeechEvaluator: SpeechEvaluating, Sendable {
    private let fallback = OnDeviceSpeechEvaluator()
    private let provider: String
    private let apiKey: String?
    private let model: String

    public init(
        provider: String = AppConstants.llmProvider,
        apiKey: String? = AppConstants.llmAPIKey,
        model: String = AppConstants.llmModel
    ) {
        self.provider = provider.lowercased()
        self.apiKey = apiKey
        self.model = model
    }

    public func evaluate(
        transcript: String,
        durationSeconds: Int,
        prompt: SpeakingPrompt,
        isSimulatorDemo: Bool = false
    ) async -> EvaluationResult {
        let localResult = await fallback.evaluate(
            transcript: transcript,
            durationSeconds: durationSeconds,
            prompt: prompt,
            isSimulatorDemo: isSimulatorDemo
        )

        guard !isSimulatorDemo,
              let apiKey,
              !apiKey.isEmpty,
              provider == "openai" || provider == "gemini",
              !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return localResult
        }

        if provider == "openai",
           let remote = await callOpenAI(
               apiKey: apiKey,
               transcript: transcript,
               durationSeconds: durationSeconds,
               prompt: prompt,
               local: localResult
           ) {
            return remote
        }

        if provider == "gemini",
           let remote = await callGemini(
               apiKey: apiKey,
               transcript: transcript,
               durationSeconds: durationSeconds,
               prompt: prompt,
               local: localResult
           ) {
            return remote
        }

        return localResult
    }

    private func gradingInstruction(transcript: String, durationSeconds: Int, prompt: SpeakingPrompt) -> String {
        """
        Evaluate a spoken language response for a daily unlock ritual.
        Target language: \(prompt.language.displayName) (\(prompt.tier.displayName) level).
        Scenario: \(prompt.scenario)
        Spoken duration: \(durationSeconds)s (target: \(prompt.tier.targetSpeakingSeconds)s).
        Transcript: "\(transcript)"

        Return strict JSON with keys:
        - passed (boolean: true if genuinely spoken in \(prompt.language.displayName) and reasonably addresses the scenario)
        - score (integer 0-100)
        - strengthNote (1 concise sentence, max 14 words)
        - improvementTip (1 concrete phrasing or vocabulary suggestion, max 18 words)
        """
    }

    private struct RemotePayload: Decodable {
        let passed: Bool
        let score: Int
        let strengthNote: String
        let improvementTip: String
    }

    private func callOpenAI(
        apiKey: String,
        transcript: String,
        durationSeconds: Int,
        prompt: SpeakingPrompt,
        local: EvaluationResult
    ) async -> EvaluationResult? {
        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "response_format": ["type": "json_object"],
            "messages": [
                ["role": "system", "content": "You are a concise, encouraging language coach. Output valid JSON only."],
                ["role": "user", "content": gradingInstruction(transcript: transcript, durationSeconds: durationSeconds, prompt: prompt)]
            ]
        ]

        guard let encoded = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        req.httpBody = encoded

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String,
              let contentData = content.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(RemotePayload.self, from: contentData)
        else {
            return nil
        }

        return EvaluationResult(
            passed: parsed.passed,
            score: max(0, min(100, parsed.score)),
            durationSeconds: durationSeconds,
            unitCount: local.unitCount,
            matchedKeywords: local.matchedKeywords,
            transcript: local.transcript,
            strengthNote: parsed.strengthNote,
            improvementTip: parsed.improvementTip,
            source: .openAI
        )
    }

    private func callGemini(
        apiKey: String,
        transcript: String,
        durationSeconds: Int,
        prompt: SpeakingPrompt,
        local: EvaluationResult
    ) async -> EvaluationResult? {
        let geminiModel = model.contains("gemini") ? model : "gemini-2.0-flash"
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(geminiModel):generateContent?key=\(apiKey)") else {
            return nil
        }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "contents": [
                ["parts": [["text": gradingInstruction(transcript: transcript, durationSeconds: durationSeconds, prompt: prompt)]]]
            ],
            "generationConfig": [
                "responseMimeType": "application/json"
            ]
        ]

        guard let encoded = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        req.httpBody = encoded

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let text = parts.first?["text"] as? String,
              let textData = text.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(RemotePayload.self, from: textData)
        else {
            return nil
        }

        return EvaluationResult(
            passed: parsed.passed,
            score: max(0, min(100, parsed.score)),
            durationSeconds: durationSeconds,
            unitCount: local.unitCount,
            matchedKeywords: local.matchedKeywords,
            transcript: local.transcript,
            strengthNote: parsed.strengthNote,
            improvementTip: parsed.improvementTip,
            source: .gemini
        )
    }
}
