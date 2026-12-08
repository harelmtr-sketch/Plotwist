# Plotwist v0.1 | MVP specification

Status: approved direction, implementation pending
Target: native iPhone demo for a smoke test, not a production multiplayer product.

## 1. Product

Plotwist turns indecision into an adventure. Open the app alone or with friends, spin a colorful wheel, and receive one nearby activity and a specific destination. A session has at most three spins. The group can accept a result or reroll while attempts remain. Participation is voluntary; users can always decline, leave, or reset a demo.

**Hypothesis:** the suspense, limited choices and shared ritual make deciding what to do entertaining enough to share and repeat.

**Definition of MVP success:** a polished, runnable demo that can be recorded on an iPhone, shown to potential users and used to test interest. Real location search and multiplayer are not prerequisites.

## 2. Scope

### P0 (required)
- SwiftUI app root and a single adaptive home screen.
- Native iOS 26 toolbar controls, no tab bar.
- Eight equal colorful activity slices with native emoji, white separators, fixed pointer and stationary center SPIN button.
- Subtle living idle motion, tap-to-spin animation, deterministic landing, pointer feedback and rate-limited haptics.
- Three-spin session limit; mock destination reveal with accept, reroll and explicit new session actions.
- Solo mode starts immediately; local mock group mode includes invite sheet, participant avatars, thumbs-up readiness and gated spin.
- Native preferences sheet; options are local and illustrative, not live search filters.
- Accessible tap alternative, Reduce Motion, semantic colors and Dynamic Type.

### P1 (only after P0 works)
- Drag rim to rotate directly; flick to trigger spin using measured angular velocity.
- Refined pointer spring, optional sound, selected-slice highlight and polished destination transition.
- Demo scenario selection for recording repeatable videos.

### Out of scope
Backend, real-time synchronization, actual invitation delivery/joining, accounts, contact access, GPS permissions, MapKit/Places requests, payment, chat, permanent friend lists, production analytics SDK, onboarding or feed. No external dependencies. Mock data must never imply real availability, pricing or distance.

## 3. Visual contract

Apple HIG is the platform reference. The agreed visual target is a white canvas, minimal native toolbar and large eight-color emoji wheel. This is an initial product decision, not an Apple-mandated palette.

- NavigationStack with centered inline "plotwist." title. Leading group button (person.2), trailing preferences button (slider.horizontal.3). Let the system provide native Liquid Glass; use glass only for controls, not the wheel/content.
- Main content: short headline and secondary subtitle, centered adaptive wheel, three attempt dots with explicit count. Group strip near lower safe area only when relevant. Solo mode does not require a redundant ready button.
- White in light mode, systemBackground in dark mode; primary/secondary semantic foregrounds. Use SF system text styles; no custom font in v0.1.
- Horizontal margin 24 pt, spacing scale 4/8/12/16/24/32 pt. Wheel diameter min(available width, 360 pt) with room for pointer; shrink or scroll as needed on compact layouts. All actions have at least 44 x 44 pt hit regions. Center button diameter about 80 pt, icons about 30–36 pt, separators 2 pt, pointer about 26 pt wide. Tune on device.
- Default light palette in clockwise order, starting at 12 o'clock boundary:

| Index | Activity | Emoji | Color |
| --- | --- | --- | --- |
| 0 | Coffee | ☕ | #B9C9F5 |
| 1 | Bowling | 🎳 | #DACAF1 |
| 2 | Nature | 🌳 | #F4CDAF |
| 3 | Food | 🍕 | #F6E2A1 |
| 4 | Cinema | 🎬 | #B9DFD0 |
| 5 | Pool / games | 🎱 | #ECC1D4 |
| 6 | Beach / outdoors | 🏖️ | #C4DDF0 |
| 7 | Arcade | 🎮 | #D5E5AE |

Native emoji, not third-party assets. No gradients, heavy card chrome, fake glass or custom status/navigation bars. The wheel is the primary visual identity. Do not rely on color alone to convey readiness or result.

## 4. Wheel interaction and motion

### Rendering
Use SwiftUI Shape/Path and relative geometry, not bitmap assets. Eight 45-degree wedges. Layer 1: rotating disc, separators and emoji. Layer 2: stationary center button. Layer 3: fixed top pointer with independent elastic response. Only the disc rotates. Emoji follow the disc during active motion.

### Idle
The wheel should feel alive without looking as if it is selecting a result. Start with a continuous gentle angular sway of approximately +/- 2 degrees over a 5–7 second cycle, rather than constant full rotation. A tiny center press response is appropriate; avoid unrelated bouncing controls. Idle does not consume spins, play haptics or affect the RNG. Stop idle while dragging, spinning, revealing, when a sheet obscures the home screen, when the scene is inactive, and under Reduce Motion. Resume from current visible orientation without a jump. Timing and amplitude are tuning defaults, not final values.

### Tap spin
1. Validate session phase, readiness and remaining attempts. Choose a mock destination uniformly from eligible categories (or inject a deterministic test choice) before animation. Decrement exactly once.
2. Stop idle motion, capture current displayed angle. Small press compression/anticipation (~0.15–0.2 s), then accelerate smoothly.
3. Complete approximately 5–7 revolutions, with a gradual deceleration over a ~4.5 s spin. No sudden stop or final angle snapping.
4. Pointer reacts to crossed boundaries; selection haptics rate-limited (initial cap 10/s, tune on device), no catch-up burst if frames are skipped. Idle is silent. Final impact when landed.
5. Settle and highlight winning slice, then reveal a mock destination card. Reroll remains available only if attempts > 0.

### Geometry convention
Clockwise positive angles in screen coordinates, pointer at -90 degrees, unrotated wedge i begins at -90 + 45*i. With 8 slices, center is -90 + 45*(i+0.5). Final disc rotation modulo 360 is -(i+0.5)*45 modulo 360. Compute shortest forward delta from current angle to target, then add full turns; use a positive modulo helper. For reverse flicks, use the backward delta instead. Never choose a boundary. Unit-test every segment and nonzero start angle. Outcome and displayed pointer must agree.

### Animation driver
Use elapsed monotonic time and a deterministic easing curve or equivalent animatable implementation that exposes the actual displayed angle. Derive segment index and pointer feedback from that angle, not from the final SwiftUI state value. Cancel motion tasks when leaving the view; pause/resolve correctly on lifecycle changes. Do not trigger state mutations or haptics from a SwiftUI body evaluation. Keep transient animation state separate from session state. No physics engine.

### Optional direct manipulation (P1)
Drag only the rim, with an inner dead zone to protect the center button. Convert touch location using atan2 relative to center; unwrap +/-180 degrees; accumulate signed angular deltas. Slow release returns to idle without spending an attempt; a qualified flick triggers the same guarded spin logic in its direction. Limit velocity influence to animation duration/turns, not result. Handle interruption and disabled states. Use DragGesture, not drag-and-drop APIs.

### Accessibility
Always offer a real Button to spin. Hide individual decorative slices from VoiceOver and expose a concise wheel description and selected result. Announce remaining attempts and readiness; labels for icon-only actions. Reduce Motion replaces lengthy spin with a brief non-rotating reveal (same result and attempt count). Honor haptic preference, stop effects in background; system Liquid Glass handles transparency settings. Test large Dynamic Type and dark appearance.

## 5. Session behavior

Use one @Observable, @MainActor session store; view-local transient state stays with the relevant component.

- Solo: ready immediately.
- Group: mock participants join via demo controls; each has id, name, avatar and readiness. Real user controls only their own readiness outside explicitly labeled demo controls.
- Group spin enabled only if all current participants are ready and attempts remain. During spin ignore repeat taps, changes to readiness, and additional flicks.
- Session starts with three spins total (initial spin plus two rerolls). The counter represents remaining attempts, not number already used.
- Phases: assembling -> ready -> spinning -> revealed -> committed. Reroll from revealed returns to ready/spinning only if eligible. A third reveal has no reroll. New session resets attempts and results. Users may exit at any time; no forced visits.
- Accept commits current result. Mock group reroll can simulate unanimous agreement; no voting backend.
- Result includes category, name, optional illustrative travel time/budget and mock flag. No claim of real location accuracy.
- Preferences (travel time, budget, transportation) are local, retained within the session, and visibly simulated. Invite sheet displays sample code/share preview, not a functional room link.

## 6. Code organization

Create files as needed rather than empty scaffolding. Xcode project: Plotwist, Swift, SwiftUI, deployment target iOS 26.0, no packages.

```text
Plotwist/
  App/PlotwistApp.swift
  DesignSystem/PlotwistColors.swift
  DesignSystem/PlotwistMetrics.swift
  Features/Home/HomeView.swift
  Features/Wheel/WheelView.swift
  Features/Wheel/WheelDisc.swift
  Features/Wheel/WheelGeometry.swift
  Features/Wheel/WheelAnimator.swift
  Features/Wheel/WheelPointer.swift
  Features/Session/SessionStore.swift
  Features/Session/ParticipantRow.swift
  Features/Preferences/PreferencesSheet.swift
  Features/Invite/InviteSheet.swift
  Features/Destination/DestinationView.swift
  Models/Activity.swift
  Models/Participant.swift
  Models/Destination.swift
  Services/HapticService.swift
  Resources/Assets.xcassets
PlotwistTests/
```

Suggested component boundary: HomeView owns the session store and sheet presentation; WheelView receives activities, enabled state and spin request/result, with completion callback. Wheel geometry is pure and independent of UI; WheelAnimator handles rendered angle and motion. SessionStore owns eligibility, results and spin counts; never couple it to wheel drawing. Inject random source/fixtures for tests. No generic repositories or dependency-injection framework.

## 7. Two-person delivery plan

Agree on Activity, Destination, spin request/completion and SessionStore interface before parallel work. Keep branches short and integrate early.

| Developer A: Wheel | Developer B: App and session |
| --- | --- |
| Draw static wheel and geometry | Xcode project, app root, toolbar, layout |
| Idle motion, tap spin, pointer | Session store, mock fixtures, attempt count |
| Haptics, Reduce Motion, geometry tests | Group strip, readiness and native sheets |
| Optional drag/flick after P0 | Destination reveal, accessibility and state tests |

Both: pair on integration, physical iPhone review, and recording. Suggested effort cap 6–8 hours each for P0, not a guarantee; postpone P1 if behind.

## 8. Acceptance checklist

- [ ] Clean build in Xcode; launch on iOS 26 simulator and at least one physical iPhone.
- [ ] Home is minimal, white in light mode; toolbar uses native system controls; no tab bar.
- [ ] Eight accurate equal slices; fixed hub/pointer; adaptive diameter without clipping.
- [ ] Idle is subtle, does not consume attempts, stops appropriately and hands off smoothly.
- [ ] Every chosen category lands on the correct slice from arbitrary starting angles.
- [ ] A rapid double-tap cannot start two spins or consume two attempts.
- [ ] Solo can spin immediately; mock group cannot spin before all ready.
- [ ] Three spins maximum; accept works; no reroll after third; reset works.
- [ ] Destination and invitations clearly mock; demo runs without network.
- [ ] Haptics and motion tested on device; no haptics in idle/background.
- [ ] Reduce Motion, VoiceOver, Dark Mode, Dynamic Type and compact iPhone checked.
- [ ] Record one clean solo flow and one group demo flow.

## 9. Validation after build

Record short vertical videos showing the three-spin social challenge, friend-group indecision and solo adventure. Link to a clearly labeled early-access waitlist. Track views, unique landing visits, signups and unsolicited repeat use. Suggested early goal: 10 group tests and at least 3 voluntary repeat sessions; these are experimental decision thresholds, not industry benchmarks. Do not build backend until evidence warrants it.

## References

- [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
- [Designing for iOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ios)
- [Materials](https://developer.apple.com/design/human-interface-guidelines/materials)
- [Layout](https://developer.apple.com/design/human-interface-guidelines/layout)
- [Motion](https://developer.apple.com/design/human-interface-guidelines/motion)
- [Gestures](https://developer.apple.com/design/human-interface-guidelines/gestures)
- [Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics)
- [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [SwiftUI Liquid Glass](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)
