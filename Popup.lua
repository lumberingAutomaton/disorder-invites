-- Adds an Ignore button and a row of replies to Blizzard's two group popups: someone inviting you, and someone asking
-- to join your group. A reply declines and whispers. Why each is handled as it is: docs/NOTES.md.

local addonName, ns = ...

local INVITE, REQUEST = "PARTY_INVITE", "GROUP_INVITE_CONFIRMATION"
local BUTTON_GAP = 5
local TEXT_GAP = 16 -- between the popup's text and its buttons
local BAR_HEIGHT = 22
local POPUP_X, POPUP_Y = 0, -135 -- where the game puts the first popup, from the top middle of the screen
local TEXT_MARGIN = 20
-- Blizzard locks Decline this long on an invite, against clicks meant for something else.
local LOCK_SECONDS = 0.5

local kindFor = { [INVITE] = ns.KINDS[1], [REQUEST] = ns.KINDS[2] }
local rows = {}
local inviter -- who sent the invite on screen; that popup doesn't carry it
local bars = {} -- an ignored popup, shrunk to a bar with the name on it

-- The player's own text if there is any, else the default. field is "label" or "whisper".
function ns.Get(kind, i, field)
	local saved = Disorder_InvitesDB and Disorder_InvitesDB[kind.key .. i]
	return saved and saved[field] or kind.replies[i][field]
end

-- Blank, or the same as the default, goes back to the default.
function ns.Set(kind, i, field, value)
	value = strtrim(value)
	if value == "" or value == kind.replies[i][field] then
		value = nil
	end
	Disorder_InvitesDB = Disorder_InvitesDB or {}
	local key = kind.key .. i
	local saved = Disorder_InvitesDB[key] or {}
	saved[field] = value
	Disorder_InvitesDB[key] = next(saved) and saved or nil
end

-- Where the popups or the bars go, from the top middle of the screen. Bars never moved sit just above the popups.
local function getPlace(what)
	local saved = Disorder_InvitesDB and Disorder_InvitesDB[what]
	if saved then
		return saved.x, saved.y
	elseif what == "bars" then
		local x, y = getPlace("popups")
		return x, y + BAR_HEIGHT + 2
	end
	return POPUP_X, POPUP_Y
end

local function savePlace(what, frame, below)
	local x = frame:GetCenter() - UIParent:GetCenter()
	Disorder_InvitesDB = Disorder_InvitesDB or {}
	Disorder_InvitesDB[what] = { x = x, y = frame:GetTop() - UIParent:GetTop() + below }
end

local function startDrag(frame)
	frame:StartMoving()
end

local function stopDrag(frame)
	frame:StopMovingOrSizing()
	frame:SetUserPlaced(false) -- the place is saved here, not by the game
end

local function placePopup(dialog)
	local x, y = getPlace("popups")
	dialog:SetPoint("TOP", UIParent, "TOP", x, y)
end

-- Popups with an AnchorDialogFrame are left out of the game's stack of popups. Only used once they've been moved.
local function useSavedPlace()
	if Disorder_InvitesDB and Disorder_InvitesDB.popups then
		for which in pairs(kindFor) do
			StaticPopupDialogs[which].AnchorDialogFrame = placePopup
		end
	end
end

local function makeMovable(dialog)
	dialog:SetMovable(true)
	dialog:SetClampedToScreen(true)
	dialog:RegisterForDrag("LeftButton")
	dialog:SetScript("OnDragStart", startDrag)
	dialog:SetScript("OnDragStop", function()
		stopDrag(dialog)
		savePlace("popups", dialog, 0)
		useSavedPlace()
		dialog:ClearAllPoints()
		placePopup(dialog)
		dialog.hasFixedPosition = true -- what the game sets for a popup with its own place
	end)
end

local function endMovable(dialog)
	dialog:StopMovingOrSizing()
	dialog:SetUserPlaced(false)
	dialog:SetScript("OnDragStart", nil)
	dialog:SetScript("OnDragStop", nil)
	dialog:RegisterForDrag()
	dialog:SetClampedToScreen(false)
	dialog:SetMovable(false)
end

-- That popup also covers confirmations where nobody asked to join: those are left as they are.
local function isJoinRequest(invite)
	local kind = GetInviteConfirmationInfo(invite)
	return kind == LE_INVITE_CONFIRMATION_REQUEST or kind == LE_INVITE_CONFIRMATION_SUGGEST
end

local function reply(which, dialog, i)
	local whisper = ns.Get(kindFor[which], i, "whisper")
	local name
	if which == INVITE then
		name = inviter
		StaticPopup_Hide(INVITE) -- closing it declines
	else
		local invite = dialog.data
		name = select(2, GetInviteConfirmationInfo(invite))
		RespondToInviteConfirmation(invite, false)
		StaticPopup_Hide(REQUEST, invite)
	end
	if name then
		C_ChatInfo.SendChatMessage(whisper, "WHISPER", nil, name)
	end
end

-- Popups are shared: leave this one before the game uses it for something else.
local function detach(row)
	local dialog = row.dialog
	row.dialog = nil
	endMovable(dialog)
	row:Hide()
	row:ClearAllPoints()
	row:SetParent(UIParent)
end

local function getRow(which)
	local row = rows[which]
	if row then
		return row
	end
	row = CreateFrame("Frame", nil, UIParent)
	row:Hide()
	row.buttons = {}
	for i = 1, #kindFor[which].replies do
		local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		button:SetScript("OnClick", function() reply(which, row.dialog, i) end)
		row.buttons[i] = button
	end
	-- Hiding the whole interface also lands here, with the popup still up.
	row:SetScript("OnHide", function()
		if row.dialog and not row.dialog:IsShown() then
			detach(row)
		end
	end)
	rows[which] = row
	return row
end

local function attach(which, dialog)
	local row = getRow(which)
	row.dialog = dialog
	row:SetParent(dialog)
	row:SetFrameLevel(dialog.ButtonContainer:GetFrameLevel())

	-- The game lines its buttons up side by side: stack them, all as wide as the widest. It lines them up again
	-- itself for the next popup.
	local container, stacked = dialog.ButtonContainer, dialog.visibleButtons
	local width, height = stacked[1]:GetSize()
	for i, button in ipairs(row.buttons) do
		button:SetText(ns.Get(kindFor[which], i, "label"))
		width = math.max(width, button:GetTextWidth() + TEXT_MARGIN)
	end
	for i, button in ipairs(stacked) do
		button:SetWidth(width)
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -(i - 1) * (height + BUTTON_GAP))
	end
	container:ClearAllPoints()
	container:SetPoint("TOP", dialog.Text, "BOTTOM", 0, -TEXT_GAP)

	for i, button in ipairs(row.buttons) do
		button:SetSize(width, height)
		button:ClearAllPoints()
		button:SetPoint("TOP", 0, -(i - 1) * (height + BUTTON_GAP))
		button:Disable()
	end
	row:SetSize(width, #row.buttons * (height + BUTTON_GAP) - BUTTON_GAP)
	row:ClearAllPoints()
	row:SetPoint("TOP", container, "BOTTOM", 0, -BUTTON_GAP)
	row:Show()
	dialog:SetWidthPadding(0) -- was making room for the buttons side by side
	dialog:Layout() -- fits the popup to what's inside it
	makeMovable(dialog)

	row.shows = (row.shows or 0) + 1
	local shows = row.shows
	C_Timer.After(LOCK_SECONDS, function()
		if shows == row.shows then
			for _, button in ipairs(row.buttons) do
				button:Enable()
			end
		end
	end)
end

hooksecurefunc("StaticPopup_Show", function(which, _, _, data)
	-- The game can reuse a popup the moment it closes, before its replies have left it.
	for kind, row in pairs(rows) do
		if row.dialog and (kind == which or row.dialog.which ~= kind) then
			detach(row)
		end
	end
	if not kindFor[which] or (which == REQUEST and not isJoinRequest(data)) then
		return
	end
	local dialog = StaticPopup_FindVisible(which, data)
	if dialog then
		attach(which, dialog)
	end
end)

local function clearBar(which)
	local bar = bars[which]
	if bar then
		bar.invite, bar.up = nil, false
		bar.count = bar.count + 1 -- its timer no longer counts
		bar:Hide()
	end
end

local function restore(which)
	local bar = bars[which]
	local invite, words = bar.invite, bar.words
	local left = math.max(bar.ends - GetTime(), 1)
	clearBar(which)
	if which == INVITE then
		StaticPopup_Show(INVITE, words)
	else
		UpdateInviteConfirmationDialogs()
	end
	local dialog = StaticPopup_FindVisible(which)
	if dialog and dialog.data == invite then
		StaticPopup_SetTimeLeft(dialog, left)
	end
end

local function runOut(which)
	local invite = bars[which].invite
	clearBar(which)
	if which == REQUEST then
		-- The game only offers the oldest request, so one never answered could hold up the rest.
		if GetNextPendingInviteConfirmation() == invite then
			RespondToInviteConfirmation(invite, false)
		end
		UpdateInviteConfirmationDialogs()
	end
end

-- The request bar goes above the invite bar when both are up; they move together.
local function rise(which)
	return which == REQUEST and BAR_HEIGHT or 0
end

local function placeBars()
	local x, y = getPlace("bars")
	for which, bar in pairs(bars) do
		bar:ClearAllPoints()
		bar:SetPoint("TOP", UIParent, "TOP", x, y + rise(which))
	end
end

local function minimize(which, dialog, name)
	local bar = bars[which]
	if not bar then
		bar = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
		bar:SetFrameStrata("DIALOG")
		bar:SetMovable(true)
		bar:SetClampedToScreen(true)
		bar:RegisterForDrag("LeftButton")
		bar:SetScript("OnDragStart", startDrag)
		bar:SetScript("OnDragStop", function()
			stopDrag(bar)
			savePlace("bars", bar, -rise(which))
			placeBars()
		end)
		bar:SetScript("OnClick", function() restore(which) end)
		bar.count = 0
		bars[which] = bar
	end
	bar.up = true
	bar.invite = dialog.data
	bar.words = dialog:GetTextFontString():GetText()
	bar.ends = GetTime() + dialog.timeleft
	bar:SetText(name)
	bar:SetSize(bar:GetTextWidth() + 2 * TEXT_MARGIN, BAR_HEIGHT)
	placeBars()
	bar:Show()

	bar.count = bar.count + 1
	local count = bar.count
	C_Timer.After(dialog.timeleft, function()
		if count == bar.count then
			runOut(which)
		end
	end)
end

local inviteInfo = StaticPopupDialogs[INVITE]
inviteInfo.button3 = ns.IGNORE
inviteInfo.OnAlt = function(dialog)
	-- Closing this popup declines unless it was accepted. This only stops that: nothing is accepted.
	dialog.inviteAccepted = 1
	minimize(INVITE, dialog, inviter)
end

local requestInfo = StaticPopupDialogs[REQUEST]
requestInfo.button3 = ns.IGNORE
requestInfo.DisplayButton3 = function(_, invite) return isJoinRequest(invite) end
requestInfo.OnAlt = function(dialog, invite)
	minimize(REQUEST, dialog, (select(2, GetInviteConfirmationInfo(invite))))
end

-- The game shows a pending request again whenever its popup closes or another request comes in.
local showRequest = HandlePendingInviteConfirmation_StaticPopup
function HandlePendingInviteConfirmation_StaticPopup(invite)
	local bar = bars[REQUEST]
	if bar and bar.up then
		if bar.invite == invite then
			return
		end
		clearBar(REQUEST) -- the ignored one is gone, or the game would have offered it first
	end
	showRequest(invite)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PARTY_INVITE_REQUEST")
events:RegisterEvent("PARTY_INVITE_CANCEL")
events:RegisterEvent("GROUP_JOINED")
events:RegisterEvent("GROUP_LEFT")
events:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name == addonName then
			useSavedPlace()
		end
		return
	elseif event == "GROUP_LEFT" then
		clearBar(REQUEST)
		return
	end
	clearBar(INVITE)
	if event == "PARTY_INVITE_REQUEST" then
		inviter = name
	end
end)
