import Foundation

public enum AppConstants {
    public static let defaultBundleID = "com.fayadhkader.saypass"
    public static let defaultAppGroupID = "group.com.fayadhkader.saypass"

    public static var appGroupID: String {
        if let configured = infoString(for: "SAYPASS_APP_GROUP_ID"), !configured.isEmpty {
            return configured
        }
        return defaultAppGroupID
    }

    public static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    public static var supabaseURL: URL? {
        guard let raw = infoString(for: "SAYPASS_SUPABASE_URL"), !raw.isEmpty else {
            return nil
        }
        return URL(string: raw)
    }

    public static var supabaseAnonKey: String? {
        guard let raw = infoString(for: "SAYPASS_SUPABASE_ANON_KEY"), !raw.isEmpty else {
            return nil
        }
        return raw
    }

    public static var llmProvider: String {
        (infoString(for: "SAYPASS_LLM_PROVIDER") ?? "local").lowercased()
    }

    public static var llmAPIKey: String? {
        guard let raw = infoString(for: "SAYPASS_LLM_API_KEY"), !raw.isEmpty else {
            return nil
        }
        return raw
    }

    public static var llmModel: String {
        let configured = infoString(for: "SAYPASS_LLM_MODEL") ?? ""
        return configured.isEmpty ? "gpt-4o-mini" : configured
    }

    public enum DeepLink {
        public static let scheme = "saypass"
        public static let speakStudioURL = URL(string: "saypass://speak")!
        public static let circleURL = URL(string: "saypass://circle")!
        public static let shieldURL = URL(string: "saypass://shield")!
    }

    private static func infoString(for key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String else {
            return nil
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.contains("$(") {
            return nil
        }
        return trimmed
    }
}

public enum SayPassCalendar {
    public static func isoDayString(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func date(fromISODay iso: String, calendar: Calendar = .current) -> Date? {
        let parts = iso.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2])
        else {
            return nil
        }
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    public static func isoWeekKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        let year = comps.yearForWeekOfYear ?? 2026
        let week = comps.weekOfYear ?? 1
        return String(format: "%04d-W%02d", year, week)
    }

    public static func dayOfYearIndex(for date: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    }
}
