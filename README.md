# Disorder - Invites

A World of Warcraft: Forever addon that adds Ignore and polite replies to group invites and requests to join.

## Installing

Put this folder in the game's `Interface/AddOns` as `Disorder_Invites`. It's listed under **Disorder** in the addon
list.

## Using it

When someone invites you, or asks to join your group, the popup has extra buttons:

- **Ignore** shrinks it to a small bar with the person's name, without answering. Click the bar to bring it back. When
  the popup would have run out the bar goes away, and a request to join is declined.
- **The three replies** decline and whisper the person why. Each kind of popup has its own three.

Drag the popup by its edge or text to move it; the bar can be dragged too. Both stay where you put them.

Change any button or whisper in Options > AddOns > Disorder - Invites. Empty a box to get the default back.

## Working on it

`docs/NOTES.md` has the design, `docs/TODO.md` what's next. There's no build step. After a change:

```sh
sh dev/check_globals.sh
lua dev/popup_check.lua
```
