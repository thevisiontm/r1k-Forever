-- Rand1000 TableUI: the TABLE tab. Left: the group's winner-stays table (who is playing, the line, JOIN/LEAVE).
-- Right: a live view of a match between two other group members. Logic lives in Table.lua.

local _, ns = ...
local T = ns.T
local C = T.C
local U = ns.UI

local page = U.NewPage("table")
local COL_W, COL_H = 278, 420
local LINE_ROWS = 8
local ROLL_ROWS = 7

local function Colorize(fs, c)
	fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

local function Wrap(fs, w, justify)
	fs:SetWidth(w)
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(true)
	return fs
end

local function TermsText(t)
	local stakes = (t.wunit == "f" or (t.amount or 0) == 0) and "FRIENDLY" or T.Amount(t.amount, t.wunit, false, 10)
	return ("RAND %s  ·  %s  ·  %s  ·  %s"):format(T.Num(t.startMax or 1000),
		(t.bestOf or 1) > 1 and ("BEST OF " .. t.bestOf) or "1 ROUND", stakes, ns.TimerLabel(t.timeout or ns.DEFAULT_TIMEOUT))
end

-- ===========================================================================
-- Left: the table
-- ===========================================================================
local left = T.Panel(page, { 1, 1, 1, 0.025 }, C.line)
left:SetSize(COL_W, COL_H)
left:SetPoint("TOPLEFT", 16, -10)
U.SectionTitle(left, "THE TABLE  ·  WINNER STAYS ON", 14, -14)

-- No table yet
local none = CreateFrame("Frame", nil, left)
none:SetAllPoints()
local noneCrown = T.Media(none, "crown", "ARTWORK")
noneCrown:SetSize(54, 54)
noneCrown:SetPoint("TOP", 0, -44)
local noneText = Wrap(T.Text(none, 11, T.FONT_BODY, C.text), COL_W - 32, "CENTER")
noneText:SetPoint("TOP", 0, -110)
noneText:SetText("Keep a game going for the whole group. Players join the line; the first two play. The winner stays on, "
	.. "the loser goes to the back, and the next in line takes on the winner.")
local noneTermsLabel = T.Label(none, "TERMS  ·  FROM YOUR PLAY TAB")
noneTermsLabel:SetPoint("TOP", 0, -218)
local noneTerms = T.Pill(none, COL_W - 32, 26, C.gold)
noneTerms:SetPoint("TOP", 0, -234)
local startBtn = T.Button(none, "START TABLE", COL_W - 32, 40, "gold", function()
	ns.StartTable(U.CurrentOptions())
end, 14)
startBtn:SetPoint("TOP", 0, -276)
local noneHint = Wrap(T.Text(none, 9, T.FONT_BODY, C.muted), COL_W - 32, "CENTER")
noneHint:SetPoint("TOP", startBtn, "BOTTOM", 0, -12)
noneHint:SetText("Everyone at the table needs R1k and must be in your group. Pick a short turn timer on the PLAY tab "
	.. "so the line keeps moving.")

-- A table is running
local run = CreateFrame("Frame", nil, left)
run:SetAllPoints()
local hostText = T.Text(run, 10, T.FONT_BODY, C.muted)
hostText:SetPoint("TOPLEFT", 14, -36)
local terms = T.Pill(run, COL_W - 28, 24, C.gold)
terms:SetPoint("TOPLEFT", 14, -54)

local nowLabel = T.Label(run, "NOW PLAYING")
nowLabel:SetPoint("TOPLEFT", 14, -92)
local nowBox = T.Panel(run, { 0, 0, 0, 0.3 }, C.line)
nowBox:SetSize(COL_W - 28, 50)
nowBox:SetPoint("TOPLEFT", 14, -106)
local nowA = T.Text(nowBox, 13, T.FONT_BODY, C.text)
nowA:SetPoint("LEFT", 12, 6)
local nowVs = T.Text(nowBox, 10, T.FONT_TITLE, C.goldDim)
nowVs:SetPoint("CENTER", 0, 6)
nowVs:SetText("VS")
local nowB = T.Text(nowBox, 13, T.FONT_BODY, C.text)
nowB:SetPoint("RIGHT", -12, 6)
local nowSub = T.Text(nowBox, 9, T.FONT_BODY, C.muted)
nowSub:SetPoint("BOTTOM", 0, 6)

local lineLabel = T.Label(run, "THE LINE")
lineLabel:SetPoint("TOPLEFT", 14, -168)
local lineRows = {}
for i = 1, LINE_ROWS do
	local r = CreateFrame("Frame", nil, run)
	r:SetSize(COL_W - 28, 22)
	r:SetPoint("TOPLEFT", 14, -182 - (i - 1) * 23)
	r.bg = T.Solid(r, { 1, 1, 1, (i % 2 == 1) and 0.035 or 0.015 }, "BACKGROUND")
	r.bg:SetAllPoints()
	r.num = T.Text(r, 10, T.FONT_BODY, C.goldDim)
	r.num:SetPoint("LEFT", 8, 0)
	r.name = T.Text(r, 11, T.FONT_BODY, C.text)
	r.name:SetPoint("LEFT", 30, 0)
	r.tag = T.Text(r, 9, T.FONT_BOLD, C.gold)
	r.tag:SetPoint("RIGHT", -8, 0)
	lineRows[i] = r
end
local lineEmpty = T.Text(run, 10, T.FONT_BODY, C.muted)
lineEmpty:SetPoint("TOPLEFT", 22, -188)
local lineMore = T.Text(run, 9, T.FONT_BODY, C.muted)
lineMore:SetPoint("TOPLEFT", 22, -182 - LINE_ROWS * 23 - 2)

local joinBtn = T.Button(run, "JOIN", 112, 34, "gold", function()
	if ns.TableSeat() then
		ns.LeaveTable()
	else
		ns.JoinTable()
	end
end, 11)
joinBtn:SetPoint("BOTTOMLEFT", 14, 12)
local skipBtn = T.Button(run, "SKIP", 64, 34, "ghost", function()
	ns.TableSkip()
end, 11)
skipBtn:SetPoint("BOTTOMRIGHT", -84, 12)
local closeBtn = T.Button(run, "CLOSE", 64, 34, "danger", function()
	ns.CloseTable()
end, 11)
closeBtn:SetPoint("BOTTOMRIGHT", -14, 12)
for _, b in ipairs({ { skipBtn, "Skip", "Send the challenger to the back of the line (they are away, or the match is stuck)." },
	{ closeBtn, "Close the table", "Ends the table for everyone. A match in progress still finishes." } }) do
	b[1]:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(b[2])
		GameTooltip:AddLine(b[3], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b[1]:HookScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

-- ===========================================================================
-- Right: live view
-- ===========================================================================
local right = T.Panel(page, { 1, 1, 1, 0.025 }, C.line)
right:SetSize(COL_W, COL_H)
right:SetPoint("TOPRIGHT", -16, -10)
local liveTitle = U.SectionTitle(right, "LIVE", 14, -14)
local liveDot = T.Media(right, "glow", "ARTWORK")
liveDot:SetSize(18, 18)
liveDot:SetPoint("LEFT", liveTitle, "RIGHT", 2, 0)
liveDot:SetVertexColor(C.red[1], C.red[2], C.red[3], 0.9)
local liveDotPulse = T.PulseAlpha(liveDot, 0.25, 1, 0.9)

local pager = T.Text(right, 10, T.FONT_BODY, C.muted)
pager:SetPoint("TOPRIGHT", -46, -15)
local prevBtn = T.Button(right, "<", 22, 20, "ghost", function() ns.WatchStep(-1) end, 10)
prevBtn:SetPoint("RIGHT", pager, "LEFT", -6, 0)
local nextBtn = T.Button(right, ">", 22, 20, "ghost", function() ns.WatchStep(1) end, 10)
nextBtn:SetPoint("TOPRIGHT", -14, -11)

local empty = CreateFrame("Frame", nil, right)
empty:SetAllPoints()
local emptyRing = T.Media(empty, "ringdash", "ARTWORK")
emptyRing:SetSize(90, 90)
emptyRing:SetPoint("TOP", 0, -70)
emptyRing:SetVertexColor(1, 1, 1, 0.25)
local emptySpin = T.Spin(emptyRing, 30, true)
local emptyDice = T.Media(empty, "emblem", "ARTWORK", 1)
emptyDice:SetSize(46, 46)
emptyDice:SetPoint("CENTER", emptyRing, "CENTER")
emptyDice:SetAlpha(0.5)
local emptyText = Wrap(T.Text(empty, 11, T.FONT_BODY, C.muted), COL_W - 40, "CENTER")
emptyText:SetPoint("TOP", 0, -180)
local refreshBtn = T.Button(empty, "LOOK AGAIN", 130, 28, "ghost", function()
	ns.AskLive(true)
end, 10)
refreshBtn:SetPoint("TOP", emptyText, "BOTTOM", 0, -14)

local view = CreateFrame("Frame", nil, right)
view:SetAllPoints()

local function SideBlock(anchor, x, justify)
	local b = {}
	b.name = T.Text(view, 13, T.FONT_BODY, C.text)
	b.name:SetPoint(anchor, x, -46)
	b.name:SetWidth(104)
	b.name:SetJustifyH(justify)
	b.name:SetWordWrap(false)
	b.turn = T.Text(view, 8, T.FONT_BOLD, C.gold)
	b.turn:SetPoint(anchor, x, -64)
	b.turn:SetWidth(104)
	b.turn:SetJustifyH(justify)
	return b
end
local sideA = SideBlock("TOPLEFT", 14, "LEFT")
local sideB = SideBlock("TOPRIGHT", -14, "RIGHT")
local score = T.Text(view, 22, T.FONT_TITLE, C.goldHi)
score:SetPoint("TOP", 0, -44)
local scoreSub = T.Text(view, 8, T.FONT_BOLD, C.muted)
scoreSub:SetPoint("TOP", 0, -70)

local ring = T.Media(view, "ring", "ARTWORK")
ring:SetSize(124, 124)
ring:SetPoint("TOP", 0, -84)
ring:SetVertexColor(1, 1, 1, 0.55)
local ringGlow = T.Media(view, "glow", "BACKGROUND")
ringGlow:SetSize(200, 200)
ringGlow:SetPoint("CENTER", ring, "CENTER")
ringGlow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.25)
local capTop = T.Text(view, 8, T.FONT_BOLD, C.muted)
capTop:SetPoint("CENTER", ring, "CENTER", 0, 22)
local bigNum = T.Text(view, 26, T.FONT_BODY, C.text, "OUTLINE")
bigNum:SetPoint("CENTER", ring, "CENTER", 0, 0)
local bigPop = T.FadePop(bigNum, 0.3)
local capBottom = T.Text(view, 8, T.FONT_BOLD, C.muted)
capBottom:SetPoint("CENTER", ring, "CENTER", 0, -22)

local result = T.Text(view, 20, T.FONT_TITLE, C.goldHi)
result:SetPoint("TOP", 0, -104)
local resultWhy = Wrap(T.Text(view, 10, T.FONT_BODY, C.muted), COL_W - 28, "CENTER")
resultWhy:SetPoint("TOP", result, "BOTTOM", 0, -4)

local rollsLabel = T.Label(view, "ROLLS THIS ROUND")
rollsLabel:SetPoint("TOPLEFT", 14, -218)
local rollRows = {}
for i = 1, ROLL_ROWS do
	local r = CreateFrame("Frame", nil, view)
	r:SetSize(COL_W - 28, 20)
	r:SetPoint("TOPLEFT", 14, -232 - (i - 1) * 21)
	r.bg = T.Solid(r, { 1, 1, 1, (i % 2 == 1) and 0.035 or 0.015 }, "BACKGROUND")
	r.bg:SetAllPoints()
	r.name = T.Text(r, 10, T.FONT_BODY, C.text)
	r.name:SetPoint("LEFT", 8, 0)
	r.of = T.Text(r, 9, T.FONT_BODY, C.dim)
	r.of:SetPoint("RIGHT", -8, 0)
	r.value = T.Text(r, 11, T.FONT_BODY, C.text)
	r.value:SetPoint("RIGHT", r.of, "LEFT", -6, 0)
	rollRows[i] = r
end

local foot = Wrap(T.Text(view, 9, T.FONT_BODY, C.dim), COL_W - 28, "CENTER")
foot:SetPoint("BOTTOM", 0, 12)

-- ===========================================================================
-- Refresh
-- ===========================================================================
local function RefreshLeft()
	local t = ns.tbl
	none:SetShown(not t)
	run:SetShown(t ~= nil)
	if not t then
		local o = U.CurrentOptions()
		T.FitText(noneTerms.text, TermsText({ startMax = o.startMax, bestOf = o.bestOf, amount = o.amount, wunit = o.wunit,
			timeout = o.timeout }), COL_W - 48, T.FONT_BODY, 11, "", 8)
		if IsInGroup() then
			startBtn:Enable()
		else
			startBtn:Disable()
		end
		return
	end
	local host = ns.IsTableHost()
	hostText:SetText(host and "YOU HOST THIS TABLE" or ("HOSTED BY  " .. string.upper(ns.TableName(t.host))))
	T.FitText(terms.text, TermsText(t.terms), COL_W - 44, T.FONT_BODY, 11, "", 9)

	local me = ns.ShortGUID(ns.UnitGUIDSafe("player"))
	local m = t.match
	if m then
		nowA:SetText(m.a == me and T.Color("YOU", C.gold) or ns.TableName(m.a))
		nowB:SetText(m.b == me and T.Color("YOU", C.gold) or ns.TableName(m.b))
		nowVs:Show()
		local w = m.started and ns.live[m.started]
		if w and w.state == "playing" then
			nowSub:SetText(("ROUND %d  ·  %d - %d  ·  ROLL 1 - %s"):format(w.round, w.score.a, w.score.b, T.Num(w.max)))
		elseif m.started then
			nowSub:SetText("IN PROGRESS")
		else
			nowSub:SetText(("STARTING  ·  %s CHALLENGES"):format(string.upper(ns.TableName(m.b))))
		end
	else
		nowA:SetText("")
		nowB:SetText("")
		nowVs:Hide()
		nowSub:SetText(#t.queue >= 2 and "NEXT MATCH IN A MOMENT" or "WAITING FOR PLAYERS  ·  2 NEEDED")
	end
	if t.streak and t.streak >= 2 and t.streakOf then
		nowSub:SetText(nowSub:GetText() .. ("  ·  %s ON A %d STREAK"):format(string.upper(ns.TableName(t.streakOf)), t.streak))
		T.FitText(nowSub, nowSub:GetText(), COL_W - 44, T.FONT_BODY, 9, "", 8)
	end

	for i, r in ipairs(lineRows) do
		local s = t.queue[i]
		if s then
			r:Show()
			r.num:SetText(i .. ".")
			r.name:SetText(ns.TableName(s))
			Colorize(r.name, s == me and C.goldHi or C.text)
			local tag = ""
			if i == 1 and m == nil and #t.queue >= 2 then
				tag = "UP NEXT"
			elseif i == 1 and m then
				tag = "NEXT"
			end
			if s == me then
				tag = (tag ~= "" and (tag .. "  ·  ") or "") .. "YOU"
			end
			if s == t.host then
				tag = (tag ~= "" and (tag .. "  ·  ") or "") .. "HOST"
			end
			r.tag:SetText(tag)
		else
			r:Hide()
		end
	end
	lineEmpty:SetText(#t.queue == 0 and "Nobody is waiting." or "")
	lineMore:SetText(#t.queue > LINE_ROWS and ("+ %d more"):format(#t.queue - LINE_ROWS) or "")

	local seat = ns.TableSeat()
	if seat == "playing" then
		joinBtn:SetLabel("PLAYING")
		joinBtn:Disable()
	elseif seat then
		joinBtn:SetLabel("LEAVE LINE")
		T.Restyle(joinBtn, "ghost")
		joinBtn:Enable()
	else
		joinBtn:SetLabel("JOIN")
		T.Restyle(joinBtn, "gold")
		joinBtn:Enable()
	end
	skipBtn:SetShown(host and m ~= nil)
	closeBtn:SetShown(host)
end

local function Who(w, k)
	return w[k].display
end

local function RefreshRight()
	local list = ns.LiveList()
	local w = ns.watchId and ns.live[ns.watchId]
	if not w and list[1] then
		w = list[1]
		ns.watchId = w.id
	end
	local idx = 0
	for i, x in ipairs(list) do
		if x == w then
			idx = i
		end
	end
	pager:SetText(#list > 1 and ("%d / %d"):format(idx, #list) or "")
	prevBtn:SetShown(#list > 1)
	nextBtn:SetShown(#list > 1)
	empty:SetShown(not w)
	view:SetShown(w ~= nil)
	if w and w.state == "playing" then
		liveDot:Show()
		if not liveDotPulse:IsPlaying() then
			liveDotPulse:Play()
		end
	else
		liveDot:Hide()
		liveDotPulse:Stop()
	end
	if not w then
		emptySpin:Play()
		if not IsInGroup() then
			emptyText:SetText("Join a group to watch your friends play. Matches between other players in your group show up "
				.. "here live.")
		elseif ns.game and ns.game.state == "playing" then
			emptyText:SetText("You are in a match: it is on the PLAY tab. Other matches in your group show up here.")
		else
			emptyText:SetText("No live matches in your group right now. When two other players start one, it shows up here.")
		end
		refreshBtn:SetShown(IsInGroup())
		return
	end
	emptySpin:Stop()

	for _, x in ipairs({ { sideA, "a" }, { sideB, "b" } }) do
		local b, k = x[1], x[2]
		b.name:SetText(Who(w, k))
		Colorize(b.name, w[k].unit and U.ClassColor(w[k].unit) or C.text)
		if w.state == "playing" then
			b.turn:SetText(w.turn == k and "TO ROLL" or "")
		else
			b.turn:SetText(w.loser == k and T.Color("LOST", C.red) or (w.loser and T.Color("WINNER", C.gold) or ""))
		end
	end
	score:SetText(("%d - %d"):format(w.score.a, w.score.b))
	local stakes = (w.unit == "f" or (w.wager or 0) == 0) and "FRIENDLY" or T.Amount(w.wager, w.unit, false, 8)
	scoreSub:SetText(w.bestOf > 1 and ("BEST OF %d  ·  %s"):format(w.bestOf, stakes) or ("1 ROUND  ·  %s"):format(stakes))

	local rolls = (#w.history == 0 and w.lastHistory) or w.history
	if w.state == "playing" then
		ring:Show()
		ringGlow:Show()
		result:SetText("")
		resultWhy:SetText("")
		capTop:SetText(#w.history == 0 and (w.round > 1 and ("ROUND %d"):format(w.round) or "STARTING AT") or "ROLL")
		bigNum:SetText(("1 - %s"):format(T.Num(w.max)))
		Colorize(bigNum, C.text)
		local left = w.timeout and (w.turnStarted + w.timeout - ns.Now())
		capBottom:SetText(left and (left > 0 and ns.TimeText(left) or "TIME UP") or "")
		if #w.history == 0 and w.roundNote then
			capBottom:SetText(string.upper(w.roundNote))
		end
		rollsLabel:SetPoint("TOPLEFT", 14, -218)
	else
		ring:Hide()
		ringGlow:Hide()
		capTop:SetText("")
		bigNum:SetText("")
		capBottom:SetText("")
		if w.loser then
			result:SetText(("%s WINS"):format(string.upper(Who(w, w.loser == "a" and "b" or "a"))))
			Colorize(result, C.goldHi)
		else
			result:SetText("MATCH VOID")
			Colorize(result, C.muted)
		end
		resultWhy:SetText(w.reason or "")
		rolls = w.history
	end
	rollsLabel:SetShown(w.state == "playing")

	local n = #rolls
	for i, r in ipairs(rollRows) do
		local e = rolls[n - i + 1]
		if e then
			r:Show()
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 14, (w.state == "playing" and -232 or -184) - (i - 1) * 21)
			r.name:SetText(Who(w, e.who))
			Colorize(r.name, w[e.who].unit and U.ClassColor(w[e.who].unit) or C.text)
			r.value:SetText(T.Num(e.value))
			Colorize(r.value, e.value == 1 and C.red or (i == 1 and C.goldHi or C.text))
			r.of:SetText(("of %s"):format(T.Num(e.max or 0)))
			r:SetAlpha(i == 1 and 1 or 0.8)
		else
			r:Hide()
		end
	end
	foot:SetText("You are watching. Every roll is checked against the server's own roll message.")
end

function ns.RefreshTable()
	RefreshLeft()
	RefreshRight()
end

-- A roll in the match we are watching: pop the number.
function ns.OnWatchRoll(w)
	if page:IsVisible() and w.id == ns.watchId then
		bigPop:Play()
		T.PlaySound("LOOT_WINDOW_COIN_SOUND")
	end
end

function ns.OnWatchOver(w)
	if page:IsVisible() and w.id == ns.watchId then
		T.PlaySound("READY_CHECK")
	end
end

-- The turn clock on the live view.
local tick = 0
page:SetScript("OnUpdate", function(_, elapsed)
	tick = tick + elapsed
	if tick >= 1 then
		tick = 0
		RefreshRight()
	end
end)

page:SetScript("OnShow", function()
	if IsInGroup() then
		ns.AskLive(false)
	end
end)
