# V1 pilot verification · December 16

Goal: one host can reveal a real place, get replies from a browser and finish an outing without a crew.

## Local evidence

Xcode 26.3, deployment target iOS 17. Run these from the project root with an available Simulator UDID. Run the server as described in [the local setup](../web/README.md). Supply only simulated test identities.

```sh
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist -destination "platform=iOS Simulator,id=$D" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO test
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist -destination "platform=iOS Simulator,id=$D" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO -configuration Release build
(cd web && npm ci && npm test)
xcrun simctl location "$D" set 40.7502,-73.9877
xcrun simctl launch --terminate-running-process "$D" com.plotwist.app -LocalInvites
```

- iOS 18.6 final run passed 32 Swift tests. One network probe is disabled by default. The earlier iOS 26.3 run and the Release Simulator build also passed. The Release executable contained neither the local launch argument nor its loopback URL.
- Before the fix, live Midtown search returned Herald Square in Nature with category MKPOICategoryPark. After screening civic spaces, the same query excluded it and retained Bryant Park and Madison Square Park. Automated coverage includes billiards, Tokyo ward grouping, cross-category rerolls, stale replies, terminal states, restart and failed writes.
- Two Node test cases passed against a fresh embedded PostgreSQL database. They exercise the actual migration, mock auth roles, host isolation, guest visibility, two same-name sessions, editing, reconfirmation and terminal links.
- Simulator 26.3 and a mobile-sized browser shared a local plan. A guest changed an unavailable reply to coming. Host time change preserved the path and reset counts. Browser reconfirmation, host confirmation, completion and History detail worked. Another host run confirmed despite a decline. No reply threshold.
- Simulator 18.6 verified permission denial, London manual search, standalone quest completion, key collection, failed sharing with configuration absent, cancellation with empty History, unavailable link, search exhaustion and cache recovery after restarting both processes. The invite was identical after successful reconnect.
- The owner has the uncommitted recording and screenshots under .audit. The review folder uses the handoff IDs. R04 and R05 are recording frames. States were captured across runs with different real results. System dialogs use the OS appearance. Handoff comparisons are visual checks, not pixel parity.

## Open before distribution

- No migration applied remotely, no web deployment, no device signing or TestFlight run. Provision staging, review the schema/grants and retention, then test Supabase anonymous sessions and the HTTPS service from separate real browsers. The local mode has a single test host. It cannot prove production authentication, guest delivery or external network reachability.
- No verified physical iPhone, iOS 17, Android, VoiceOver, largest text size or cross-device account recovery. History is a device cache of acknowledged completions. Only the active outing is polled. Standalone keys stay local. There is no analytics export or automatic data purge.
- Original names may be Hebrew. Pool-name heuristics can miss real halls, especially outside supported scripts. Other categories depend on provider classifications. Tokyo grouping covers recognized ward suffixes. Travel is a radius heuristic. Prices, hours and bookings are unknown.
- Plain tabs are the default. Handoff art has a bowling illustration only. Other activities use system symbols. The compact tag is drawn in SwiftUI. Motion uses a hinge, key lift and tag transition. No continuous ambient animation. Guest pending, offline, loading and rate-limit screens were not visually captured. Product review should cover final artwork, link retention and privacy copy.
