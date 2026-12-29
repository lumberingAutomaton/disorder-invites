-- Runs the addon against a mock of Blizzard's popups (written from their Forever source): replies, Ignore, plain
-- buttons and edited text. Usage: lua dev/popup_check.lua (from the addon folder).
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) end end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local W = {}
W.__index = function(_, k) return W[k] or (k:match("^[A-Z]") and k ~= "ButtonContainer" and function() end) or nil end
local created = {}
local function widget() return setmetatable({ shown = true, enabled = true, scripts = {}, kids = {} }, W) end
function W:SetScript(n, f) self.scripts[n] = f end
W.HookScript = W.SetScript
function W:SetText(t) self.value = t end
function W:GetText() return self.value or "" end
function W:GetTextWidth() return 60 end
function W:GetWidth() return self.w or 440 end
function W:SetSize(w, h) self.w, self.h = w, h end
function W:GetSize() return self.w or 140, self.h or 21 end
function W:SetWidth(w) self.w = w end
function W:SetPoint(...) self.point = { ... } end
function W:RegisterForDrag(b) self.drag = b end
function W:GetCenter() return self.cx or 1000 end
function W:GetTop() return self.top or 800 end
function W:GetFrameLevel() return 1 end
function W:IsShown() return self.shown end
function W:Enable() self.enabled = true end
function W:Disable() self.enabled = false end
function W:SetParent(p)
	if self.parent then self.parent.kids[self] = nil end
	self.parent = p
	if p then p.kids[self] = true end
end
function W:Show() self.shown = true end
function W:Hide()
	if not self.shown then return end
	self.shown = false
	local function fire(f) if f.scripts.OnHide then f.scripts.OnHide(f) end; for k in pairs(f.kids) do if k.shown then fire(k) end end end
	fire(self)
end
function W:GetTextFontString() return self.words end
function W:CreateFontString() return widget() end
function CreateFrame(_, _, parent, template)
	local w = widget(); w.template = template; w:SetParent(parent); created[#created + 1] = w; return w
end
UIParent = widget()
function hooksecurefunc(k, f) local o = _G[k]; _G[k] = function(...) local r = o(...); f(...); return r end end
local timers, now = {}, 0
function GetTime() return now end
C_Timer = { After = function(s, f) timers[#timers + 1] = { s, f } end }
local function runTimers(upTo) local t = timers; timers = {}; for _, x in ipairs(t) do if x[1] <= upTo then x[2]() else timers[#timers + 1] = x end end end
Settings = { RegisterCanvasLayoutCategory = function(p) return p end, RegisterAddOnCategory = function() end }

local sent, declined, answers, pending = {}, 0, {}, {}
local people = { r1 = { 1, "Ann Smith" }, r2 = { 1, "Bob Jones" }, s1 = { 2, "Cat Hill" }, o1 = { 3, "Dan Fox" } }
LE_INVITE_CONFIRMATION_REQUEST, LE_INVITE_CONFIRMATION_SUGGEST = 1, 2
C_ChatInfo = { SendChatMessage = function(...) sent[#sent + 1] = { ... } end }
function GetInviteConfirmationInfo(i) return people[i][1], people[i][2] end
function GetNextPendingInviteConfirmation() return pending[1] end
function RespondToInviteConfirmation(i, yes)
	for n, p in ipairs(pending) do if p == i then table.remove(pending, n) end end
	answers[#answers + 1] = i .. tostring(yes)
end

StaticPopupDialogs = {
	PARTY_INVITE = {
		OnShow = function(d) d.inviteAccepted = nil end,
		OnAccept = function(d) d.inviteAccepted = 1 end,
		OnCancel = function() declined = declined + 1 end,
		OnHide = function(d) if not d.inviteAccepted then declined = declined + 1 end end,
	},
	GROUP_INVITE_CONFIRMATION = {
		OnAccept = function(_, i) RespondToInviteConfirmation(i, true) end,
		OnCancel = function(_, i) RespondToInviteConfirmation(i, false) end,
		OnHide = function() UpdateInviteConfirmationDialogs() end,
	},
}
local dialogs = {}
for n = 1, 4 do
	local d = widget(); d.shown = false; d.ButtonContainer = widget(); d.words = widget(); d.Text = d.words
	d.visibleButtons = { widget(), widget(), widget() }
	d.scripts.OnHide = function() StaticPopupDialogs[d.which].OnHide(d, d.data) end
	dialogs[n] = d
end
function StaticPopup_FindVisible(which) for _, d in ipairs(dialogs) do if d.shown and d.which == which then return d end end end
function StaticPopup_SetTimeLeft(d, t) d.timeleft = t end
function StaticPopup_Show(which, words, _, data)
	local d
	for _, x in ipairs(dialogs) do if not x.shown then d = x; break end end
	d.which, d.data, d.timeleft = which, data, 60
	d.words:SetText(words)
	d.point = nil
	if StaticPopupDialogs[which].AnchorDialogFrame then StaticPopupDialogs[which].AnchorDialogFrame(d) end
	d:Show()
	local info = StaticPopupDialogs[which]
	if info.OnShow then info.OnShow(d, data) end
	return d
end
function StaticPopup_Hide(which) local d = StaticPopup_FindVisible(which); if d then d:Hide() end end
function HandlePendingInviteConfirmation_StaticPopup(i)
	if not StaticPopup_FindVisible("GROUP_INVITE_CONFIRMATION") then StaticPopup_Show("GROUP_INVITE_CONFIRMATION", "", nil, i) end
end
function UpdateInviteConfirmationDialogs()
	local i = GetNextPendingInviteConfirmation()
	if i then HandlePendingInviteConfirmation_StaticPopup(i) end
end
local function click(which, n)
	local d = StaticPopup_FindVisible(which)
	local info = StaticPopupDialogs[which]
	local f = ({ info.OnAccept, info.OnCancel, info.OnAlt })[n]
	f(d, d.data, "clicked")
	if d.shown and d.which == which then d:Hide() end
end

local ns = {}
for _, f in ipairs({ "Text.lua", "Popup.lua", "Options.lua" }) do assert(loadfile(f))("Disorder_Invites", ns) end
local events
for _, w in ipairs(created) do if w.scripts.OnEvent then events = w end end
local function row(which) local d = StaticPopup_FindVisible(which); for k in pairs(d and d.kids or {}) do if k.buttons then return k end end end
local function reset() sent, declined, answers, pending, timers = {}, 0, {}, {}, {} end
local function invite(name) StaticPopup_Show("PARTY_INVITE", name); events.scripts.OnEvent(events, "PARTY_INVITE_REQUEST", name) end
local function bar(name) for _, w in ipairs(created) do if w.shown and w.value == name and w.parent == UIParent then return w end end end
local function request(id) pending[#pending + 1] = id; UpdateInviteConfirmationDialogs() end
local I, R = "PARTY_INVITE", "GROUP_INVITE_CONFIRMATION"

-- Invite: reply
invite("Eve Stone")
local r = row(I)
check(r and #r.buttons == 3 and r.buttons[1].value == "Going solo", "invite shows three replies")
check(not r.buttons[1].enabled, "replies start locked"); runTimers(1); check(r.buttons[1].enabled, "replies unlock")
r.buttons[3].scripts.OnClick()
check(declined == 1, "invite reply declines once, got " .. declined)
check(#sent == 1 and sent[1][2] == "WHISPER" and sent[1][4] == "Eve Stone" and sent[1][1]:find("finish something up"), "invite reply whispers")
check(r.parent == UIParent and not r.shown, "replies leave the popup")
-- Invite: Ignore, Decline, Accept
reset(); invite("Eve Stone"); click(I, 3); check(declined == 0 and #sent == 0 and not StaticPopup_FindVisible(I), "ignored invite sends nothing")
invite("Eve Stone"); StaticPopup_FindVisible(I):Hide(); check(declined == 1, "an invite after an ignored one still declines on close")
reset(); invite("Eve Stone"); click(I, 1); check(declined == 0 and #sent == 0, "accept untouched")
-- Invite: the bar
reset(); invite("Eve Stone"); click(I, 3); check(bar("Eve Stone"), "ignored invite leaves a bar")
now = 20; bar("Eve Stone").scripts.OnClick()
local d = StaticPopup_FindVisible(I)
check(d and d.timeleft == 40 and d.words.value == "Eve Stone" and row(I) and not bar("Eve Stone"), "the bar brings the invite back")
runTimers(60); check(StaticPopup_FindVisible(I) and declined == 0, "the old timer is dead")
row(I).buttons[1].scripts.OnClick(); check(declined == 1 and sent[1][4] == "Eve Stone", "a reply works after coming back")
reset(); invite("Eve Stone"); click(I, 3); runTimers(60); check(not bar("Eve Stone") and declined == 0 and #sent == 0, "the invite bar runs out quietly")
invite("Eve Stone"); click(I, 3); events.scripts.OnEvent(events, "PARTY_INVITE_CANCEL"); check(not bar("Eve Stone"), "a cancelled invite takes its bar")
-- Hiding the interface keeps the replies
reset(); invite("Eve Stone"); r = row(I); r.scripts.OnHide(r); check(row(I) == r and r.shown, "replies survive a hidden interface"); click(I, 2)
-- Request: reply, next one follows
reset(); request("r1"); request("r2"); row(R).buttons[1].scripts.OnClick()
check(answers[1] == "r1false" and #answers == 1 and sent[1][4] == "Ann Smith" and sent[1][1]:find("full"), "request reply declines and whispers")
check(StaticPopup_FindVisible(R).data == "r2" and row(R) and row(R).shown, "next request shows with replies")
click(R, 1); check(answers[2] == "r2true" and #sent == 1, "accept a request")
-- Request: Ignore
reset(); request("r1"); click(R, 3)
check(not StaticPopup_FindVisible(R) and #answers == 0 and #sent == 0, "ignored request stays hidden, unanswered")
request("r2"); check(not StaticPopup_FindVisible(R), "ignored request isn't brought back by another")
runTimers(60); check(answers[1] == "r1false" and StaticPopup_FindVisible(R).data == "r2", "when it runs out the next one shows"); click(R, 2)
-- Request: the bar
reset(); now = 0; request("r1"); click(R, 3); now = 15; check(bar("Ann Smith"), "ignored request leaves a bar")
bar("Ann Smith").scripts.OnClick()
check(StaticPopup_FindVisible(R).timeleft == 45 and row(R) and not bar("Ann Smith"), "the bar brings the request back")
runTimers(60); check(#answers == 0, "the old request timer is dead")
click(R, 3); check(bar("Ann Smith"), "ignored again"); runTimers(45); check(answers[1] == "r1false" and not bar("Ann Smith"), "keeps its first deadline")
reset(); request("r1"); click(R, 3); table.remove(pending, 1); request("r2")
check(not bar("Ann Smith") and StaticPopup_FindVisible(R).data == "r2", "a request that's gone takes its bar"); click(R, 2)
-- Suggested by a groupmate, and other confirmations
reset(); request("s1"); row(R).buttons[2].scripts.OnClick(); check(sent[1][4] == "Cat Hill", "suggestion whispers the candidate")
reset(); request("o1"); check(not row(R) and not StaticPopupDialogs[R].DisplayButton3(nil, "o1"), "other confirmations left alone"); click(R, 2)
-- All six in one column, the same size
reset(); invite("Eve Stone"); r = row(I)
check(r.buttons[1].point[3] == 0 and r.buttons[2].point[3] == -26 and r.buttons[3].point[3] == -52 and r.h == 73, "replies stack")
d = StaticPopup_FindVisible(I)
for n, b in ipairs(d.visibleButtons) do check(b.point[5] == -26 * (n - 1) and b.w == 140 and r.buttons[n].w == 140, "button " .. n .. " stacks") end
check(r.point[2] == d.ButtonContainer and r.point[5] == -5, "replies follow on below")
-- Moving the popup, and back to normal once it's gone
d = StaticPopup_FindVisible(I); check(d.drag == "LeftButton" and d.point == nil, "movable, and in the game's place until moved")
d.cx, d.top = 1300, 500; d.scripts.OnDragStart(d); d.scripts.OnDragStop(d)
check(Disorder_InvitesDB.popups.x == 300 and Disorder_InvitesDB.popups.y == -300, "place saved")
click(I, 3); check(not d.drag and not d.scripts.OnDragStart, "the shared popup stops being movable")
local b = bar("Eve Stone"); check(b.point[4] == 300 and b.point[5] == -276, "the bar follows the popup until moved")
b.cx, b.top = 900, 700; b.scripts.OnDragStop(b); check(Disorder_InvitesDB.bars.x == -100 and Disorder_InvitesDB.bars.y == -100, "bar place saved")
b.scripts.OnClick(); d = StaticPopup_FindVisible(I); check(d.point[4] == 300 and d.point[5] == -300, "comes back where it was put"); click(I, 2)
reset(); request("r1"); check(StaticPopup_FindVisible(R).point[4] == 300, "requests use the same place")
click(R, 3); b = bar("Ann Smith"); check(b.point[5] == -78, "request bar sits above the invite's")
b.cx, b.top = 1000, 722; b.scripts.OnDragStop(b); check(Disorder_InvitesDB.bars.y == -100, "either bar moves both"); runTimers(60)
-- A popup reused at once for a confirmation without replies
reset(); request("r1"); request("o1"); click(R, 2)
check(StaticPopup_FindVisible(R).data == "o1" and not row(R) and not StaticPopup_FindVisible(R).drag, "replies don't linger on a reused popup"); click(R, 2)
Disorder_InvitesDB = { popups = { x = 5, y = -6 } }; for _, i in pairs(StaticPopupDialogs) do i.AnchorDialogFrame = nil end
events.scripts.OnEvent(events, "ADDON_LOADED", "Disorder_Invites"); reset(); invite("Eve Stone")
check(StaticPopup_FindVisible(I).point[5] == -6, "place kept after a reload"); click(I, 2); Disorder_InvitesDB = nil
-- Edited text
local K = ns.KINDS[2]
ns.Set(K, 1, "whisper", " No room! "); check(ns.Get(K, 1, "whisper") == "No room!" and ns.Get(K, 1, "label") == "We're full", "edit one field")
reset(); request("r1"); row(R).buttons[1].scripts.OnClick(); check(sent[1][1] == "No room!", "edited whisper is sent")
ns.Set(K, 1, "whisper", ""); check(ns.Get(K, 1, "whisper") == K.replies[1].whisper and next(Disorder_InvitesDB) == nil, "blank goes back to default")
for _, k in ipairs(ns.KINDS) do for _, x in ipairs(k.replies) do check(#x.whisper <= 255 and #x.label <= 20, "fits: " .. x.label) end end
print(fails == 0 and "popup OK" or fails .. " failed"); os.exit(fails == 0)
