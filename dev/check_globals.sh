#!/bin/sh
# Fail if any addon file reads or writes a global that isn't a known WoW API, Lua library or the addon's own.
# Catches a local declared below the function that uses it. Usage: sh dev/check_globals.sh (from the addon folder).
# Add new legitimate names to ALLOWED.
ALLOWED="ipairs pairs next select math strtrim CreateFrame hooksecurefunc UIParent C_Timer C_ChatInfo Settings
GetTime StaticPopupDialogs StaticPopup_Show StaticPopup_SetTimeLeft StaticPopup_Hide StaticPopup_FindVisible GetInviteConfirmationInfo RespondToInviteConfirmation
GetNextPendingInviteConfirmation UpdateInviteConfirmationDialogs HandlePendingInviteConfirmation_StaticPopup
LE_INVITE_CONFIRMATION_REQUEST LE_INVITE_CONFIRMATION_SUGGEST Disorder_InvitesDB"
status=0
for f in *.lua; do
	luac -p "$f" || { status=1; continue; }
	for name in $(luac -p -l "$f" | grep -E '(GET|SET)TABUP.*_ENV' | grep -oE '"[A-Za-z_][A-Za-z_0-9]*"' | tr -d '"' | sort -u); do
		case " $(echo $ALLOWED) " in
			*" $name "*) ;;
			*) echo "$f: unexpected global '$name'"; status=1 ;;
		esac
	done
done
[ $status -eq 0 ] && echo "globals OK"
exit $status
