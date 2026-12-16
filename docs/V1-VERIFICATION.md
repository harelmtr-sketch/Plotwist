# V1 pilot verification · December 16

One host can reveal a real place, get replies from a browser and finish an outing without a crew.

## Local evidence

Xcode 26.3, deployment target iOS 17. Run these from the project root with an available Simulator UDID. Run the server as described in [the local setup](../web/README.md). Supply only simulated test identities.

```sh
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist -destination "platform=iOS Simulator,id=$D" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO test
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist -destination "platform=iOS Simulator,id=$D" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO -configuration Release build
(cd web && npm ci && npm test)
xcrun simctl location "$D" set 40.7502,-73.9877
xcrun simctl launch --terminate-running-process "$D" com.plotwist.app -LocalInvites
```

- The initial iOS 18.6 run passed 32 Swift tests. One network probe is disabled by default. The earlier iOS 26.3 run and the Release Simulator build also passed. The Release executable contained neither the local launch argument nor its loopback URL.
- Before the fix, live Midtown search returned Herald Square in Nature with category MKPOICategoryPark. After screening civic spaces, the same query excluded it and retained Bryant Park and Madison Square Park. Automated coverage includes billiards, Tokyo ward grouping, cross-category rerolls, stale replies, terminal states, restart and failed writes.
- The first two Node test cases passed against a fresh embedded PostgreSQL database. They exercise the actual migration, mock auth roles, host isolation, guest visibility, two same-name sessions, editing, reconfirmation and terminal links.
- Simulator 26.3 and a mobile-sized browser shared a local plan. A guest changed an unavailable reply to coming. Host time change preserved the path and reset counts. Browser reconfirmation, host confirmation, completion and History detail worked. Another host run confirmed despite a decline. No reply threshold.
- Simulator 18.6 verified permission denial, London manual search, standalone quest completion, key collection, failed sharing with configuration absent, cancellation with empty History, unavailable link, search exhaustion and cache recovery after restarting both processes. The invite was identical after successful reconnect.
- The owner has the uncommitted recording and screenshots under .audit. The review folder uses the handoff IDs. R04 and R05 are recording frames. States were captured across runs with different real results. System dialogs use the OS appearance. Handoff comparisons are visual checks, not pixel parity.

## Open before distribution

- No migration applied remotely, no web deployment, no device signing or TestFlight run. Provision staging, review the schema/grants and retention, then test Supabase anonymous sessions and the HTTPS service from separate real browsers. The local mode has a single test host. It cannot prove production authentication, guest delivery or external network reachability.
- No verified physical iPhone, iOS 17, Android, VoiceOver, largest text size or cross-device account recovery. History is a device cache of acknowledged completions. Only the active outing is polled. Standalone keys stay local. There is no analytics export or automatic data purge.
- Original names may be Hebrew. Pool-name heuristics can miss real halls, especially outside supported scripts. Other categories depend on provider classifications. Tokyo grouping covers recognized ward suffixes. Travel is a radius heuristic. Prices, hours and bookings are unknown.
- The initial build used plain tabs. The compact tag is drawn in SwiftUI. Product review should cover final artwork, link retention and privacy copy.

## Draft 5 follow-up

The first follow-up iOS 18.6 run passed 34 Swift tests, with one opt-in provider probe skipped. New checks load all eight illustrations at 240 × 372 points and reject invalid sharing origins.

- Compared all eight transparent PNGs with the originals using cmp. Each was identical. For the category captures, the Simulator used real searches with temporary activity exclusions in the local journal and a simulated position near Coney Island for beach. Restored Midtown, all categories and Reduce Motion off after checking. The category files in the review folder show the same door composition. The plan badge uses the same image cropped to its bottom square.
- Played back both Simulator recordings as frame sequences. Normal motion turns the handle over 140 ms and swings the leaf from 12° to 84° over 720 ms while the opening widens. A 400 ms key lift precedes the 250 ms tag turn. These are configured durations. Reduce Motion holds the door still for a 100 ms cut and shows the readable tag immediately. That build had no idle loops.
- Verified Proposed with a local reply on r14 and r15. Cancelled this test outing. The guest captures use a 393 × 852 browser, a loopback proxy and a local service with isolated PGlite storage. Delayed requests exposed pending and loading. Stopping the proxy during submission produced the offline state. Retrying preserved the selection and name and returned HTTP 200. The service rejected request 31 with HTTP 429. The browser showed a disabled send button and re-enabled it after a minute. Compared g03, g07, g08 and g09 with the December 16 references. Plan data, browser typography, system chrome and privacy text differ.
- Three Node tests passed with npm test in web, including public-origin validation. A local service restart returned HTTP 200 for the invitation. See [staging preparation](../web/README.md) for required server credentials, app settings and approval boundaries.

### Build and archive

From the worktree root with Xcode 26.3 (17C529), the following commands checked the build-setting handoff and produced the unsigned device archive. The example origin was inspected locally without connecting to it. The second build cleared the example setting.

```sh
D=C16E6A44-8B4F-44D9-B1EB-32AC96B48353
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist -destination "platform=iOS Simulator,id=$D" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO PLOTWIST_ORIGIN=https://invite.example.test build
plutil -extract PLOTWIST_ORIGIN raw DerivedData/Build/Products/Debug-iphonesimulator/Plotwist.app/Info.plist
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist -destination "platform=iOS Simulator,id=$D" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO build
xcodebuild -project Plotwist.xcodeproj -scheme Plotwist -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$PWD/DerivedData" -archivePath "$PWD/.audit/Plotwist.xcarchive" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO archive
app=.audit/Plotwist.xcarchive/Products/Applications/Plotwist.app
file "$app/Plotwist"
plutil -p "$app/Info.plist"
codesign -d --entitlements :- "$app"
find Plotwist "$app" -name '*.entitlements' -o -name embedded.mobileprovision
grep -E 'CODE_SIGN_ENTITLEMENTS|DEVELOPMENT_TEAM' Plotwist.xcodeproj/project.pbxproj
strings -a "$app/Plotwist" | grep -E 'localhost|127[.]0[.]0[.]1|LocalInvites'
xcrun assetutil --info "$app/Assets.car" | grep '"Name" : "category-'
```

Both Simulator builds and the Release archive succeeded. The archive contains an arm64 executable, dSYM, icon and all eight category renditions. The bundle is com.plotwist.app version 0.2.0 (4), minimum iOS 17.0. The origin and project URL are empty, so public sharing is disabled. Neither -LocalInvites nor the loopback invitation URL is present. The binary includes unrelated SDK strings for Supabase Auth (localhost port 9999), Sentry (localhost port 8969) and a bare loopback address.

The app is unsigned as expected. There is no embedded provisioning profile, target entitlements file or configured team. No signed entitlements could be inspected. Before TestFlight, confirm the Apple team and App Store Connect app, verify build 4 is unused for 0.2.0 or increment it, configure the approved staging service, create a signed distribution build with the team’s certificate, private key and profile, and validate its signature and entitlements. No upload or remote validation was performed.

## Phone feedback trial

The previous archive and screenshots describe the earlier revision. This trial used the iOS 18.6 Simulator only, with the same Debug test command above and npm test in web. Swift passed 36 tests with the opt-in network probe skipped. All four Node tests passed.

- Tested the capsule across all three tabs. Selected a 15-minute walk and a party of four in the compact panel, checked the secondary activities list, revealed a result and dismissed it. The candidate cleared and the shown place stayed excluded.
- Restricted activities temporarily with Simulator journal overrides to exercise the three new searches. MapKit returned The Morgan Library & Museum, Kumble Theater at Long Island University and Mid Manhattan Public Library. Verified the symbols in Reveal. Restored all activities.
- Shared the library plan locally, changed the count from four to three and confirmed with zero guest replies. The service returned three people at revision 1. Cancelled the local test outing.
- Sampled a horizontal line through the illuminated gap at 4 Hz. Its idle width varied from 17 to 26 pixels over a four-second cycle and stayed at 22 pixels with Reduce Motion enabled. Restored Reduce Motion off. Physical haptic strength requires device review.
- Local screenshots and clips are under .audit/phone-feedback. The capsule uses the existing material. New visual frames and venue photography remain pending.

## Review round 2

Used an iPhone 16 Simulator on iOS 18.6 at the handoff resolution of 1179 × 2556. Set D=BF942C25-965E-4940-ACBF-9EBFF5356D69 for the Simulator test command above. Swift passed 39 tests with one optional provider probe skipped. All four Node tests passed. A separate live MapKit check identified the mini golf and food market categories near Midtown. Compared the three illustration PNGs and five lighting PNGs byte for byte with the handoff. The tab reference images are excluded from the catalog.

- The summary and chevron toggle the four-row panel. The tune glyph opens the other preferences. Verified changing the count from the default two to four. Budget is a preference based on activity type and falls back when the preferred types have no eligible results.
- Compared the idle view and panel, search, beams, pop and place sheet with the six Reveal references. The three transient states are frames from the Simulator recording. Reduce Motion skips opening and pop. Tested swipe dismissal, close, venue sharing, acceptance and a local invitation. The place sheet uses SwiftUI over the tab bar, with a drag gesture on the image and grabber.
- Tested a new search with temporary category exclusions for each supplied illustration. MapKit returned mini golf, farmers markets and museums. Tall art uses a wider crop than bowling. The provider can misclassify venues. The picker rejects bowling associations, skips excluded categories in the request and reuses matching results in memory for up to a minute. It still excludes all shown places.
- Completed three standalone quests to populate the rail, opened the key collection, then accepted a bowling plan and attached and completed a quest. Confirmed and completed the local outing to check History. Captured ready, contextual and active Quests plus the History capsule. The rail reflects actual keys and is hidden before the first completion.
- The local review folder is .audit/round2. Native text, real venues, address wrapping, number of completed outings, system material and share UI differ from the drafts. No photo provider or map view was added. This revision was tested only on the Simulator and the local service.
