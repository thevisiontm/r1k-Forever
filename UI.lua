-- Rand1000 UI: the main window (Play, League, Ledger, History) and the slash commands.

local _, ns = ...
local T = ns.T
local C = T.C

local W, H = 600, 566
local CONTENT_TOP = -92

local L -- ns.Ledger, set at load

-- ===========================================================================
-- Window
-- ===========================================================================
local main = CreateFrame("Frame", "Rand1000Frame", UIParent)
main:SetSize(W, H)
main:SetPoint("CENTER")
main:SetFrameStrata("HIGH")
main:SetToplevel(true)
main:SetMovable(true)
main:EnableMouse(true)
main:SetClampedToScreen(true)
main:RegisterForDrag("LeftButton")
main:SetScript("OnDragStart", main.StartMoving)
-- Put the window's top-left corner on a whole screen pixel; text on a half pixel renders broken up.
local function SnapToPixels(self)
	local s, l, t = self:GetEffectiveScale(), self:GetLeft(), self:GetTop()
	if not (s and l and t) or s <= 0 then
		return
	end
	l, t = math.floor(l * s + 0.5) / s, math.floor(t * s + 0.5) / s
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
	return l, t
end
main:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local l, t = SnapToPixels(self)
	if ns.db and l then
		ns.db.pos = { "TOPLEFT", "BOTTOMLEFT", l, t }
	end
end)
main:Hide()
tinsert(UISpecialFrames, "Rand1000Frame")

T.Shadow(main, 46, 0.8)
local bg = T.Solid(main, C.bg, "BACKGROUND", -7)
bg:SetAllPoints()
local sheen = T.Tex(main, "BACKGROUND", -6)
sheen:SetPoint("TOPLEFT")
sheen:SetPoint("TOPRIGHT")
sheen:SetHeight(180)
T.Gradient(sheen, "VERTICAL", T.D(C.gold, 0, 0.17), T.D(C.gold, 0.40, 0.27))
local vignette = T.Tex(main, "BACKGROUND", -5)
vignette:SetPoint("BOTTOMLEFT")
vignette:SetPoint("BOTTOMRIGHT")
vignette:SetHeight(140)
T.Gradient(vignette, "VERTICAL", { 0, 0, 0, 0.45 }, { 0, 0, 0, 0 })
T.Border(main, { 1, 1, 1, 0.10 })
T.Dress(main)

-- Header band: a slightly lifted strip behind the logo and tabs, closed by a gold rule.
local headerBand = T.Tex(main, "BACKGROUND", -2)
headerBand:SetPoint("TOPLEFT", 1, -1)
headerBand:SetPoint("TOPRIGHT", -1, -1)
headerBand:SetHeight(89)
T.Gradient(headerBand, "VERTICAL", { 1, 1, 1, 0.035 }, { 1, 1, 1, 0.0 })

local topL, topR = T.Hairline(main, C.gold, 2)
topL:SetPoint("TOPLEFT")
topL:SetPoint("TOPRIGHT", main, "TOP")
topR:SetPoint("TOPLEFT", main, "TOP")
topR:SetPoint("TOPRIGHT")

-- Header: the R1k logo (TheVisionTM's art: skull die + lettering), a tagline beside it; record, help and close on
-- the right. The logo texture is 512x256 with the art in the top 213 rows, cropped off with SetTexCoord.
local LOGO_H = 58
local LOGO_W = math.floor(LOGO_H * 512 / 213 + 0.5)
local DEEP_RED = { 0.62, 0.04, 0.05 }
-- The glow lives in a frame that clips to the window, so the red never spills outside its edge.
local logoClip = CreateFrame("Frame", nil, main)
logoClip:SetAllPoints()
logoClip:SetClipsChildren(true)
local logoGlowHolder = CreateFrame("Frame", nil, logoClip)
logoGlowHolder:SetAllPoints()
local logoGlow = T.Media(logoGlowHolder, "glow", "BACKGROUND")
logoGlow:SetSize(150, 150)
logoGlow:SetPoint("CENTER", main, "TOPLEFT", 12 + LOGO_W * 0.175, -3 - LOGO_H * 0.5)
logoGlow:SetVertexColor(DEEP_RED[1], DEEP_RED[2], DEEP_RED[3], 1)
local logoPulse = T.PulseAlpha(logoGlow, 0.5, 1, 2.2)
logoPulse:Play()
local wordmark = T.Media(logoGlowHolder, "wordmark", "ARTWORK", 2)
wordmark:SetSize(LOGO_W, LOGO_H)
wordmark:SetTexCoord(0, 1, 0, 213 / 256)
wordmark:SetPoint("TOPLEFT", 12, -3)

local tagline = T.Text(main, 13, T.FONT_TITLE, C.goldDim)
tagline:SetPoint("BOTTOMLEFT", wordmark, "BOTTOMRIGHT", 10, 13)
tagline:SetText("A WoW Forever Death Roll Dice Game")
T.TextColor(tagline, T.D(C.gold, 1, 0.83))

local closeBtn = T.CloseButton(main, function()
	main:Hide()
end)
closeBtn:SetPoint("TOPRIGHT", -12, -12)

local helpBtn = CreateFrame("Button", nil, main)
helpBtn:SetSize(24, 24)
helpBtn:SetPoint("TOPRIGHT", -44, -12)
-- Ring and "?" are one texture, so the mark is centred exactly (text gets snapped to whole pixels).
local helpRing = T.Media(helpBtn, "helpbutton", "ARTWORK")
helpRing:SetAllPoints()
T.Tint(helpRing, C.gold, 0.90)
helpBtn:SetScript("OnEnter", function()
	T.Tint(helpRing, C.goldHi, 1)
	GameTooltip:SetOwner(helpBtn, "ANCHOR_BOTTOM")
	GameTooltip:SetText("How to play")
	GameTooltip:Show()
end)
helpBtn:SetScript("OnLeave", function()
	T.Tint(helpRing, C.gold, 0.90)
	GameTooltip:Hide()
end)
helpBtn:SetScript("OnClick", function()
	T.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
	if ns.ShowHelp then
		ns.ShowHelp()
	end
end)

local recordBadge = T.Text(main, 11, T.FONT_BOLD, C.muted)
recordBadge:SetPoint("RIGHT", helpBtn, "LEFT", -12, 0)

local byline = T.Text(main, 9, T.FONT_BODY, C.dim)
byline:SetPoint("TOPRIGHT", -16, -42)
byline:SetText("by TheVisionTM")

-- Tabs
local tabLine = T.Solid(main, C.line, "ARTWORK")
tabLine:SetPoint("TOPLEFT", 0, -90)
tabLine:SetPoint("TOPRIGHT", 0, -90)
tabLine:SetHeight(1)
local tabRuleL, tabRuleR = T.Hairline(main, C.goldDim, 1)
tabRuleL:SetPoint("TOPLEFT", 0, -90)
tabRuleL:SetPoint("TOPRIGHT", main, "TOP", 0, -90)
tabRuleR:SetPoint("TOPLEFT", main, "TOP", 0, -90)
tabRuleR:SetPoint("TOPRIGHT", 0, -90)

local content = CreateFrame("Frame", nil, main)
content:SetPoint("TOPLEFT", 0, CONTENT_TOP)
content:SetPoint("BOTTOMRIGHT", 0, 28)

-- Footer
local footerIcon = T.Media(main, "check", "ARTWORK")
footerIcon:SetSize(11, 11)
footerIcon:SetPoint("BOTTOMLEFT", 36, 10)
T.Tint(footerIcon, C.green, 1)
local footer = T.Text(main, 9, T.FONT_BODY, C.dim)
footer:SetPoint("LEFT", footerIcon, "RIGHT", 6, 0)
footer:SetText("Every roll is checked against the server's own roll message")
local footerRight = T.Text(main, 9, T.FONT_BODY, C.dim)
footerRight:SetPoint("BOTTOMRIGHT", -36, 10)
do
	-- The packager writes the release tag into the .toc; a copy straight from git still has the placeholder.
	local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local version = getMeta and getMeta("Rand1000", "Version")
	if type(version) ~= "string" or version == "" or version:find("@", 1, true) then
		version = "dev"
	elseif not version:find("^[vV]") then
		version = "v" .. version
	end
	footerRight:SetText("/r1k  ·  " .. version)
end

local pages = {}
local PAGE_ORDER = { "play", "table", "league", "ledger", "history" }
local currentPage = "play"

local tabs = T.Tabs(main, { "PLAY", "TABLE", "LEAGUE", "LEDGER", "HISTORY" }, function(i)
	currentPage = PAGE_ORDER[i]
	for key, page in pairs(pages) do
		if key == currentPage then
			page:Show()
		else
			page:Hide()
		end
	end
	if ns.Refresh then
		ns.Refresh()
	end
	if pages[currentPage] and main:IsShown() then
		T.Enter(pages[currentPage])
	end
end)
tabs:SetPoint("TOPLEFT", 8, -62)

-- The tagline sits at the right end of the tab row, under the byline.
local subtitle = T.Text(main, 9, T.FONT_BOLD, C.muted)
subtitle:SetPoint("RIGHT", main, "TOPRIGHT", -16, -76)
subtitle:SetText("FIRST TO ROLL A 1 LOSES")

local function NewPage(key)
	local p = CreateFrame("Frame", nil, content)
	p:SetAllPoints()
	p:Hide()
	pages[key] = p
	return p
end

local function SectionTitle(parent, text, x, y)
	local bar = T.Solid(parent, C.gold, "ARTWORK")
	bar:SetSize(3, 11)
	bar:SetPoint("TOPLEFT", x, y)
	local fs = T.Text(parent, 10, T.FONT_BODY, C.goldHi)
	fs:SetPoint("LEFT", bar, "RIGHT", 7, 0)
	fs:SetText(text)
	return fs
end

local function ClassInfo(unit)
	if not unit then
		return nil
	end
	local ok, _, class = pcall(UnitClass, unit)
	class = ok and ns.SafeString(class) or nil
	return class
end

local function ClassColor(class)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if c then
		return { c.r, c.g, c.b }
	end
	return C.text
end

local function SetClassIcon(tex, unit)
	local class = ClassInfo(unit)
	local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	if coords then
		tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
		tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		tex:SetVertexColor(1, 1, 1)
	else
		tex:SetTexture(T.MEDIA .. "emblem")
		tex:SetTexCoord(0, 1, 0, 1)
		tex:SetVertexColor(1, 1, 1)
	end
end

local function Colorize(fs, c)
	T.TextColor(fs, c)
end

local function SignedColor(n)
	if n > 0 then
		return C.green
	elseif n < 0 then
		return C.red
	end
	return C.muted
end

-- Each page is built inside its own do ... end block: Lua 5.1 allows only 200 locals per function.
-- What the pages share with the rest of the file is declared here.
local startInput, wagerInput, bestInput, unitSeg, timerSeg
local ChallengeUnit, CurrentOptions, UpdateMatchHint
local RefreshPlay, SelectedLeague, RefreshLeague, RefreshLedger, RefreshHistory

-- What TableUI.lua (loaded after this file) needs to build the TABLE page.
ns.UI = {
	main = main, NewPage = NewPage, SectionTitle = SectionTitle, Colorize = Colorize,
	ClassColor = function(unit) return ClassColor(ClassInfo(unit)) end, SetClassIcon = SetClassIcon,
	CurrentOptions = function() return CurrentOptions and CurrentOptions() or {} end,
	ChallengeUnit = function() return ChallengeUnit and ChallengeUnit() end,
	helpBtn = helpBtn, recordBadge = recordBadge,
}

do
-- ===========================================================================
-- PLAY: idle (new challenge), waiting, game
-- ===========================================================================
local play = NewPage("play")

-- ---------- idle ----------
local idle = CreateFrame("Frame", nil, play)
idle:SetAllPoints()

local cc = T.Panel(idle, { 1, 1, 1, 0.025 }, C.line)
cc:SetPoint("TOPLEFT", 18, -10)
cc:SetSize(340, 396)
SectionTitle(cc, "NEW CHALLENGE", 16, -16)

local practiceBtn = T.Button(cc, "PRACTICE", 84, 22, "ghost", nil, 9) -- click handler set below the inputs
practiceBtn:SetPoint("TOPRIGHT", -14, -10)

local oppLabel = T.Label(cc, "OPPONENT")
oppLabel:SetPoint("TOPLEFT", 16, -44)
local oppIcon = T.Tex(cc, "ARTWORK")
oppIcon:SetSize(30, 30)
oppIcon:SetPoint("TOPLEFT", 16, -58)
local oppName = T.Text(cc, 15, T.FONT_BODY, C.text)
oppName:SetPoint("TOPLEFT", 54, -60)
oppName:SetWidth(270)
oppName:SetJustifyH("LEFT")
local oppHint = T.Text(cc, 12, T.FONT_BODY, C.text)
oppHint:SetPoint("TOPLEFT", 54, -80)

local startLabel = T.Label(cc, "START AT")
startLabel:SetPoint("TOPLEFT", 16, -100)
startInput = T.Input(cc, 96, 28, true, 7, "1000")
startInput:SetPoint("TOPLEFT", 16, -114)

local wagerLabel = T.Label(cc, "WAGER")
wagerLabel:SetPoint("TOPLEFT", 120, -100)
wagerInput = T.Input(cc, 96, 28, true, 8, "0")
wagerInput:SetPoint("TOPLEFT", 120, -114)

local bestLabel = T.Label(cc, "BEST OF")
bestLabel:SetPoint("TOPLEFT", 224, -100)
bestInput = T.Input(cc, 100, 28, true, 2, "1")
bestInput:SetPoint("TOPLEFT", 224, -114)

local stakesLabel = T.Label(cc, "STAKES")
stakesLabel:SetPoint("TOPLEFT", 16, -152)
unitSeg = T.Segmented(cc, {
	{ text = "POINTS", value = "p" },
	{ text = "FRIENDLY", value = "f" },
}, 308, 24, function(v)
	if v == "f" then
		wagerInput:SetText("")
		wagerInput:Disable()
		wagerInput:SetAlpha(0.4)
	else
		wagerInput:Enable()
		wagerInput:SetAlpha(1)
	end
	if ns.db then
		ns.db.wager.unit = v
	end
end)
unitSeg:SetPoint("TOPLEFT", 16, -166)

local timerLabel = T.Label(cc, "TURN TIMER  ·  MISS IT = LOSS")
timerLabel:SetPoint("TOPLEFT", 16, -198)
local timerOptions = {}
for _, t in ipairs(ns.TIMEOUTS) do
	timerOptions[#timerOptions + 1] = { text = ns.TimerLabel(t), value = t }
end
timerSeg = T.Segmented(cc, timerOptions, 308, 24, function(v)
	if ns.db then
		ns.db.timeout = v
	end
end)
timerSeg:SetPoint("TOPLEFT", 16, -212)

function ChallengeUnit()
	if UnitExists("target") and UnitIsPlayer("target") and not UnitIsUnit("target", "player")
		and (UnitInParty("target") or UnitInRaid("target")) then
		return "target"
	end
	if IsInGroup() and not IsInRaid() and GetNumSubgroupMembers() == 1 then
		return "party1"
	end
	return nil
end

function CurrentOptions()
	local amount = tonumber(wagerInput:GetText()) or 0
	local bestOf = ns.NormalizeBestOf(bestInput:GetText())
	if ns.db then
		ns.db.wager.amount = amount
		ns.db.bestOf = bestOf
	end
	return {
		startMax = tonumber(startInput:GetText()),
		amount = amount,
		wunit = unitSeg.value,
		bestOf = bestOf,
		timeout = timerSeg.value,
	}
end

local challengeGlow = T.Media(cc, "glow", "BACKGROUND", 1)
challengeGlow:SetSize(380, 90)
challengeGlow:SetPoint("TOP", 0, -180)
T.Tint(challengeGlow, C.gold, 0.25)

local challengeBtn = T.Button(cc, "CHALLENGE", 308, 40, "gold", function()
	ns.Challenge(ChallengeUnit() or "target", CurrentOptions())
end, 16)
challengeBtn:SetPoint("TOPLEFT", 16, -246)

local matchHint = T.Text(cc, 9, T.FONT_BODY, C.muted)
matchHint:SetPoint("TOP", challengeBtn, "BOTTOM", 0, -6)
function UpdateMatchHint()
	local n = ns.NormalizeBestOf(bestInput:GetText())
	if n > 1 then
		T.FitText(matchHint, ("Best of %d: first to %d wins. Points are paid at match end."):format(n, ns.Need(n)), 308, T.FONT_BODY, 9, "", 9)
	else
		T.FitText(matchHint, "One round. Points are paid when someone rolls a 1.", 308, T.FONT_BODY, 9, "", 9)
	end
end
bestInput:HookScript("OnTextChanged", UpdateMatchHint)

practiceBtn:SetScript("OnClick", function()
	local o = CurrentOptions()
	ns.StartPractice(o.startMax, o.amount, o.wunit, o.bestOf)
end)

local div = T.Solid(cc, C.line, "ARTWORK")
div:SetPoint("TOPLEFT", 16, -316)
div:SetPoint("TOPRIGHT", -16, -316)
div:SetHeight(1)

local inviteLabel = T.Label(cc, "CHALLENGE BY NAME  ·  FRIENDS & GUILD")
inviteLabel:SetPoint("TOPLEFT", 16, -326)
local nameInput = T.Input(cc, 160, 28, false, 64, "Start typing a name")
nameInput:SetPoint("TOPLEFT", 16, -340)
local inviteBtn = T.Button(cc, "GROUP", 70, 28, "ghost", function()
	ns.InviteByName(nameInput:GetText(), CurrentOptions())
end)
inviteBtn:SetPoint("LEFT", nameInput, "RIGHT", 6, 0)
local remoteBtn = T.Button(cc, "REMOTE", 72, 28, "ghost", function()
	ns.ChallengeRemote(nameInput:GetText(), CurrentOptions())
end)
remoteBtn:SetPoint("LEFT", inviteBtn, "RIGHT", 6, 0)
local function ButtonTip(btn, title, text)
	btn:HookScript("OnEnter", function()
		GameTooltip:SetOwner(btn, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		GameTooltip:AddLine(text, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	btn:HookScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end
ButtonTip(inviteBtn, "Group and challenge", "Invites them to your group; the challenge goes out when they join. "
	.. "Rolls are real /roll results checked against the WoW server: the most secure way to play.")
ButtonTip(remoteBtn, "Remote challenge", "Plays without a group, by whisper. Rolls are made by both addons together "
	.. "and cannot be changed by either player, but only grouped /roll is checked by the WoW server.")
local modeNote = T.Text(cc, 9, T.FONT_BODY, C.muted)
modeNote:SetPoint("TOPLEFT", 16, -374)
modeNote:SetWidth(308)
modeNote:SetJustifyH("LEFT")
modeNote:SetText(("%s server-checked.   %s no group needed.")
	:format(T.Color("GROUP:", C.green), T.Color("REMOTE:", C.blue)))

-- ---------- name autocomplete: friends, Battle.net friends in this game, guild ----------
local SUGGEST_ROWS = 7
local suggest = CreateFrame("Frame", nil, main)
suggest:SetFrameStrata("FULLSCREEN_DIALOG")
suggest:SetWidth(308)
suggest:SetPoint("BOTTOMLEFT", nameInput, "TOPLEFT", 0, 3)
suggest:EnableMouse(true)
suggest:Hide()
T.Shadow(suggest, 16, 0.75)
local suggestBg = T.Solid(suggest, T.D(C.panel, 0.98, 0.82), "BACKGROUND")
suggestBg:SetAllPoints()
T.Border(suggest, T.D(C.gold, 0.45))

local SOURCE_COLOR = { Friend = C.green, ["Battle.net"] = C.blue, Guild = C.gold }
local suggestRows, suggestList, suggestSel, nameCache = {}, {}, 1, nil

local function AcceptSuggestion(i)
	local e = suggestList[i or suggestSel]
	if e then
		nameInput:SetText(e.name)
		nameInput:SetCursorPosition(#e.name)
	end
	suggest:Hide()
end

for i = 1, SUGGEST_ROWS do
	local b = CreateFrame("Button", nil, suggest)
	b:SetHeight(24)
	b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 24)
	b:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 24)
	b.sel = T.Solid(b, T.D(C.gold, 0.14), "BACKGROUND")
	b.sel:SetAllPoints()
	b.hl = T.Solid(b, { 1, 1, 1, 0.06 }, "HIGHLIGHT")
	b.hl:SetAllPoints()
	b.dot = T.Media(b, "glow", "ARTWORK")
	b.dot:SetSize(14, 14)
	b.dot:SetPoint("LEFT", 4, 0)
	b.name = T.Text(b, 12, T.FONT_BODY, C.text)
	b.name:SetPoint("LEFT", 22, 0)
	b.name:SetWidth(190)
	b.name:SetJustifyH("LEFT")
	b.source = T.Text(b, 9, T.FONT_BODY, C.muted)
	b.source:SetPoint("RIGHT", -8, 0)
	b:SetScript("OnClick", function()
		AcceptSuggestion(i)
		nameInput:SetFocus()
	end)
	b:SetScript("OnEnter", function()
		suggestSel = i
		for j, r in ipairs(suggestRows) do
			r.sel:SetShown(j == i)
		end
	end)
	suggestRows[i] = b
end

-- Everyone we can suggest. Names come back exactly as the game gives them (with surnames), so the invite works.
local function CollectNames()
	local list, seen = {}, {}
	local function add(name, online, source)
		name = ns.SafeString(name)
		if not name or seen[name:lower()] or ns.NameMatchesUnit(name, "player") then
			return
		end
		seen[name:lower()] = true
		list[#list + 1] = { name = name, online = online and true or false, source = source }
	end
	if C_FriendList and C_FriendList.GetNumFriends then
		local okN, n = pcall(C_FriendList.GetNumFriends)
		for i = 1, (okN and tonumber(n)) or 0 do
			local ok, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
			if ok and type(info) == "table" then
				add(info.name, info.connected, "Friend")
			end
		end
	end
	if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
		local okN, n = pcall(BNGetNumFriends)
		for i = 1, (okN and tonumber(n)) or 0 do
			local ok, acc = pcall(C_BattleNet.GetFriendAccountInfo, i)
			local gi = ok and type(acc) == "table" and acc.gameAccountInfo
			if type(gi) == "table" and gi.isOnline and gi.characterName
				and (not WOW_PROJECT_ID or gi.wowProjectID == WOW_PROJECT_ID) then
				add(gi.characterName, true, "Battle.net")
			end
		end
	end
	if IsInGuild and IsInGuild() and GetNumGuildMembers then
		local okN, n = pcall(GetNumGuildMembers)
		for i = 1, (okN and tonumber(n)) or 0 do
			local ok, name, _, _, _, _, _, _, _, online = pcall(GetGuildRosterInfo, i)
			if ok then
				add(name, online, "Guild")
			end
		end
	end
	return list
end

local function SortNames(a, b)
	if a.online ~= b.online then
		return a.online
	end
	return a.name:lower() < b.name:lower()
end

local function UpdateSuggest()
	if not nameInput:HasFocus() then
		suggest:Hide()
		return
	end
	nameCache = nameCache or CollectNames()
	local q = nameInput:GetText():lower()
	local starts, contains = {}, {}
	for _, e in ipairs(nameCache) do
		local n = e.name:lower()
		if q == "" then
			if e.online then
				starts[#starts + 1] = e
			end
		elseif n:sub(1, #q) == q then
			starts[#starts + 1] = e
		elseif n:find(q, 1, true) then
			contains[#contains + 1] = e
		end
	end
	table.sort(starts, SortNames)
	table.sort(contains, SortNames)
	suggestList = {}
	for _, e in ipairs(starts) do
		suggestList[#suggestList + 1] = e
	end
	for _, e in ipairs(contains) do
		suggestList[#suggestList + 1] = e
	end
	if #suggestList == 0 or (#suggestList == 1 and suggestList[1].name:lower() == q) then
		suggest:Hide()
		return
	end
	suggestSel = math.min(math.max(suggestSel, 1), math.min(#suggestList, SUGGEST_ROWS))
	for i, b in ipairs(suggestRows) do
		local e = suggestList[i]
		if e then
			b.name:SetText(e.name)
			local col = SOURCE_COLOR[e.source] or C.muted
			b.source:SetText(string.upper(e.source))
			Colorize(b.source, col)
			if e.online then
				T.Tint(b.dot, C.green, 1)
				Colorize(b.name, C.text)
			else
				b.dot:SetVertexColor(0.5, 0.5, 0.55, 0.5)
				Colorize(b.name, C.muted)
			end
			b.sel:SetShown(i == suggestSel)
			b:Show()
		else
			b:Hide()
		end
	end
	suggest:SetHeight(math.min(#suggestList, SUGGEST_ROWS) * 24 + 8)
	suggest:Show()
end

nameInput:SetAltArrowKeyMode(false)
nameInput:HookScript("OnTextChanged", function(_, user)
	if user then
		suggestSel = 1
	end
	UpdateSuggest()
end)
nameInput:HookScript("OnEditFocusGained", function()
	nameCache = nil
	if C_GuildInfo and C_GuildInfo.GuildRoster then
		pcall(C_GuildInfo.GuildRoster)
	elseif GuildRoster then
		pcall(GuildRoster)
	end
	UpdateSuggest()
end)
nameInput:HookScript("OnEditFocusLost", function()
	C_Timer.After(0.2, function()
		if not nameInput:HasFocus() then
			suggest:Hide()
		end
	end)
end)
nameInput:SetScript("OnTabPressed", function()
	if suggest:IsShown() then
		AcceptSuggestion()
	end
end)
nameInput:SetScript("OnEnterPressed", function(self)
	if suggest:IsShown() then
		AcceptSuggestion()
	else
		self:ClearFocus()
		ns.InviteByName(self:GetText(), CurrentOptions())
	end
end)
nameInput:SetScript("OnArrowPressed", function(_, key)
	if not suggest:IsShown() then
		return
	end
	local count = math.min(#suggestList, SUGGEST_ROWS)
	if key == "DOWN" then
		suggestSel = suggestSel % count + 1
	elseif key == "UP" then
		suggestSel = (suggestSel - 2) % count + 1
	else
		return
	end
	for j, r in ipairs(suggestRows) do
		r.sel:SetShown(j == suggestSel)
	end
end)

-- Record card
local rc = T.Panel(idle, { 1, 1, 1, 0.025 }, C.line)
rc:SetPoint("TOPRIGHT", -18, -10)
rc:SetSize(206, 396)
SectionTitle(rc, "YOUR RECORD", 16, -16)

local rcWL = T.Text(rc, 36, T.FONT_TITLE, C.text)
rcWL:SetPoint("TOP", 0, -46)
local rcWLLabel = T.Label(rc, "WINS  ·  LOSSES")
rcWLLabel:SetPoint("TOP", 0, -90)

local rateBg = T.Solid(rc, { 1, 1, 1, 0.07 }, "ARTWORK")
rateBg:SetSize(170, 6)
rateBg:SetPoint("TOP", 0, -112)
local rateFill = T.Tex(rc, "ARTWORK", 1)
rateFill:SetPoint("TOPLEFT", rateBg, "TOPLEFT")
rateFill:SetHeight(6)
T.Gradient(rateFill, "HORIZONTAL", T.D(C.green, 1, 0.6), C.green)
local rateText = T.Text(rc, 10, T.FONT_BODY, C.muted)
rateText:SetPoint("TOP", rateBg, "BOTTOM", 0, -6)

local rcRows = {}
local rcRowNames = { "NET POINTS", "BIGGEST WIN", "BEST STREAK", "GAMES PLAYED" }
for i, label in ipairs(rcRowNames) do
	local y = -152 - (i - 1) * 34
	local line = T.Solid(rc, C.line, "ARTWORK")
	line:SetPoint("TOPLEFT", 16, y + 8)
	line:SetPoint("TOPRIGHT", -16, y + 8)
	line:SetHeight(1)
	local l = T.Label(rc, label)
	l:SetPoint("TOPLEFT", 16, y - 4)
	local v = T.Text(rc, 13, T.FONT_BODY, C.text)
	v:SetPoint("TOPRIGHT", -16, y - 2)
	rcRows[i] = v
end
local rcHero = T.Text(rc, 18, T.FONT_TITLE, C.gold)
rcHero:SetPoint("BOTTOM", 0, 22)

-- ---------- waiting ----------
local waiting = CreateFrame("Frame", nil, play)
waiting:SetAllPoints()
local waitGlow = T.Media(waiting, "glow", "BACKGROUND")
waitGlow:SetSize(300, 300)
waitGlow:SetPoint("CENTER", 0, 50)
T.Tint(waitGlow, C.gold, 0.25)
local waitRing = T.Media(waiting, "ringdash", "ARTWORK")
waitRing:SetSize(150, 150)
waitRing:SetPoint("CENTER", 0, 50)
T.Tint(waitRing, C.gold, 0.8)
local waitSpin = T.Spin(waitRing, 2.4, true)
local waitDice = T.Media(waiting, "emblem", "ARTWORK", 1)
waitDice:SetSize(64, 64)
waitDice:SetPoint("CENTER", 0, 50)
local waitPulse = T.PulseAlpha(waitDice, 0.4, 1, 0.7)
local waitText = T.Text(waiting, 18, T.FONT_TITLE, C.text)
waitText:SetPoint("CENTER", 0, -50)
local waitPill = T.Pill(waiting, 220, 26, C.gold)
waitPill:SetPoint("CENTER", 0, -84)
local cancelBtn = T.Button(waiting, "CANCEL", 130, 30, "ghost", function()
	ns.CancelChallenge()
end)
cancelBtn:SetPoint("CENTER", 0, -130)

-- ---------- game ----------
local game = CreateFrame("Frame", nil, play)
game:SetAllPoints()

local pot = T.Pill(game, 220, 28, C.gold)
pot:SetPoint("TOP", 0, -6)
T.SetFont(pot.text, T.FONT_BODY, 12)

-- Round / match line (left) and the turn timer (right)
local matchLine = T.Text(game, 10, T.FONT_BODY, C.goldHi)
matchLine:SetPoint("TOPLEFT", 18, -14)
local matchSub = T.Label(game, "")
matchSub:SetPoint("TOPLEFT", 18, -28)
local timerIcon = T.Media(game, "ring", "ARTWORK")
timerIcon:SetSize(12, 12)
local timerText = T.Text(game, 11, T.FONT_BODY, C.text)
timerText:SetPoint("TOPRIGHT", -18, -14)
timerIcon:SetPoint("RIGHT", timerText, "LEFT", -5, 0)
local timerLabel2 = T.Label(game, "TURN TIMER")
timerLabel2:SetPoint("TOPRIGHT", -18, -28)

local arena = CreateFrame("Frame", nil, game)
arena:SetSize(210, 210)
arena:SetPoint("TOP", 0, -40)

local arenaGlow = T.Media(arena, "glow", "BACKGROUND")
arenaGlow:SetSize(330, 330)
arenaGlow:SetPoint("CENTER")
local arenaGlowPulse = T.PulseAlpha(arenaGlow, 0.55, 1, 1.4)
local ringBase = T.Media(arena, "ring", "ARTWORK")
ringBase:SetSize(200, 200)
ringBase:SetPoint("CENTER")
ringBase:SetVertexColor(1, 1, 1, 0.07)
local ringDash = T.Media(arena, "ringdash", "ARTWORK", 1)
ringDash:SetSize(200, 200)
ringDash:SetPoint("CENTER")
T.Tint(ringDash, C.gold, 0.6)
local ringSlow = T.Spin(ringDash, 40, true)
local ringFast = T.Media(arena, "ringdash", "ARTWORK", 2)
ringFast:SetSize(176, 176)
ringFast:SetPoint("CENTER")
ringFast:SetVertexColor(1, 1, 1, 0.5)
ringFast:Hide()
local ringFastSpin = T.Spin(ringFast, 0.5, false)
local innerDisc = T.Media(arena, "glow", "ARTWORK", -1)
innerDisc:SetSize(170, 170)
innerDisc:SetPoint("CENTER")
innerDisc:SetVertexColor(0, 0, 0, 0.7)

local capTop = T.Text(arena, 9, T.FONT_BODY, C.muted)
capTop:SetPoint("CENTER", 0, 40)
-- The roll number uses the game's own font at a fixed size. A bundled font's measured width can come back wrong in
-- game, which once blew the number up past the ring; the game font measures reliably. Long numbers shrink to fit.
local number = T.Text(arena, 44, T.FONT_BODY, C.text, "OUTLINE")
number:SetPoint("CENTER", 0, 0)
number:SetJustifyH("CENTER")
number:SetJustifyV("MIDDLE")
local NUM_SIZE, NUM_MAX_W = 44, 150
local numCur
local function NumFont(size)
	if numCur == size then
		return
	end
	numCur = size
	if number:SetFont(T.FONT_BODY, size, "OUTLINE") == false then
		number:SetFont(T.FONT_FALLBACK, size, "OUTLINE")
	end
end
local function SetNumber(text)
	NumFont(NUM_SIZE)
	number:SetText(text)
	local w = number:GetStringWidth()
	if w and w > NUM_MAX_W then
		NumFont(math.max(16, math.min(NUM_SIZE, math.floor(NUM_SIZE * NUM_MAX_W / w))))
	end
end
-- Fade-only pops: a scale animation on text stretches an already-drawn image and leaves it blurry.
local numberPop = T.FadePop(number, 0.3)
local capBottom = T.Text(arena, 10, T.FONT_BODY, C.muted)
capBottom:SetPoint("CENTER", 0, -40)
local bust = T.Text(arena, 34, T.FONT_TITLE, C.red)
bust:SetPoint("CENTER", 0, -70)
bust:SetText("BUSTED")
bust:Hide()
local bustPop = T.FadePop(bust, 0.35)
local shake = T.Shake(main, 1.5)
local thud = T.Shake(main, 0.5)

-- A die tumbling behind the number while a roll is in the air.
local tumble = T.Media(arena, "dice", "ARTWORK", 3)
tumble:SetSize(84, 84)
tumble:SetPoint("CENTER")
T.Tint(tumble, C.gold, 1)
tumble:Hide()

-- Full-window colour flash (red on a bust, gold on a close call). Sits above everything, takes no clicks.
local flashFrame = CreateFrame("Frame", nil, main)
flashFrame:SetAllPoints()
flashFrame:SetFrameLevel(main:GetFrameLevel() + 60)
local flash = T.Solid(flashFrame, { 1, 1, 1, 1 }, "OVERLAY")
flash:SetAllPoints()
flash:SetAlpha(0)
local flashRim = T.Media(flashFrame, "glow", "OVERLAY", 1)
flashRim:SetPoint("TOPLEFT", -120, 120)
flashRim:SetPoint("BOTTOMRIGHT", 120, -120)
flashRim:SetAlpha(0)
local function Flash(c, alpha, dur)
	flash:SetColorTexture(c[1], c[2], c[3], 1)
	flashRim:SetVertexColor(c[1], c[2], c[3], 1)
	T.Tween(flash, dur or 0.7, function(p)
		flash:SetAlpha(alpha * (1 - p))
		flashRim:SetAlpha(alpha * 1.4 * (1 - p))
	end)
end

-- Player cards
local function PlayerCard(anchor, x)
	local c = T.Panel(game, { 1, 1, 1, 0.03 }, C.line)
	c:SetSize(150, 180)
	c:SetPoint(anchor, x, -50)
	c.glow = T.Media(c, "glow", "BACKGROUND", -1)
	c.glow:SetPoint("TOPLEFT", -40, 40)
	c.glow:SetPoint("BOTTOMRIGHT", 40, -40)
	T.Tint(c.glow, C.gold, 0.35)
	c.glowPulse = T.PulseAlpha(c.glow, 0.3, 1, 0.8)
	c.iconRing = T.Media(c, "ring", "ARTWORK")
	c.iconRing:SetSize(54, 54)
	c.iconRing:SetPoint("TOP", 0, -14)
	c.icon = T.Tex(c, "ARTWORK", -1)
	c.icon:SetSize(44, 44)
	c.icon:SetPoint("CENTER", c.iconRing)
	c.role = T.Text(c, 9, T.FONT_BODY, C.muted)
	c.role:SetPoint("TOP", 0, -74)
	c.name = T.Text(c, 13, T.FONT_BODY, C.text)
	c.name:SetPoint("TOP", 0, -88)
	c.name:SetWidth(138)
	c.vs = T.Text(c, 10, T.FONT_BODY, C.muted)
	c.vs:SetPoint("TOP", 0, -112)
	c.bal = T.Text(c, 11, T.FONT_BODY, C.text)
	c.bal:SetPoint("TOP", 0, -128)
	c.score = T.Text(c, 24, T.FONT_TITLE, C.goldHi)
	c.score:SetPoint("TOPRIGHT", -10, -8)
	c.turn = T.Text(c, 10, T.FONT_BODY, C.goldHi)
	c.turn:SetPoint("BOTTOM", 0, 12)
	c.turnPulse = T.PulseAlpha(c.turn, 0.35, 1, 0.6)
	return c
end
local youCard = PlayerCard("TOPLEFT", 18)
local oppCard = PlayerCard("TOPRIGHT", -18)

-- Danger meter
local danger = CreateFrame("Frame", nil, game)
danger:SetSize(330, 30)
danger:SetPoint("TOP", 0, -258)
local dangerLabel = T.Label(danger, "BUST CHANCE")
dangerLabel:SetPoint("TOPLEFT")
local dangerValue = T.Text(danger, 11, T.FONT_BODY, C.text)
dangerValue:SetPoint("TOPRIGHT")
local dangerBg = T.Solid(danger, { 1, 1, 1, 0.07 }, "ARTWORK")
dangerBg:SetPoint("TOPLEFT", 0, -16)
dangerBg:SetPoint("TOPRIGHT", 0, -16)
dangerBg:SetHeight(6)
local dangerFill = T.Tex(danger, "ARTWORK", 1)
dangerFill:SetPoint("TOPLEFT", dangerBg, "TOPLEFT")
dangerFill:SetHeight(6)
local dangerTip = T.Media(danger, "glow", "ARTWORK", 2)
dangerTip:SetSize(26, 26)

-- Roll feed: chips, newest on the right
local CHIP_COUNT = 9
local chips = {}
for i = 1, CHIP_COUNT do
	local chip = T.Panel(game, { 0, 0, 0, 0.45 }, C.line)
	chip:SetSize(56, 24)
	chip.text = T.Text(chip, 11, T.FONT_BODY, C.text)
	chip.text:SetPoint("CENTER", 5, 0)
	chip.mark = T.Media(chip, "check", "ARTWORK")
	chip.mark:SetSize(9, 9)
	chip.mark:SetPoint("LEFT", 5, 0)
	-- who rolled it, under the chip
	chip.who = T.Text(chip, 8, T.FONT_BOLD, C.muted)
	chip.who:SetPoint("TOP", chip, "BOTTOM", 0, -3)
	chip.pop = T.FadePop(chip, 0.25)
	chip:Hide()
	chips[i] = chip
end

local rollGlow = T.Media(game, "glow", "BACKGROUND", 1)
rollGlow:SetSize(380, 110)
rollGlow:SetPoint("BOTTOM", 0, -24)
T.Tint(rollGlow, C.gold, 0.5)
local rollGlowPulse = T.PulseAlpha(rollGlow, 0.25, 1, 0.7)

local rollBtn = T.Button(game, "ROLL", 250, 46, "gold", function()
	local g = ns.game
	if g and g.state == "playing" and not ns.OpponentInGroup(g) then
		ns.InviteOpponent()
		return
	end
	ns.RollNow()
end, 17)
rollBtn:SetPoint("BOTTOM", 0, 8)

local forfeitBtn = T.Button(game, "FORFEIT", 84, 24, "danger", function()
	ns.Forfeit()
end, 10)
forfeitBtn:SetPoint("BOTTOMRIGHT", -18, 18)

local warnText = T.Text(game, 10, T.FONT_BODY, C.red)
warnText:SetPoint("BOTTOMLEFT", 18, 18)
warnText:SetWidth(150)
warnText:SetWordWrap(true)
warnText:SetJustifyH("LEFT")

-- Result overlay
local over = CreateFrame("Frame", nil, game)
over:SetAllPoints()
over:SetFrameLevel(game:GetFrameLevel() + 20)
over:Hide()
local overBand = T.Tex(over, "BACKGROUND")
overBand:SetPoint("LEFT", 0, 0)
overBand:SetPoint("RIGHT", 0, 0)
overBand:SetPoint("TOP", 0, -60)
overBand:SetHeight(218)
T.Gradient(overBand, "VERTICAL", T.D(C.bg, 0.97, 0.47), T.D(C.panel, 0.97, 0.6))
local overLineT1, overLineT2 = T.Hairline(over, C.gold, 1)
overLineT1:SetPoint("BOTTOMLEFT", overBand, "TOPLEFT")
overLineT1:SetPoint("BOTTOMRIGHT", overBand, "TOP")
overLineT2:SetPoint("BOTTOMLEFT", overBand, "TOP")
overLineT2:SetPoint("BOTTOMRIGHT", overBand, "TOPRIGHT")
local overLineB1, overLineB2 = T.Hairline(over, C.gold, 1)
overLineB1:SetPoint("TOPLEFT", overBand, "BOTTOMLEFT")
overLineB1:SetPoint("TOPRIGHT", overBand, "BOTTOM")
overLineB2:SetPoint("TOPLEFT", overBand, "BOTTOM")
overLineB2:SetPoint("TOPRIGHT", overBand, "BOTTOMRIGHT")
local overGlow = T.Media(over, "glow", "BORDER")
overGlow:SetSize(520, 220)
overGlow:SetPoint("CENTER", overBand, "TOP", 0, -109)
-- Layout runs from the band top: 24 of padding, the 170-tall laurels (title and amount sit between the wings),
-- the reason line, then 24 of padding again at the bottom.
local overTitle = T.Text(over, 46, T.FONT_TITLE, C.goldHi)
overTitle:SetPoint("CENTER", overBand, "TOP", 0, -101)
local overTitlePop = T.FadePop(overTitle, 0.4)
local overTitleDrop = T.SlideIn(overTitle, 0, -36, 0.32)
-- Defeat art (TheVisionTM): cracked laurels framing the title. The texture is padded to 1024x512, so crop it.
local overFlourish = T.Media(over, "defeat_flourish", "ARTWORK", 1)
overFlourish:SetTexCoord(0, 1, 0.166, 0.832)
overFlourish:SetSize(510, 170)
overFlourish:SetPoint("TOP", overBand, "TOP", 0, -24)
overFlourish:Hide()
local overCrown = T.Media(over, "crown", "ARTWORK", 2)
overCrown:SetSize(34, 34)
overCrown:SetPoint("BOTTOM", overTitle, "TOP", 0, 2)
T.Tint(overCrown, C.goldHi, 1)
local overCrownPop = T.Pop(overCrown, 2.6, 0.45)
-- a band of light that sweeps across the banner once
local overSweep = T.Media(over, "sweep", "ARTWORK", 3)
overSweep:SetSize(150, 218)
overSweep:SetBlendMode("ADD")
overSweep:SetAlpha(0)
-- victory burst: stars thrown out from behind the title
local burst = {}
for i = 1, 12 do
	local st = T.Media(over, "star", "ARTWORK", 2)
	T.Tint(st, C.goldHi, 1)
	st:Hide()
	burst[i] = st
end
local function Burst()
	for i, st in ipairs(burst) do
		local ang = (i / #burst) * 2 * math.pi + math.random() * 0.4
		local dist = 110 + math.random() * 120
		local size = 10 + math.random(0, 8)
		st:SetSize(size, size)
		st:Show()
		T.Tween(st, 0.9 + math.random() * 0.3, function(p)
			st:ClearAllPoints()
			st:SetPoint("CENTER", overTitle, "CENTER", math.cos(ang) * dist * p, math.sin(ang) * dist * 0.55 * p)
			st:SetRotation(p * 3)
			st:SetAlpha(1 - p * p)
		end, {
			delay = 0.08,
			done = function()
				st:Hide()
			end,
		})
	end
end
local function Sweep()
	local half = W / 2 - 75
	T.Tween(overSweep, 0.9, function(p)
		overSweep:ClearAllPoints()
		overSweep:SetPoint("CENTER", overBand, "CENTER", -half + 2 * half * p, 0)
		overSweep:SetAlpha(0.22 * math.sin(p * math.pi))
	end, { delay = 0.2, ease = T.EaseInOut })
end
local overAmount = T.Text(over, 15, T.FONT_BODY, C.text)
overAmount:SetPoint("CENTER", overBand, "TOP", 0, -149)
local overReason = T.Text(over, 11, T.FONT_BODY, C.muted)
overReason:SetPoint("CENTER", overBand, "TOP", 0, -187)
local overEnter = T.SlideIn(over, 0, 0, 0.35)
local rematchBtn = T.Button(over, "REMATCH", 160, 42, "gold", function()
	over:Hide()
	T.StopSting()
	ns.Rematch()
end, 15)
rematchBtn:SetPoint("BOTTOM", -86, 8)
local doneBtn = T.Button(over, "DONE", 160, 42, "ghost", function()
	over:Hide()
	T.StopSting()
	ns.CloseGame()
end, 15)
doneBtn:SetPoint("BOTTOM", 86, 8)

-- ---------- play logic ----------
local anim = { active = false }

local function DangerColor(frac)
	-- green -> gold -> red
	if frac < 0.5 then
		local t = frac / 0.5
		return { C.green[1] + (C.gold[1] - C.green[1]) * t, C.green[2] + (C.gold[2] - C.green[2]) * t, C.green[3] + (C.gold[3] - C.green[3]) * t }
	end
	local t = (frac - 0.5) / 0.5
	return { C.gold[1] + (C.red[1] - C.gold[1]) * t, C.gold[2] + (C.red[2] - C.gold[2]) * t, C.gold[3] + (C.red[3] - C.gold[3]) * t }
end

local function UpdateDanger(g)
	local max = g.max
	local frac = 1 - math.log(max) / math.log(math.max(g.startMax, 2))
	frac = math.max(0, math.min(1, frac))
	local col = DangerColor(frac)
	local width = 330 * math.max(frac, 0.02)
	dangerFill:SetWidth(width)
	T.Gradient(dangerFill, "HORIZONTAL", C.green, col)
	dangerTip:ClearAllPoints()
	dangerTip:SetPoint("CENTER", dangerFill, "RIGHT")
	dangerTip:SetVertexColor(col[1], col[2], col[3], 0.9)
	local pct = 100 / max
	dangerValue:SetText(("%s%%  ·  1 in %s"):format(pct >= 10 and ("%.0f"):format(pct) or ("%.2f"):format(pct), T.Num(max)))
	Colorize(dangerValue, col)
	arenaGlow:SetVertexColor(col[1], col[2], col[3], 0.45)
end

local pendingOver = false -- the result screen is on its way (after the last roll's animation)
local function Holding()
	return anim.active or GetTime() < (anim.holdUntil or 0)
end

local function UpdateChips(g)
	-- While a finished round's result is on screen, keep showing that round's rolls.
	local hist = (Holding() and g.lastHistory and #g.history == 0) and g.lastHistory or g.history
	local n = #hist
	local shown = math.min(n, CHIP_COUNT)
	local total = shown * 56 + (shown - 1) * 6
	for i = 1, CHIP_COUNT do
		local chip = chips[i]
		if i <= shown then
			local e = hist[n - shown + i]
			chip.text:SetText(T.Num(e.value))
			-- your surviving rolls green, the opponent's light grey. A 1 is red when you rolled it and gold when
			-- your opponent did, because that one is a win for you.
			local lostRoll = e.value == 1
			local endCol = e.who == "me" and C.red or C.gold
			local col = lostRoll and endCol or (e.who == "me" and C.green or C.muted)
			chip.border.SetColor(col[1], col[2], col[3], 0.7)
			Colorize(chip.text, col)
			chip.who:SetText(e.who == "me" and "YOU" or "THEM")
			chip.who:SetTextColor(col[1], col[2], col[3], 0.85)
			-- the mark (server check, or sync for remote rolls) takes the 1's colour too
			local markCol = e.verified and C.green or C.gold
			if lostRoll then
				markCol = endCol
			end
			chip.mark:SetTexture(T.MEDIA .. (e.verified and "check" or "sync"))
			chip.mark:SetVertexColor(markCol[1], markCol[2], markCol[3])
			chip:ClearAllPoints()
			chip:SetPoint("TOPLEFT", game, "TOP", -total / 2 + (i - 1) * 62, -298)
			if not chip:IsShown() or chip.seq ~= n - shown + i then
				chip.seq = n - shown + i
				chip:Show()
				if i == shown then
					chip.pop:Play()
				end
			end
		else
			chip:Hide()
			chip.seq = nil
		end
	end
end

local function FillPlayerCard(c, unit, isMe, g)
	local class = ClassInfo(unit)
	SetClassIcon(c.icon, unit)
	c.name:SetText(isMe and ns.DisplayName("player") or g.opp.display)
	Colorize(c.name, ClassColor(class))
	c.role:SetText(isMe and "YOU" or "OPPONENT")
	local me = L.Me()
	local p = me and L.Pair(me, g.opp.guid) or { wins = 0, losses = 0, gold = 0, points = 0 }
	if isMe then
		c.vs:SetText(("RECORD VS  %d - %d"):format(p.wins, p.losses))
		local s = me and L.Stats(me) or { netP = 0 }
		c.bal:SetText("NET " .. T.Amount(s.netP, "p", true, 10))
	else
		c.vs:SetText(("RECORD VS  %d - %d"):format(p.losses, p.wins))
		if p.points ~= 0 then
			c.bal:SetText(p.points > 0 and ("OWES YOU " .. T.Amount(p.points, "p")) or ("YOU OWE " .. T.Amount(-p.points, "p")))
		else
			c.bal:SetText(T.Color("ALL SQUARE", C.muted))
		end
	end
	if g.bestOf and g.bestOf > 1 then
		c.score:SetText(tostring(g.score[isMe and "me" or "opp"]))
		c.score:Show()
	else
		c.score:Hide()
	end
	local active = g.state == "playing" and g.turn == (isMe and "me" or "opp") and not Holding()
	if active then
		local col = isMe and C.gold or C.blue
		c.border.SetColor(col[1], col[2], col[3], 0.9)
		c.glow:SetVertexColor(col[1], col[2], col[3], 0.4)
		c.glow:Show()
		if not c.glowPulse:IsPlaying() then
			c.glowPulse:Play()
		end
		c.turn:SetText(isMe and "YOUR TURN" or "ROLLING...")
		Colorize(c.turn, col)
		c.turn:Show()
		if not c.turnPulse:IsPlaying() then
			c.turnPulse:Play()
		end
		c.iconRing:SetVertexColor(col[1], col[2], col[3], 0.9)
	else
		T.BorderColor(c.border, C.line)
		c.glow:Hide()
		c.glowPulse:Stop()
		c.turn:Hide()
		c.turnPulse:Stop()
		c.iconRing:SetVertexColor(1, 1, 1, 0.15)
	end
end

local function ShowOver(g, quiet)
	local won = g.loser == "opp"
	if not g.loser then
		overTitle:SetText("VOID")
		Colorize(overTitle, C.muted)
		overAmount:SetText("No winner, no wager")
		overGlow:SetVertexColor(1, 1, 1, 0.1)
	elseif won then
		overTitle:SetText("VICTORY")
		Colorize(overTitle, C.goldHi)
		overAmount:SetText(g.unit == "f" and "Bragging rights" or T.Amount(g.wager, g.unit, true, 18))
		T.Tint(overGlow, C.gold, 0.45)
		if quiet then
			-- shown again without the music (the window was reopened on a finished match)
		elseif ns.db.stings == false or not T.PlaySting("r1k-Win.mp3") then
			T.PlaySound("LFG_REWARDS", "IG_QUEST_LIST_COMPLETE")
		end
	else
		overTitle:SetText("YOU LOSE")
		Colorize(overTitle, C.red)
		overAmount:SetText(g.unit == "f" and "Better luck next time" or T.Amount(-g.wager, g.unit, true, 18))
		T.Tint(overGlow, C.red, 0.4)
		if quiet then
			-- no music when shown again
		elseif ns.db.stings == false or not T.PlaySting("r1k-Loss.mp3") then
			T.PlaySound("IG_QUEST_CANCEL")
		end
	end
	overReason:SetText(g.reason or "")
	if g.bestOf and g.bestOf > 1 and g.loser then
		overAmount:SetText(overAmount:GetText() .. "    " .. T.Color(("%d - %d"):format(g.score.me, g.score.opp), C.muted))
	end
	over:Show()
	overEnter:Play()
	overFlourish:Hide()
	overCrown:SetShown(won and g.loser ~= nil)
	if won and g.loser then
		overTitlePop:Play()
		overCrownPop:Play()
		Burst()
		Sweep()
	elseif g.loser then
		-- defeat lands heavily: the title drops in, the cracked laurels fade up and the window takes a small hit
		overTitleDrop:Play()
		overFlourish:Show()
		overFlourish:SetAlpha(0)
		T.FadeTo(overFlourish, 0.95, 0.5, 0.15)
		C_Timer.After(0.3, function()
			thud:Play()
		end)
	else
		overTitlePop:Play()
	end
	if g.practice or ns.UnitByGUID(g.opp.guid) then
		rematchBtn:Enable()
	else
		rematchBtn:Disable()
	end
end

-- Turn timer: counts down for whoever must roll. Under an hour it turns red.
function ns.RefreshTimer()
	local g = ns.game
	local left = ns.TimeLeft(g)
	if not left then
		timerText:SetText(g and g.practice and "NO TIMER" or "")
		Colorize(timerText, C.muted)
		timerIcon:SetShown(false)
		timerLabel2:SetShown(false)
		return
	end
	timerIcon:SetShown(true)
	timerLabel2:SetShown(true)
	timerLabel2:SetText(g.turn == "me" and "YOU MUST ROLL WITHIN" or (string.upper(g.opp.display) .. " MUST ROLL WITHIN"))
	timerText:SetText(ns.TimeText(left))
	local col = left < 3600 and C.red or (g.turn == "me" and C.gold or C.text)
	Colorize(timerText, col)
	timerIcon:SetVertexColor(col[1], col[2], col[3], 0.9)
end

function RefreshPlay()
	local g = ns.game
	idle:Hide()
	waiting:Hide()
	game:Hide()
	waitSpin:Stop()
	waitPulse:Stop()

	if g then
		game:Show()
		if not ringSlow:IsPlaying() then
			ringSlow:Play()
		end
		if not arenaGlowPulse:IsPlaying() then
			arenaGlowPulse:Play()
		end
		pot.text:SetText(g.unit == "f" and "FRIENDLY MATCH" or ("POT   " .. T.Amount(g.wager * 2, g.unit, false, 12)))
		pot:SetWidth(math.max(180, pot.text:GetStringWidth() + 40))
		if g.bestOf and g.bestOf > 1 then
			-- two short lines so they clear the pot in the middle
			matchLine:SetText(("BEST OF %d  ·  ROUND %d"):format(g.bestOf, g.round))
			matchSub:SetText(("%sFIRST TO %d WINS"):format(g.remote and "REMOTE  ·  " or "", g.need))
		else
			matchLine:SetText(g.practice and "PRACTICE" or "SINGLE ROUND")
			matchSub:SetText(g.remote and "REMOTE" or "")
		end
		ns.RefreshTimer()
		FillPlayerCard(youCard, "player", true, g)
		FillPlayerCard(oppCard, g.opp.unit, false, g)
		UpdateDanger(g)
		UpdateChips(g)
		warnText:SetText(g.warnings[#g.warnings] or "")
		if g.remote and g.state == "playing" and not g.warnings[1] and g.oppOffline then
			warnText:SetText(("%s looks offline. Rolls go through when you are both online."):format(g.opp.display))
		end

		if not Holding() then
			if g.state == "playing" then
				bust:Hide()
				SetNumber(T.Num(g.max))
				Colorize(number, C.text)
				if #g.history == 0 then
					capTop:SetText(g.bestOf > 1 and ("ROUND %d  ·  STARTING AT"):format(g.round) or "STARTING AT")
				else
					capTop:SetText("CURRENT MAX")
				end
				capBottom:SetText(("ROLL  1 - %s"):format(T.Num(g.max)))
			end
		end

		if g.state == "playing" then
			over:Hide()
			forfeitBtn:Show()
			rollBtn:Show()
			if not ns.OpponentInGroup(g) then
				rollBtn:SetLabel(("INVITE %s BACK"):format(string.upper(g.opp.display)))
				rollBtn:Enable()
				rollGlow:Hide()
				rollGlowPulse:Stop()
				warnText:SetText(("%s is not in your group. Rolls only count when you are grouped. The turn timer keeps running."):format(g.opp.display))
			elseif Holding() then
				rollBtn:Disable()
				rollGlow:Hide()
				rollGlowPulse:Stop()
			elseif g.turn == "me" and g.remote and g.myRoll then
				rollBtn:SetLabel(g.oppOffline and ("%s OFFLINE  ·  ROLL QUEUED"):format(string.upper(g.opp.display))
					or ("LOCKED IN  ·  WAITING FOR %s"):format(string.upper(g.opp.display)))
				rollBtn:Disable()
				rollGlow:Hide()
				rollGlowPulse:Stop()
			elseif g.turn == "me" then
				rollBtn:SetLabel(("ROLL  1 - %s"):format(T.Num(g.max)))
				if g.rolling or anim.active then
					rollBtn:Disable()
				else
					rollBtn:Enable()
				end
				rollGlow:Show()
				if not rollGlowPulse:IsPlaying() then
					rollGlowPulse:Play()
				end
			else
				rollBtn:SetLabel(("WAITING FOR %s"):format(string.upper(g.opp.display)))
				rollBtn:Disable()
				rollGlow:Hide()
				rollGlowPulse:Stop()
			end
		else
			rollBtn:Hide()
			forfeitBtn:Hide()
			rollGlow:Hide()
			rollGlowPulse:Stop()
			-- A finished match must always end on its result screen (with REMATCH and DONE), never a bare dial.
			if not over:IsShown() and not Holding() and not pendingOver then
				ShowOver(g, true)
			end
		end
		return
	end

	ringSlow:Stop()
	arenaGlowPulse:Stop()
	over:Hide()

	if ns.outgoing then
		waiting:Show()
		waitSpin:Play()
		waitPulse:Play()
		waitText:SetText(("Waiting for %s%s"):format(ns.OutName(ns.outgoing), ns.outgoing.remote and "  (remote)" or ""))
		local o = ns.outgoing
		waitPill.text:SetText(("RAND %s  ·  %s  ·  %s"):format(T.Num(o.startMax),
			o.bestOf > 1 and ("BEST OF " .. o.bestOf) or "1 ROUND",
			o.wunit == "f" and "FRIENDLY" or T.Amount(o.amount, o.wunit)))
		waitPill:SetWidth(math.max(200, waitPill.text:GetStringWidth() + 40))
		return
	end

	idle:Show()
	local unit = ChallengeUnit()
	if unit then
		oppName:SetText(ns.DisplayName(unit))
		Colorize(oppName, ClassColor(ClassInfo(unit)))
		SetClassIcon(oppIcon, unit)
		oppHint:SetText(unit == "target" and "Your target" or "Your group partner")
		challengeBtn:Enable()
	else
		oppName:SetText("No opponent")
		Colorize(oppName, C.dim)
		SetClassIcon(oppIcon, nil)
		oppHint:SetText("Target a player in your group")
		challengeBtn:Disable()
	end

	local me = L.Me()
	local s = me and L.Stats(me) or L.Stats("")
	rcWL:SetText(("%d - %d"):format(s.wins, s.losses))
	local rate = s.games > 0 and s.wins / s.games or 0
	rateFill:SetWidth(math.max(1, 170 * rate))
	rateText:SetText(s.games > 0 and ("%d%% WIN RATE"):format(math.floor(rate * 100 + 0.5)) or "NO GAMES YET")
	rcRows[1]:SetText(T.Amount(s.netP, "p", true))
	rcRows[2]:SetText(s.bigP > 0 and T.Amount(s.bigP, "p") or "-")
	rcRows[3]:SetText(s.best > 0 and (s.best .. " wins") or "-")
	rcRows[4]:SetText(T.Num(s.games))
	if s.netP > 0 then
		rcHero:SetText("YOU ARE UP")
		Colorize(rcHero, C.green)
	elseif s.netP < 0 then
		rcHero:SetText("YOU ARE DOWN")
		Colorize(rcHero, C.red)
	else
		rcHero:SetText(s.games > 0 and "DEAD EVEN" or "READY TO ROLL")
		Colorize(rcHero, C.gold)
	end
end

-- Roll animation: a die tumbles while the number counts down from the top of the range and settles on the
-- server's result. A 1 flashes the window red and shakes it; a low roll flashes gold.
local ROLL_TIME = 0.95

function ns.OnRoll(g, entry)
	if not main:IsShown() or currentPage ~= "play" then
		return
	end
	anim.active = true
	anim.t0 = GetTime()
	bust:Hide()
	ringFast:Show()
	ringFastSpin:Play()
	tumble:Show()
	T.PlaySound("UI_BAG_SORTING_01")
	capTop:SetText(entry.who == "me" and "YOU ROLL" or string.upper(g.opp.display))
	capBottom:SetText(("1 - %s"):format(T.Num(entry.max)))
	local col = entry.who == "me" and C.gold or C.blue
	local from, to = entry.max, entry.value
	arena:SetScript("OnUpdate", function(self)
		local t = GetTime() - anim.t0
		if t < ROLL_TIME then
			local p = t / ROLL_TIME
			local e = 1 - (1 - p) * (1 - p) * (1 - p)
			local shown = math.floor(from + (to - from) * e + 0.5)
			if p < 0.65 then
				-- early on the digits flicker so it reads as a roll, not a slide
				local wobble = math.floor(from * 0.05 * (1 - p))
				if wobble > 0 then
					shown = shown + math.random(-wobble, wobble)
				end
			end
			shown = math.max(1, math.min(from, shown))
			SetNumber(T.Num(shown))
			Colorize(number, { 1, 1, 1, 0.45 + 0.4 * p })
			tumble:SetRotation(e * 7.5 * math.pi)
			local size = 92 - 30 * e
			tumble:SetSize(size, size)
			tumble:SetAlpha(0.30 * (1 - p))
			return
		end
		self:SetScript("OnUpdate", nil)
		anim.active = false
		ringFastSpin:Stop()
		ringFast:Hide()
		tumble:Hide()
		SetNumber(T.Num(entry.value))
		numberPop:Play()
		if entry.value == 1 then
			Colorize(number, C.red)
			bust:Show()
			bustPop:Play()
			shake:Play()
			Flash(C.red, 0.42, 0.85)
			T.PlaySound("RAID_WARNING")
			if g.state == "over" then
				pendingOver = true
				C_Timer.After(1.1, function()
					pendingOver = false
					if ns.game == g then
						ShowOver(g)
					end
				end)
			else
				-- Round over, match goes on: hold the result on screen, then show the next round.
				local winner = entry.who == "me" and "opp" or "me"
				capTop:SetText(("ROUND %d  ·  %s"):format(g.round - 1, winner == "me" and "YOU WIN IT" or (string.upper(g.opp.display) .. " WINS IT")))
				capBottom:SetText(("SCORE  %d - %d"):format(g.score.me, g.score.opp))
				anim.holdUntil = GetTime() + 2.6
				C_Timer.After(2.7, function()
					if ns.game == g then
						ns.Refresh()
					end
				end)
			end
		else
			Colorize(number, col)
			if entry.value <= 10 and entry.max > 10 then
				Flash(C.gold, 0.16, 0.6)
				thud:Play()
				T.PlaySound("MAP_PING", "RAID_WARNING")
				capBottom:SetText(("CLOSE CALL  ·  NEXT  1 - %s"):format(T.Num(entry.value)))
			else
				T.PlaySound("LOOT_WINDOW_COIN_SOUND")
				capBottom:SetText(("NEXT ROLL  1 - %s"):format(T.Num(entry.value)))
			end
			C_Timer.After(1.0, function()
				if ns.game == g and not anim.active then
					ns.Refresh()
				end
			end)
		end
		ns.Refresh()
	end)
	ns.Refresh()
end

function ns.OnGameStart(g)
	over:Hide()
	T.StopSting()
	anim.active = false
	anim.holdUntil = 0
	arena:SetScript("OnUpdate", nil)
	bust:Hide()
	tumble:Hide()
	ringFastSpin:Stop()
	ringFast:Hide()
	SetNumber(T.Num(g.max))
	numberPop:Play()
end

function ns.OnGameOver(g)
	-- A roll of 1 shows the result after its animation; forfeits and voids show it now.
	local last = g.history[#g.history]
	if not (last and last.value == 1 and main:IsShown() and currentPage == "play") then
		pendingOver = true
		C_Timer.After(0.1, function()
			pendingOver = false
			if ns.game == g then
				ShowOver(g)
			end
		end)
	end
end

end -- PLAY

do
-- ===========================================================================
-- LEAGUE
-- ===========================================================================
local league = NewPage("league")
local leagueCreating = false

-- Empty state / create
local create = CreateFrame("Frame", nil, league)
create:SetAllPoints()
local createGlow = T.Media(create, "glow", "BACKGROUND")
createGlow:SetSize(260, 260)
createGlow:SetPoint("TOP", 0, 10)
T.Tint(createGlow, C.gold, 0.3)
local createCrown = T.Media(create, "crown", "ARTWORK")
createCrown:SetSize(64, 64)
createCrown:SetPoint("TOP", 0, -50)
T.Tint(createCrown, C.goldHi, 1)
local createTitle = T.Text(create, 28, T.FONT_TITLE, C.goldHi)
createTitle:SetPoint("TOP", 0, -126)
createTitle:SetText("Start a League")
local createDesc = T.Text(create, 12, T.FONT_BODY, C.muted)
createDesc:SetPoint("TOP", 0, -166)
createDesc:SetWidth(420)
createDesc:SetWordWrap(true)
createDesc:SetText("A league is your group of friends. Games between members, played while both are in the league, count toward one leaderboard: wins, losses and points. It syncs on its own whenever members group up.")
local leagueNameInput = T.Input(create, 240, 32, false, 24, "League name")
leagueNameInput:SetPoint("TOP", -66, -230)
local createBtn = T.Button(create, "CREATE", 124, 32, "gold", function()
	local lg = L.CreateLeague(leagueNameInput:GetText())
	if lg then
		leagueNameInput:SetText("")
		ns.selectedLeague = lg.id
		leagueCreating = false
		ns.Refresh()
	end
end)
createBtn:SetPoint("LEFT", leagueNameInput, "RIGHT", 8, 0)
local createBack = T.Button(create, "BACK", 90, 26, "ghost", function()
	leagueCreating = false
	ns.Refresh()
end)
createBack:SetPoint("TOP", 0, -286)

-- League view
local view = CreateFrame("Frame", nil, league)
view:SetAllPoints()

local prevBtn = T.Button(view, "<", 24, 24, "ghost")
prevBtn:SetPoint("TOPLEFT", 18, -12)
local nextBtn = T.Button(view, ">", 24, 24, "ghost")
nextBtn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
local leagueName = T.Text(view, 24, T.FONT_TITLE, C.goldHi)
-- left-anchored on a fixed centre line, so a long name that shrinks to fit stays level with the buttons
leagueName:SetPoint("LEFT", view, "TOPLEFT", 78, -21)
local leagueSub = T.Text(view, 10, T.FONT_BODY, C.muted)
leagueSub:SetPoint("TOPLEFT", 79, -36)
-- which of your leagues this is ("2 OF 3"), under the < > buttons
local leagueCount = T.Text(view, 9, T.FONT_BODY, C.muted)
leagueCount:SetPoint("TOP", prevBtn, "BOTTOMRIGHT", 2, -3)

local leaveBtn = T.Button(view, "LEAVE", 64, 24, "danger", nil, 10)
leaveBtn:SetPoint("TOPRIGHT", -18, -12)
local newBtn = T.Button(view, "NEW", 54, 24, "ghost", function()
	leagueCreating = true
	ns.Refresh()
end, 10)
newBtn:SetPoint("RIGHT", leaveBtn, "LEFT", -6, 0)
local inviteLeagueBtn = T.Button(view, "INVITE TARGET", 116, 24, "ghost", nil, 10)
inviteLeagueBtn:SetPoint("RIGHT", newBtn, "LEFT", -6, 0)

local COLS = {
	{ key = "rank", text = "#", x = 10, w = 26, justify = "CENTER" },
	{ key = "name", text = "PLAYER", x = 44, w = 180, justify = "LEFT" },
	{ key = "wl", text = "W - L", x = 228, w = 64, justify = "CENTER" },
	{ key = "rate", text = "WIN %", x = 296, w = 52, justify = "CENTER" },
	{ key = "pts", text = "NET POINTS", x = 352, w = 104, justify = "RIGHT" },
	{ key = "games", text = "GAMES", x = 460, w = 56, justify = "RIGHT" },
	{ key = "streak", text = "STRK", x = 520, w = 40, justify = "RIGHT" },
}

local tableHead = T.Panel(view, { 1, 1, 1, 0.04 }, C.line)
tableHead:SetPoint("TOPLEFT", 18, -60)
tableHead:SetPoint("TOPRIGHT", -18, -60)
tableHead:SetHeight(22)
for _, col in ipairs(COLS) do
	local fs = T.Label(tableHead, col.text)
	fs:SetWidth(col.w)
	fs:SetJustifyH(col.justify)
	fs:SetPoint("LEFT", col.x, 0)
end

local LEAGUE_ROWS = 10
local leagueRows = {}
local leagueOffset = 0
for i = 1, LEAGUE_ROWS do
	local r = CreateFrame("Frame", nil, view)
	r:SetPoint("TOPLEFT", 18, -84 - (i - 1) * 25)
	r:SetPoint("TOPRIGHT", -18, -84 - (i - 1) * 25)
	r:SetHeight(25)
	r.bg = T.Solid(r, { 1, 1, 1, (i % 2 == 0) and 0.025 or 0 }, "BACKGROUND")
	r.bg:SetAllPoints()
	r.me = T.Tex(r, "BACKGROUND", 1)
	r.me:SetAllPoints()
	T.Gradient(r.me, "HORIZONTAL", T.D(C.gold, 0.16), T.D(C.gold, 0))
	r.meBar = T.Solid(r, C.gold, "ARTWORK")
	r.meBar:SetPoint("TOPLEFT")
	r.meBar:SetPoint("BOTTOMLEFT")
	r.meBar:SetWidth(2)
	r.crown = T.Media(r, "crown", "ARTWORK")
	r.crown:SetSize(16, 16)
	r.crown:SetPoint("LEFT", 15, 0)
	T.Tint(r.crown, C.goldHi, 1)
	r.cells = {}
	for _, col in ipairs(COLS) do
		local fs = T.Text(r, col.key == "name" and 12 or 11, T.FONT_BODY, C.text)
		fs:SetWidth(col.w)
		fs:SetJustifyH(col.justify)
		fs:SetPoint("LEFT", col.x, 0)
		r.cells[col.key] = fs
	end
	leagueRows[i] = r
end

local leagueEmptyRows = T.Text(view, 12, T.FONT_BODY, C.muted)
leagueEmptyRows:SetPoint("TOP", 0, -150)
leagueEmptyRows:SetText("No games between members yet. Group up and roll!")

local syncIcon = T.Media(view, "sync", "ARTWORK")
syncIcon:SetSize(11, 11)
syncIcon:SetPoint("BOTTOMLEFT", 18, 8)
T.Tint(syncIcon, C.muted, 1)
local syncText = T.Text(view, 9, T.FONT_BODY, C.muted)
syncText:SetPoint("LEFT", syncIcon, "RIGHT", 6, 0)
local syncBtn = T.Button(view, "SYNC NOW", 90, 22, "ghost", nil, 9)
syncBtn:SetPoint("BOTTOMRIGHT", -18, 4)

function SelectedLeague()
	local list = L.MyLeagues()
	if #list == 0 then
		return nil, list, 0
	end
	for i, lg in ipairs(list) do
		if lg.id == ns.selectedLeague then
			return lg, list, i
		end
	end
	ns.selectedLeague = list[1].id
	return list[1], list, 1
end

prevBtn:SetScript("OnClick", function()
	local _, list, i = SelectedLeague()
	if #list > 1 then
		ns.selectedLeague = list[(i - 2) % #list + 1].id
		leagueOffset = 0
		ns.Refresh()
	end
end)
nextBtn:SetScript("OnClick", function()
	local _, list, i = SelectedLeague()
	if #list > 1 then
		ns.selectedLeague = list[i % #list + 1].id
		leagueOffset = 0
		ns.Refresh()
	end
end)
inviteLeagueBtn:SetScript("OnClick", function()
	local lg = SelectedLeague()
	if lg then
		L.InviteToLeague(lg, ChallengeUnit() or "target")
	end
end)
leaveBtn:SetScript("OnClick", function()
	local lg = SelectedLeague()
	if not lg then
		return
	end
	ns.Cards.Show({
		key = "leave" .. lg.id,
		kind = "league",
		title = "LEAVE LEAGUE",
		text = "Leave this league? Your games stay on its leaderboard and in its history.",
		big = lg.name,
		buttons = {
			{ text = "LEAVE", style = "danger", fn = function()
				L.LeaveLeague(lg)
				ns.selectedLeague = nil
			end },
			{ text = "STAY", style = "ghost" },
		},
	})
end)
syncBtn:SetScript("OnClick", function()
	local lg = SelectedLeague()
	if not lg then
		return
	end
	if not ns.GroupChannel() then
		ns.Print("League sync works when league members are in your group.")
		return
	end
	L.SendLeague(lg)
	ns.Print("Sync sent to your group.")
end)

view:EnableMouseWheel(true)
view:SetScript("OnMouseWheel", function(_, delta)
	leagueOffset = math.max(0, leagueOffset - delta)
	ns.Refresh()
end)

local function Ago(t)
	if not t then
		return "never"
	end
	local d = ns.Now() - t
	if d < 60 then
		return "just now"
	elseif d < 3600 then
		return math.floor(d / 60) .. "m ago"
	elseif d < 86400 then
		return math.floor(d / 3600) .. "h ago"
	end
	return math.floor(d / 86400) .. "d ago"
end

function RefreshLeague()
	local lg, list = SelectedLeague()
	if not lg or leagueCreating then
		create:Show()
		view:Hide()
		if #list > 0 then
			createBack:Show()
		else
			createBack:Hide()
		end
		return
	end
	create:Hide()
	view:Show()
	if #list > 1 then
		prevBtn:Enable()
		nextBtn:Enable()
	else
		prevBtn:Disable()
		nextBtn:Disable()
	end
	local _, _, idx = SelectedLeague()
	leagueCount:SetText(#list > 1 and ("%d OF %d"):format(idx, #list) or "")

	local members = 0
	for _, m in pairs(lg.members) do
		if not m.left then
			members = members + 1
		end
	end
	local totals = L.LeagueTotals(lg)
	-- room up to the INVITE TARGET button (600 - 18 - 64 - 6 - 54 - 6 - 116 = 336), less a gap
	T.FitText(leagueName, lg.name, 336 - 78 - 10, T.FONT_TITLE, 24, "", 11)
	leagueSub:SetText(("%d MEMBERS  ·  %d GAMES%s"):format(members, totals.games,
		totals.points > 0 and ("  ·  " .. T.Amount(totals.points, "p") .. " WAGERED") or ""))

	local rows = L.Leaderboard(lg)
	local me = L.Me()
	leagueOffset = math.min(leagueOffset, math.max(0, #rows - LEAGUE_ROWS))
	for i = 1, LEAGUE_ROWS do
		local r = leagueRows[i]
		local idx = i + leagueOffset
		local s = rows[idx]
		if s then
			r:Show()
			local isMe = s.guid == me
			r.me:SetShown(isMe)
			r.meBar:SetShown(isMe)
			r.crown:SetShown(idx == 1 and s.games > 0)
			r.cells.rank:SetText((idx == 1 and s.games > 0) and "" or tostring(idx))
			r.cells.name:SetText(s.name .. (isMe and T.Color("  (you)", C.muted) or "") .. (s.left and T.Color("  (left)", C.dim) or ""))
			Colorize(r.cells.name, isMe and C.goldHi or (s.left and C.muted or C.text))
			r.cells.wl:SetText(("%d - %d"):format(s.wins, s.losses))
			r.cells.rate:SetText(s.games > 0 and (math.floor(s.wins / s.games * 100 + 0.5) .. "%") or "-")
			r.cells.pts:SetText(T.Amount(s.netP, "p", true, 10))
			r.cells.games:SetText(T.Num(s.games))
			if s.streak > 1 then
				r.cells.streak:SetText(T.Color("W" .. s.streak, C.green))
			elseif s.streak < -1 then
				r.cells.streak:SetText(T.Color("L" .. -s.streak, C.red))
			else
				r.cells.streak:SetText(T.Color("-", C.dim))
			end
		else
			r:Hide()
		end
	end
	leagueEmptyRows:SetShown(totals.games == 0)
	syncText:SetText(("Synced with group members automatically  ·  last sync %s"):format(Ago(lg.lastSync)))
end

end -- LEAGUE

do
-- ===========================================================================
-- LEDGER
-- ===========================================================================
local ledger = NewPage("ledger")

local hero = T.Panel(ledger, { 1, 1, 1, 0.025 }, C.line)
hero:SetPoint("TOPLEFT", 18, -10)
hero:SetPoint("TOPRIGHT", -18, -10)
hero:SetHeight(96)
local heroGlow = T.Media(hero, "glow", "BACKGROUND", 1)
heroGlow:SetSize(360, 160)
heroGlow:SetPoint("LEFT", -80, 0)
local heroLabel = T.Label(hero, "YOUR STANDING")
heroLabel:SetPoint("TOPLEFT", 18, -14)
local heroText = T.Text(hero, 30, T.FONT_TITLE, C.text)
heroText:SetPoint("TOPLEFT", 16, -28)
local heroSub = T.Text(hero, 10, T.FONT_BODY, C.muted)
heroSub:SetPoint("BOTTOMLEFT", 18, 12)
local heroGold = T.Text(hero, 22, T.FONT_BODY, C.text)
heroGold:SetPoint("TOPRIGHT", -18, -22)
local heroPts = T.Text(hero, 14, T.FONT_BODY, C.text)
heroPts:SetPoint("TOPRIGHT", -18, -52)

SectionTitle(ledger, "BALANCES", 18, -120)
local balHint = T.Text(ledger, 9, T.FONT_BODY, C.dim)
balHint:SetPoint("TOPRIGHT", -18, -120)
balHint:SetText("Settle with a player while they are in your group")

local BAL_ROWS = 5
local balRows = {}
local balOffset = 0
for i = 1, BAL_ROWS do
	local r = CreateFrame("Frame", nil, ledger)
	r:SetPoint("TOPLEFT", 18, -140 - (i - 1) * 32)
	r:SetPoint("TOPRIGHT", -18, -140 - (i - 1) * 32)
	r:SetHeight(30)
	r.bg = T.Solid(r, { 1, 1, 1, 0.025 }, "BACKGROUND")
	r.bg:SetAllPoints()
	r.bar = T.Solid(r, C.muted, "ARTWORK")
	r.bar:SetPoint("TOPLEFT")
	r.bar:SetPoint("BOTTOMLEFT")
	r.bar:SetWidth(2)
	r.name = T.Text(r, 12, T.FONT_BODY, C.text)
	r.name:SetPoint("LEFT", 12, 0)
	r.name:SetWidth(170)
	r.name:SetJustifyH("LEFT")
	r.record = T.Text(r, 10, T.FONT_BODY, C.muted)
	r.record:SetPoint("LEFT", 186, 0)
	r.gold = T.Text(r, 12, T.FONT_BODY, C.text)
	r.gold:SetPoint("RIGHT", -170, 0)
	r.pts = T.Text(r, 11, T.FONT_BODY, C.text)
	r.pts:SetPoint("RIGHT", -150, 0)
	r.status = T.Text(r, 9, T.FONT_BODY, C.muted)
	r.status:SetPoint("RIGHT", -88, 0)
	r.settle = T.Button(r, "SETTLE", 72, 22, "ghost", nil, 9)
	r.settle:SetPoint("RIGHT", -6, 0)
	balRows[i] = r
end
local balEmpty = T.Text(ledger, 12, T.FONT_BODY, C.muted)
balEmpty:SetPoint("TOP", 0, -190)
balEmpty:SetText("No balances yet. Play a wagered game to start the ledger.")

local planTitle = SectionTitle(ledger, "LEAGUE SETTLE PLAN", 18, -310)
local PLAN_ROWS = 3
local planRows = {}
for i = 1, PLAN_ROWS do
	local fs = T.Text(ledger, 11, T.FONT_BODY, C.text)
	fs:SetPoint("TOPLEFT", 30, -330 - (i - 1) * 17)
	fs:SetWidth(540)
	fs:SetJustifyH("LEFT")
	planRows[i] = fs
end

local ledgerScroll = CreateFrame("Frame", nil, ledger)
ledgerScroll:SetPoint("TOPLEFT", 0, -136)
ledgerScroll:SetPoint("TOPRIGHT", 0, -136)
ledgerScroll:SetHeight(BAL_ROWS * 32)
ledgerScroll:EnableMouseWheel(true)
ledgerScroll:SetScript("OnMouseWheel", function(_, delta)
	balOffset = math.max(0, balOffset - delta)
	ns.Refresh()
end)
ledgerScroll:SetFrameLevel(ledger:GetFrameLevel())

function RefreshLedger()
	local me = L.Me()
	if not me then
		return
	end
	local s = L.Stats(me)
	if s.netP > 0 then
		heroText:SetText("YOU ARE UP")
		Colorize(heroText, C.green)
		T.Tint(heroGlow, C.green, 0.2)
	elseif s.netP < 0 then
		heroText:SetText("YOU ARE DOWN")
		Colorize(heroText, C.red)
		T.Tint(heroGlow, C.red, 0.2)
	else
		heroText:SetText("ALL SQUARE")
		Colorize(heroText, C.gold)
		T.Tint(heroGlow, C.gold, 0.15)
	end
	heroGold:SetText(T.Amount(s.netP, "p", true, 18))
	heroPts:SetText(T.Color(("%d W  ·  %d L"):format(s.wins, s.losses), C.muted))
	local owed = {}
	if s.owedP ~= 0 then
		owed[#owed + 1] = s.owedP > 0 and ("others owe you " .. T.Amount(s.owedP, "p")) or ("you owe " .. T.Amount(-s.owedP, "p"))
	end
	heroSub:SetText(#owed > 0 and ("UNSETTLED:  " .. table.concat(owed, "  ·  ")) or "Nothing left to settle. Net is what you won minus what you lost.")

	local list = {}
	for _, p in ipairs(L.Opponents()) do
		if p.points ~= 0 or p.games > 0 then
			list[#list + 1] = p
		end
	end
	table.sort(list, function(a, b)
		return math.abs(a.points) > math.abs(b.points)
	end)
	balOffset = math.min(balOffset, math.max(0, #list - BAL_ROWS))
	for i = 1, BAL_ROWS do
		local r = balRows[i]
		local p = list[i + balOffset]
		if p then
			r:Show()
			r.name:SetText(L.Name(p.guid))
			r.record:SetText(("%d - %d"):format(p.wins, p.losses))
			r.gold:SetText(p.points ~= 0 and T.Amount(p.points, "p", true, 10) or T.Color("-", C.dim))
			r.pts:SetText("")
			local col
			if p.points > 0 then
				r.status:SetText("OWES YOU")
				col = C.green
			elseif p.points < 0 then
				r.status:SetText("YOU OWE")
				col = C.red
			else
				r.status:SetText("SQUARE")
				col = C.muted
			end
			Colorize(r.status, col)
			r.bar:SetColorTexture(col[1], col[2], col[3], 0.9)
			local guid = p.guid
			r.settle:SetScript("OnClick", function()
				L.RequestSettle(guid)
			end)
			if p.points ~= 0 and ns.UnitByGUID(guid) then
				r.settle:Enable()
			else
				r.settle:Disable()
			end
		else
			r:Hide()
		end
	end
	balEmpty:SetShown(#list == 0)

	local lg = SelectedLeague()
	for i = 1, PLAN_ROWS do
		planRows[i]:SetText("")
	end
	if not lg then
		planTitle:SetText("LEAGUE SETTLE PLAN")
		planRows[1]:SetText(T.Color("Join or start a league to see who pays whom.", C.muted))
		return
	end
	planTitle:SetText("LEAGUE SETTLE PLAN  ·  " .. string.upper(lg.name))
	local plan = L.SettlePlan(lg)
	if #plan == 0 then
		planRows[1]:SetText(T.Color("Everyone in the league is square.", C.muted))
		return
	end
	for i = 1, PLAN_ROWS do
		local step = plan[i]
		if step then
			local fromName = L.Name(step.from)
			local toName = L.Name(step.to)
			if step.from == me then
				fromName = T.Color("You", C.goldHi)
			end
			if step.to == me then
				toName = T.Color("you", C.goldHi)
			end
			planRows[i]:SetText(("%s  %s  %s   %s"):format(fromName, T.Color("pays", C.muted), toName, T.Amount(step.amount, step.unit)))
		end
	end
	if #plan > PLAN_ROWS then
		planRows[PLAN_ROWS]:SetText(planRows[PLAN_ROWS]:GetText() .. T.Color(("   (+%d more)"):format(#plan - PLAN_ROWS), C.dim))
	end
end

end -- LEDGER

do
-- ===========================================================================
-- HISTORY
-- ===========================================================================
local history = NewPage("history")
SectionTitle(history, "HISTORY", 18, -14)
local historyMode = "mine"
local historyOffset = 0
local historySeg = T.Segmented(history, { { text = "MINE", value = "mine" }, { text = "LEAGUE", value = "league" } }, 170, 24, function(v)
	historyMode = v
	historyOffset = 0
	ns.Refresh()
end)
historySeg:SetPoint("TOPRIGHT", -18, -8)

local HIST_ROWS = 12
local HIST_AMOUNT_W = 96
local HIST_DETAIL_R = 28 + HIST_AMOUNT_W + 12
local HIST_ROW_W = 600 - 36
local histRows = {}

-- Fit a row: the name keeps up to 200 px; the details get the rest, dropping their least useful parts (one size for all rows).
local function FitHistRow(r, parts)
	r.main:SetWidth(0)
	local mainW = math.min(math.ceil(r.main:GetStringWidth()), 200)
	r.main:SetWidth(mainW + 2)
	local maxW = HIST_ROW_W - HIST_DETAIL_R - (138 + mainW + 16)
	for n = #parts, 1, -1 do
		local text = table.concat(parts, "  ·  ", 1, n)
		if T.FitText(r.detail, text, maxW, T.FONT_BODY, 10, "", 99) or n == 1 then
			return
		end
	end
end
for i = 1, HIST_ROWS do
	local r = CreateFrame("Frame", nil, history)
	r:SetPoint("TOPLEFT", 18, -42 - (i - 1) * 27)
	r:SetPoint("TOPRIGHT", -18, -42 - (i - 1) * 27)
	r:SetHeight(26)
	r.bg = T.Solid(r, { 1, 1, 1, (i % 2 == 1) and 0.03 or 0.012 }, "BACKGROUND")
	r.bg:SetAllPoints()
	r.date = T.Text(r, 10, T.FONT_BODY, C.muted)
	r.date:SetPoint("LEFT", 10, 0)
	r.date:SetWidth(84)
	r.date:SetJustifyH("LEFT")
	r.pill = T.Pill(r, 30, 18, C.green)
	r.pill:SetPoint("LEFT", 98, 0)
	T.SetFont(r.pill.text, T.FONT_BODY, 10)
	r.main = T.Text(r, 12, T.FONT_BODY, C.text)
	r.main:SetPoint("LEFT", 138, 0)
	r.main:SetJustifyH("LEFT")
	r.main:SetWordWrap(false)
	-- the details sit right-aligned against a fixed points column, so they can never run into the points
	r.detail = T.Text(r, 10, T.FONT_BODY, C.muted)
	r.detail:SetPoint("RIGHT", -HIST_DETAIL_R, 0)
	r.detail:SetJustifyH("RIGHT")
	r.detail:SetWordWrap(false)
	r.amount = T.Text(r, 12, T.FONT_BODY, C.text)
	r.amount:SetPoint("RIGHT", -28, 0)
	r.amount:SetWidth(HIST_AMOUNT_W)
	r.amount:SetJustifyH("RIGHT")
	r.src = T.Tex(r, "ARTWORK")
	r.src:SetSize(10, 10)
	r.src:SetPoint("RIGHT", -10, 0)
	histRows[i] = r
end
local histEmpty = T.Text(history, 12, T.FONT_BODY, C.muted)
histEmpty:SetPoint("TOP", 0, -150)
history:EnableMouseWheel(true)
history:SetScript("OnMouseWheel", function(_, delta)
	historyOffset = math.max(0, historyOffset - delta * 3)
	ns.Refresh()
end)

function RefreshHistory()
	local me = L.Me()
	local list
	if historyMode == "league" then
		local lg = SelectedLeague()
		list = lg and L.History(lg) or {}
		histEmpty:SetText(lg and "No league games yet." or "Join a league to see its history.")
	else
		list = L.History()
		histEmpty:SetText("No games yet. Your rolls will show up here.")
	end
	historyOffset = math.min(historyOffset, math.max(0, #list - HIST_ROWS))
	for i = 1, HIST_ROWS do
		local r = histRows[i]
		local e = list[i + historyOffset]
		if e then
			r:Show()
			r.date:SetText(date("%b %d  %H:%M", e.t))
			if e.k == "G" then
				local mine = e.w == me or e.l == me
				local won = e.w == me
				if mine then
					r.pill.text:SetText(won and "W" or "L")
					local col = won and C.green or C.red
					r.pill:SetAccent(col)
					Colorize(r.pill.text, col)
					r.main:SetText("vs " .. (won and (e.ln or L.Name(e.l)) or (e.wn or L.Name(e.w))))
					r.amount:SetText(e.u == "f" and T.Color("friendly", C.dim) or T.Amount(won and e.a or -e.a, e.u, true, 10))
				else
					r.pill.text:SetText("G")
					r.pill:SetAccent(C.blue)
					Colorize(r.pill.text, C.blue)
					r.main:SetText(("%s %s %s"):format(e.wn or "?", T.Color("beat", C.muted), e.ln or "?"))
					r.amount:SetText(e.u == "f" and T.Color("friendly", C.dim) or T.Amount(e.a, e.u, false, 10))
				end
				local parts = {}
				if e.rm then
					parts[1] = "Remote"
				end
				if (e.bo or 1) > 1 then
					parts[#parts + 1] = ("Best of %d"):format(e.bo)
					parts[#parts + 1] = e.sc or "?"
				end
				parts[#parts + 1] = "Rand " .. T.Num(e.s or 0)
				parts[#parts + 1] = ("%d rolls"):format(e.r or 0)
				FitHistRow(r, parts)
			else
				r.pill.text:SetText("$")
				r.pill:SetAccent(C.gold)
				Colorize(r.pill.text, C.gold)
				r.main:SetText(("%s settled with %s"):format(e.fn or "?", e.ton or "?"))
				local parts = {}
				if e.p ~= 0 then
					parts[#parts + 1] = T.Amount(math.abs(e.p), "p", false, 10)
				end
				r.amount:SetText(table.concat(parts, " "))
				FitHistRow(r, { "Settlement" })
			end
			if e.src == "self" then
				r.src:SetTexture(T.MEDIA .. "check")
				T.Tint(r.src, C.green, 1)
			else
				r.src:SetTexture(T.MEDIA .. "sync")
				T.Tint(r.src, C.muted, 1)
			end
		else
			r:Hide()
		end
	end
	histEmpty:SetShown(#list == 0)
end

end -- HISTORY

do
-- ===========================================================================
-- HOW TO PLAY (the ? button)
-- ===========================================================================
local help = NewPage("help")
local helpReturn = 1

SectionTitle(help, "HOW TO PLAY", 18, -14)
local helpBack = T.Button(help, "BACK", 74, 22, "ghost", function()
	tabs:Select(helpReturn)
end, 9)
helpBack:SetPoint("TOPRIGHT", -16, -8)

local helpScroll = CreateFrame("ScrollFrame", nil, help)
helpScroll:SetPoint("TOPLEFT", 18, -38)
helpScroll:SetPoint("BOTTOMRIGHT", -18, 6)
local helpBody = CreateFrame("Frame", nil, helpScroll)
helpBody:SetSize(556, 10)
helpScroll:SetScrollChild(helpBody)
helpScroll:EnableMouseWheel(true)
helpScroll:SetScript("OnMouseWheel", function(self, delta)
	local maxScroll = math.max(0, helpBody:GetHeight() - self:GetHeight())
	self:SetVerticalScroll(math.min(maxScroll, math.max(0, self:GetVerticalScroll() - delta * 48)))
end)

local helpFade = T.Tex(help, "OVERLAY")
helpFade:SetPoint("BOTTOMLEFT", 0, 6)
helpFade:SetPoint("BOTTOMRIGHT", 0, 6)
helpFade:SetHeight(26)
T.Gradient(helpFade, "VERTICAL", T.D(C.bg, 1), T.D(C.bg, 0))

local helpItems = {}
local HELP_W = 548

local function HelpHeading(text, accent)
	local bar = T.Solid(helpBody, accent or C.gold, "ARTWORK")
	bar:SetSize(3, 12)
	local fs = T.Text(helpBody, 12, T.FONT_BODY, C.goldHi)
	fs:SetText(text)
	helpItems[#helpItems + 1] = { kind = "heading", bar = bar, fs = fs, gap = 18 }
end

local function HelpPara(text, color)
	local fs = T.Text(helpBody, 11, T.FONT_BODY, color or C.text)
	fs:SetWidth(HELP_W)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(true)
	fs:SetSpacing(3)
	fs:SetText(text)
	helpItems[#helpItems + 1] = { kind = "text", fs = fs, gap = 8, raw = text }
end

local function HelpCallout(title, text, accent)
	local box = T.Panel(helpBody, { accent[1], accent[2], accent[3], 0.08 }, { accent[1], accent[2], accent[3], 0.6 })
	box:SetWidth(HELP_W)
	local strip = T.Solid(box, accent, "ARTWORK")
	strip:SetPoint("TOPLEFT")
	strip:SetPoint("BOTTOMLEFT")
	strip:SetWidth(3)
	local head = T.Text(box, 11, T.FONT_BODY, accent)
	head:SetPoint("TOPLEFT", 16, -12)
	head:SetText(title)
	local fs = T.Text(box, 11, T.FONT_BODY, C.text)
	fs:SetPoint("TOPLEFT", 16, -30)
	fs:SetWidth(HELP_W - 32)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(true)
	fs:SetSpacing(3)
	fs:SetText(text)
	helpItems[#helpItems + 1] = { kind = "box", box = box, fs = fs, gap = 12 }
end

local G = function(s) return T.Color(s, C.goldHi) end

HelpHeading("THE GAME")
HelpPara(("R1k is a death roll. The first player rolls from 1 to the start number (usually 1000). Every roll after "
	.. "that goes from 1 up to the number just rolled, so the numbers keep shrinking. %s"):format(G("Whoever rolls a 1 loses the round.")))

HelpHeading("STARTING A MATCH")
HelpPara(("%s Group with your friend, target them, set START AT, WAGER and BEST OF, then press %s.")
	:format(G("Grouped:"), G("CHALLENGE")))
HelpPara(("%s Type their name in the box at the bottom (friends and guild mates are suggested as you type). %s invites "
	.. "them to your group and challenges them when they join. %s challenges them without a group.")
	:format(G("By name:"), G("GROUP"), G("REMOTE")))
HelpPara("Your opponent gets a popup to accept, decline, or counter with a different wager.")

HelpHeading("BEST OF X")
HelpPara(("Best of 1 is a single round. Best of 10 means %s. The first roller swaps every round, and the score shows on "
	.. "each player's card. %s"):format(G("first to 6 round wins takes the match"),
	G("Points only move when the whole match is over.")))

HelpHeading("TURN TIMER")
HelpPara(("Every turn has a time limit: 10 min, 1 hr, %s or 7 days. %s The countdown is at the top right of the match "
	.. "screen and turns red in the last hour. Matches are saved, so you can log out between turns.")
	:format(G("24 hr (default)"), G("If the player whose turn it is does not roll in time, they lose the match and the wager.")))

HelpHeading("GROUPED VS REMOTE PLAY")
HelpPara(("%s Rolls are real /roll results from the WoW server. Both addons read the server's own roll message, so "
	.. "nobody can fake a number. Rolls only count while you are both in the same group.")
	:format(T.Color("GROUPED", C.green)))
HelpPara(("%s No group needed; the addons talk by whisper. Each roll is made by both addons together: the roller's "
	.. "addon locks in a hidden number, the other addon adds a random number of its own, then the hidden number is "
	.. "revealed and both addons work out the same result. Neither player can pick or redo a roll, and a fake reveal is "
	.. "caught at once. You both need to be online at the same moment for a roll to go through; the addon keeps "
	.. "retrying on its own.")
	:format(T.Color("REMOTE", C.blue)))
HelpCallout("ROLL INTEGRITY",
	"Only in-group rolls made by the WoW server (/roll) guarantee the integrity of every roll. Remote rolls are "
	.. "built to resist cheating, but they are made by the addons, not by the WoW server. For matches that matter, "
	.. "play grouped.", C.gold)

HelpHeading("POINTS, LEDGER AND LEAGUES")
HelpPara(("Points are bookkeeping between friends, not gold. %s shows who owes whom and how far up or down you are; "
	.. "SETTLE records a payment once both players confirm it. %s puts a group of friends on one leaderboard, which "
	.. "syncs whenever members are grouped together. Only games between members played while both were in the league "
	.. "count there; games against anyone else stay in your own ledger. A player who leaves stays on the leaderboard "
	.. "with the games they played as a member, and keeps them if they rejoin. You can be in as many leagues as you like: "
	.. "NEW starts another, an invite adds one, and < > switch between them. %s lists every match."):format(G("LEDGER"), G("LEAGUE"), G("HISTORY")))

HelpHeading("PRACTICE")
HelpPara(("Press %s on the PLAY tab to play a Training Dummy. Your rolls are real /rolls, the dummy's are simulated, and "
	.. "nothing is recorded. It is the quickest way to check that the addon reads your rolls."):format(G("PRACTICE")))

HelpHeading("WATCH AND THE TABLE")
HelpPara(("%s shows matches between other players in your group as they happen. Viewers check every roll against the "
	.. "server's roll message, just like the players, so what you watch is real.  To keep a game going for the whole "
	.. "group, one player presses %s. Everyone who wants to play presses %s. The first two in line play; the winner "
	.. "stays on, the loser goes to the back, and the next in line takes on the winner. Matches start by themselves "
	.. "with the host's start number, wager, best-of and turn timer. A short turn timer keeps the line moving.")
	:format(G("TABLE"), G("START TABLE"), G("JOIN")))

HelpHeading("COMPACT MODE")
HelpPara(("For raids, dungeons and fights. The %s button at the top right shrinks R1k to a small window with only the "
	.. "roll dial, who is playing, whose turn it is, the bust chance and the roll button. The square in the compact "
	.. "window brings the full window back. The %s (gear) can switch to compact by itself in dungeons, in raids or in "
	.. "combat, and back to full when you leave. Escape does not close the compact window; its X does.")
	:format(G("-"), G("SETTINGS")))

HelpHeading("THEMES AND LOOK")
HelpPara(("The %s page (the gear) changes how R1k looks. Pick a built-in theme with < >, or make your own: click any "
	.. "colour to change it (or type a hex code), choose the title and text fonts, and set the background opacity, the "
	.. "texture and the corner ornaments. Name it and press %s to keep it; your themes sit in the list with the "
	.. "built-in ones. %s undoes changes you have not saved. %s also sizes the full and compact windows.")
	:format(G("SETTINGS"), G("SAVE"), G("RESET"), G("SIZE")))

HelpHeading("COMMANDS")
HelpPara(table.concat({
	G("/r1k") .. "  open or close the window",
	G("/r1k help") .. "  this page",
	G("/r1k challenge [start] [points] [bestof]") .. "  challenge your target",
	G("/r1k invite <name>") .. "  invite to your group and challenge",
	G("/r1k remote <name>") .. "  challenge without a group",
	G("/r1k test [start] [points] [bestof]") .. "  practice against the Training Dummy",
	G("/r1k roll") .. "   " .. G("/r1k forfeit") .. "   " .. G("/r1k league <name>"),
	G("/r1k trust") .. "  grouped only: accept rolls the server cannot confirm (off by default)",
	G("/r1k table") .. "  watch live matches and see the table",
	G("/r1k join") .. "   " .. G("/r1k leave") .. "  join or leave the table's line",
	G("/r1k sound") .. "  turn the win/loss music on or off",
	G("/r1k compact") .. "  compact mode on or off   " .. G("/r1k full") .. "  full window   " .. G("/r1k settings"),
	G("/r1k theme [name]") .. "  list the themes, or switch to one",
}, "\n"), C.muted)

local function LayoutHelp()
	-- highlighted words were coloured when the page was built; give them the current theme's colours
	for _, it in ipairs(helpItems) do
		if it.raw then
			it.fs:SetText(T.Recolor(it.raw))
		end
	end
	local y = 4
	for i, it in ipairs(helpItems) do
		if i > 1 then
			y = y + it.gap
		end
		if it.kind == "heading" then
			it.bar:ClearAllPoints()
			it.bar:SetPoint("TOPLEFT", 0, -y)
			it.fs:ClearAllPoints()
			it.fs:SetPoint("LEFT", it.bar, "RIGHT", 8, 0)
			y = y + 14
		elseif it.kind == "text" then
			it.fs:ClearAllPoints()
			it.fs:SetPoint("TOPLEFT", 0, -y)
			y = y + it.fs:GetStringHeight()
		else
			local h = it.fs:GetStringHeight() + 44
			it.box:ClearAllPoints()
			it.box:SetPoint("TOPLEFT", 0, -y)
			it.box:SetHeight(h)
			y = y + h
		end
	end
	helpBody:SetHeight(y + 24)
end

help:SetScript("OnShow", function()
	LayoutHelp()
	helpScroll:SetVerticalScroll(0)
end)

function ns.ShowHelp()
	main:Show()
	if currentPage ~= "help" then
		for i, key in ipairs(PAGE_ORDER) do
			if key == currentPage then
				helpReturn = i
			end
		end
	end
	currentPage = "help"
	for key, page in pairs(pages) do
		page:SetShown(key == "help")
	end
	for _, b in ipairs(tabs.tabs or {}) do
		T.TextColor(b.label, C.muted, 1)
	end
	tabs.under:Hide()
	tabs.glow:Hide()
	tabs.ux = nil
	tabs.selected = nil
	T.Enter(pages.help)
end

end -- HOW TO PLAY

-- ===========================================================================
-- Refresh, show, toggle
-- ===========================================================================
function ns.Refresh()
	if not main:IsShown() or not L then
		return
	end
	local me = L.Me()
	if me then
		local s = L.Stats(me)
		recordBadge:SetText(("%d W  ·  %d L    %s"):format(s.wins, s.losses, T.Amount(s.netP, "p", true, 11)))
	end
	if ns.game and ns.game.remote then
		footer:SetText("Remote match: rolls are made by both addons. Only grouped /roll is checked by the WoW server.")
		T.Tint(footerIcon, C.blue, 1)
	else
		footer:SetText("Every grouped roll is checked against the server's own roll message")
		T.Tint(footerIcon, C.green, 1)
	end
	if currentPage == "help" then
		return
	elseif currentPage == "settings" then
		if ns.RefreshSettings then
			ns.RefreshSettings()
		end
	elseif currentPage == "play" then
		RefreshPlay()
	elseif currentPage == "table" then
		if ns.RefreshTable then
			ns.RefreshTable()
		end
	elseif currentPage == "league" then
		RefreshLeague()
	elseif currentPage == "ledger" then
		RefreshLedger()
	elseif currentPage == "history" then
		RefreshHistory()
	end
end

function ns.ShowFrame(page)
	main:Show()
	if page then
		for i, key in ipairs(PAGE_ORDER) do
			if key == page then
				tabs:Select(i)
			end
		end
	end
	ns.Refresh()
end

-- A page with no tab of its own (SETTINGS) shows with no tab selected; ns.BackFromExtraPage returns to the last tab.
local extraReturn = 1
function ns.ShowExtraPage(key)
	if not pages[key] then
		return
	end
	if currentPage ~= key and tabs.selected then
		extraReturn = tabs.selected
	end
	currentPage = key
	main:Show()
	for k, page in pairs(pages) do
		page:SetShown(k == key)
	end
	for _, b in ipairs(tabs.tabs or {}) do
		T.TextColor(b.label, C.muted, 1)
	end
	tabs.under:Hide()
	tabs.glow:Hide()
	tabs.ux = nil
	tabs.selected = nil
	T.Enter(pages[key])
	ns.Refresh()
end
function ns.BackFromExtraPage()
	tabs:Select(extraReturn or 1)
end

function ns.Toggle()
	if main:IsShown() then
		main:Hide()
	else
		ns.ShowFrame()
	end
end

-- Opening: the window fades up, then the page cascades in. (No scale animation: text laid out while the window
-- is scaled can stay drawn at that scale.)
local openAnim = main:CreateAnimationGroup()
do
	local fa = openAnim:CreateAnimation("Alpha")
	fa:SetFromAlpha(0)
	fa:SetToAlpha(1)
	fa:SetDuration(0.16)
end

main:SetScript("OnShow", function(self)
	SnapToPixels(self)
	T.RefreshFonts(self)
	T.PlaySound("IG_CHARACTER_INFO_OPEN")
	ns.Refresh()
	openAnim:Stop()
	openAnim:Play()
	if pages[currentPage] then
		T.Enter(pages[currentPage])
	end
end)
-- If the UI scale or resolution changes while the window is open, redraw its text at the new scale.
for _, ev in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	ns.On(ev, function()
		if main:IsShown() then
			SnapToPixels(main)
			T.RefreshFonts(main)
		end
	end)
end
main:SetScript("OnHide", function()
	T.PlaySound("IG_CHARACTER_INFO_CLOSE")
end)

ns.On("PLAYER_TARGET_CHANGED", function()
	if main:IsShown() and currentPage == "play" and not ns.game then
		ns.Refresh()
	end
end)

function ns.OnLoaded()
	L = ns.Ledger
	startInput:SetText(tostring(ns.db.startMax or 1000))
	bestInput:SetText(tostring(ns.db.bestOf or 1))
	timerSeg:SetValue(ns.NormalizeTimeout(ns.db.timeout), true)
	UpdateMatchHint()
	local w = ns.db.wager or {}
	unitSeg:SetValue(w.unit == "f" and "f" or "p", true)
	if w.amount and w.amount > 0 and w.unit ~= "f" then
		wagerInput:SetText(tostring(w.amount))
	end
	local p = ns.db.pos
	if type(p) == "table" and p[1] then
		main:ClearAllPoints()
		main:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	end
	tabs:Select(1)
end

-- ===========================================================================
-- Slash commands
-- ===========================================================================
local HELP = {
	"/r1k - open or close the window",
	"/r1k challenge [start] [points] [bestof] - challenge your target (turn timer from the window)",
	"/r1k invite <name> - invite a friend to your group and challenge them",
	"/r1k remote <name> - challenge without a group (addon-made rolls; only grouped /roll is server-checked)",
	"/r1k help - how to play",
	"/r1k test [start] [points] [bestof] - practice against a Training Dummy (not recorded)",
	"/r1k roll - roll on your turn",
	"/r1k forfeit - give up the current game",
	"/r1k league <name> - start a league",
	"/r1k trust - accept rolls the server cannot confirm (off by default; easier to cheat)",
	"/r1k table - watch live matches in your group and see the table",
	"/r1k join  /  /r1k leave - join or leave the group's table (winner stays on)",
	"/r1k sound - turn the win/loss music on or off",
	"/r1k compact - compact mode on or off  (/r1k full - back to the full window)",
	"/r1k settings - compact mode, themes, colours, fonts, opacity and window size",
	"/r1k theme [name] - list the themes, or switch to one",
}

-- The key and the SLASH_ names must match exactly: SlashCmdList.RANDONEK <-> SLASH_RANDONEK1, SLASH_RANDONEK2.
SLASH_RANDONEK1 = "/r1k"
SLASH_RANDONEK2 = "/rand1000"
SlashCmdList.RANDONEK = function(input)
	input = input or ""
	local cmd, rest = input:match("^%s*(%S*)%s*(.-)%s*$")
	cmd = string.lower(cmd or "")

	if cmd == "" then
		ns.Toggle()
	elseif cmd == "challenge" then
		local startMax, amount, bestOf = rest:match("^(%d*)%s*(%d*)%s*(%d*)")
		ns.ShowFrame("play")
		ns.Challenge(ChallengeUnit() or "target", {
			startMax = tonumber(startMax), amount = tonumber(amount), wunit = tonumber(amount) and "p" or "f",
			bestOf = tonumber(bestOf), timeout = timerSeg.value,
		})
	elseif cmd == "invite" then
		if rest == "" then
			ns.Print("Usage: /r1k invite <name>")
			return
		end
		ns.ShowFrame("play")
		ns.InviteByName(rest, CurrentOptions())
	elseif cmd == "remote" then
		if rest == "" then
			ns.Print("Usage: /r1k remote <name>")
			return
		end
		ns.ShowFrame("play")
		ns.ChallengeRemote(rest, CurrentOptions())
	elseif cmd == "help" or cmd == "?" then
		ns.ShowHelp()
	elseif cmd == "test" or cmd == "practice" then
		local startMax, amount, bestOf = rest:match("^(%d*)%s*(%d*)%s*(%d*)")
		ns.StartPractice(tonumber(startMax), tonumber(amount), tonumber(amount) and "p" or "f", tonumber(bestOf))
	elseif cmd == "roll" then
		ns.RollNow()
	elseif cmd == "forfeit" then
		ns.Forfeit()
	elseif cmd == "league" then
		if rest ~= "" then
			local lg = L.CreateLeague(rest)
			if lg then
				ns.selectedLeague = lg.id
			end
		end
		ns.ShowFrame("league")
	elseif cmd == "trust" then
		ns.db.trust = not ns.db.trust
		ns.Print("Trust mode " .. (ns.db.trust and "ON: rolls the server cannot confirm are accepted." or "OFF: only server-confirmed rolls count."))
	elseif cmd == "table" or cmd == "watch" then
		ns.ShowFrame("table")
	elseif cmd == "join" then
		ns.JoinTable()
		ns.ShowFrame("table")
	elseif cmd == "leave" then
		ns.LeaveTable()
	elseif cmd == "sound" or cmd == "sounds" then
		ns.db.stings = ns.db.stings == false
		ns.Print("Win/loss music " .. (ns.db.stings and "ON." or "OFF (short game sounds instead)."))
	elseif cmd == "debug" then
		ns.debug = not ns.debug
		ns.Print("Debug " .. (ns.debug and "on" or "off"))
	else
		for _, line in ipairs(HELP) do
			ns.Print(line)
		end
	end
end
