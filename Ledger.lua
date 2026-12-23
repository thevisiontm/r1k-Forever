-- Rand1000 Ledger: game and settlement records, balances, leagues, stats and league sync.
--
-- Records (ns.db.entries, keyed by id):
--   game:       { id, k="G", t, w, wn, l, ln, a, u, r, s, src }   winner/loser GUID + name, amount, unit ("g"/"p"/"f"),
--                                                                 number of rolls, start number
--   settlement: { id, k="S", t, f, fn, to, ton, g, p, src }      f paid `to` g gold and p points (can be negative)
--   src = "self" when this client saw the game itself (server-verified rolls), "sync" when a league member sent it.
--
-- Wagers are in points only (unit "p"; "f" = friendly). The "g" fields stay in the record format but are always 0.
-- Nothing moves in game: the addon only keeps the score.
--
-- Two numbers per player:
--   NET   = what you won minus what you lost in games (are you UP or DOWN).
--   OWED  = NET plus settlements (positive: others still owe you; negative: you still owe).
--
-- Leagues are member lists: { n = name, t = last change, j = joined, left = true once gone, p = past stints }. p is a
-- list of { j, l } (joined, left) for every earlier time in the league, so someone who leaves and comes back keeps the
-- games from their first stint. A league's stats use only records made while BOTH players were members. Games against
-- outsiders, and games from before both were in the league, do not count. Games against a member who has since left
-- still count, and former members stay on the leaderboard (marked as left). You can be in any number of leagues.
-- League sync: when league members are in a group together, their clients compare a digest of the league and send
-- each other what is missing. This also restores data if SavedVariables are lost.

local _, ns = ...

local L = {}
ns.Ledger = L

local function Refresh()
	if ns.Refresh then
		ns.Refresh()
	end
end

function L.Me()
	return ns.UnitGUIDSafe("player")
end

function L.SetName(guid, name)
	name = ns.SafeString(name)
	if guid and name and name ~= "?" then
		ns.db.names[guid] = ns.Clean(name, 48)
	end
end

function L.Name(guid)
	if guid and guid == L.Me() then
		return ns.db.names[guid] or ns.DisplayName("player")
	end
	return (guid and ns.db.names[guid]) or "Unknown"
end

-- ---------------------------------------------------------------------------
-- Records
-- ---------------------------------------------------------------------------
local sortedCache

local function Changed()
	sortedCache = nil
	L.ScheduleHello()
	Refresh()
end

-- All records, oldest first.
function L.Sorted()
	if not sortedCache then
		sortedCache = {}
		for _, e in pairs(ns.db.entries) do
			sortedCache[#sortedCache + 1] = e
		end
		table.sort(sortedCache, function(a, b)
			if a.t == b.t then
				return a.id < b.id
			end
			return a.t < b.t
		end)
	end
	return sortedCache
end

local function Valid(e)
	if type(e.id) ~= "string" or e.id == "" or type(e.t) ~= "number" then
		return false
	end
	if e.k == "G" then
		return type(e.w) == "string" and type(e.l) == "string" and e.w ~= e.l and type(e.a) == "number" and e.a >= 0
			and (e.u == "g" or e.u == "p" or e.u == "f")
	elseif e.k == "S" then
		return type(e.f) == "string" and type(e.to) == "string" and e.f ~= e.to and type(e.g) == "number" and type(e.p) == "number"
	end
	return false
end

function L.Add(e, src)
	if not Valid(e) then
		return false
	end
	local cur = ns.db.entries[e.id]
	if cur then
		if cur.src ~= "self" and src == "self" then
			cur.src = "self"
		end
		return false
	end
	e.src = src
	ns.db.entries[e.id] = e
	if e.k == "G" then
		L.SetName(e.w, e.wn)
		L.SetName(e.l, e.ln)
	else
		L.SetName(e.f, e.fn)
		L.SetName(e.to, e.ton)
	end
	Changed()
	return true
end

function L.RecordGame(g)
	local me = L.Me()
	if not me or not g.opp.guid or not g.loser then
		return
	end
	local myName = ns.DisplayName("player")
	local iWon = g.loser == "opp"
	local score = g.score or { me = 0, opp = 0 }
	local ws, ls = iWon and score.me or score.opp, iWon and score.opp or score.me
	L.Add({
		id = g.id, k = "G", t = ns.Now(),
		w = iWon and me or g.opp.guid, wn = iWon and myName or g.opp.display,
		l = iWon and g.opp.guid or me, ln = iWon and g.opp.display or myName,
		a = g.wager or 0, u = g.unit or "f", r = g.totalRolls or #g.history, s = g.startMax,
		bo = g.bestOf or 1, sc = ("%d-%d"):format(ws, ls), rm = g.remote and 1 or nil,
	}, "self")
end

-- ---------------------------------------------------------------------------
-- Stats
-- ---------------------------------------------------------------------------
-- lg: optional league; only records that count for it (L.InLeague) are used.
function L.Stats(guid, lg)
	local s = { games = 0, wins = 0, losses = 0, netG = 0, netP = 0, owedG = 0, owedP = 0, streak = 0, best = 0, bigG = 0, bigP = 0, rolls = 0 }
	for _, e in ipairs(L.Sorted()) do
		if e.k == "G" and (e.w == guid or e.l == guid) and (not lg or L.InLeague(lg, e)) then
			local won = e.w == guid
			s.games = s.games + 1
			s.rolls = s.rolls + (tonumber(e.r) or 0)
			if won then
				s.wins = s.wins + 1
				s.streak = s.streak >= 0 and s.streak + 1 or 1
				if s.streak > s.best then
					s.best = s.streak
				end
			else
				s.losses = s.losses + 1
				s.streak = s.streak <= 0 and s.streak - 1 or -1
			end
			local delta = won and e.a or -e.a
			if e.u == "g" then
				s.netG = s.netG + delta
				if won and e.a > s.bigG then
					s.bigG = e.a
				end
			elseif e.u == "p" then
				s.netP = s.netP + delta
				if won and e.a > s.bigP then
					s.bigP = e.a
				end
			end
		elseif e.k == "S" and (not lg or L.InLeague(lg, e)) then
			if e.f == guid then
				s.owedG = s.owedG + e.g
				s.owedP = s.owedP + e.p
			elseif e.to == guid then
				s.owedG = s.owedG - e.g
				s.owedP = s.owedP - e.p
			end
		end
	end
	s.owedG = s.owedG + s.netG
	s.owedP = s.owedP + s.netP
	return s
end

-- Between me and one other player. gold/points > 0: they owe me.
function L.Pair(me, other)
	local p = { gold = 0, points = 0, wins = 0, losses = 0, games = 0 }
	for _, e in ipairs(L.Sorted()) do
		if e.k == "G" and ((e.w == me and e.l == other) or (e.w == other and e.l == me)) then
			local won = e.w == me
			p.games = p.games + 1
			if won then
				p.wins = p.wins + 1
			else
				p.losses = p.losses + 1
			end
			local delta = won and e.a or -e.a
			if e.u == "g" then
				p.gold = p.gold + delta
			elseif e.u == "p" then
				p.points = p.points + delta
			end
		elseif e.k == "S" then
			if e.f == me and e.to == other then
				p.gold = p.gold + e.g
				p.points = p.points + e.p
			elseif e.f == other and e.to == me then
				p.gold = p.gold - e.g
				p.points = p.points - e.p
			end
		end
	end
	return p
end

-- Everyone I have played, with the pair balance, most recent first.
function L.Opponents()
	local me = L.Me()
	local seen, list = {}, {}
	local sorted = L.Sorted()
	for i = #sorted, 1, -1 do
		local e = sorted[i]
		local other
		if e.k == "G" then
			other = (e.w == me and e.l) or (e.l == me and e.w) or nil
		else
			other = (e.f == me and e.to) or (e.to == me and e.f) or nil
		end
		if other and not seen[other] then
			seen[other] = true
			local p = L.Pair(me, other)
			p.guid = other
			list[#list + 1] = p
		end
	end
	return list
end

-- Records that involve me (or, with lg, that count for a league), newest first.
function L.History(lg)
	local me = L.Me()
	local out = {}
	local sorted = L.Sorted()
	for i = #sorted, 1, -1 do
		local e = sorted[i]
		local a, b
		if e.k == "G" then
			a, b = e.w, e.l
		else
			a, b = e.f, e.to
		end
		if (lg and L.InLeague(lg, e)) or (not lg and (a == me or b == me)) then
			out[#out + 1] = e
		end
	end
	return out
end

-- ---------------------------------------------------------------------------
-- Leagues
-- ---------------------------------------------------------------------------
function L.MyLeagues()
	local me = L.Me()
	local list = {}
	for _, lg in pairs(ns.db.leagues) do
		local m = me and lg.members[me]
		if m and not m.left then
			list[#list + 1] = lg
		end
	end
	table.sort(list, function(a, b)
		return (a.created or 0) < (b.created or 0)
	end)
	return list
end

function L.MemberSet(lg, includeLeft)
	local set = {}
	for guid, m in pairs(lg.members) do
		if includeLeft or not m.left then
			set[guid] = true
		end
	end
	return set
end

-- When a member joined. Records from before v2.2.1 have no j: a current member joined at t (t only changes on a
-- join or a leave); for one who has left we cannot tell, so the league's start is used.
local function Joined(lg, m)
	if m.j then
		return m.j
	end
	if not m.left then
		return m.t
	end
	return lg.created or 0
end

-- Does record e (a game or a settlement) count for league lg? Both players must have been members when it happened.
function L.InLeague(lg, e)
	local a, b
	if e.k == "G" then
		a, b = e.w, e.l
	else
		a, b = e.f, e.to
	end
	local t = e.t or 0
	for _, guid in ipairs({ a, b }) do
		local m = guid and lg.members[guid]
		if not m or not L.WasMember(lg, m, t) then
			return false
		end
	end
	return true
end

-- Was member m in league lg at time t (in their current stint or an earlier one)?
function L.WasMember(lg, m, t)
	if t >= Joined(lg, m) and not (m.left and t > m.t) then
		return true
	end
	for _, s in ipairs(m.p or {}) do
		if t >= s[1] and t <= s[2] then
			return true
		end
	end
	return false
end

-- Past stints as text for the LM message: "joined-left.joined-left".
local function StintsText(m)
	local parts = {}
	for _, s in ipairs(m.p or {}) do
		parts[#parts + 1] = s[1] .. "-" .. s[2]
	end
	return table.concat(parts, ".")
end
L.StintsText = StintsText

-- Add stints we did not know about (from text or a list). Returns true if anything was added.
local function MergeStints(m, list)
	local added = false
	for _, s in ipairs(list) do
		local j, l = tonumber(s[1]), tonumber(s[2])
		if j and l and l >= j then
			local have = false
			for _, o in ipairs(m.p or {}) do
				if o[1] == j and o[2] == l then
					have = true
					break
				end
			end
			if not have then
				m.p = m.p or {}
				m.p[#m.p + 1] = { j, l }
				added = true
			end
		end
	end
	if added then
		table.sort(m.p, function(x, y) return x[1] < y[1] end)
	end
	return added
end

function L.ParseStints(text)
	local list = {}
	for j, l in tostring(text or ""):gmatch("(%d+)%-(%d+)") do
		list[#list + 1] = { j, l }
	end
	return list
end

function L.CreateLeague(name)
	local me = L.Me()
	name = ns.Clean(name, 24):gsub("^%s+", ""):gsub("%s+$", "")
	if not me or name == "" then
		return nil
	end
	local id = "L" .. tostring(ns.Now()) .. tostring(math.random(100, 999))
	local lg = { id = id, name = name, owner = me, created = ns.Now(), members = {} }
	lg.members[me] = { n = ns.DisplayName("player"), t = ns.Now(), j = ns.Now() }
	ns.db.leagues[id] = lg
	L.SetName(me, ns.DisplayName("player"))
	ns.Print(("League %s created. Invite friends from the League tab."):format(name))
	Changed()
	return lg
end

-- t: when this change happened; j: when they joined (nil: unknown); stints: earlier { j, l } stints we were told about.
function L.SetMember(lg, guid, name, t, left, j, stints)
	local m = lg.members[guid]
	local merged = m and stints and MergeStints(m, stints) or false
	if m and m.t >= t then
		-- an older message can still tell us they joined earlier than we thought (e.g. the player who invited us)
		if j and not left and not m.left and j < Joined(lg, m) then
			m.j = j
			return true
		end
		return merged
	end
	local past = m and m.p or nil
	if m and m.left and not left then
		-- coming back: the stint that ended when they left stays in the league's books
		past = past or {}
		past[#past + 1] = { Joined(lg, m), m.t }
		if j and j < m.t then
			j = nil -- a join time from before they left belongs to the old stint
		end
	end
	if not j then
		if left then
			j = m and Joined(lg, m) or nil
		else
			j = (m and not m.left) and Joined(lg, m) or t
		end
	end
	lg.members[guid] = { n = ns.Clean(name, 48), t = t, j = j, left = left or nil, p = past }
	if stints then
		MergeStints(lg.members[guid], stints)
	end
	L.SetName(guid, name)
	return true
end

function L.LeaveLeague(lg)
	local me = L.Me()
	if not me then
		return
	end
	L.SetMember(lg, me, ns.DisplayName("player"), ns.Now(), true)
	L.SendMembers(lg) -- tell any league members in the group
	ns.Print(("You left %s."):format(lg.name))
	Changed()
end

-- Totals for a league header.
function L.LeagueTotals(lg)
	local t = { games = 0, gold = 0, points = 0 }
	for _, e in ipairs(L.Sorted()) do
		if e.k == "G" and L.InLeague(lg, e) then
			t.games = t.games + 1
			if e.u == "g" then
				t.gold = t.gold + e.a
			elseif e.u == "p" then
				t.points = t.points + e.a
			end
		end
	end
	return t
end

function L.Leaderboard(lg)
	local rows = {}
	for guid, m in pairs(lg.members) do
		local s = L.Stats(guid, lg)
		-- someone who has left stays on the board while their games count here
		if not m.left or s.games > 0 then
			s.guid = guid
			s.name = m.n
			s.left = m.left
			rows[#rows + 1] = s
		end
	end
	table.sort(rows, function(a, b)
		if a.netP ~= b.netP then
			return a.netP > b.netP
		end
		if a.wins ~= b.wins then
			return a.wins > b.wins
		end
		return a.name < b.name
	end)
	return rows
end

-- The fewest payments that make everyone in the league square.
function L.SettlePlan(lg)
	local set = L.MemberSet(lg, true)
	local plan = {}
	for _, unit in ipairs({ "p" }) do
		local creditors, debtors = {}, {}
		for guid in pairs(set) do
			local s = L.Stats(guid, lg)
			local owed = unit == "g" and s.owedG or s.owedP
			if owed > 0 then
				creditors[#creditors + 1] = { guid = guid, amt = owed }
			elseif owed < 0 then
				debtors[#debtors + 1] = { guid = guid, amt = -owed }
			end
		end
		table.sort(creditors, function(a, b) return a.amt > b.amt end)
		table.sort(debtors, function(a, b) return a.amt > b.amt end)
		local i, j = 1, 1
		while i <= #debtors and j <= #creditors do
			local pay = math.min(debtors[i].amt, creditors[j].amt)
			if pay > 0 then
				plan[#plan + 1] = { from = debtors[i].guid, to = creditors[j].guid, amount = pay, unit = unit }
			end
			debtors[i].amt = debtors[i].amt - pay
			creditors[j].amt = creditors[j].amt - pay
			if debtors[i].amt <= 0 then
				i = i + 1
			end
			if creditors[j].amt <= 0 then
				j = j + 1
			end
		end
	end
	return plan
end

-- ---------------------------------------------------------------------------
-- League invites (any member can invite a group member)
-- ---------------------------------------------------------------------------
function L.InviteToLeague(lg, unit)
	local guid, me = ns.UnitGUIDSafe(unit), L.Me()
	if not guid or not me or not (UnitInParty(unit) or UnitInRaid(unit)) or UnitIsUnit(unit, "player") then
		ns.Print("Target a player in your group to invite them to the league.")
		return
	end
	local m = lg.members[guid]
	if m and not m.left then
		ns.Print(("%s is already in %s."):format(ns.DisplayName(unit), lg.name))
		return
	end
	ns.Send("LINV", lg.id, ns.Clean(lg.name, 24), guid, me)
	ns.Print(("League invite sent to %s."):format(ns.DisplayName(unit)))
end

ns.Handle.LINV = function(sender, f)
	local lid, lname, target, from = f[2], f[3], f[4], f[5]
	local me = L.Me()
	if target ~= me then
		return
	end
	local unit = ns.UnitByGUID(from)
	if not unit or not (ns.NameMatchesUnit(sender, unit) or ns.UnitByName(sender) == unit) then
		return
	end
	local existing = ns.db.leagues[lid]
	if existing and existing.members[me] and not existing.members[me].left then
		return
	end
	ns.Cards.Show({
		key = "linv" .. lid,
		kind = "league",
		title = "LEAGUE INVITE",
		text = ("%s invites you to join"):format(ns.DisplayName(unit)),
		big = lname,
		timeout = 90,
		buttons = {
			{ text = "JOIN", style = "gold", fn = function()
				local lg = ns.db.leagues[lid] or { id = lid, name = lname, owner = from, created = ns.Now(), members = {} }
				ns.db.leagues[lid] = lg
				L.SetMember(lg, me, ns.DisplayName("player"), ns.Now(), false)
				L.SetMember(lg, from, ns.DisplayName(unit), ns.Now() - 1, false)
				ns.Send("LACC", lid, me)
				ns.selectedLeague = lid
				ns.Print(("You joined %s."):format(lname))
				Changed()
			end },
			{ text = "NOT NOW", style = "ghost" },
		},
	})
end

ns.Handle.LACC = function(sender, f)
	local lid, guid = f[2], f[3]
	local lg = ns.db.leagues[lid]
	local me = L.Me()
	if not lg or not lg.members[me] or lg.members[me].left then
		return
	end
	local unit = ns.UnitByGUID(guid)
	if not unit then
		return
	end
	L.SetMember(lg, guid, ns.DisplayName(unit), ns.Now(), false)
	ns.Print(("%s joined %s."):format(ns.DisplayName(unit), lg.name))
	Changed()
	L.SendLeague(lg) -- bring the new member up to date
end

-- ---------------------------------------------------------------------------
-- League sync
-- ---------------------------------------------------------------------------
local function Hash(s)
	local h = 7
	for i = 1, #s do
		h = (h * 31 + s:byte(i)) % 2147483647
	end
	return h
end

function L.Digest(lg)
	local d = 0
	for guid, m in pairs(lg.members) do
		local st = StintsText(m)
		d = (d + Hash(guid .. ":" .. m.t .. ":" .. (m.j or 0) .. ":" .. (m.left and 1 or 0) .. (st ~= "" and (":" .. st) or ""))) % 2147483647
	end
	local set = L.MemberSet(lg, true)
	for _, e in pairs(ns.db.entries) do
		local a, b
		if e.k == "G" then
			a, b = e.w, e.l
		else
			a, b = e.f, e.to
		end
		if set[a] and set[b] then
			d = (d + Hash(e.id)) % 2147483647
		end
	end
	return d
end

function L.SendMembers(lg)
	for guid, m in pairs(lg.members) do
		ns.SendLater("LM", lg.id, guid, ns.Clean(m.n, 48), m.t, m.left and 1 or 0, Joined(lg, m), StintsText(m))
	end
end

function L.SendLeague(lg)
	ns.SendLater("LH", lg.id, L.Digest(lg), ns.Clean(lg.name, 24))
	L.SendMembers(lg)
	local set = L.MemberSet(lg, true)
	for _, e in ipairs(L.Sorted()) do
		if e.k == "G" and set[e.w] and set[e.l] then
			ns.SendLater("LE", lg.id, e.id, "G", e.t, e.w, ns.Clean(e.wn, 48), e.l, ns.Clean(e.ln, 48), e.a, e.u, e.r or 0, e.s or 0, e.bo or 1, e.sc or "", e.rm or "")
		elseif e.k == "S" and set[e.f] and set[e.to] then
			ns.SendLater("LE", lg.id, e.id, "S", e.t, e.f, ns.Clean(e.fn, 48), e.to, ns.Clean(e.ton, 48), e.g, e.p)
		end
	end
	lg.lastSync = ns.Now()
end

-- Announce our digests to the group (debounced).
local helloPending = false
function L.ScheduleHello()
	if helloPending or not ns.GroupChannel() then
		return
	end
	helloPending = true
	C_Timer.After(3, function()
		helloPending = false
		for _, lg in ipairs(L.MyLeagues()) do
			ns.SendLater("LH", lg.id, L.Digest(lg), ns.Clean(lg.name, 24))
		end
	end)
end

local answered = {} -- [league..sender..digest] = true: send our data once per change

ns.Handle.LH = function(sender, f)
	local lid, digest = f[2], tonumber(f[3])
	local lg = ns.db.leagues[lid]
	local me = L.Me()
	if not lg or not lg.members[me] or lg.members[me].left then
		return
	end
	local mine = L.Digest(lg)
	lg.lastSync = ns.Now()
	if digest == mine then
		return
	end
	local key = lid .. sender .. mine
	if answered[key] then
		return
	end
	answered[key] = true
	L.SendLeague(lg)
end

ns.Handle.LM = function(sender, f)
	local lid, guid, name, t, left, j, stints = f[2], f[3], f[4], tonumber(f[5]), f[6] == "1", tonumber(f[7]), L.ParseStints(f[8])
	local lg = ns.db.leagues[lid]
	local me = L.Me()
	if not lg or not lg.members[me] or lg.members[me].left or not t or guid == "" then
		return
	end
	if guid == me then
		return -- only this client decides whether we are in the league
	end
	if L.SetMember(lg, guid, name, t, left, j, stints) then
		Changed()
	end
end

ns.Handle.LE = function(sender, f)
	local lid = f[2]
	local lg = ns.db.leagues[lid]
	local me = L.Me()
	if not lg or not lg.members[me] or lg.members[me].left then
		return
	end
	local e
	if f[4] == "G" then
		e = { id = f[3], k = "G", t = tonumber(f[5]), w = f[6], wn = f[7], l = f[8], ln = f[9], a = tonumber(f[10]), u = f[11], r = tonumber(f[12]), s = tonumber(f[13]),
			bo = tonumber(f[14]) or 1, sc = (f[15] and f[15]:match("^%d+%-%d+$")) and f[15] or nil,
			rm = f[16] == "1" and 1 or nil }
	elseif f[4] == "S" then
		e = { id = f[3], k = "S", t = tonumber(f[5]), f = f[6], fn = f[7], to = f[8], ton = f[9], g = tonumber(f[10]), p = tonumber(f[11]) }
	end
	if e then
		L.Add(e, "sync")
	end
end

ns.On("GROUP_ROSTER_UPDATE", function()
	L.ScheduleHello()
end)

ns.On("PLAYER_ENTERING_WORLD", function()
	L.ScheduleHello()
	L.SetName(L.Me(), ns.DisplayName("player"))
end)

-- ---------------------------------------------------------------------------
-- Settling up: both players confirm, then both clients record the same settlement.
-- ---------------------------------------------------------------------------
local pendingSettle

function L.RequestSettle(otherGUID)
	local me = L.Me()
	local unit = ns.UnitByGUID(otherGUID)
	if not unit then
		ns.Print("You can settle with a player when they are in your group.")
		return
	end
	local p = L.Pair(me, otherGUID)
	if p.points == 0 then
		ns.Print("You are already square.")
		return
	end
	local id = "S" .. tostring(ns.Now()) .. tostring(math.random(1000, 9999))
	pendingSettle = { id = id, guid = otherGUID, gold = 0, points = p.points }
	ns.Send("SR", id, me, 0, p.points)
	ns.Print(("Settle request sent to %s. They must confirm."):format(ns.DisplayName(unit)))
end

local function SettleText(gold, points, otherName)
	-- gold/points from the receiver's view: positive = the receiver owes `other`.
	local parts = {}
	if points > 0 then
		parts[#parts + 1] = ("you paid %s %s"):format(otherName, ns.T.Amount(points, "p"))
	elseif points < 0 then
		parts[#parts + 1] = ("%s paid you %s"):format(otherName, ns.T.Amount(-points, "p"))
	end
	return table.concat(parts, "\n")
end

local function RecordSettle(id, payer, payerName, payee, payeeName, gold, points)
	L.Add({ id = id, k = "S", t = ns.Now(), f = payer, fn = payerName, to = payee, ton = payeeName, g = gold, p = points }, "self")
end

ns.Handle.SR = function(sender, f)
	local id, from, gold, points = f[2], f[3], tonumber(f[4]), tonumber(f[5])
	local unit = ns.UnitByGUID(from)
	if not unit or not gold or not points or not (ns.NameMatchesUnit(sender, unit) or ns.UnitByName(sender) == unit) then
		return
	end
	gold = 0 -- points only
	local me = L.Me()
	local name = ns.DisplayName(unit)
	ns.Cards.Show({
		key = "settle" .. id,
		kind = "settle",
		title = "SETTLE UP",
		text = ("%s marks your balance as paid:"):format(name),
		big = SettleText(gold, points, name),
		note = "Confirm only if the points were really paid.",
		timeout = 90,
		buttons = {
			{ text = "CONFIRM", style = "green", fn = function()
				ns.Send("SA", id, me, gold, points)
				-- They are owed `gold` by me: I am the payer.
				RecordSettle(id, me, ns.DisplayName("player"), from, name, gold, points)
				ns.Print(("Settled with %s."):format(name))
			end },
			{ text = "DISPUTE", style = "danger", fn = function()
				ns.Send("SD", id)
			end },
		},
	})
end

ns.Handle.SA = function(sender, f)
	local id, from, gold, points = f[2], f[3], tonumber(f[4]), tonumber(f[5])
	local s = pendingSettle
	if not s or s.id ~= id or s.guid ~= from or s.gold ~= gold or s.points ~= points then
		return
	end
	pendingSettle = nil
	local unit = ns.UnitByGUID(from)
	local name = unit and ns.DisplayName(unit) or L.Name(from)
	RecordSettle(id, from, name, L.Me(), ns.DisplayName("player"), gold, points)
	ns.Print(("%s confirmed. You are square."):format(name))
end

ns.Handle.SD = function(sender, f)
	if pendingSettle and pendingSettle.id == f[2] then
		pendingSettle = nil
		ns.Print("|cffff5555Your settle request was disputed.|r")
	end
end
