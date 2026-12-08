# Plotwist

**Three spins. One adventure.**

Plotwist is a native iOS experience that turns deciding what to do into a playful ritual. Spin a colorful wheel alone or with friends, discover an activity, and choose whether to go or use one of your remaining spins.

## v0.2

A high-fidelity, offline smoke-test demo. Not a production service.

- SwiftUI, iOS 26+, native Liquid Glass controls.
- Eight pastel activity wedges, native emoji and a responsive, tactile wheel.
- Subtle idle animation, smooth spinning, haptics and three attempts per session.
- Date picker with sample past adventures and a separate live session for today.
- Local friend rooms with native sharing, simulated readiness and majority voting.
- Bundled sample destinations and profile photos for offline recording.
- No backend, authentication, location requests or external dependencies.

## Development

Start with the [MVP specification](docs/MVP.md). It contains the visual contract, animation and gesture behavior, session rules, architecture, developer split and acceptance checklist.

Open `Plotwist.xcodeproj` in Xcode and run the Plotwist target on an iOS 26 simulator or device. Tap **Spin** or flick the wheel rim. To try a group session, tap the invite button and create a demo room. Add simulated friends and mark them ready under **Host controls**, then return to the wheel and tap **I'm ready**. On the result sheet, use **Simulate friend votes** to complete the vote. The preferences sheet can fix a wheel result for repeatable recordings.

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

### Platform reference

[Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)

Native everywhere. Custom where it matters.
