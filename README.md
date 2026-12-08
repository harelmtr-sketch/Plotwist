# Plotwist

**Three spins. One adventure.**

Plotwist turns “what should we do?” into a three-spin adventure. Spin the wheel, discover a sample destination, and vote on the plan. Start alone or use a simulated friend room to try the group flow on one iPhone.

## What’s in v0.2

- An eight-activity wheel with tap and flick gestures, upright emoji, and haptic feedback.
- A calendar for sample past adventures that preserves today’s session.
- Native invitation sharing, local friend readiness, and host-only group spins.
- Photo-backed destination sheets with majority voting, reaction animations, and a three-spin limit.

This is an offline smoke-test demo. Destination photos, travel times, prices, and friends are illustrative. Shared room codes demonstrate the system share sheet. Friends join and vote through local simulation controls.

## Run locally

Use macOS with Xcode 26 or later and an iOS 26+ simulator or iPhone. The app is written in Swift 6 and SwiftUI and has zero package dependencies.

1. Open `Plotwist.xcodeproj` and select the **Plotwist** scheme.
2. Choose a simulator and run. For a physical iPhone, configure your development team under **Signing & Capabilities**, then select the paired device.
3. Tap **Spin** or flick the rim. Vote **Like** or **Dislike** on the destination sheet. If a result is rejected and spins remain, return to the wheel for the next spin.

### Try a group session

1. Open **Invite friends**, create a demo room, and add friends using **Host controls**.
2. Mark the simulated friends ready, return to the wheel, and tap **I’m ready**. The host can spin when everyone is ready.
3. Vote on the destination and use **Simulate friend votes** to cast the other votes. All votes are required, and approval takes more than half.

For repeatable recordings, set **Wheel result** in **Preferences**. Use the calendar to inspect sample adventures from past dates, then return to **Today** to continue your session.

## Checks

Run the geometry and session checks on a Mac without booting a simulator.

```sh
build_dir=$(mktemp -d)
xcrun swiftc -swift-version 6 \
  Plotwist/Models/Activity.swift \
  Plotwist/Features/Session/SessionStore.swift \
  Plotwist/Features/Wheel/WheelGeometry.swift \
  PlotwistTests/PlotwistSmokeChecks.swift \
  -o "$build_dir/plotwist-checks" &&
  "$build_dir/plotwist-checks"
```

The checks cover 144 wheel landing cases, host eligibility, changing votes before resolution, ties, and the three-spin limit.

## Product documentation

- [Product requirements and implementation spec](docs/PRD.md) covers the product goals, delivered behavior, technical decisions, and release verification.
- [Original v0.1 MVP brief](docs/MVP.md) records the initial scope and wheel design.
