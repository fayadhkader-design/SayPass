# SayPass

> **Speak aloud to unlock your morning.**
> Native iOS 26 app that locks distracting apps each morning via Apple Screen Time (`FamilyControls`, `ManagedSettings`, `DeviceActivity`) until you complete a 20–45 second spoken language scenario—paired with a quiet Friend Streak Circle, 12-week speaking heatmap, Lock Screen widgets, and Dynamic Island Live Activity.

---

## Core Experience

1. **Daily Morning Lock (`FamilyControls` + `DeviceActivity`):** Selected apps automatically lock every morning at your chosen reset hour. One completed speaking prompt unlocks them for the rest of the day—avoiding awkward speaking prompts in public throughout the afternoon.
2. **Guided Scenario Speaking Studio (`AVAudioEngine` + `Speech`):** Curated real-world scenarios across **Spanish, French, Japanese, Korean, and German** (Beginner / Intermediate / Advanced) with collapsible vocabulary hints, live acoustic cadence bars, real-time speech transcription, and concise fluency feedback.
3. **Weekly Emergency Bypass:** Need an app in a quiet library or commute? Users get **1 Emergency Bypass per week** behind a deliberate 10-second hold gesture—logging the day as `Bypassed` (no streak credit) and surfacing it to their Friend Circle.
4. **Friend Streak Circle:** Mix languages inside a tight 2–6 person circle using 6-character join codes (`SAY72K`). Track daily status (`Unlocked` / `Locked` / `Bypassed`), shared circle streaks, 1-tap `Nudge` / `Kudos`, and optional daily voice clips played inline.
5. **Latent-Inspired Quiet Studio UI:** Dark-first obsidian canvas with Adaptive Light Mode, oversized tabular numerals, a 12-week speaking consistency heatmap, 1-tap exportable streak proof cards, and zero SaaS clutter.

---

## Native iOS 26 / Swift 6 Architecture

Built for **Xcode 26.6** (`iOS 26.0+`, `Swift 6.0`) with **6 native targets** and **zero third-party SPM dependencies**:

| Target | Bundle Suffix | Responsibility |
|---|---|---|
| `SayPass` | *(base)* | Main SwiftUI app (`Today`, `Circle`, `Shield`, Speaking Studio, Onboarding, Settings) |
| `SayPassWidgets` | `.widgets` | Home Screen Small/Medium widgets, Lock Screen accessories, Dynamic Island Live Activity |
| `SayPassMonitor` | `.monitor` | `DeviceActivityMonitor` daily morning lock re-engagement |
| `SayPassShieldConfig` | `.shield-config` | Custom Quiet Studio Screen Time shield over blocked apps |
| `SayPassShieldAction` | `.shield-action` | Routes Shield taps via notification deep link straight into Speaking Studio |
| `SayPassTests` | `.tests` | XCTest suite covering prompts, speech evaluator, streaks, heatmap, bypass policy & circles |

### Repository Layout

```text
saypass/
├── Config/
│   ├── Base.xcconfig                 # Single-line APP_BUNDLE_ID & APP_GROUP_ID
│   └── Secrets.xcconfig.example      # Copy to gitignored Config/Secrets.xcconfig for Team ID / API keys
├── Shared/                           # Shared models, prompt library, App Group snapshots & Live Activity
├── SharedShield/                     # Shared Screen Time config, bypass policy & ManagedSettings store
├── SayPass/                          # Main SwiftUI iOS app
│   ├── App/                          # SayPassApp, AppState, RootTabView
│   ├── Core/
│   │   ├── DesignSystem/             # SayPassTheme, VoiceCadenceWave, SpeakingHeatmap, StreakShareCard
│   │   ├── Persistence/              # SwiftData DailySessionLog, StreakCalculator, UserPreferences
│   │   └── Services/                 # SpeechCaptureService, SpeechEvaluationService, ShieldService, CircleService
│   ├── Features/                     # Onboarding, Today, SpeakingStudio, Circle, Shield, Settings
│   └── Resources/                    # Assets.xcassets, Info.plist, Entitlements, PrivacyInfo.xcprivacy
├── SayPassWidgets/                   # WidgetKit + ActivityKit Live Activity extension
├── SayPassMonitor/                   # DeviceActivityMonitor extension
├── SayPassShieldConfig/              # ShieldConfigurationDataSource extension
├── SayPassShieldAction/              # ShieldActionDelegate extension
├── SayPassTests/                     # Unit tests
├── supabase/schema.sql               # Postgres + RLS schema for live Friend Circles
├── scripts/generate_xcodeproj.py     # Deterministic Xcode project generator
├── PRODUCT.md                        # Product specification
└── DESIGN.md                         # "Quiet Studio" design system reference
```

---

## Quickstart

Works **100% out-of-the-box** in the iOS Simulator or on a physical iPhone with zero API keys required (includes on-device Apple Speech + smart local evaluator, pre-seeded demo circle `SAY72K`, and a Simulator Demo Speak button).

```bash
# 1. Regenerate Xcode project if adding/removing files
python3 scripts/generate_xcodeproj.py

# 2. Build all 6 targets for iOS Simulator
xcodebuild -project SayPass.xcodeproj -scheme SayPass \
  -destination 'generic/platform=iOS Simulator' build

# 3. Run unit tests
xcodebuild -project SayPass.xcodeproj -scheme SayPass \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

### Optional: Physical Device Signing, External LLM Grading, or Live Supabase

```bash
cp Config/Secrets.xcconfig.example Config/Secrets.xcconfig
# Set DEVELOPMENT_TEAM, optional LLM_PROVIDER (openai/gemini) + LLM_API_KEY,
# and optional SUPABASE_URL + SUPABASE_ANON_KEY.
```

> **Security Hygiene:** `Config/Secrets.xcconfig` is strictly gitignored. Never commit API keys, signing certificates, or service role tokens.
