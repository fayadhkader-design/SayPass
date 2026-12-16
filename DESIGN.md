# SayPass Design System — "Quiet Studio"

SayPass is a calm, native iOS 26 speak-to-unlock language utility built in the intersection of **Latent**'s minimalist dark focus aesthetic and **FajrClub**'s native Apple HIG discipline.

## Aesthetic Principles

1. **Latent-first Dark Studio, Adaptive Light Mode:** Defaults to warm obsidian (`#0A0A0C`) with muted graphite surfaces (`#141417`) for quiet morning focus, while adapting cleanly to warm alabaster (`#F6F4EF`) in Light Mode (switchable between Dark, System, and Light in Settings). The full-screen **Speaking Studio** remains pitch-black OLED (`#000000`) to isolate voice focus.
2. **Native iOS first, zero SaaS chrome:** No radial spotlight halos, no nested cards inside cards, no 1px bordered boxes around every row, and no ALL-CAPS tracked kicker/eyebrow labels above headings.
3. **Restrained semantic color:** Color communicates state only—warm amber-sand for active voice & primary speaking CTA, quiet sage for unlocked/passed states & heatmap activity, muted slate for engaged Shield protection, and muted terracotta for bypassed/destructive actions.
4. **Quiet human copy:** Controls name their action in 1–3 clear words (`Start Speaking`, `Choose Apps`, `Send Nudge`). Never expose internal SDK names, API terms, or filler slogans.
5. **Signature SayPass visual grammar:**
   - **VoiceCadenceWave** — architectural vertical acoustic bars driven by real microphone decibels (`AVAudioEngine`) with gentle idle breathing.
   - **Speaking Consistency Heatmap** — 12-week Latent-style modular activity matrix showing daily speaking duration intensity and bypassed days at a glance.
   - **Circle Pulse Strip** — understated horizontal avatar rings in `Circle` displaying `Unlocked`, `Locked`, and `Bypassed` status plus inline opt-in voice clip playback.
   - **Streak Proof Share Card** — clean, exportable card (`Day 14 · Spanish · SayPass`) for sharing milestones without clutter.

## Color Tokens (`SayPassTheme`)

| Token | Dark Studio (Default) | Adaptive Light | Role |
|---|---|---|---|
| `canvas` | `#0A0A0C` | `#F6F4EF` | Primary screen canvas (warm obsidian / warm alabaster) |
| `surface` | `#141417` | `#FFFFFF` | Grouped section & sheet surface |
| `surfaceElevated` | `#1E1E22` | `#ECE9E2` | Secondary fills, inactive chips, segmented backgrounds |
| `accent` | `#E0A458` | `#B57428` | Warm Amber-Sand (active speaking CTA, live cadence wave, focus tint) |
| `sage` | `#57A77F` | `#2B6E4F` | Quiet Sage (unlocked, passed prompt, active streak, heatmap cells) |
| `shieldSlate` | `#84A2C2` | `#466280` | Tranquil Slate (morning shield armed/engaged) |
| `bypassTerracotta` | `#DF6A62` | `#BC423B` | Muted Terracotta (Emergency Bypass, destructive confirmations) |
| `textPrimary` | `#F5F2EC` | `#151412` | Primary warm ink |
| `textSecondary` | `#A4A099` | `#5C5851` | Secondary metadata & labels (≥ 6:1 contrast) |
| `textTertiary` | `#7A7771` | `#726E66` | Quiet timestamps & captions (≥ 4.6:1 contrast) |

## Typography (`SayPassType`)

- **Landmark Display (`New York` serif):** Strictly reserved for hero greetings, daily scenario prompts, circle names, and onboarding titles.
- **UI & Controls (`SF Pro`):** Native iOS Dynamic Type hierarchy across all tabs, rows, buttons, and navigation titles. No `.rounded` font mixing.
- **Display Numerals & Timers (`.monospacedDigit()`):** Oversized Latent-style streak counts, live speaking stopwatch (`00:24`), daily minutes, and 6-character circle invite codes use `SF Pro` with `.monospacedDigit()`.

## Iconography & Motion

- Bare, unboxed SF Symbols aligned via `.font(...)`—never stuffed inside colored circles on non-Settings surfaces.
- Outline variants for neutral states; `.fill` reserved for active/selected states.
- Zero emojis in UI or widgets; zero `sparkles` cliché icons.
- Crisp 180–260ms state transitions honoring `@Environment(\.accessibilityReduceMotion)`.
