import Foundation
import Observation

public struct SharedVoiceClip: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let durationSeconds: Int
    public let promptTitle: String
    public let transcriptSnippet: String
    public let localFilename: String?
    public let recordedAt: Date

    public init(
        id: UUID = UUID(),
        durationSeconds: Int,
        promptTitle: String,
        transcriptSnippet: String,
        localFilename: String? = nil,
        recordedAt: Date = .now
    ) {
        self.id = id
        self.durationSeconds = durationSeconds
        self.promptTitle = promptTitle
        self.transcriptSnippet = transcriptSnippet
        self.localFilename = localFilename
        self.recordedAt = recordedAt
    }

    public var localFileURL: URL? {
        guard let localFilename, !localFilename.isEmpty else { return nil }
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return dir.appendingPathComponent("VoiceClips", isDirectory: true)
            .appendingPathComponent(localFilename)
    }
}

public struct FriendCircleMember: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var displayName: String
    public var language: TargetLanguage
    public var status: DailyUnlockStatus
    public var streak: Int
    public var isCurrentUser: Bool
    public var kudosCount: Int
    public var hasSentKudos: Bool
    public var nudgedToday: Bool
    public var sharedClip: SharedVoiceClip?
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        displayName: String,
        language: TargetLanguage,
        status: DailyUnlockStatus,
        streak: Int,
        isCurrentUser: Bool = false,
        kudosCount: Int = 0,
        hasSentKudos: Bool = false,
        nudgedToday: Bool = false,
        sharedClip: SharedVoiceClip? = nil,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.displayName = displayName
        self.language = language
        self.status = status
        self.streak = streak
        self.isCurrentUser = isCurrentUser
        self.kudosCount = kudosCount
        self.hasSentKudos = hasSentKudos
        self.nudgedToday = nudgedToday
        self.sharedClip = sharedClip
        self.updatedAt = updatedAt
    }

    public var initials: String {
        let parts = displayName
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first.map(String.init) }
        return parts.isEmpty ? "Y" : parts.joined().uppercased()
    }
}

public struct FriendCircle: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var inviteCode: String
    public var groupStreak: Int
    public var members: [FriendCircleMember]
    public var isDemoCircle: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        inviteCode: String,
        groupStreak: Int,
        members: [FriendCircleMember],
        isDemoCircle: Bool = false
    ) {
        self.id = id
        self.name = name
        self.inviteCode = inviteCode
        self.groupStreak = groupStreak
        self.members = members
        self.isDemoCircle = isDemoCircle
    }

    public var unlockedCount: Int {
        members.filter { $0.status == .unlocked }.count
    }

    public var bypassedMembers: [FriendCircleMember] {
        members.filter { $0.status == .bypassed }
    }
}

public enum InviteCodeGenerator {
    private static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    public static func generate(length: Int = 6) -> String {
        String((0..<length).map { _ in alphabet.randomElement() ?? "S" })
    }

    public static func normalize(_ raw: String) -> String {
        raw.uppercased().filter { $0.isLetter || $0.isNumber }
    }
}

/// Manages local-first Friend Streak Circles with 6-character invite codes,
/// mixed-language member pulses, nudges/kudos, Emergency Bypass visibility,
/// and opt-in daily voice clip sharing. Ready to bridge cleanly to `supabase/schema.sql`.
@MainActor
@Observable
public final class FriendCircleService {
    public private(set) var circles: [FriendCircle] = []
    public private(set) var lastActionNotice: String?

    private let defaults: UserDefaults
    private let storageKey = "saypass.circles.v1"

    public init(defaults: UserDefaults = AppConstants.sharedDefaults) {
        self.defaults = defaults
        loadCircles()
    }

    public var primaryCircle: FriendCircle? {
        circles.first
    }

    public func loadCircles() {
        if let data = defaults.data(forKey: storageKey),
           var decoded = try? JSONDecoder().decode([FriendCircle].self, from: data),
           !decoded.isEmpty {
            var migrated = false
            for idx in decoded.indices where decoded[idx].isDemoCircle && decoded[idx].name == "Morning Polyglots" {
                decoded[idx].name = "Daily Crew"
                migrated = true
            }
            circles = decoded
            if migrated { persist() }
            return
        }
        circles = [Self.makeDemoCircle()]
        persist()
    }

    @discardableResult
    public func createCircle(
        name: String,
        userName: String,
        language: TargetLanguage,
        currentStatus: DailyUnlockStatus,
        currentStreak: Int
    ) -> FriendCircle? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let code = InviteCodeGenerator.generate()
        let me = FriendCircleMember(
            displayName: userName.isEmpty ? "You" : userName,
            language: language,
            status: currentStatus,
            streak: currentStreak,
            isCurrentUser: true
        )
        let circle = FriendCircle(
            name: trimmed,
            inviteCode: code,
            groupStreak: currentStatus == .unlocked ? 1 : 0,
            members: [me],
            isDemoCircle: false
        )
        circles.insert(circle, at: 0)
        persist()
        lastActionNotice = "Created \(trimmed) · Code \(code)"
        return circle
    }

    @discardableResult
    public func joinCircle(
        code rawCode: String,
        userName: String,
        language: TargetLanguage,
        currentStatus: DailyUnlockStatus,
        currentStreak: Int
    ) -> Result<FriendCircle, CircleJoinError> {
        let code = InviteCodeGenerator.normalize(rawCode)
        guard code.count == 6 else {
            return .failure(.invalidCodeLength)
        }

        if let existing = circles.first(where: { $0.inviteCode == code }) {
            return .success(existing)
        }

        let circle: FriendCircle
        if code == "SAY72K" {
            circle = Self.makeDemoCircle(
                userName: userName,
                userLanguage: language,
                userStatus: currentStatus,
                userStreak: currentStreak
            )
        } else {
            let me = FriendCircleMember(
                displayName: userName.isEmpty ? "You" : userName,
                language: language,
                status: currentStatus,
                streak: currentStreak,
                isCurrentUser: true
            )
            let partner = FriendCircleMember(
                displayName: "Sam",
                language: language == .spanish ? .french : .spanish,
                status: .unlocked,
                streak: 5,
                isCurrentUser: false,
                kudosCount: 1,
                sharedClip: SharedVoiceClip(
                    durationSeconds: 24,
                    promptTitle: "Morning Coffee Order",
                    transcriptSnippet: "Bonjour ! Je voudrais une baguette tradition..."
                )
            )
            circle = FriendCircle(
                name: "Circle \(code.prefix(3))",
                inviteCode: code,
                groupStreak: 5,
                members: [me, partner],
                isDemoCircle: true
            )
        }

        circles.insert(circle, at: 0)
        persist()
        lastActionNotice = "Joined \(circle.name)."
        return .success(circle)
    }

    public func leaveCircle(_ circle: FriendCircle) {
        circles.removeAll { $0.id == circle.id }
        persist()
        lastActionNotice = "Left \(circle.name)."
    }

    public func syncCurrentUser(
        displayName: String,
        language: TargetLanguage,
        status: DailyUnlockStatus,
        streak: Int,
        sharedClip: SharedVoiceClip? = nil,
        clearClip: Bool = false
    ) {
        var didChange = false
        for idx in circles.indices {
            if let memberIdx = circles[idx].members.firstIndex(where: { $0.isCurrentUser }) {
                circles[idx].members[memberIdx].displayName = displayName.isEmpty ? "You" : displayName
                circles[idx].members[memberIdx].language = language
                circles[idx].members[memberIdx].status = status
                circles[idx].members[memberIdx].streak = streak
                circles[idx].members[memberIdx].updatedAt = .now
                if let sharedClip {
                    circles[idx].members[memberIdx].sharedClip = sharedClip
                } else if clearClip {
                    circles[idx].members[memberIdx].sharedClip = nil
                }
                didChange = true
            }
        }
        if didChange {
            persist()
        }
    }

    public func sendNudge(to memberID: UUID, in circleID: UUID) {
        guard let cIdx = circles.firstIndex(where: { $0.id == circleID }),
              let mIdx = circles[cIdx].members.firstIndex(where: { $0.id == memberID })
        else { return }

        circles[cIdx].members[mIdx].nudgedToday = true
        let name = circles[cIdx].members[mIdx].displayName
        persist()
        lastActionNotice = "Sent a morning nudge to \(name)."
    }

    public func toggleKudos(for memberID: UUID, in circleID: UUID) {
        guard let cIdx = circles.firstIndex(where: { $0.id == circleID }),
              let mIdx = circles[cIdx].members.firstIndex(where: { $0.id == memberID })
        else { return }

        if circles[cIdx].members[mIdx].hasSentKudos {
            circles[cIdx].members[mIdx].hasSentKudos = false
            circles[cIdx].members[mIdx].kudosCount = max(0, circles[cIdx].members[mIdx].kudosCount - 1)
        } else {
            circles[cIdx].members[mIdx].hasSentKudos = true
            circles[cIdx].members[mIdx].kudosCount += 1
        }
        persist()
    }

    public func clearNotice() {
        lastActionNotice = nil
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(circles) else { return }
        defaults.set(data, forKey: storageKey)
    }

    public static func makeDemoCircle(
        userName: String = "You",
        userLanguage: TargetLanguage = .spanish,
        userStatus: DailyUnlockStatus = .locked,
        userStreak: Int = 0
    ) -> FriendCircle {
        FriendCircle(
            name: "Daily Crew",
            inviteCode: "SAY72K",
            groupStreak: 9,
            members: [
                FriendCircleMember(
                    displayName: userName,
                    language: userLanguage,
                    status: userStatus,
                    streak: userStreak,
                    isCurrentUser: true
                ),
                FriendCircleMember(
                    displayName: "Maya",
                    language: .japanese,
                    status: .unlocked,
                    streak: 14,
                    kudosCount: 2,
                    sharedClip: SharedVoiceClip(
                        durationSeconds: 26,
                        promptTitle: "Convenience Store Checkout",
                        transcriptSnippet: "すみません、このお弁当を温めてください。袋はいりません。",
                        recordedAt: Date.now.addingTimeInterval(-3800)
                    ),
                    updatedAt: Date.now.addingTimeInterval(-3800)
                ),
                FriendCircleMember(
                    displayName: "Noah",
                    language: .french,
                    status: .unlocked,
                    streak: 9,
                    kudosCount: 1,
                    sharedClip: SharedVoiceClip(
                        durationSeconds: 31,
                        promptTitle: "At the Boulangerie",
                        transcriptSnippet: "Bonjour ! Je voudrais une baguette tradition et deux croissants.",
                        recordedAt: Date.now.addingTimeInterval(-2100)
                    ),
                    updatedAt: Date.now.addingTimeInterval(-2100)
                ),
                FriendCircleMember(
                    displayName: "Lina",
                    language: .korean,
                    status: .locked,
                    streak: 11,
                    updatedAt: Date.now.addingTimeInterval(-7200)
                )
            ],
            isDemoCircle: true
        )
    }
}

public enum CircleJoinError: LocalizedError, Equatable, Sendable {
    case invalidCodeLength

    public var errorDescription: String? {
        switch self {
        case .invalidCodeLength:
            "Enter a 6-character circle code (for example, SAY72K)."
        }
    }
}
