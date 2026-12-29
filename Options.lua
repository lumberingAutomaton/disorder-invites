-- The options page, under Options > AddOns: each reply's button label and whisper. Changes save as they're typed;
-- an emptied box goes back to the default.

local _, ns = ...

local LEFT, LABEL_WIDTH = 24, 130
local ROW_HEIGHT = 30
local MAX_LABEL = 20
local MAX_WHISPER_BYTES = 255 -- the game's limit for a chat message

local panel = CreateFrame("Frame")
panel:Hide()
local boxes = {}

local function text(font, words, x, y)
	local line = panel:CreateFontString(nil, "ARTWORK", font)
	line:SetPoint("TOPLEFT", x, y)
	line:SetText(words)
end

local function newBox(kind, i, field)
	local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	box:SetAutoFocus(false)
	box:SetHeight(20)
	box.Refresh = function()
		box:SetText(ns.Get(kind, i, field))
		box:SetCursorPosition(0)
	end
	box:SetScript("OnTextChanged", function(_, typed)
		if typed then
			ns.Set(kind, i, field, box:GetText())
		end
	end)
	box:SetScript("OnEnterPressed", function() box:ClearFocus() end)
	box:HookScript("OnEditFocusLost", box.Refresh)
	boxes[#boxes + 1] = box
	return box
end

text("GameFontNormalLarge", ns.OPTIONS_TITLE, LEFT - 8, -16)
local y = -56
for _, kind in ipairs(ns.KINDS) do
	text("GameFontNormal", kind.title, LEFT - 8, y)
	y = y - 24
	text("GameFontHighlightSmall", ns.OPTIONS_LABEL, LEFT - 4, y)
	text("GameFontHighlightSmall", ns.OPTIONS_WHISPER, LEFT + LABEL_WIDTH + 16, y)
	y = y - 16
	for i = 1, #kind.replies do
		local label = newBox(kind, i, "label")
		label:SetMaxLetters(MAX_LABEL)
		label:SetWidth(LABEL_WIDTH)
		label:SetPoint("TOPLEFT", LEFT, y)
		local whisper = newBox(kind, i, "whisper")
		whisper:SetMaxBytes(MAX_WHISPER_BYTES + 1) -- counts one for the end of the text
		whisper:SetPoint("TOPLEFT", LEFT + LABEL_WIDTH + 20, y)
		whisper:SetPoint("TOPRIGHT", -24, y)
		y = y - ROW_HEIGHT
	end
	y = y - 20
end

panel:SetScript("OnShow", function()
	for _, box in ipairs(boxes) do
		box.Refresh()
	end
end)

Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, ns.OPTIONS_TITLE))
