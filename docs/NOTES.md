# Disorder - Invites: notes

## Agreed (user, 2026-12-22)

Both popups get Accept, Decline and Ignore, with three replies below. Replies differ by popup, decline as well as
whisper, start with thanks and end on something friendly. Labels and whispers are editable; the defaults are in
`Text.lua`. Ignore shrinks the popup to a small bar with the name; clicking it brings the popup back. All six buttons
are in one column at normal button size; the popup and the bar can be moved (user, 2026-12-23).

## How it works

From Blizzard's source (Gethe/wow-ui-source, branch `forever`: Blizzard_StaticPopup, Blizzard_StaticPopup_Game,
Blizzard_LFGUtil/Mainline/LFGUtil.lua), not all seen in game:

- Ignore is the popup's own third button. The replies are a frame put inside the popup, which grows to fit its
  children. The game puts its own buttons side by side on every show, and they're stacked after that.
- `PARTY_INVITE`: closing it declines unless `dialog.inviteAccepted` is set, so Ignore sets it. The popup doesn't
  carry the inviter; the name comes from `PARTY_INVITE_REQUEST`.
- `GROUP_INVITE_CONFIRMATION`: closing it doesn't answer, and the game shows the oldest pending request again on every
  close and every new request. `HandlePendingInviteConfirmation_StaticPopup` is wrapped to skip an ignored one.
- An ignored popup keeps its deadline, 60 seconds from first showing, on the bar and when brought back. An invite's bar
  then just goes away. A request is declined: only the oldest is offered, so an ignored one holds up the rest.
- A bar also goes when its invite is cancelled or replaced, or you join a group; a request's when you leave the group.
- When a groupmate suggests someone, the whisper goes to the person suggested.
- Replies are locked for half a second, as Blizzard does with Decline on invites.
- Both popups share one place and both bars another. Bars never moved follow the popups. A moved popup uses the
  definition's `AnchorDialogFrame`, which takes it out of the game's stack of popups; dragging is switched on only
  while the replies are on the popup, since its frame is shared.
- The save, `Disorder_InvitesDB`, holds text that differs from the defaults, and `popups` and `bars` places.
