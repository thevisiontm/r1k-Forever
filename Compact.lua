-- Rand1000 Compact: a small window for raids, dungeons and combat (the dial, who is playing, the bust chance and the
-- roll button), the gear that opens SETTINGS (Settings.lua), and the game's Options > AddOns page.

local _, ns = ...
local T = ns.T
local C = T.C
local UI = ns.UI
local main = UI.main

local Compact = {}
ns.Compact = Compact

local CW = 270
local H_GAME, H_SMALL = 246, 112
local DIAL = 104
local BAR_W = CW - 24

local function Colorize(fs, c)
	T.TextColor(fs, c)
end

-- ===========================================================================
-- When to be compact
-- ===========================================================================
local inCombat = InCombatLockdown and InCombatLockdown() or false
local suppressed -- the automatic reason the player pressed "full window" during; cleared once it no longer applies

local function AutoReason()
	local db = ns.db
	if not db then
		return nil
	end
	if db.compactCombat and inCombat then
		return "combat"
	end
	local ok, inInstance, kind = pcall(IsInInstance)
	if ok and inInstance and not (issecretvalue and issecretvalue(kind)) then
		if kind == "party" and db.compactDungeon then
			return "dungeon"
		elseif kind == "raid" and db.compactRaid then
			return "raid"
		end
	end
	return nil
end

function Compact.Wanted()
	if ns.db and ns.db.compact then
		return true
	end
	local reason = AutoReason()
	if not reason then
		suppressed = nil
		return false
	end
	return reason ~= suppressed
end

-- ===========================================================================
-- The compact window
-- ===========================================================================
local frame = CreateFrame("Frame", "Rand1000Compact", UIParent)
frame:SetSize(CW, H_GAME)
frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
frame:SetFrameStrata("MEDIUM")
frame:SetToplevel(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:SetClampedToScreen(true)
frame:RegisterForDrag("LeftButton")
frame:Hide()
-- Not in UISpecialFrames on purpose: Escape is pressed all the time in a raid, and it should not close this.

local function SnapAndSave(self)
	local s, l, t = self:GetEffectiveScale(), self:GetLeft(), self:GetTop()
	if not (s and l and t) or s <= 0 then
		return
	end
	l, t = math.floor(l * s + 0.5) / s, math.floor(t * s + 0.5) / s
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
	if ns.db then
		ns.db.compactPos = { l, t }
	end
end
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	SnapAndSave(self)
end)

T.Shadow(frame, 22, 0.7)
local bg = T.Solid(frame, C.bg, "BACKGROUND", -7)
bg:SetAllPoints()
local sheen = T.Tex(frame, "BACKGROUND", -6)
sheen:SetPoint("TOPLEFT")
sheen:SetPoint("TOPRIGHT")
sheen:SetHeight(60)
T.Gradient(sheen, "VERTICAL", T.D(C.gold, 0, 0.17), T.D(C.gold, 0.35, 0.27))
T.Border(frame, { 1, 1, 1, 0.10 })
local topL, topR = T.Hairline(frame, C.gold, 2)
topL:SetPoint("TOPLEFT")
topL:SetPoint("TOPRIGHT", frame, "TOP")
topR:SetPoint("TOPLEFT", frame, "TOP")
topR:SetPoint("TOPRIGHT")

-- Header: R1k, what kind of match it is, then "full window" and close.
local title = T.Text(frame, 13, T.FONT_TITLE, C.goldHi)
title:SetPoint("TOPLEFT", 10, -7)
title:SetText("R1k")
local headInfo = T.Text(frame, 9, T.FONT_BODY, C.muted)
headInfo:SetPoint("LEFT", title, "RIGHT", 8, -1)
headInfo:SetPoint("RIGHT", frame, "TOPRIGHT", -58, -15)
headInfo:SetJustifyH("LEFT")

local closeBtn = T.CloseButton(frame, function()
	frame:Hide()
end)
closeBtn:SetPoint("TOPRIGHT", -4, -2)

local Expand -- set below
local fullBtn = CreateFrame("Button", nil, frame)
fullBtn:SetSize(24, 24)
fullBtn:SetPoint("RIGHT", closeBtn, "LEFT", -2, 0)
do
	-- a "maximize" square drawn from four bars
	local bars = {}
	local function Bar(w, h, point, x, y)
		local b = T.Solid(fullBtn, C.muted, "ARTWORK")
		b:SetSize(w, h)
		b:SetPoint(point, fullBtn, "CENTER", x, y)
		bars[#bars + 1] = b
	end
	Bar(12, 2, "TOP", 0, 6)
	Bar(12, 1, "BOTTOM", 0, -6)
	Bar(1, 12, "LEFT", -6, 0)
	Bar(1, 12, "RIGHT", 6, 0)
	local function Tint(c)
		for _, b in ipairs(bars) do
			b:SetColorTexture(c[1], c[2], c[3], 1)
		end
	end
	fullBtn:SetScript("OnEnter", function(self)
		Tint(C.goldHi)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Full window")
		GameTooltip:AddLine("Back to the full R1k window.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	fullBtn:SetScript("OnLeave", function()
		Tint(C.muted)
		GameTooltip:Hide()
	end)
	fullBtn:SetScript("OnClick", function()
		T.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
		Expand()
	end)
end

-- ---------- small view: no game, or waiting for an answer ----------
local small = CreateFrame("Frame", nil, frame)
small:SetAllPoints()
local smallLine = T.Text(small, 12, T.FONT_BODY, C.text)
smallLine:SetPoint("TOP", 0, -36)
smallLine:SetWidth(CW - 24)
local smallSub = T.Text(small, 9, T.FONT_BODY, C.muted)
smallSub:SetPoint("TOP", 0, -54)
smallSub:SetWidth(CW - 24)
local smallBtn = T.Button(small, "CHALLENGE", BAR_W, 28, "gold", function(self)
	if self.action then
		self.action()
	end
end, 12)
smallBtn:SetPoint("BOTTOM", 0, 10)

-- ---------- game view ----------
local game = CreateFrame("Frame", nil, frame)
game:SetAllPoints()

local function Side(point, x, justify)
	local s = {}
	s.name = T.Text(game, 12, T.FONT_BODY, C.text)
	s.name:SetPoint(point, x, -32)
	s.name:SetWidth(88)
	s.name:SetJustifyH(justify)
	s.role = T.Label(game, "")
	s.role:SetPoint(point, x, -48)
	s.role:SetWidth(88)
	s.role:SetJustifyH(justify)
	-- whose turn it is: a gold bar under the name
	s.turn = T.Solid(game, C.gold, "ARTWORK")
	s.turn:SetSize(30, 2)
	s.turn:SetPoint(point, x, -62)
	s.pulse = T.PulseAlpha(s.turn, 0.35, 1, 0.6)
	return s
end
local you = Side("TOPLEFT", 12, "LEFT")
local opp = Side("TOPRIGHT", -12, "RIGHT")
local vs = T.Text(game, 11, T.FONT_TITLE, C.goldDim)
vs:SetPoint("TOP", 0, -34)
local potText = T.Text(game, 9, T.FONT_BODY, C.gold)
potText:SetPoint("TOP", 0, -50)

-- The roll dial
local dial = CreateFrame("Frame", nil, game)
dial:SetSize(DIAL, DIAL)
dial:SetPoint("TOP", 0, -60)
local dialGlow = T.Media(dial, "glow", "BACKGROUND")
dialGlow:SetSize(DIAL * 1.55, DIAL * 1.55)
dialGlow:SetPoint("CENTER")
local dialGlowPulse = T.PulseAlpha(dialGlow, 0.55, 1, 1.4)
local ringBase = T.Media(dial, "ring", "ARTWORK")
ringBase:SetAllPoints()
ringBase:SetVertexColor(1, 1, 1, 0.07)
local ringDash = T.Media(dial, "ringdash", "ARTWORK", 1)
ringDash:SetAllPoints()
T.Tint(ringDash, C.gold, 0.6)
local ringSlow = T.Spin(ringDash, 40, true)
local ringFast = T.Media(dial, "ringdash", "ARTWORK", 2)
ringFast:SetSize(DIAL - 12, DIAL - 12)
ringFast:SetPoint("CENTER")
ringFast:SetVertexColor(1, 1, 1, 0.5)
ringFast:Hide()
local ringFastSpin = T.Spin(ringFast, 0.5, false)
local disc = T.Media(dial, "glow", "ARTWORK", -1)
disc:SetSize(DIAL - 16, DIAL - 16)
disc:SetPoint("CENTER")
disc:SetVertexColor(0, 0, 0, 0.7)

local number = T.Text(dial, 26, T.FONT_BODY, C.text, "OUTLINE")
number:SetPoint("CENTER", 0, 2)
number:SetJustifyH("CENTER")
local NUM_SIZE, NUM_MAX_W = 26, DIAL - 30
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
		NumFont(math.max(12, math.min(NUM_SIZE, math.floor(NUM_SIZE * NUM_MAX_W / w))))
	end
end
local numberPop = T.FadePop(number, 0.3)
local capTop = T.Text(dial, 8, T.FONT_BODY, C.muted)
capTop:SetPoint("CENTER", 0, 24)
local capBottom = T.Text(dial, 8, T.FONT_BODY, C.muted)
capBottom:SetPoint("CENTER", 0, -22)

-- Bust chance
local dangerLabel = T.Label(game, "BUST CHANCE")
dangerLabel:SetPoint("TOPLEFT", 12, -172)
local dangerValue = T.Text(game, 11, T.FONT_BODY, C.text)
dangerValue:SetPoint("TOPRIGHT", -12, -171)
local dangerBg = T.Solid(game, { 1, 1, 1, 0.07 }, "ARTWORK")
dangerBg:SetPoint("TOPLEFT", 12, -188)
dangerBg:SetSize(BAR_W, 4)
local dangerFill = T.Tex(game, "ARTWORK", 1)
dangerFill:SetPoint("TOPLEFT", dangerBg, "TOPLEFT")
dangerFill:SetHeight(4)

-- Result line (replaces the bust chance when the match is over)
local result = T.Text(game, 16, T.FONT_TITLE, C.goldHi)
result:SetPoint("TOP", 0, -172)
result:SetWidth(CW - 20)

local rollBtn = T.Button(game, "ROLL", BAR_W, 30, "gold", function()
	local g = ns.game
	if g and g.state == "playing" and not ns.OpponentInGroup(g) then
		ns.InviteOpponent()
		return
	end
	ns.RollNow()
end, 13)
rollBtn:SetPoint("TOP", 0, -198)

local rematchBtn = T.Button(game, "REMATCH", (BAR_W - 8) / 2, 30, "gold", function()
	T.StopSting()
	ns.Rematch()
end, 12)
rematchBtn:SetPoint("TOPLEFT", 12, -198)
local doneBtn = T.Button(game, "DONE", (BAR_W - 8) / 2, 30, "ghost", function()
	T.StopSting()
	ns.CloseGame()
end, 12)
doneBtn:SetPoint("TOPRIGHT", -12, -198)

-- Turn timer, or a warning when something needs the player's attention
local foot = T.Text(game, 9, T.FONT_BODY, C.muted)
foot:SetPoint("TOP", 0, -232)
foot:SetWidth(CW - 20)

-- ===========================================================================
-- Drawing
-- ===========================================================================
local anim = { active = false, holdUntil = 0 }
local function Holding()
	return anim.active or GetTime() < (anim.holdUntil or 0)
end

local function DangerColor(frac)
	local a, b, t
	if frac < 0.5 then
		a, b, t = C.green, C.gold, frac / 0.5
	else
		a, b, t = C.gold, C.red, (frac - 0.5) / 0.5
	end
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

local function UpdateDanger(g)
	local max = math.max(1, g.max or 1)
	local frac = 1 - math.log(math.max(max, 1)) / math.log(math.max(g.startMax or 2, 2))
	frac = math.max(0, math.min(1, frac))
	local col = DangerColor(frac)
	dangerFill:SetWidth(BAR_W * math.max(frac, 0.02))
	T.Gradient(dangerFill, "HORIZONTAL", C.green, col)
	local pct = 100 / max
	dangerValue:SetText(("%s%%  ·  1 in %s"):format(pct >= 10 and ("%.0f"):format(pct) or ("%.2f"):format(pct), T.Num(max)))
	Colorize(dangerValue, col)
	dialGlow:SetVertexColor(col[1], col[2], col[3], 0.45)
end

local function ClassColorOf(unit)
	if UI.ClassColor and unit then
		local ok, c = pcall(UI.ClassColor, unit)
		if ok and c then
			return c
		end
	end
	return C.text
end

local function FillSide(s, isMe, g, myTurn)
	local name = isMe and ns.DisplayName("player") or (g.opp and g.opp.display) or "?"
	T.FitText(s.name, name, 88, T.FONT_BODY, 12, nil, 9)
	Colorize(s.name, ClassColorOf(isMe and "player" or (g.opp and g.opp.unit)))
	s.role:SetText(isMe and "YOU" or (g.practice and "DUMMY" or "OPPONENT"))
	local on = g.state == "playing" and myTurn
	s.turn:SetShown(on)
	if on and not s.pulse:IsPlaying() then
		s.pulse:Play()
	elseif not on then
		s.pulse:Stop()
	end
	s.name:SetAlpha((g.state ~= "playing" or myTurn) and 1 or 0.6)
end

local function TimerText(g)
	local left = ns.TimeLeft and ns.TimeLeft(g)
	if not left then
		return g.practice and "PRACTICE  ·  NO TIMER" or "", C.muted
	end
	local who = g.turn == "me" and "YOU MUST ROLL WITHIN " or (string.upper(g.opp.display) .. " MUST ROLL WITHIN ")
	return who .. ns.TimeText(left), left < 3600 and C.red or (g.turn == "me" and C.gold or C.muted)
end

local function RefreshFoot(g)
	if not g or g.state ~= "playing" then
		foot:SetText("") -- the reason is in chat; the full window shows it too
		return
	end
	if not ns.OpponentInGroup(g) then
		T.FitText(foot, ("%s is not in your group: rolls do not count."):format(g.opp.display), CW - 20, T.FONT_BODY, 9, nil, 8)
		Colorize(foot, C.red)
		return
	end
	local warn = g.warnings and g.warnings[#g.warnings]
	if warn then
		T.FitText(foot, warn, CW - 20, T.FONT_BODY, 9, nil, 8)
		Colorize(foot, C.red)
		return
	end
	local text, col = TimerText(g)
	T.FitText(foot, text, CW - 20, T.FONT_BODY, 9, nil, 8)
	Colorize(foot, col)
end

local function RefreshGame(g)
	game:Show()
	small:Hide()
	frame:SetHeight(H_GAME)
	if not ringSlow:IsPlaying() then
		ringSlow:Play()
	end
	if not dialGlowPulse:IsPlaying() then
		dialGlowPulse:Play()
	end

	if g.bestOf and g.bestOf > 1 then
		headInfo:SetText(("BEST OF %d  ·  ROUND %d"):format(g.bestOf, g.round))
		vs:SetText(("%d - %d"):format(g.score.me, g.score.opp))
	else
		headInfo:SetText(g.practice and "PRACTICE" or (g.remote and "REMOTE" or "SINGLE ROUND"))
		vs:SetText("VS")
	end
	if g.unit ~= "f" and (g.wager or 0) > 0 then
		T.FitText(potText, "POT " .. T.Amount(g.wager * 2, g.unit, false, 9), 70, T.FONT_BODY, 9, nil, 8)
	else
		potText:SetText(g.unit == "f" and "FRIENDLY" or "")
	end
	FillSide(you, true, g, g.turn == "me")
	FillSide(opp, false, g, g.turn ~= "me")
	UpdateDanger(g)
	RefreshFoot(g)

	local playing = g.state == "playing"
	dangerLabel:SetShown(playing)
	dangerValue:SetShown(playing)
	dangerBg:SetShown(playing)
	dangerFill:SetShown(playing)
	rollBtn:SetShown(playing)
	result:SetShown(not playing)
	rematchBtn:SetShown(not playing)
	doneBtn:SetShown(not playing)

	if not playing then
		if not Holding() then
			local won = g.loser == "opp"
			if not g.loser then
				result:SetText("VOID")
				Colorize(result, C.muted)
			elseif won then
				result:SetText(g.unit == "f" and "VICTORY" or ("VICTORY  " .. T.Amount(g.wager, g.unit, true, 14)))
				Colorize(result, C.goldHi)
			else
				result:SetText(g.unit == "f" and "YOU LOSE" or ("YOU LOSE  " .. T.Amount(-g.wager, g.unit, true, 14)))
				Colorize(result, C.red)
			end
			local last = g.history and g.history[#g.history]
			if last then
				SetNumber(T.Num(last.value))
				Colorize(number, last.value == 1 and C.red or C.text)
			end
			capTop:SetText(g.loser and "FINAL" or "")
			capBottom:SetText("")
		end
		if g.practice or (ns.UnitByGUID and ns.UnitByGUID(g.opp.guid)) then
			rematchBtn:Enable()
		else
			rematchBtn:Disable()
		end
		return
	end

	if not Holding() then
		SetNumber(T.Num(g.max))
		Colorize(number, C.text)
		capTop:SetText(#g.history == 0 and "STARTING AT" or "CURRENT MAX")
		capBottom:SetText(("1 - %s"):format(T.Num(g.max)))
	end

	if not ns.OpponentInGroup(g) then
		rollBtn:SetLabel(("INVITE %s BACK"):format(string.upper(g.opp.display)))
		rollBtn:Enable()
	elseif Holding() then
		rollBtn:Disable()
	elseif g.turn == "me" and g.remote and g.myRoll then
		rollBtn:SetLabel(g.oppOffline and "ROLL QUEUED" or ("LOCKED IN  ·  WAITING FOR %s"):format(string.upper(g.opp.display)))
		rollBtn:Disable()
	elseif g.turn == "me" then
		rollBtn:SetLabel(("ROLL  1 - %s"):format(T.Num(g.max)))
		if g.rolling then
			rollBtn:Disable()
		else
			rollBtn:Enable()
		end
	else
		rollBtn:SetLabel(("WAITING FOR %s"):format(string.upper(g.opp.display)))
		rollBtn:Disable()
	end
end

local function RefreshSmall()
	game:Hide()
	small:Show()
	frame:SetHeight(H_SMALL)
	ringSlow:Stop()
	dialGlowPulse:Stop()
	headInfo:SetText("")
	local o = ns.outgoing
	if o then
		T.FitText(smallLine, ("Waiting for %s"):format(ns.OutName(o)), CW - 24, T.FONT_BODY, 12, nil, 9)
		Colorize(smallLine, C.text)
		T.FitText(smallSub, ("RAND %s  ·  %s  ·  %s"):format(T.Num(o.startMax),
			o.bestOf > 1 and ("BEST OF " .. o.bestOf) or "1 ROUND",
			o.wunit == "f" and "FRIENDLY" or T.Amount(o.amount, o.wunit, false, 9)), CW - 24, T.FONT_BODY, 9, nil, 8)
		smallBtn:SetLabel("CANCEL")
		T.Restyle(smallBtn, "ghost")
		smallBtn:Enable()
		smallBtn.action = function()
			ns.CancelChallenge()
		end
		return
	end
	smallLine:SetText("No match in progress")
	Colorize(smallLine, C.muted)
	local unit = UI.ChallengeUnit and UI.ChallengeUnit()
	T.Restyle(smallBtn, "gold")
	if unit then
		local name = ns.DisplayName(unit)
		T.FitText(smallSub, "Opponent: " .. T.Color(name, ClassColorOf(unit)), CW - 24, T.FONT_BODY, 9, nil, 8)
		smallBtn:SetLabel("CHALLENGE " .. string.upper(name))
		smallBtn:Enable()
		smallBtn.action = function()
			ns.Challenge(unit, UI.CurrentOptions())
		end
	else
		smallSub:SetText("Target a group member to challenge them")
		smallBtn:SetLabel("CHALLENGE")
		smallBtn:Disable()
		smallBtn.action = nil
	end
end

function Compact.Refresh()
	if not frame:IsShown() or not ns.db then
		return
	end
	local g = ns.game
	if g then
		RefreshGame(g)
	else
		RefreshSmall()
	end
end

-- A shorter version of the main window's roll: the number counts down and settles on the result.
local ROLL_TIME = 0.8
function Compact.OnRoll(g, entry)
	if not frame:IsShown() then
		return
	end
	anim.active = true
	anim.t0 = GetTime()
	ringFast:Show()
	ringFastSpin:Play()
	capTop:SetText(entry.who == "me" and "YOU ROLL" or string.upper(g.opp.display))
	capBottom:SetText(("1 - %s"):format(T.Num(entry.max)))
	local col = entry.who == "me" and C.gold or C.blue
	local from, to = entry.max, entry.value
	dial:SetScript("OnUpdate", function(self)
		local p = (GetTime() - anim.t0) / ROLL_TIME
		if p < 1 then
			local e = 1 - (1 - p) * (1 - p) * (1 - p)
			SetNumber(T.Num(math.max(1, math.min(from, math.floor(from + (to - from) * e + 0.5)))))
			Colorize(number, { 1, 1, 1, 0.45 + 0.4 * p })
			return
		end
		self:SetScript("OnUpdate", nil)
		anim.active = false
		ringFastSpin:Stop()
		ringFast:Hide()
		SetNumber(T.Num(entry.value))
		numberPop:Play()
		if entry.value == 1 then
			Colorize(number, C.red)
			capTop:SetText(entry.who == "me" and "YOU BUST" or (string.upper(g.opp.display) .. " BUSTS"))
			capBottom:SetText("")
			T.PlaySound("IG_QUEST_CANCEL")
			if g.state == "playing" then
				-- round over, the match goes on: show who took the round for a moment
				capBottom:SetText(("SCORE  %d - %d"):format(g.score.me, g.score.opp))
				anim.holdUntil = GetTime() + 2.2
				C_Timer.After(2.3, function()
					if ns.game == g then
						Compact.Refresh()
					end
				end)
			else
				anim.holdUntil = GetTime() + 1.0
				C_Timer.After(1.1, Compact.Refresh)
			end
		else
			Colorize(number, col)
			capBottom:SetText(("NEXT  1 - %s"):format(T.Num(entry.value)))
			T.PlaySound("LOOT_WINDOW_COIN_SOUND")
			anim.holdUntil = GetTime() + 0.9
			C_Timer.After(1.0, function()
				if ns.game == g and not anim.active then
					Compact.Refresh()
				end
			end)
		end
		Compact.Refresh()
	end)
	Compact.Refresh()
end

frame:SetScript("OnShow", function(self)
	T.RefreshFonts(self)
	Compact.Refresh()
end)
frame:SetScript("OnHide", function()
	dial:SetScript("OnUpdate", nil)
	anim.active = false
	ringFastSpin:Stop()
	ringFast:Hide()
end)

-- ===========================================================================
-- Switching between the windows
-- ===========================================================================
local origShowFrame, origToggle, origShowHelp = ns.ShowFrame, ns.Toggle, ns.ShowHelp
local origRefresh, origRefreshTimer, origOnRoll, origOnGameStart = ns.Refresh, ns.RefreshTimer, ns.OnRoll, ns.OnGameStart
local pendingPage -- a page asked for while compact; the full window opens on it

local function ShowCompact()
	main:Hide()
	frame:Show()
	Compact.Refresh()
end

function ns.ShowFrame(page)
	if Compact.Wanted() then
		if page then
			pendingPage = page
		end
		ShowCompact()
		return
	end
	frame:Hide()
	origShowFrame(page)
end

function ns.Toggle()
	if main:IsShown() or frame:IsShown() then
		main:Hide()
		frame:Hide()
	else
		ns.ShowFrame()
	end
end

-- Help is asked for on purpose, so it always opens the full window.
function ns.ShowHelp()
	frame:Hide()
	origShowHelp()
end

function ns.Refresh()
	origRefresh()
	Compact.Refresh()
end

function ns.RefreshTimer()
	origRefreshTimer()
	if frame:IsShown() and ns.game and ns.game.state == "playing" then
		RefreshFoot(ns.game)
	end
end

function ns.OnRoll(g, entry)
	origOnRoll(g, entry)
	Compact.OnRoll(g, entry)
end

function ns.OnGameStart(g)
	origOnGameStart(g)
	dial:SetScript("OnUpdate", nil)
	anim.active = false
	anim.holdUntil = 0
	ringFastSpin:Stop()
	ringFast:Hide()
	if frame:IsShown() then
		SetNumber(T.Num(g.max))
		numberPop:Play()
	end
end

-- Full window now. Turns the compact setting off; if compact came on by itself (dungeon, raid or combat), it stays
-- full until that no longer applies.
function Expand()
	if ns.db.compact then
		Compact.Set("compact", false)
	end
	suppressed = AutoReason()
	frame:Hide()
	local page = pendingPage
	pendingPage = nil
	origShowFrame(page)
end

-- Shrink to compact (the button in the main window's header). Turns the compact setting on.
local function Shrink()
	suppressed = nil
	Compact.Set("compact", true)
	ShowCompact()
end

-- Put whichever window is open into the mode that applies now.
function Compact.Apply()
	local want = Compact.Wanted()
	if want and main:IsShown() then
		ShowCompact()
	elseif not want and frame:IsShown() then
		frame:Hide()
		local page = pendingPage
		pendingPage = nil
		origShowFrame(page)
	end
end

ns.On("PLAYER_REGEN_DISABLED", function()
	inCombat = true
	Compact.Apply()
end)
ns.On("PLAYER_REGEN_ENABLED", function()
	inCombat = false
	Compact.Apply()
end)
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
	ns.On(ev, function()
		inCombat = InCombatLockdown and InCombatLockdown() or false
		Compact.Apply()
	end)
end
ns.On("PLAYER_TARGET_CHANGED", function()
	if frame:IsShown() and not ns.game then
		Compact.Refresh()
	end
end)
for _, ev in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	ns.On(ev, function()
		if frame:IsShown() then
			T.RefreshFonts(frame)
		end
	end)
end

-- ===========================================================================
-- Settings: the gear opens the SETTINGS page (Settings.lua); the compact options are also under Options > AddOns
-- ===========================================================================
local KEYS = { "compact", "compactDungeon", "compactRaid", "compactCombat" }
local blizz = {} -- [key] = setting object on the game's options page
Compact.frame = frame

-- The SETTINGS page sets Compact.onChange to redraw its checkboxes.
local function UpdateChecks()
	if Compact.onChange then
		Compact.onChange()
	end
end

function Compact.Set(key, value)
	if key == "stings" then
		ns.db.stings = value and true or false
	else
		ns.db[key] = value and true or false
		if blizz[key] then
			pcall(blizz[key].SetValue, blizz[key], ns.db[key])
		end
	end
	UpdateChecks()
	Compact.Apply()
end

-- Header buttons on the main window: compact (a dash) and settings (a gear).
local shrinkBtn = CreateFrame("Button", nil, main)
shrinkBtn:SetSize(24, 24)
shrinkBtn:SetPoint("RIGHT", UI.helpBtn, "LEFT", -6, 0)
local shrinkBar = T.Solid(shrinkBtn, C.gold, "ARTWORK")
shrinkBar:SetSize(12, 2)
shrinkBar:SetPoint("CENTER", 0, -4)
shrinkBar:SetAlpha(0.9)
shrinkBtn:SetScript("OnEnter", function(self)
	T.Fill(shrinkBar, C.goldHi, 1)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetText("Compact mode")
	GameTooltip:AddLine("A small window with just the dial, the players and the bust chance.", 1, 1, 1, true)
	GameTooltip:Show()
end)
shrinkBtn:SetScript("OnLeave", function()
	T.Fill(shrinkBar, C.gold, 0.9)
	GameTooltip:Hide()
end)
shrinkBtn:SetScript("OnClick", function()
	T.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
	Shrink()
end)

local gearBtn = CreateFrame("Button", nil, main)
gearBtn:SetSize(24, 24)
gearBtn:SetPoint("RIGHT", shrinkBtn, "LEFT", -2, 0)
local gear = T.Media(gearBtn, "gear", "ARTWORK")
gear:SetSize(18, 18)
gear:SetPoint("CENTER")
T.Tint(gear, C.gold, 0.9)
if UI.recordBadge then
	UI.recordBadge:ClearAllPoints()
	UI.recordBadge:SetPoint("RIGHT", gearBtn, "LEFT", -8, 0)
end

gearBtn:SetScript("OnEnter", function(self)
	T.Tint(gear, C.goldHi, 1)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetText("Settings")
	GameTooltip:AddLine("Compact mode, themes, colours, fonts and sizes.", 1, 1, 1, true)
	GameTooltip:Show()
end)
gearBtn:SetScript("OnLeave", function()
	T.Tint(gear, C.gold, 0.9)
	GameTooltip:Hide()
end)
gearBtn:SetScript("OnClick", function()
	T.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
	Compact.ShowSettings()
end)

function Compact.ShowSettings()
	frame:Hide()
	if ns.ShowExtraPage then
		ns.ShowExtraPage("settings")
	end
end

-- The game's own options page. Kept in a pcall: if the Settings API is missing or different, the gear still works.
local LABELS = {
	compact = { "Compact mode", "A small window with only the roll dial, the players and the bust chance." },
	compactDungeon = { "Compact in dungeons", "Switch to the compact window inside a dungeon." },
	compactRaid = { "Compact in raids", "Switch to the compact window inside a raid." },
	compactCombat = { "Compact in combat", "Switch to the compact window while you are in combat." },
}
local function RegisterOptions()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then
		return
	end
	local category = Settings.RegisterVerticalLayoutCategory("R1k")
	for _, key in ipairs(KEYS) do
		local l = LABELS[key]
		local setting = Settings.RegisterAddOnSetting(category, "RAND1000_" .. string.upper(key), key, ns.db,
			Settings.VarType.Boolean, l[1], Settings.Default.False)
		setting:SetValueChangedCallback(function()
			UpdateChecks()
			Compact.Apply()
		end)
		Settings.CreateCheckbox(category, setting, l[2])
		blizz[key] = setting
	end
	Settings.RegisterAddOnCategory(category)
end

local origOnLoaded = ns.OnLoaded
function ns.OnLoaded()
	origOnLoaded()
	for _, key in ipairs(KEYS) do
		ns.db[key] = ns.db[key] == true
	end
	local p = ns.db.compactPos
	if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) then
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
	end
	local ok, err = pcall(RegisterOptions)
	if not ok and ns.debug then
		ns.Print("options page: " .. tostring(err))
	end
	UpdateChecks()
end

-- /r1k compact, /r1k full, /r1k settings
local origSlash = SlashCmdList.RANDONEK
SlashCmdList.RANDONEK = function(input)
	local cmd = string.lower((input or ""):match("^%s*(%S*)") or "")
	if cmd == "compact" or cmd == "mini" then
		suppressed = nil
		Compact.Set("compact", not ns.db.compact)
		if ns.db.compact then
			ShowCompact()
		end
		ns.Print("Compact mode " .. (ns.db.compact and "ON." or "OFF."))
	elseif cmd == "full" then
		Expand()
	elseif cmd == "settings" or cmd == "options" or cmd == "config" then
		Compact.ShowSettings()
	else
		origSlash(input)
	end
end
