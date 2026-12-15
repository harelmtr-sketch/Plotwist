# Host-only planning (proposal under consideration)

- **Status** Proposal, not decided. Added Dec 16, 2026.
- **Source** Ilay, passed on by Harel on Dec 16, 2026.
- **Applies to** Any visual direction we pick.

## The idea

Today the group flow assumes every friend installs Plotwist, joins the crew with an invite code, readies up, and votes from their own phone.

Ilay's suggestion: only one person installs the app and acts as the host. The host plans an outing for some number of friends, then shares something those friends can interact with without installing anything. That makes the first use much easier, because the outing no longer waits on everyone downloading the app.

## How it could work

1. The host opens Plotwist and starts an outing for a chosen number of friends.
2. The host sets the plan inputs: area, travel time, transport, budget, and which activities are on the wheel.
3. The host spins and gets a place, or a short list of places, plus an optional side quest.
4. The host shares a link, for example through the system share sheet into WhatsApp or iMessage.
5. Friends open the link in a browser and respond: like or dislike the pick, say if they are coming, and optionally share their area or preferences.
6. The host sees the responses live and locks the plan.

## What this changes from the current build

| Area | Current build (main, e661018) | Host-only proposal |
| --- | --- | --- |
| Who installs | Every friend | Only the host |
| Joining | Invite code entered in the app | Link opened in a browser |
| Readiness | Each member readies up in the app | Not required, friends just respond |
| Location | Ready members share a location snapshot, midpoint if same city | Host location by default, friends' area optional through the link |
| Voting | In-app ballots, majority rules | Responses from the shared page, host decides how to weigh them |
| Backend | Anonymous sign-in per app user, membership-based access rules | Needs a public, link-scoped way for guests to read the outing and send a response |

## Open questions

- What exactly is the shared thing: a web page, a rich link preview, or an image with a link?
- What can friends do on it: vote, suggest, mark coming, share preferences?
- Is the in-app crew flow kept as an option, or replaced?
- Should friends' responses count as votes under the current majority rules, or be advice the host decides on?
- How long does a shared link stay valid, and who can open it?
- Does this change the Thursday TestFlight plan, which assumed friends install the build?

## Impact on the sprint

No code or design change starts from this note. It is recorded so the next design and build decisions account for it.
