# Plotwist

**Three spins. One adventure.**

Plotwist is a native iOS experience that turns deciding what to do into a playful ritual. Spin a colorful wheel alone or with friends, discover an activity, and choose whether to go or use one of your remaining spins.

## v0.1

A high-fidelity, offline smoke-test demo. Not a production service.

- SwiftUI, iOS 26+, native Liquid Glass controls.
- Eight pastel activity wedges, native emoji and a responsive, tactile wheel.
- Subtle idle animation, smooth spinning, haptics and three attempts per session.
- Simulated group readiness, invitations and destination reveals.
- No backend, authentication, location requests or external dependencies.

## Development

Start with the [MVP specification](docs/MVP.md). It contains the visual contract, animation and gesture behavior, session rules, architecture, developer split and acceptance checklist.

The Xcode project has not yet been scaffolded. The first implementation milestone is the app root, adaptive home layout and static wheel, followed by the animation system.

### Platform reference

[Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)

Native everywhere. Custom where it matters.
