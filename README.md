# Plotwist

Reveal a nearby activity, share a browser invitation, and confirm the outing yourself. Only completed outings appear in History. Lock in an outing before drawing a quest. The former wheel and crew screens are unreachable from the pilot shell. Their tables and tests remain intact.

## Run locally

Use Xcode 26, Swift 6 and an iOS 17+ simulator. Open Plotwist.xcodeproj, select Plotwist and run. Set a Simulator location or choose an area at the top of Reveal. Discovery uses real network searches. No fallback city, account, purchase or guest install is required.

Default builds use the public Plotwist Supabase invite service and GitHub Pages. For isolated Simulator sharing, follow the [local invitation instructions](web/README.md) and add the Debug Simulator launch argument `-LocalInvites`. Normal builds keep a draft when sharing is unavailable. A local invitation is only usable on the same Mac. Do not use this configuration with real guests.

## Configuration

The app target expands these build settings through Config/Pilot.plist in Debug and Release. For development, an empty setting falls back to the corresponding scheme environment variable. Omit unavailable values. See [hosting and local setup](web/README.md) for the matching service configuration.

| Name | Value |
| --- | --- |
| PLOTWIST_ORIGIN | Bare lowercase HTTPS invitation domain, no trailing slash or port |
| PLOTWIST_SUPABASE_URL | Matching Supabase HTTPS project URL |
| PLOTWIST_SUPABASE_KEY | Project publishable key beginning with sb_publishable_ for anonymous sign-in |
| SENTRY_DSN | iOS project DSN for crash reports and sanitized sync errors |
| REVENUECAT_IOS_API_KEY | Public Apple SDK key beginning with appl_ |

No paywall, products or entitlements are required. Keep server credentials out of the target. Decide on consent, telemetry, privacy disclosures and symbol upload before enabling reporting.

## Pilot decisions

- On iOS 26 and later, the host uses the system SwiftUI tab bar with Liquid Glass. Earlier versions use the existing `HostTabs` capsule. Set `glass` in `HostTabs` to `false` to switch the fallback to plain tabs. The deployment target stays at iOS 17.
- Replace the transparent 3× layers in Plotwist/HostArt.xcassets without changing their artboards. MysteryDoor retains the frame and swings the leaf around x=16. KeyHat positions each key separately. The door, place sheet and plan badge load the same eleven category illustrations. Replace category-NAME.imageset/category-NAME@3x.png (720 × 1116). Bowling retains the name category-bowling-example. If a rendition is missing the corresponding system symbol appears. The idle leaf sways on a four-second cycle. A SwiftUI gradient spills from the threshold onto the floor. The door opens over 0.74 seconds. The illustration eases into the opening at 0.56 seconds and the place sheet appears at 0.88 seconds. Reduce Motion skips both stages. Quest draws use a short key lift unless Reduce Motion is enabled.
- Travel time sets an approximate radius at 5, 15 or 30 km/h for walking, transit or driving. Any uses driving. Distance is straight-line. The picker draws an eligible category, then one of its nearest five matches. Budget prioritizes category hints with a fallback to other eligible options. Venue prices are unknown. The host catalog includes 13 categories. Libraries and live theaters use SF Symbols. Mini golf uses the dedicated category on iOS 18 and a name check on iOS 17. Markets require food-market classification and a farmers market or greenmarket name.
- Reveal keeps the activity in the open door. The vote card counts the host as coming, shows every current reply, then any remaining open seats. Visiting without replying creates no guest record. Confirmation locks in the outing. The details control opens the full plan. The optional hat stays on the board. It requires a locked outing without an active quest. Each draw pins a note, and completed notes stay on the board.
- The summary opens a four-row panel for area, travel time, budget and people. Tap the tune icon to change transport, activity exclusions and other settings. Share on the candidate sheet asks for confirmation before accepting the place and creating an RSVP link. Share again reuses that link. The count includes the host, starts at two and can be one. Changing it on an outing preserves the invitation, revision and replies. An older outing can have no recorded size. Dismissing a candidate retains its exclusion and returns to the existing outing when choosing a replacement.
- Venue names follow the provider. The meeting zone uses venue metadata when available and the device zone otherwise. Guests never receive the search origin. Host state and standalone keys are cached on-device. Active plans refresh every four seconds while foregrounded. There is no cross-device restoration or account recovery UI.

## Checks

Run the **Plotwist** scheme’s tests with **⌘U** or substitute an available simulator name below.

```sh
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

The suite covers outing transitions, quest eligibility, persistence, place selection and legacy behavior. Enable the disabled Midtown provider probe in PlotwistTests/Probe.swift only for live diagnostics. Run npm test in web for database and RSVP tests.

## Product documentation

- [Product requirements and implementation spec](docs/PRD.md) describes the original offline demo.
- [Original v0.1 MVP brief](docs/MVP.md) records the initial scope and wheel design.
