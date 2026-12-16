# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Stack

Native SwiftUI (iOS 26.0+, Swift 6.0, `@Observable`, `SwiftData`, `AVAudioEngine`, `Speech`, `FamilyControls`, `ManagedSettings`, `ManagedSettingsUI`, `DeviceActivity`, `WidgetKit`, `ActivityKit`), zero external SPM dependencies, deterministic 6-target Xcode project, local-first storage with swappable OpenAI/Gemini HTTP evaluation adapter and Supabase Postgres schema.

## Users

People actively trying to build real spoken fluency in a second language (Spanish, French, Japanese, Korean, or German) who already rely on passive tap-based apps and lose mornings to mindless scrolling on TikTok, Instagram, or YouTube. Most join alongside 2–6 friends in an informal accountability circle.

## Product Purpose

SayPass turns the morning scroll reflex into a daily 20–45 second spoken language ritual. Distracting apps lock automatically each morning via Apple Screen Time and unlock for the rest of the day only after the user speaks aloud in their target language on a realistic daily scenario prompt.

## Positioning

Unlike passive tap-flashcard blockers or single-player screen-time timers, SayPass combines real spoken scenario practice across 5 languages and 3 fluency tiers with a quiet mixed-language Friend Streak Circle—including a weekly 10-second hold Emergency Bypass that marks the day Bypassed and alerts friends, plus opt-in daily voice clip sharing.

## Operating Context

- **Morning unlock ritual:** Executed once each morning (often at home before opening social apps) to avoid forcing spoken prompts in public spaces throughout the day.
- **Emergency bypass edge case:** When genuinely in a library, dorm, or commute, users have 1 Emergency Bypass per week behind a deliberate 10-second press-and-hold gesture; it unlocks apps without preserving the streak and surfaces to their Friend Circle.
- **Local-first v1 prototype:** Runs 100% offline/locally in Simulator and on physical iPhone using Apple's `SFSpeechRecognizer` + smart on-device transcript evaluator, with optional `Config/Secrets.xcconfig` keys to activate an external LLM evaluator or live Supabase friend circles.

## Capabilities and Constraints

- **Languages & Tiers:** Spanish, French, Japanese, Korean, German × Beginner, Intermediate, Advanced.
- **Unlock Mechanic:** Guided daily scenario prompt with collapsible vocabulary hints, level-scaled speaking target (20s / 30s / 40s), live microphone waveform, live speech transcript, evaluation score, and one concise naturalness tip.
- **Screen Time Privacy:** Apple `FamilyControls` opaque tokens remain strictly on-device; friend circles never see which specific apps a user blocked, only language, status (`Unlocked` / `Locked` / `Bypassed`), streak, and optional voice clips.
- **v1 Monetization:** Intentionally 100% free (no paywall or StoreKit friction) to prioritize product craft and friend-group testing first.
- **Simulator Support:** Because Xcode Simulator lacks `FamilyControls` enforcement and live mic hardware in headless sessions, SayPass includes a clean Simulator Demo Speak action and simulated shield toggle so the full end-to-end flow can be verified anywhere.

## Brand Commitments

- **Name:** SayPass (*SayPass: Speak to Unlock Apps*).
- **Aesthetic lineage:** Combines **Latent**'s quiet, dark-first minimalist focus/heatmap restraint with **FajrClub**'s native iOS 26 discipline (zero SaaS chrome, zero emoji clutter, bare unboxed SF Symbols, quiet 1–3 word copy).
- **Privacy & Honesty:** Zero ads, zero fabricated user metrics, secrets strictly gitignored in `Config/Secrets.xcconfig`.

## Product Principles

1. **One ritual, once a morning:** Speak aloud for 20–45 seconds to earn the day—never interrupt users in public every 15 minutes.
2. **Quiet utility over loud gamification:** Calm typography, honest consistency heatmaps, and real speaking progress beat confetti and streak guilt-tripping.
3. **Social stakes without social feed noise:** A tight 2–6 person pulse strip, group streak, 1-tap nudges, and opt-in voice clips create real accountability without becoming another feed to scroll.
4. **Native iOS first:** Standard navigation, Dynamic Type, Reduce Motion, and real system surfaces across every screen and widget.
5. **Local-first resilience:** Every core flow works immediately on-device without mandatory API keys or accounts.

## Accessibility & Inclusion

- Dynamic Type across all text roles (`SF Pro` body/UI + `New York` serif landmarks, 11pt floor).
- Minimum 44×44pt interactive touch targets on all buttons and controls.
- Full `accessibilityReduceMotion` fallbacks across transitions, voice waveforms, and hold-to-bypass rings.
- WCAG AA contrast (≥ 4.5:1 body text, ≥ 3:1 large text) verified across both Dark Studio and Adaptive Light Mode.
