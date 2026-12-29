-- Everything players read, and the default replies. A reply is a button's label and the whisper it sends.

local _, ns = ...

ns.IGNORE = "Ignore"

ns.KINDS = {
	{
		key = "invite",
		title = "Invite to their group",
		replies = {
			{ label = "Going solo", whisper = "Thanks for the invite, but I'm going solo right now. Have fun!" },
			{ label = "Heading out", whisper = "Thanks for the invite, but I'm about to head out. Best of luck!" },
			{
				label = "Maybe later",
				whisper = "Thanks for the invite, I need to finish something up, and will get back to you shortly"
					.. " if you're still open. Good luck in the meantime!",
			},
		},
	},
	{
		key = "request",
		title = "Request to join yours",
		replies = {
			{ label = "We're full", whisper = "Thanks, but we're full. Best of luck!" },
			{ label = "We're leaving", whisper = "Thanks, but we're leaving. Have a good one!" },
			{ label = "Specific comp", whisper = "Thanks, but we're looking for a specific comp. glhf!" },
		},
	},
}

ns.OPTIONS_TITLE = "Disorder - Invites"
ns.OPTIONS_LABEL = "Button"
ns.OPTIONS_WHISPER = "Whisper"
