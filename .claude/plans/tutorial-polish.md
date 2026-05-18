# Tutorial Mode — Polish Plan (v2, post-review)

Restructured after iOS architect + designer + PM critique of v1. Replaces the original "Phase 1/2/3 by workstream" structure with **measurement-first** sequencing per PM pushback, accessibility-correct microinteraction path per architect, and tone-consistent visual elevation per designer.

---

## Strategic frame

**Award-worthy is an outcome, not a strategy.** Tertia is a single-dev paid iOS app on the App Store. Tutorial just shipped with zero telemetry on whether it actually converts new players. PM critique: "Every visual polish hour is a bet placed blind until you can measure trial-to-trio funnel + D1/D7 retention."

This plan therefore wires measurement and acquisition surfaces FIRST, then ships polish in two waves: small mechanical wins that don't gate on the big art bet, then the big art bet on its own.

KPIs to instrument before phase 1 visual work:
1. Tutorial entry rate (how many players who hit Mode Select tap Tutorial)
2. Per-puzzle furthest reached (drop-off curve)
3. Skip rate per puzzle (intentional exit vs continuation)
4. Tutorial completion rate (capstone solved)
5. Post-tutorial mode picked (Play Normal CTA vs Back to menu)
6. D1 / D7 retention for tutorial-completers vs skippers

Without these we can't tell if A polish moves the needle vs B.

---

## Phase 0 — measurement (ship FIRST)

Effort: ~1–2 days. Zero design changes. Unblocks everything else.

### 0.1 Analytics service

Create `Tertia/Services/TutorialAnalytics.swift` — `@Observable` service emitting six events to a free-tier vendor (TelemetryDeck recommended — privacy-first, no SDK weight, free tier covers indie volume).

Events:
- `tutorial_started` — fires on TutorialView appear
- `tutorial_puzzle_reached(n: Int)` — fires on advance to puzzle n
- `tutorial_puzzle_wrong(n: Int, attemptNumber: Int)` — fires on each wrong-pick verdict
- `tutorial_skipped(at: Int)` — fires on skip confirmation
- `tutorial_completed` — fires on natural finish
- `tutorial_completion_choice(mode: String)` — Play Normal vs Back to menu

Wire via dependency injection through `TutorialView` (existing FeedbackService pattern). Promote the existing `tutorialFurthestPuzzleReached` `@AppStorage` to also emit the analytics event.

### 0.2 First-run auto-launch

**The PM's "highest-leverage one-line change."** Current state: tutorial is a soft-nudge badge on mode select. For a paid app where the user already converted, self-discovery is the wrong default.

Add to `ContentView.swift`: after `OnboardingView` dismisses (`hasCompletedOnboarding` flips true), if `!hasFinishedTutorial && !hasSkippedTutorial`, auto-launch the tutorial cover. New AppStorage flag `hasSkippedTutorial` ensures repeated skip doesn't re-trap.

The Skip button in the tutorial already exists and is appropriately friendly. No UI change beyond the route change.

### 0.3 TestFlight build + first cohort

Cut a TestFlight build of `ff14acb` (current main) before any further changes. Push to 20–50 testers. Watch the analytics for one week.

This becomes the **baseline** against which phase 1+2 polish is measured.

### 0.4 App Store assets

The tutorial is a conversion story ("Learn Set in 12 puzzles") that belongs on the App Store listing.
- Capture three new screenshots: mode select with tutorial highlighted, mid-tutorial puzzle with hint banner visible, capstone moment with verdict card
- Draft "What's New" copy
- Refresh App Store Connect listing in the same release that promotes the analytics build to production

---

## Phase 1 — small wins (ship together as one small PR)

Effort: ~4–6 hours. Mechanical changes, low risk, immediate user-visible polish, doesn't gate on the big art bet.

### 1.1 Selection color — drop yellow, promote to all modes

Designer + PM both argued: the per-mode accent on selection reinforces *where you are* more than universal yellow reinforces *what selection means* (the border itself does that). Architect dissented; outcome: **promote indigo → all modes use their accent color for selection.**

Implementation:
- Add `selectionColor: Color` parameter to `SetCardView` (no default — explicit at call site)
- Update all five callers (Tutorial, Practice, Normal, Time Attack, Daily, Versus) to pass their mode's `accentColor`
- Thread the color through `emphasisBorderColor` and `emphasisShadowColor` (currently hardcoded `.yellow`)
- The `emphasisShadowColor` opacity (`0.7`) may need tuning per color — add a `#Preview` per mode and verify

Files: `Tertia/Views/SetCardView.swift`, all five game view call sites.

### 1.2 Microinteraction — custom `ButtonStyle`

**Architect-critical:** do NOT drop `Button` for custom gestures (kills VoiceOver, Switch Control, Full Keyboard Access). Correct path: custom `ButtonStyle` reading `configuration.isPressed`.

Create `Tertia/Views/Cards/CardPressStyle.swift`:

```swift
struct CardPressStyle: ButtonStyle {
    var reduceMotion: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
    }
}
```

Apply via `.buttonStyle(CardPressStyle(reduceMotion: reduceMotion))` on `SetCardView`'s outer `Button`.

Haptic timing (designer): `.soft` on touch-down for selection (immediate feedback), `.rigid` on the third tap (trio-completing moment). Touch-down haptic requires moving from `action`-fired haptic to `simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { ... })` — coexists with Button without breaking accessibility. Verify in `FeedbackService` that `.soft` and `.rigid` styles work as expected on the target hardware.

Reduce-motion: scale-press disabled when `accessibilityReduceMotion == true`. Halo crescendo (1.3) also gates on this.

### 1.3 Halo crescendo on selection

When 1/2/3 cards selected, draw an indigo halo around selected cards with opacity ramping by selection count:
- 1 selected: opacity 0.35
- 2 selected: opacity 0.55
- 3 selected: opacity 0.78 (verdict bar takes over after this anyway)

Implement via existing `SetCardView.haloOpacity` mechanism; gate on the new `selectionColor` from 1.1.

### 1.4 Completion arrival moment — un-deferred

PM + designer: this is the social-share moment. Architect's "once-per-player" deferral is exactly why it matters — first impressions stick.

Before the `TutorialCompletionSheet` presents, hold a ~1.5s typographic moment:

```
[fade in]
   ready.
[hold 1.4s]
[fade out, sheet slides up]
```

Same typographic language as the capstone "TRIO" celebration — heavy rounded display, indigo, soft shadow, generous letter-tracking. No badge, no overlay plate. Sits over the (now empty) board area.

Implementation: new `TutorialReadyMoment.swift` view, presented in `TutorialView` between capstone celebration dismiss and completion sheet sheet-binding flip. Add 1.5s delay to the existing capstone-dismiss-to-sheet flow.

### 1.5 Toolbar fix — designer-flagged, missed in v1

Current `.toolbarBackground(.regularMaterial)` over the cream board background creates a washed-out gradient. Two acceptable resolutions:

**Pick A:** Match the toolbar background to the board cream so the bar disappears visually (player sees one continuous surface).

```swift
.toolbarBackground(Color(red: 0.955, green: 0.940, blue: 0.910), for: .navigationBar)
```

**Pick B:** Drop `toolbarBackground(.visible)` entirely. Cards can breathe up to the safe area. Floating skip button sits on the paper surface directly.

My pick: **A.** Continuous cream feels grounded; the floating "Liquid Glass" buttons sit cleanly on top.

### 1.6 Progress treatment — replace "n / 12" with a thin track

Designer-preferred over progress dots (cliché). Replace the principal toolbar text with a thin horizontal progress track:

- 200pt wide × 3pt tall, rounded ends
- Background: secondary fill 0.15 opacity
- Fill: tutorial accent (indigo) at the current progress fraction
- Animates smoothly between puzzles

For the capstone, keep "The Real Deal" headline as-is — the progress track is replaced by the moment.

---

## Phase 2 — visual identity (the big art bet, own PR)

Effort: ~12–18 hours (designer's "3x your 6-8 hour estimate" caveat). Ships only after Phase 1 lands and TestFlight data from Phase 0 confirms players are actually engaging with the tutorial.

### 2.1 Custom card design — `CardChrome` composition

**Architect-critical:** the v1 plan's `cardStyle` enum on `SetCardView` is wrong factoring. `SetCardView` is already 180 lines of branching. Correct: extract a `CardChrome` protocol with two concrete implementations.

```swift
protocol CardChrome {
    func face(for card: SetCard) -> AnyView
    func selectionBorder(color: Color, lineWidth: CGFloat) -> AnyView
    var cornerRadius: CGFloat { get }
}

struct GameCardChrome: CardChrome { ... }   // current behavior
struct TutorialCardChrome: CardChrome { ... } // new artwork
```

`SetCardView` takes `chrome: CardChrome` at construction time. Tutorial passes `TutorialCardChrome()`; all other modes pass `GameCardChrome()`.

**Specifications (designer-locked):**
- Outer corner radius: **16pt** (was 14pt; "card-ness" vs "button-ness")
- Mini-card corner radius: **6pt**
- Custom `Shape` types for circle/square/triangle, drawn manually (not SF Symbols). Triangle: equilateral with rounded corners (radius 1pt). Circle: clean stroke. Square: rounded corners (radius 1pt).
- **Stroke width:** 2.5pt for outlined fill, consistent across all three shapes
- **Half fill:** vertical split with a 1pt seam in the card-face color (NOT a gradient — designer: "gradients age badly and read muddy at 32pt")
- **Hairline:** `Color(red: 0.35, green: 0.28, blue: 0.20).opacity(0.18)` — warmer brown, not pure black
- **Card face:** keep the ivory/cream gradient from current `SetCardView`, but verify against the new shape stroke weight

**VoiceOver:** custom Shapes carry no semantic labels. Add `accessibilityLabel` derived from card attributes to `SetCardLayoutView` so VoiceOver reads "two red empty circles" etc. The label string was previously implicit via SF Symbol; make it explicit.

**Dark mode:** stroke color pair: light mode `0.35/0.28/0.20`, dark mode `0.85/0.82/0.78`. Card face uses existing dark-mode logic in `SetCardView`.

**Performance callout:** custom `Shape` renders via GPU per frame vs SF Symbol caching. At 12 cards + pulse animations this is fine, but verify on iPhone SE-class devices in TestFlight.

**Test plan:**
- Snapshot tests for each card's render at 3 fill states × 3 colors × 3 shapes (27 cases — Swift Testing parameterized)
- `#Preview` per mode showing the chrome in selection / invalid / halo states
- Reduce-motion verification

### 2.2 Verdict card visual elevation — same PR

Designer: "Card art will make the verdict's iOS-Form-ness more obvious by contrast. Elevate them together."

Changes:
- **Drop the SF Symbol** from verdict header (`checkmark.circle.fill` / `xmark.circle.fill`). Tone consistency with capstone TRIO typography
- Header: "Trio." (valid) or "Not a trio" (invalid) in same rounded display weight as capstone, smaller size
- **Pills → thin colored bars:** 3pt × 32pt with 4pt vertical end caps. Solid for pass, dashed for mixed (metaphor: "broken connection" reads better than red pill)
- **Monospaced digit alignment** for numeric attribute values so the row reads as a tabular comparison
- **Background:** drop `.regularMaterial`, use the cream board background color (verdict is part of the board surface, not a foggy overlay)
- **Board-card outline link:** when verdict shows, the three selected board cards get a thin colored stroke (green valid, red invalid) — connects verdict back to source. **Architect-correct path:** thread a `verdictOutlineColor: Color?` parameter through `SetCardView`, computed in `TutorialView` from `controller.verdict`. No new abstraction needed.

Files: `TutorialVerdictCard.swift`, `SetCardView.swift` (outline parameter), `TutorialView.swift` (compute + pass).

### 2.3 Hint banner + small celebration bubble elevation

Designer caught this: after custom cards land, the `.regularMaterial` hint banner and "Nice!" celebration bubbles will be the most generic elements on screen.

- **Hint banner:** drop `.regularMaterial`, use cream (matching board). Indigo stroke stays. Becomes a "note on the board" rather than a floating overlay.
- **Small celebration bubbles ("Nice!" / "You got it!" / "That's a trio!" / "Four for four!"):** replace material capsules with a corner-anchored typographic flourish à la Threes' "+3" rising number. Lives bottom-right or top-right of the board area, 28pt heavy rounded text in tutorial accent, fades up + out over 0.9s.

This brings the three current tone dialects (capstone typography / verdict iconography / small bubble material) into one consistent typographic language.

---

## Phase 3 — data-driven from TestFlight

Don't pre-spec. Read the Phase 0 analytics after Phase 1 lands. Likely candidates:

- **Per-puzzle drop-off > expected at puzzle N:** rewrite that puzzle's hint, simplify the trio structure, or split into two easier puzzles
- **High skip rate at puzzle 1:** auto-launch is too aggressive — change to first-launch prompt
- **Low completion-to-Normal conversion:** completion sheet CTA needs work, or Normal mode itself has friction
- **High wrong-pick count at puzzle N:** puzzle is genuinely ambiguous — re-author or add a midway hint

These are speculative until measured. **Do not implement them in Phase 1 or 2.**

---

## Architecture decisions (locked, do not revisit)

1. **Microinteraction press feedback via `ButtonStyle` (not custom gestures).** Preserves accessibility. Haptic-on-touch-down via `simultaneousGesture` is acceptable.

2. **`CardChrome` composition (not `cardStyle` enum on `SetCardView`).** Branch lives at call site, not in the leaf view.

3. **Verdict-to-board outline coordination via parameter pass-through (not a new abstraction).** `verdictOutlineColor: Color?` on `SetCardView`, computed in `TutorialView`.

4. **Selection color promoted to all modes (not tutorial-only).** Per-mode accent. Yellow as universal selection is a UIKit fiction.

5. **Completion celebration NOT deferred.** Phase 1 ships it.

6. **PR strategy: small steady wins.** Phase 1 is one PR; Phase 2 is one PR. v1 plan's "ship 1+2+4 together" rejected.

---

## Specifications quick-reference

For the engineer implementing — designer-locked values:

| Element | Value |
|---|---|
| Card outer corner radius | 16pt |
| Mini-card corner radius | 6pt |
| Custom shape stroke (outlined) | 2.5pt |
| Half-fill seam width | 1pt (card-face color) |
| Hairline color (light) | `Color(red: 0.35, green: 0.28, blue: 0.20).opacity(0.18)` |
| Hairline color (dark) | `Color(red: 0.85, green: 0.82, blue: 0.78).opacity(0.18)` |
| Press scale | 0.96 (NOT 0.95 — reads as broken button) |
| Press spring | `.spring(response: 0.28, dampingFraction: 0.72)` |
| Halo opacity ramp (1/2/3 selected) | 0.35 / 0.55 / 0.78 |
| Touch-down haptic | `.soft` |
| Third-tap haptic | `.rigid` |
| Verdict bar | 3pt × 32pt, 4pt end caps, solid pass / dashed mixed |
| Progress track | 200pt × 3pt, accent fill, secondary 0.15 bg |
| Completion moment hold | 1.4s |

---

## Out of scope (explicit)

- **A/B testing infrastructure.** Single-dev indie scale; ship-and-watch beats test-and-decide.
- **Localization.** Current copy is English-only; matches the rest of the app.
- **Watch app, iPad-specific overhaul, second puzzle pack.** Different work streams.
- **Verdict-as-live-board-annotation** (designer's A→A+ "X-ray" move). Too ambitious for this round; revisit after Phase 2 lands.
- **Card placement choreography** (stagger fade-in). Risk of "iOS app trying hard." Revisit if Phase 2 needs more delight.
- **Idle breath animation** (designer's Threes reference). Adds engine surface for ambiguous gain. Revisit post-data.
- **Game Center achievement on tutorial completion.** Different work.
- **Custom typeface licensing.** SF Pro Rounded covers it.

---

## Open questions

Most v1 questions were resolved by reviewers. Remaining:

1. **TelemetryDeck vs PostHog vs CloudKit for analytics.** Recommend TelemetryDeck (free tier, privacy-first, no SDK weight). User call.

2. **Auto-launch on FIRST run only, or every new install?** First-run only — repeated launches with `hasSkippedTutorial == true` should not re-trap.

3. **Does Phase 2 wait on Phase 0 data, or ship immediately after Phase 1?** Recommend wait — Phase 2 is ~15hr of work; better to know it's worth the bet.

4. **Touch-down haptic on selection** may feel "twitchy" if the player drag-selects. Need to test in Phase 1 — fallback is touch-up haptic.
