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
2. Choose a simulator and run, or follow the [first-time iPhone installation guide](#install-on-a-new-iphone).
3. Tap **Spin** or flick the rim. Vote **Like** or **Dislike** on the destination sheet. If a result is rejected and spins remain, return to the wheel for the next spin.

### Install on a new iPhone

This demo is installed from source through Xcode. You’ll need a Mac with Xcode 26 or later, an Apple Account, and an iPhone running iOS 26 or later.

1. **Get the project.** On the Mac, clone the repository and open the Xcode project.

   ```sh
   git clone https://github.com/harelmtr-sketch/Plotwist.git
   cd Plotwist
   open Plotwist.xcodeproj
   ```

2. **Set up signing.** Add your Apple Account in **Xcode → Settings → Apple Accounts**. Open the **Plotwist** app target, select **Signing & Capabilities**, enable **Automatically manage signing**, and choose your **Personal Team** or development team. If Xcode says `com.plotwist.app` is unavailable for your team, set a unique bundle identifier such as `com.yourname.plotwist` in your local checkout. [Apple’s Xcode device guide](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)
3. **Pair the iPhone.** Unlock it, connect it to the Mac with a data-capable USB cable, and approve the trust prompt on the iPhone if it appears. Select the iPhone as the run destination beside the **Plotwist** scheme. If it’s missing, open Xcode’s device manager from the **Window** menu and finish pairing.
4. **Enable Developer Mode.** On the iPhone, go to **Settings → Privacy & Security → Developer Mode**, turn it on, then restart. After the restart, unlock the phone and confirm that you want Developer Mode enabled. If the setting is missing, start pairing in Xcode first. [Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
5. **Install and open.** Keep the iPhone connected and unlocked, then press **⌘R** in Xcode. The first run may take longer while Xcode prepares the device. Once Xcode finishes, open **Plotwist** from the Home Screen or App Library whenever you want to run the demo.

### Try a group session

1. Open **Invite friends**, create a demo room, and add friends using **Host controls**.
2. Simulated friends mark themselves ready about two seconds after joining. Return to the wheel and tap **I’m ready**. The host can spin when everyone is ready.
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
