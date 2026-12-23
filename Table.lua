-- Rand1000 Table: watch other players' grouped matches live, and run a winner-stays queue for the group.
--
-- WATCHING: when a grouped match starts, both players' addons tell the group (LIVE). Any group member with the addon
-- can then follow it. A viewer moves the match only on the server's own roll messages, with the same rules as the
-- players (right player, right turn, range exactly 1-<current max>), so what a viewer sees cannot be faked by
-- either player's addon. A viewer who arrives mid-match asks for the current state (LQ) and gets a LIVE snapshot.
-- Forfeits and timeouts reach viewers as LEND; a viewer accepts that only as a concession (the sender says they
-- lost), because a roll of 1 it sees for itself.
--
-- THE TABLE (queue): one group member hosts. Others JOIN; the host keeps the order and tells the group (TQ).
-- The first two in line play. The winner stays on, the loser goes to the back of the line, and the next in line
-- challenges the winner. The host sets the terms (start number, wager, best-of, turn timer) for every table match.
-- Table challenges carry a tag; a player in the queue accepts a tagged challenge from the player the host named
-- automatically, with the host's terms, so the table keeps moving without clicks.
--
-- Players are named by the last part of their GUID ("Player-<server>-<id>" -> "<id>") to keep messages short.

local _, ns = ...
local H = ns.Handle

ns.live = {}         -- [matchId] = a match between two other group members that we are watching
ns.watchId = nil     -- the match shown on the TABLE page
ns.tbl = nil         -- the group's table, as the host last announced it

local MAX_QUEUE = 20
local KEEP_OVER = 600     -- seconds a finished watched match stays listed
local START_WAIT = 75     -- seconds for the named pair to start their match before the host moves on
local NEXT_DELAY = 7      -- seconds between a table result and the next pairing (time for the result screen)
local HIST_SEND = 12      -- rolls of the current round sent in a snapshot

local function Refresh()
	if ns.Refresh then
		ns.Refresh()
	end
end

-- ---------------------------------------------------------------------------
-- Short player ids
-- ---------------------------------------------------------------------------
local function Short(guid)
	if type(guid) ~= "string" then
		return nil
	end
	return guid:match("([^%-]+)$")
end
ns.ShortGUID = Short

local function MyShort()
	return Short(ns.UnitGUIDSafe("player"))
end

-- The unit of a group member (or "player") from a short id.
local function UnitByShort(s)
	if not s or s == "" then
		return nil
	end
	if Short(ns.UnitGUIDSafe("player")) == s then
		return "player"
	end
	for _, u in ipairs(ns.GroupUnits()) do
		if Short(ns.UnitGUIDSafe(u)) == s then
			return u
		end
	end
	return nil
end
ns.UnitByShort = UnitByShort

local function SenderShort(sender)
	local u = ns.UnitByName(sender)
	if u then
		return Short(ns.UnitGUIDSafe(u))
	end
	if ns.NameMatchesUnit(sender, "player") then
		return MyShort()
	end
	return nil
end

-- A display name for a short id: the group member's name, or what we last knew.
local known = {}
local function NameOf(s)
	local u = UnitByShort(s)
	if u then
		known[s] = ns.DisplayName(u)
	end
	return known[s] or "?"
end
ns.TableName = NameOf

-- ---------------------------------------------------------------------------
-- WATCHING
-- ---------------------------------------------------------------------------
local function Side(s)
	local u = UnitByShort(s)
	return { s = s, unit = u, names = u and ns.UnitNames(u) or {}, display = NameOf(s) }
end

-- Player "a" is the challenger: they roll first in odd rounds.
local function FirstOf(w)
	return (w.round % 2 == 1) and "a" or "b"
end

local function Other(k)
	return k == "a" and "b" or "a"
end

local function SideOf(w, name)
	for _, k in ipairs({ "a", "b" }) do
		local p = w[k]
		if (p.unit and ns.NameMatchesUnit(name, p.unit)) or ns.NameMatchesList(name, p.names) then
			return k
		end
	end
	return nil
end

local function WatchOver(w, loser, reason)
	if w.state == "over" then
		return
	end
	w.state = "over"
	w.loser = loser
	w.reason = reason
	w.endedAt = ns.Now()
	if ns.TableMatchOver then
		ns.TableMatchOver(w.tag, loser and w[Other(loser)].s, loser and w[loser].s)
	end
	if ns.OnWatchOver then
		ns.OnWatchOver(w)
	end
	Refresh()
end

-- A server roll for a watched match. Same rules as the players' own check.
local function WatchRoll(w, k, value, high)
	local entry = { who = k, value = value, max = high }
	w.history[#w.history + 1] = entry
	w.lastRoll = entry
	if value ~= 1 then
		w.max = value
		w.turn = Other(k)
		w.turnStarted = ns.Now()
		if ns.OnWatchRoll then
			ns.OnWatchRoll(w, entry)
		end
		Refresh()
		return
	end
	local winner = Other(k)
	w.score[winner] = w.score[winner] + 1
	local pct = 100 / math.max(1, high)
	local odds = pct >= 10 and ("%.0f"):format(pct) or ("%.2f"):format(pct)
	local why = ("%s rolled a 1 out of %s, a %s%% chance."):format(w[k].display, ns.T.Num(high), odds)
	if ns.OnWatchRoll then
		ns.OnWatchRoll(w, entry)
	end
	if w.score[winner] >= w.need then
		if w.bestOf > 1 then
			why = why .. (" Match %d-%d."):format(w.score[winner], w.score[k])
		end
		WatchOver(w, k, why)
		return
	end
	w.round = w.round + 1
	w.lastHistory = w.history
	w.history = {}
	w.max = w.startMax
	w.turn = FirstOf(w)
	w.turnStarted = ns.Now()
	w.roundNote = ("Round %d to %s."):format(w.round - 1, w[winner].display)
	Refresh()
end

ns.On("CHAT_MSG_SYSTEM", function(message)
	if ns.IsSecret(message) or not next(ns.live) then
		return
	end
	local name, value, low, high = ns.ParseRoll(message)
	if not name or low ~= 1 then
		return
	end
	for _, w in pairs(ns.live) do
		if w.state == "playing" then
			local k = SideOf(w, name)
			if k and k == w.turn and high == w.max and w.a.unit and w.b.unit then
				WatchRoll(w, k, value, high)
				return
			end
		end
	end
end)

-- What a player tells the group about their match: a snapshot from the challenger's side ("a").
-- LIVE id aShort bShort startMax bestOf timeout wager wunit round scoreA scoreB max turn(a|b) secondsSinceTurn hist tag
local lastLive = 0
local function SendLive(g, force)
	if not g or g.practice or g.remote or g.state ~= "playing" then
		return
	end
	local now = ns.Now()
	if not force and now - lastLive < 1 then
		return
	end
	lastLive = now
	local me, opp = MyShort(), Short(g.opp.guid)
	if not me or not opp then
		return
	end
	local iAmA = g.challengerIsMe
	local function k(who)
		return ((who == "me") == iAmA) and "a" or "b"
	end
	local vals = {}
	for i = math.max(1, #g.history - HIST_SEND + 1), #g.history do
		vals[#vals + 1] = tostring(g.history[i].value)
	end
	ns.Send("LIVE", g.id, iAmA and me or opp, iAmA and opp or me, g.startMax, g.bestOf, g.timeout or 0, g.wager or 0,
		g.unit or "f", g.round, iAmA and g.score.me or g.score.opp, iAmA and g.score.opp or g.score.me, g.max, k(g.turn),
		math.max(0, now - (g.turnStarted or now)), table.concat(vals, ","), g.tableTag or "")
end
ns.SendLive = SendLive

local function Announced(w)
	if w.announced then
		return
	end
	w.announced = true
	if not w.tag and not (ns.game and ns.game.state == "playing") then
		ns.Print(("Live: %s vs %s. Open the TABLE tab to watch (/r1k table)."):format(w.a.display, w.b.display))
	end
end

H.LIVE = function(sender, f)
	local id, sa, sb = f[2], f[3], f[4]
	local me = MyShort()
	if not id or not sa or not sb or sa == me or sb == me then
		return -- our own match lives on the PLAY tab
	end
	local from = SenderShort(sender)
	if from ~= sa and from ~= sb then
		return -- only one of the two players can describe their match
	end
	local round, scoreA, scoreB = tonumber(f[10]), tonumber(f[11]), tonumber(f[12])
	local max, turn, ago = tonumber(f[13]), f[14], tonumber(f[15]) or 0
	local startMax, bestOf = tonumber(f[5]), ns.NormalizeBestOf(f[6])
	if not round or not scoreA or not scoreB or not max or not startMax or (turn ~= "a" and turn ~= "b") then
		return
	end
	local hist = {}
	for v in (f[16] or ""):gmatch("%d+") do
		hist[#hist + 1] = tonumber(v)
	end
	local w = ns.live[id]
	if w then
		if w.state ~= "playing" then
			return
		end
		-- Only a snapshot that is further along than what we saw replaces ours (we may have missed rolls).
		if not (round > w.round or (round == w.round and #hist > #w.history)) then
			return
		end
	else
		w = { id = id, a = Side(sa), b = Side(sb), state = "playing", seenAt = ns.Now() }
		ns.live[id] = w
	end
	w.startMax, w.bestOf, w.need = startMax, bestOf, ns.Need(bestOf)
	w.timeout = tonumber(f[7]) ~= 0 and tonumber(f[7]) or nil
	w.wager, w.unit = ns.NormalizeWager(f[8], f[9])
	w.round, w.score = round, { a = scoreA, b = scoreB }
	w.max, w.turn, w.turnStarted = max, turn, ns.Now() - ago
	w.tag = f[17] ~= "" and f[17] or nil
	-- Rebuild the round's rolls: they alternate, and the newest one leaves `turn` to roll next.
	w.history = {}
	local who = Other(turn)
	for i = #hist, 1, -1 do
		table.insert(w.history, 1, { who = who, value = hist[i], max = hist[i - 1] or startMax })
		who = Other(who)
	end
	if not ns.watchId or not ns.live[ns.watchId] or ns.live[ns.watchId].state ~= "playing" then
		ns.watchId = id
	end
	if ns.TableMatchStarted then
		ns.TableMatchStarted(w.tag, id, sa, sb)
	end
	Announced(w)
	Refresh()
end

-- LQ: someone wants the state of live matches. Players in a grouped match answer with a snapshot.
H.LQ = function()
	if ns.game and ns.game.state == "playing" then
		SendLive(ns.game)
	end
end

local lastAsk = 0
function ns.AskLive(force)
	local now = ns.Now()
	if not force and now - lastAsk < 5 then
		return
	end
	lastAsk = now
	ns.Send("LQ")
	ns.Send("TR")
end

-- LEND id loserShort kind   (a player's match ended: kind = roll | quit | time | void)
H.LEND = function(sender, f)
	local w = ns.live[f[2]]
	if not w or w.state ~= "playing" then
		return
	end
	local from = SenderShort(sender)
	if from ~= w.a.s and from ~= w.b.s then
		return
	end
	local loserShort, kind = f[3], f[4]
	if kind == "void" then
		WatchOver(w, nil, "Match void.")
		return
	end
	if loserShort ~= from then
		return -- a player can only concede for themselves; a 1 we see for ourselves
	end
	local k = (w.a.s == from) and "a" or "b"
	local why
	if kind == "time" then
		why = ("%s did not roll in time."):format(w[k].display)
	elseif kind == "roll" then
		why = ("%s rolled a 1."):format(w[k].display)
	else
		why = ("%s forfeited."):format(w[k].display)
	end
	w.score[Other(k)] = math.max(w.score[Other(k)], kind == "roll" and w.need or w.score[Other(k)])
	WatchOver(w, k, why)
end

-- Called by Game.lua for our own grouped matches.
function ns.OnLiveBegin(g)
	if g.practice or g.remote then
		return
	end
	ns.live[g.id] = nil
	C_Timer.After(0.5, function()
		SendLive(g, true)
	end)
	if ns.TableMatchStarted then
		ns.TableMatchStarted(g.tableTag, g.id, g.challengerIsMe and MyShort() or Short(g.opp.guid),
			g.challengerIsMe and Short(g.opp.guid) or MyShort())
	end
end

function ns.OnLiveEnd(g)
	if g.practice or g.remote then
		return
	end
	local last = g.history[#g.history]
	local kind
	if not g.loser then
		kind = "void"
	elseif last and last.value == 1 then
		kind = "roll"
	elseif g.reason and g.reason:find("did not roll", 1, true) then
		kind = "time"
	else
		kind = "quit"
	end
	local loserShort = g.loser == "me" and MyShort() or (g.loser == "opp" and Short(g.opp.guid)) or ""
	ns.Send("LEND", g.id, loserShort, kind)
	if ns.TableMatchOver and g.loser then
		ns.TableMatchOver(g.tableTag, g.loser == "me" and Short(g.opp.guid) or MyShort(), loserShort)
	end
end

-- The matches the TABLE page can show: live first, then finished ones, newest first.
function ns.LiveList()
	local list = {}
	local now = ns.Now()
	for id, w in pairs(ns.live) do
		if w.state == "over" and now - (w.endedAt or now) > KEEP_OVER then
			ns.live[id] = nil
		else
			list[#list + 1] = w
		end
	end
	table.sort(list, function(x, y)
		if (x.state == "playing") ~= (y.state == "playing") then
			return x.state == "playing"
		end
		return (x.seenAt or 0) > (y.seenAt or 0)
	end)
	return list
end

function ns.WatchStep(dir)
	local list = ns.LiveList()
	if #list == 0 then
		return
	end
	local at = 1
	for i, w in ipairs(list) do
		if w.id == ns.watchId then
			at = i
		end
	end
	at = ((at - 1 + dir) % #list) + 1
	ns.watchId = list[at].id
	Refresh()
end

-- ---------------------------------------------------------------------------
-- THE TABLE (winner-stays queue)
-- ---------------------------------------------------------------------------
-- tbl = { id, host, terms = { startMax, bestOf, timeout, amount, wunit }, queue = { shorts }, match = { a, b, no, at,
--         started }, no, seq }.  match.a defends (the winner who stays), match.b challenges.
local function IsHost()
	return ns.tbl and ns.tbl.host == MyShort()
end
ns.IsTableHost = IsHost

local function InQueue(s)
	local t = ns.tbl
	if not t or not s then
		return nil
	end
	for i, q in ipairs(t.queue) do
		if q == s then
			return i
		end
	end
	return nil
end

local function InMatch(s)
	local m = ns.tbl and ns.tbl.match
	return m and s and (m.a == s or m.b == s)
end

function ns.TableSeat(s)
	s = s or MyShort()
	if InMatch(s) then
		return "playing"
	end
	local i = InQueue(s)
	return i and i or nil
end

local function Tag(t, m)
	return t.id .. ":" .. m.no
end

-- TQ id host seq startMax bestOf timeout amount wunit matchNo matchA matchB matchStarted(0|1) queueCSV
local function SendTQ(t)
	local m = t.match
	ns.Send("TQ", t.id, t.host, t.seq, t.terms.startMax, t.terms.bestOf, t.terms.timeout, t.terms.amount, t.terms.wunit,
		m and m.no or 0, m and m.a or "", m and m.b or "", m and m.started and "1" or "0", table.concat(t.queue, ","))
end

local function Broadcast()
	local t = ns.tbl
	if not t or not IsHost() then
		return
	end
	t.seq = (t.seq or 0) + 1
	SendTQ(t)
	ns.db.hostTable = t
end

local challengedNo -- the table match we already sent our challenge for

-- Our part when the host names a pair: the challenger ("b") sends the table challenge to the defender.
local function PlayYourPart()
	local t = ns.tbl
	local m = t and t.match
	if not m or m.started or m.b ~= MyShort() or challengedNo == Tag(t, m) then
		return
	end
	if ns.game and ns.game.state == "playing" then
		return
	end
	local tag = Tag(t, m)
	challengedNo = tag
	C_Timer.After(2, function()
		local now = ns.tbl
		if not now or not now.match or Tag(now, now.match) ~= tag or now.match.started then
			return
		end
		local unit = UnitByShort(now.match.a)
		if not unit or unit == "player" then
			return
		end
		if ns.outgoing then
			ns.CancelChallenge()
		end
		ns.CloseGame()
		ns.Print(("Table: your turn. Challenging %s."):format(NameOf(now.match.a)))
		ns.Challenge(unit, {
			startMax = now.terms.startMax, amount = now.terms.amount, wunit = now.terms.wunit,
			bestOf = now.terms.bestOf, timeout = now.terms.timeout, tableTag = tag,
		})
	end)
end

-- Host: pair the next two if nobody is playing.
local Advance
local function StartTimer(t, m)
	C_Timer.After(START_WAIT, function()
		if ns.tbl ~= t or t.match ~= m or m.started or not IsHost() then
			return
		end
		-- The challenger could not start it (busy, out of range, no addon): send them to the back and move on.
		ns.Print(("Table: %s vs %s did not start. %s goes to the back of the line."):format(NameOf(m.a), NameOf(m.b),
			NameOf(m.b)))
		t.match = nil
		table.insert(t.queue, 1, m.a)
		t.queue[#t.queue + 1] = m.b
		Advance()
	end)
end

Advance = function()
	local t = ns.tbl
	if not t or not IsHost() then
		return
	end
	if not t.match and #t.queue >= 2 then
		t.no = (t.no or 0) + 1
		local m = { a = table.remove(t.queue, 1), b = table.remove(t.queue, 1), no = t.no, at = ns.Now() }
		t.match = m
		StartTimer(t, m)
	end
	Broadcast()
	PlayYourPart()
	Refresh()
end

-- A match started (seen by the host as a player or a viewer).
function ns.TableMatchStarted(tag, id, sa, sb)
	local t = ns.tbl
	local m = t and t.match
	if not m or m.started or not tag or tag ~= Tag(t, m) then
		return
	end
	if not ((sa == m.a and sb == m.b) or (sa == m.b and sb == m.a)) then
		return
	end
	m.started = id
	if IsHost() then
		Broadcast()
	end
	Refresh()
end

-- A table match ended: the winner stays on, the loser goes to the back of the line.
function ns.TableMatchOver(tag, winnerShort, loserShort)
	local t = ns.tbl
	local m = t and t.match
	if not m or not tag or tag ~= Tag(t, m) or not IsHost() then
		return
	end
	t.match = nil
	t.left = t.left or {}
	if winnerShort and loserShort then
		if not t.left[winnerShort] and UnitByShort(winnerShort) then
			table.insert(t.queue, 1, winnerShort)
		end
		if not t.left[loserShort] and UnitByShort(loserShort) then
			t.queue[#t.queue + 1] = loserShort
		end
		t.last = { w = winnerShort, l = loserShort }
		t.streak = (t.streakOf == winnerShort) and (t.streak or 0) + 1 or 1
		t.streakOf = winnerShort
	else
		-- void: both keep their places, the challenger after the defender
		for _, s in ipairs({ m.b, m.a }) do
			if not t.left[s] and UnitByShort(s) then
				table.insert(t.queue, 1, s)
			end
		end
	end
	Broadcast()
	Refresh()
	C_Timer.After(NEXT_DELAY, function()
		if ns.tbl == t then
			Advance()
		end
	end)
end

-- Host actions --------------------------------------------------------------
function ns.StartTable(opts)
	if ns.tbl then
		ns.Print(IsHost() and "You already host a table." or ("%s already hosts a table in this group."):format(NameOf(ns.tbl.host)))
		return
	end
	if not IsInGroup() then
		ns.Print("Form a group first: the table is for the players in your group.")
		return
	end
	local me = MyShort()
	if not me then
		ns.Print("Cannot read your player ID here. Try again outside.")
		return
	end
	local amount, wunit = ns.NormalizeWager(opts.amount, opts.wunit)
	local startMax = math.floor(tonumber(opts.startMax) or 1000)
	if startMax < 2 or startMax > 1000000 then
		startMax = 1000
	end
	ns.tbl = {
		id = "T" .. tostring(ns.Now() % 100000) .. tostring(math.random(10, 99)),
		host = me,
		terms = { startMax = startMax, bestOf = ns.NormalizeBestOf(opts.bestOf), timeout = ns.NormalizeTimeout(opts.timeout),
			amount = amount, wunit = wunit },
		queue = { me },
		left = {},
		no = 0,
		seq = 0,
	}
	ns.Print("Table open. Group members with R1k can press JOIN on the TABLE tab (or type /r1k join).")
	Advance()
end

function ns.CloseTable()
	if not ns.tbl then
		return
	end
	if IsHost() then
		ns.Send("TX", ns.tbl.id)
		ns.db.hostTable = nil
		ns.Print("Table closed.")
	end
	ns.tbl = nil
	challengedNo = nil
	Refresh()
end

-- Host: send the current challenger to the back (they are away, the match will not start, or it is stuck).
function ns.TableSkip()
	local t = ns.tbl
	if not t or not IsHost() or not t.match then
		return
	end
	local m = t.match
	t.match = nil
	table.insert(t.queue, 1, m.a)
	t.queue[#t.queue + 1] = m.b
	Advance()
end

local function HostAdd(s)
	local t = ns.tbl
	if not t or not s or InQueue(s) or InMatch(s) or #t.queue >= MAX_QUEUE or not UnitByShort(s) then
		return false
	end
	t.queue[#t.queue + 1] = s
	if t.left then
		t.left[s] = nil
	end
	return true
end

local function HostRemove(s)
	local t = ns.tbl
	if not t or not s then
		return
	end
	local i = InQueue(s)
	if i then
		table.remove(t.queue, i)
	end
	t.left = t.left or {}
	local m = t.match
	if m and (m.a == s or m.b == s) then
		if m.started then
			t.left[s] = true -- they finish (or forfeit) this match, then leave the line
		else
			t.match = nil
			local other = m.a == s and m.b or m.a
			if not t.left[other] then
				table.insert(t.queue, 1, other)
			end
		end
	end
end

-- Everyone ------------------------------------------------------------------
function ns.JoinTable()
	local t = ns.tbl
	if not t then
		ns.Print("There is no table in your group. Start one on the TABLE tab.")
		return
	end
	if IsHost() then
		if HostAdd(MyShort()) then
			Advance()
		end
		return
	end
	ns.Send("TJ", t.id)
	ns.Print("Asked to join the table.")
end

function ns.LeaveTable()
	local t = ns.tbl
	if not t then
		return
	end
	if IsHost() then
		HostRemove(MyShort())
		Advance()
		return
	end
	ns.Send("TL", t.id)
end

H.TJ = function(sender, f)
	if not IsHost() or f[2] ~= ns.tbl.id then
		return
	end
	if HostAdd(SenderShort(sender)) then
		Advance()
	else
		Broadcast()
	end
end

H.TL = function(sender, f)
	if not IsHost() or f[2] ~= ns.tbl.id then
		return
	end
	HostRemove(SenderShort(sender))
	Advance()
end

local lastTR = 0
H.TR = function()
	if IsHost() and ns.Now() - lastTR >= 2 then
		lastTR = ns.Now()
		SendTQ(ns.tbl)
	end
end

H.TQ = function(sender, f)
	local id, host, seq = f[2], f[3], tonumber(f[4]) or 0
	if not id or not host or SenderShort(sender) ~= host or host == MyShort() then
		return
	end
	local t = ns.tbl
	if t and t.host ~= host then
		return -- one table per group: the first one we heard of
	end
	if t and t.id == id and seq < (t.seq or 0) then
		return
	end
	local amount, wunit = ns.NormalizeWager(f[8], f[9])
	t = {
		id = id, host = host, seq = seq,
		terms = { startMax = tonumber(f[5]) or 1000, bestOf = ns.NormalizeBestOf(f[6]), timeout = ns.NormalizeTimeout(f[7]),
			amount = amount, wunit = wunit },
		queue = {},
	}
	for s in (f[14] or ""):gmatch("[^,]+") do
		t.queue[#t.queue + 1] = s
		NameOf(s)
	end
	local no = tonumber(f[10]) or 0
	if no > 0 and f[11] ~= "" and f[12] ~= "" then
		t.match = { no = no, a = f[11], b = f[12], started = f[13] == "1" }
		NameOf(f[11])
		NameOf(f[12])
	end
	ns.tbl = t
	PlayYourPart()
	Refresh()
end

H.TX = function(sender, f)
	local t = ns.tbl
	if t and t.id == f[2] and SenderShort(sender) == t.host then
		ns.tbl = nil
		challengedNo = nil
		ns.Print("The table was closed.")
		Refresh()
	end
end

-- A tagged table challenge from the player the host named, with the host's terms: accept it without a click.
function ns.TableAutoAccept(data, unit)
	local t = ns.tbl
	local m = t and t.match
	if not m or not data.tableTag or data.tableTag ~= Tag(t, m) or m.started then
		return false
	end
	if m.a ~= MyShort() or m.b ~= Short(ns.UnitGUIDSafe(unit)) then
		return false
	end
	local tm = t.terms
	if data.startMax ~= tm.startMax or data.amount ~= tm.amount or data.wunit ~= tm.wunit or data.bestOf ~= tm.bestOf
		or data.timeout ~= tm.timeout then
		return false
	end
	ns.Print(("Table: %s is up. Match accepted."):format(NameOf(m.b)))
	return true
end

-- ---------------------------------------------------------------------------
-- Group changes, login
-- ---------------------------------------------------------------------------
ns.On("GROUP_ROSTER_UPDATE", function()
	-- watched matches whose players left the group stop updating; drop them once both are gone
	for id, w in pairs(ns.live) do
		w.a.unit, w.b.unit = UnitByShort(w.a.s), UnitByShort(w.b.s)
		if w.a.unit then
			w.a.names = ns.UnitNames(w.a.unit)
		end
		if w.b.unit then
			w.b.names = ns.UnitNames(w.b.unit)
		end
		if not w.a.unit and not w.b.unit then
			ns.live[id] = nil
		end
	end
	local t = ns.tbl
	if t then
		if not IsInGroup() then
			if IsHost() then
				ns.db.hostTable = nil
			end
			ns.tbl = nil
			challengedNo = nil
		elseif IsHost() then
			local changed = false
			for i = #t.queue, 1, -1 do
				if not UnitByShort(t.queue[i]) then
					table.remove(t.queue, i)
					changed = true
				end
			end
			local m = t.match
			if m and not m.started and (not UnitByShort(m.a) or not UnitByShort(m.b)) then
				HostRemove(not UnitByShort(m.a) and m.a or m.b)
				changed = true
			end
			if changed then
				Advance()
			end
		elseif not UnitByShort(t.host) then
			ns.tbl = nil -- the host left
			challengedNo = nil
		end
	end
	if IsInGroup() then
		C_Timer.After(3, function()
			ns.AskLive(false)
		end)
	end
	Refresh()
end)

ns.On("PLAYER_LOGIN", function()
	C_Timer.After(6, function()
		local saved = ns.db and ns.db.hostTable
		if type(saved) == "table" and saved.id and saved.host == MyShort() and IsInGroup() and not ns.tbl then
			ns.tbl = saved
			saved.left = saved.left or {}
			if saved.match and not saved.match.started then
				StartTimer(saved, saved.match)
			end
			Broadcast()
		elseif ns.db then
			ns.db.hostTable = nil
		end
		if IsInGroup() then
			ns.AskLive(true)
			if ns.game and ns.game.state == "playing" then
				SendLive(ns.game, true)
			end
		end
	end)
end)
