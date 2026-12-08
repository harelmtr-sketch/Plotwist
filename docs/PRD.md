# Plotwist product requirements

- **Current release** v0.2.0, build 4
- **Platform** Native iPhone app for iOS 26+
- **Release stage** Offline demo for smoke testing and marketing recordings

## Product goal

When someone asks “what should we do?”, Plotwist gives a person or friend group a low-effort way to choose. The wheel supplies a concrete destination and the three-spin limit keeps the session short. A group can reject every suggestion and end without selecting a plan.

The demo should let a tester complete the solo and simulated group flows without setup or connectivity. A recorder should be able to replay a chosen result and capture a predictable flow. Whether these flows reduce time to reach a decision is a product hypothesis awaiting user testing.

## Release history

| Release | Delivered |
| --- | --- |
| v0.1 baseline | Native SwiftUI prototype with eight pastel activities, idle motion, tap and flick, deterministic wheel landing, haptics, three spins, local readiness, and sample destinations. The initial result flow used accept and reroll. |
| v0.1 design iteration | White canvas independent of system appearance, custom result actions, dedicated friend room, avatars, roster, and individual readiness. |
| v0.2 | Rounded typography, date navigation, anchored friend controls, upright wheel emoji, photo profiles and destinations, native invite sharing, and equal-weight majority voting with reaction animations. |

The [original MVP brief](MVP.md) contains the initial requirements. The behavior below describes v0.2.

## Experience requirements

### Home, calendar, and preferences

- Use a white canvas, SF Pro Rounded, semantic SwiftUI text styles, near-black primary text, muted secondary text, and the existing eight pastel activity colors. Use SF Symbols for controls and native emoji on the wheel.
- Center the selected date in the native navigation toolbar. Put the calendar at left and preferences at right. The home screen has no tab bar or introductory marketing text.
- Keep the wheel and spin counter centered and the friend controls near the bottom safe area. Allow overflow scrolling on smaller displays or with large text. Opening a result must preserve the underlying layout and scroll position.
- Open a graphical date picker in a native sheet. Disable future dates. Past dates display deterministic sample adventures. Returning to today restores today’s active in-memory session.
- Preferences include illustrative travel time, budget, and transport controls, a wheel haptics toggle, and a fixed-result demo option for recordings. The illustrative fields do not filter live places.

### Wheel and session

- Show eight equal wedges for coffee, bowling, nature, food, cinema, pool or games, beach or outdoors, and arcade. Counter-rotate emoji so they stay upright. Keep the white hub and black spring pointer stationary relative to the screen.
- Support a tap and a clockwise or counterclockwise rim flick. The wheel is capped at approximately 360 pt, with subtle idle motion of about ±2° over six seconds. Idle motion pauses while sheets cover the home screen, while spinning, in the background, and under Reduce Motion.
- The hub shows a lock and waiting label before readiness, **Spin** when eligible, a rotation symbol while spinning, and the selected category once a destination is revealed.
- Solo play is immediately eligible. In a group, only the host may spin, and all current participants must be ready. Consume one spin when a spin starts, ignore duplicate spin requests, and cap each session at three spins.
- Preserve landing geometry, the elapsed-time easing and pointer bounce, and rate-limited haptic selection ticks. Reduce Motion uses an abbreviated, non-spinning reveal. Reset clears the result and votes and restores three spins. A group reset also clears readiness.

### Friend room and sharing

- Show mock profiles for the host and up to three simulated friends. Use circular photos, names below, a crown over the host, and overlapping badges for waiting, ready, pending vote, like, and dislike. Keep the invite control reachable as the roster scrolls horizontally.
- Show the live ready count. The host readiness action is a black capsule in its default state and soft green when selected, with pressed feedback and a selection haptic.
- Allow the host to create and leave a local room, simulate friends joining or leaving, and change simulated readiness before a spin. Newly invited friends mark themselves ready after two seconds unless the host changes their readiness first. The host marks their own readiness. Freeze the roster during spinning and voting.
- Provide a copyable sample room code and use the system share sheet. Shared codes are previews for the local demo. They do not connect devices or create accounts.

### Destination and voting

- After landing, automatically present a native sheet with medium and large detents, a drag indicator, and background dimming. Keep the wheel still behind it. If the sheet is dismissed during voting, the wheel hub can reopen it without consuming a spin.
- Show a bundled destination photo, place name, category, illustrative travel time and price, participant badges, vote count, and spins left. Provide equal-weight **Like** and **Dislike** actions with neutral, green, and red states.
- Give each current participant one vote, including the host. Accept changes until the final outstanding vote arrives. Approve only when more than half vote **Like**. In solo mode, the player is the only voter.
- A tie or rejection with spins remaining returns to the wheel. Only the eligible host can start the next group spin. A final rejection ends the round without approval or a fourth spin.
- Apply a light haptic on vote changes. Animate the reaction symbol upward around 70 pt, overshoot to 1.25×, and fade over about 750 ms. Use native keyframes, a single reusable overlay per action, and a reduced-motion color transition.

## Technical design

| Area | Responsibility |
| --- | --- |
| App and theme | SwiftUI root, light appearance, white background, rounded typography, and reusable pressed button styling |
| Home and calendar | Date and sheet routing, adaptive layout, and history navigation |
| Wheel | Canvas wedges, counter-rotated emoji, gestures, easing, pointer response, and haptic feedback |
| Session store | Main-actor state for readiness, host eligibility, remaining spins, selections, and vote resolution |
| Room and destination views | System sharing, mock room controls, badges, result presentation, and reaction feedback |
| Bundled data | Eight activity and destination fixtures, four mock profiles, generated demo photos, and the app icon |

The wheel geometry is pure Swift. The pointer stays at the top while the wheel settles at the selected segment’s midpoint. The UI owns transient animation and presentation state. Session state stays in memory and does not persist across launches. The project uses Swift 6, SwiftUI, and system frameworks.

## Scope boundaries

The demo has no cross-device multiplayer, authentication, real location or venue lookup, live pricing, production analytics, payments, or external packages. The calendar is a sample history, and sharing demonstrates the iOS share experience with a sample code.

## Verification and recording

| Check | Evidence or method |
| --- | --- |
| Geometry | The smoke checks exercise 144 landings across all eight slices, varied starting angles, and both directions. |
| Session rules | Automated checks cover duplicate spin requests, readiness, host-only spinning, an unknown voter, vote changes, ties, majority approval, and final rejection. |
| Build and install | Signed v0.2.0 build 4 was installed and verified on an iPhone 13. |
| Visual and interaction QA | On iOS 26, verify white appearance, toolbar and date picker, upright emoji, haptics and pointer timing, roster scrolling, copy and Share, sheet dimming, vote feedback, Dynamic Type, VoiceOver, and Reduce Motion. Full device walkthrough remains manual. |

Record one solo session and one simulated group session. For each, start at the wheel, reveal a destination, and resolve it. Use a fixed result for repeatable footage and a rejection to demonstrate the spin counter when useful.

Platform reference. [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
