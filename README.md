# Plotwist

**Three spins. One adventure.**

Plotwist turns “what should we do?” into a three-spin adventure. Spin the wheel, discover a nearby place, and vote on the plan. Start alone or invite friends on their own phones.

## What’s in the app

- An eight-activity wheel with tap and flick gestures, upright emoji, and haptic feedback.
- A calendar for sample past adventures that preserves today’s session.
- Native invitation sharing, live crew readiness, and host-only group spins.
- Photo-backed destination sheets with majority voting, reaction animations, and a three-spin limit.

Nearby search needs a network connection. Plotwist requests location when you spin solo or ready up in a crew. Ready members share a location snapshot until they unready or leave. It uses the ready crew’s midpoint when everyone shares a confirmed city and country and stays within 40 km of the midpoint. Otherwise it searches around the host. If the host location is unavailable, the demo uses Netanya and offers a link to Settings.

Travel time and transport set the straight-line radius, with a 500 m minimum. Walking uses 5 km/h, transit 15 km/h and driving 30 km/h. “Any” uses 30 minutes or driving for the corresponding preference. The budget hints in Preferences describe activities. They don’t filter places.

The calendar history and category photos remain illustrative. Crew data uses the [live Supabase project](supabase/README.md) and anonymous sign-in.

## Run locally

Use macOS with Xcode 26 or later and an iOS 17+ simulator or iPhone. The app is written in Swift 6 and SwiftUI and uses supabase-swift via Swift Package Manager.

1. Open `Plotwist.xcodeproj` and select the **Plotwist** scheme.
2. Choose a simulator and run, or follow the [first-time iPhone installation guide](#install-on-a-new-iphone).
3. Tap **Spin** or flick the rim. Vote **Like** or **Dislike** on the destination sheet. Tap a place for external directions. A majority dislike tries another place in the same activity for free. Return to the wheel to spend a spin on a new activity draw.

### Install on a new iPhone

This demo is installed from source through Xcode. You’ll need a Mac with Xcode 26 or later, an Apple Account, and an iPhone running iOS 17 or later.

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

1. Open **Invite friends**, enter a display name and crew name, and choose **Create crew**. Share the code. Friends choose **Join crew** and enter their names and the code.
2. Return to the wheel and tap **I’m ready** on each device. Allow location while using the app. Only the host can spin when everyone is ready.
3. Vote on the destination from each phone. Keep the host online to resolve votes. A strict dislike majority replaces the candidate immediately. Approval requires all votes and a strict like majority. A tie or an exhausted category returns to the wheel if spins remain.
4. Each available activity has equal odds. Each suggestion comes from its five nearest eligible places. The device remembers disliked places and skips approved places for 30 days.

### Debug crews

In a Debug build, choose **Create local debug crew** and choose **Invite a debug guest**. Select a preset or enter decimal latitude and longitude. The optional offset moves the guest up to 3 km. The host uses the device location. The wheel and destination show the origin decision in Debug builds.

To seed three ready guests and a ready host, run the following with an installed Debug build and one booted simulator.

```sh
xcrun simctl location booted set 35.6812,139.7671
xcrun simctl launch --terminate-running-process booted com.plotwist.app -PlotwistDebugCrew tokyo:4
```

The count includes the host and supports 2–12 members. The same value also works in the `PlotwistDebugCrew` environment variable. Preset IDs are `telaviv`, `netanya`, `newyork`, `london`, `paris`, `tokyo`, `saopaulo`, `sydney`, `berlin` and `zichron`. Change only the host location to test mixed cities.

## Checks

Run the **Plotwist** scheme’s tests with **⌘U** or substitute an available simulator name below.

```sh
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

The tests cover 144 wheel landings, readiness and voting, the spin limit, origin selection, radius, category fairness, candidate filtering and local history. They use local fixtures and do not require location access or live searches.

## Product documentation

- [Product requirements and implementation spec](docs/PRD.md) describes the original offline demo.
- [Original v0.1 MVP brief](docs/MVP.md) records the initial scope and wheel design.
- [Host-only planning proposal](docs/HOST_ONLY_PLANNING.md) records Ilay's Dec 16, 2026 idea that only the host installs the app, uncovers the activity, and sends something to the group chat that friends can interact with. It is under consideration and not built.
