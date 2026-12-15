# Host-only planning (proposal under consideration)

- **Status** Proposal, not decided. Added Dec 16, 2026.
- **Source** Ilay, passed on by Harel on Dec 16, 2026. Clarified by Harel the same day.
- **Applies to** Any visual direction we pick.

## The idea

Today the group flow assumes every friend installs Plotwist, joins the crew with an invite code, readies up, and votes from their own phone.

Ilay's suggestion, as Harel clarified it: only one person installs the app and acts as the host. The host plans an outing for some number of friends and uncovers the activity in the app. The host then sends something to the group chat that the friends can interact with. Friends never need to install Plotwist, which makes the first use much easier.

## How it could work

1. The host opens Plotwist and starts an outing for a chosen number of friends.
2. The host sets the plan inputs: area, travel time, transport, budget, and which activities are on the wheel.
3. The host spins and uncovers the activity and place, plus an optional side quest.
4. The host sends the result to the friends' group chat, for example through the system share sheet into WhatsApp or iMessage.
5. Friends interact with what was sent, from the group chat, without installing anything. What they can do is still open.
6. The host sees the friends' responses and settles the plan.

## What this changes from the current build

| Area | Current build (main, e661018) | Host-only proposal |
| --- | --- | --- |
| Who installs | Every friend | Only the host |
| How friends take part | Invite code entered in the app | Something the host sends to the group chat |
| Readiness | Each member readies up in the app | Not required |
| Location | Ready members share a location snapshot, midpoint if same city | Host location by default |
| Voting | In-app ballots, majority rules | Friends respond to what the host sent, host decides how to weigh it |
| Backend | Anonymous sign-in per app user, membership-based access rules | Needs a way for friends without the app to see the result and respond |

## Open questions

- What exactly does the host send to the group chat: a web page link, a rich link preview, an interactive card, or an image with a link?
- What can friends do with it: like or dislike, suggest something else, say if they are coming?
- Do friends' responses count as votes under the current majority rules, or is it advice the host decides on?
- Is the in-app crew flow kept as an option, or replaced?
- Does this change the Thursday TestFlight plan, which assumed friends install the build?

## Impact on the sprint

No code or design change starts from this note. It is recorded so the next design and build decisions account for it.
