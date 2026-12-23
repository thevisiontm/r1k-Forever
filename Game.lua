-- Rand1000 Game: challenges, wagers, best-of-X matches, turn timers, grouped and remote play.
--
-- GROUPED matches (most secure): rolls are real /roll results from the WoW server.
--   1. Only the server's roll message ("<Name> rolls N (1-M)", CHAT_MSG_SYSTEM) moves the game. Every group
--      member's client receives it, so each client checks both players' rolls itself. An addon message
--      (a "claim") never changes the game state.
--   2. A roll counts only if it is the right player's turn, the range is exactly 1-<current max>, and both
--      players are in the same group (so both clients see the same roll).
--   3. The FIRST valid roll of a turn counts. Rolling again cannot replace it: every roll is visible.
--   4. If an opponent's claim does not match what the server said, the player sees a tamper warning.
--   5. If the server message never arrives (for example in an instance, where chat can be secret), the game
--      waits. Unverified claims are accepted only when the player turns that on (/r1k trust).
--
-- REMOTE matches (no group needed): the server cannot show your roll to someone outside your group, so each roll
-- is made by both addons together with commit-reveal (see Hash.lua). Neither player can choose or redo a roll, and
-- a fake reveal is caught at once. It is still addon-made, not a WoW server roll: only grouped /roll is guaranteed
-- by the server. Messages go by whisper, whose sender name the server stamps. Both players must be online at the
-- same moment for a roll to complete; the addon retries on its own.
--
-- Both kinds: wager, best-of and turn timer are part of the handshake. Best of N = first to floor(N/2)+1 round
-- wins; the first roller alternates each round. Points are recorded once, when the match ends. If the player whose
-- turn it is does not roll in time, they lose the match. The match is saved and survives /reload and logout.

local _, ns = ...

ns.game = nil          -- the current match
ns.outgoing = nil      -- our challenge that waits for an answer
ns.incoming = nil      -- a challenge we received (for counter-offers)
ns.pendingName = nil   -- a friend we invited to the group; challenge them when they join

local VERIFY_TIMEOUT = 8
local INVITE_TIMEOUT = 60
local REMOTE_INVITE_TIMEOUT = 90
local MAX_WAGER = 10000000
local TIMER_GRACE = 30
local RESEND = 30      -- seconds between retries of a remote roll step
local HELLO = 120      -- seconds between remote "are you there" state messages
ns.TIMEOUTS = { 600, 3600, 86400, 604800 }
ns.DEFAULT_TIMEOUT = 86400

local function NewId()
	return "G" .. tostring(ns.Now()) .. tostring(math.random(1000, 9999))
end

local function Refresh()
	if ns.Refresh then
		ns.Refresh()
	end
end

local function Warn(text)
	ns.Print("|cffff4040" .. text .. "|r")
	if ns.game then
		ns.game.warnings[#ns.game.warnings + 1] = text
	end
	Refresh()
end

function ns.NormalizeWager(amount, unit)
	if unit ~= "p" then
		return 0, "f"
	end
	amount = math.floor(tonumber(amount) or 0)
	if amount <= 0 then
		return 0, "f"
	end
	if amount > MAX_WAGER then
		amount = MAX_WAGER
	end
	return amount, unit
end

function ns.NormalizeBestOf(n)
	n = math.floor(tonumber(n) or 1)
	if n < 1 then
		n = 1
	elseif n > 99 then
		n = 99
	end
	return n
end

function ns.NormalizeTimeout(t)
	t = tonumber(t)
	for _, v in ipairs(ns.TIMEOUTS) do
		if v == t then
			return t
		end
	end
	return ns.DEFAULT_TIMEOUT
end

function ns.Need(bestOf)
	return math.floor(bestOf / 2) + 1
end

function ns.TimeText(seconds)
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 86400 then
		local d = math.floor(seconds / 86400)
		local h = math.floor((seconds % 86400) / 3600)
		return h > 0 and ("%dd %dh"):format(d, h) or ("%dd"):format(d)
	elseif seconds >= 3600 then
		return ("%dh %02dm"):format(math.floor(seconds / 3600), math.floor((seconds % 3600) / 60))
	elseif seconds >= 60 then
		return ("%dm %02ds"):format(math.floor(seconds / 60), seconds % 60)
	end
	return ("%ds"):format(seconds)
end

function ns.TimerLabel(t)
	if t >= 86400 and t % 86400 == 0 then
		local d = math.floor(t / 86400)
		return d == 1 and "24 HR" or (d .. " DAYS")
	elseif t >= 3600 then
		return math.floor(t / 3600) .. " HR"
	end
	return math.floor(t / 60) .. " MIN"
end

local function WagerText(amount, unit)
	if unit == "f" or amount == 0 then
		return "a friendly match"
	end
	return ns.T.Amount(amount, unit)
end

local function MatchText(bestOf)
	return bestOf > 1 and ("best of %d"):format(bestOf) or "one round"
end

-- Who rolls first in a round: the challenger in odd rounds, the other player in even rounds.
local function FirstOfRound(g)
	local challengerTurn = (g.round % 2 == 1)
	if challengerTurn == g.challengerIsMe then
		return "me"
	end
	return "opp"
end

function ns.TimeLeft(g)
	if not g or g.practice or not g.timeout or g.state ~= "playing" then
		return nil
	end
	return g.turnStarted + g.timeout - ns.Now()
end

-- Can a roll be made right now? Grouped matches need the opponent in the group; remote and practice do not.
function ns.OpponentInGroup(g)
	return g and (g.practice or g.remote or ns.UnitByGUID(g.opp.guid) ~= nil)
end

-- Send to a challenge or match partner: by whisper for remote, to the group otherwise.
local function Reply(remoteName, ...)
	if remoteName then
		return ns.Whisper(remoteName, ...)
	end
	return ns.Send(...)
end

local function ToOpp(g, ...)
	return Reply(g.remote and g.opp.invite or nil, ...)
end

local function SenderIsUnit(sender, unit)
	return unit and (ns.NameMatchesUnit(sender, unit) or ns.UnitByName(sender) == unit)
end

local function SameName(a, b)
	return a and b and ns.NameMatchesList(a, { b })
end

-- Did this message come from our match opponent?
local function FromOpp(g, sender, channel)
	local ok
	if g.remote then
		ok = channel == "WHISPER" and SameName(sender, g.opp.invite)
	else
		ok = SenderIsUnit(sender, g.opp.unit)
	end
	if ok then
		g.lastHeard = ns.Now()
		if g.oppOffline then
			g.oppOffline = false
			Refresh()
		end
	end
	return ok
end

-- A GUID someone claims in a whisper: it must be a player GUID, and if this client knows that GUID's name, the name
-- must be the whisper's sender (the server sets the sender, so it cannot be faked).
local function PlausibleGUID(guid, sender)
	if type(guid) ~= "string" or not guid:match("^Player%-") then
		return false
	end
	if GetPlayerInfoByGUID then
		local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, guid)
		name = ok and ns.SafeString(name) or nil
		if name and name ~= "" and not SameName(sender, name) and ns.FirstToken(sender) ~= ns.FirstToken(name) then
			return false
		end
	end
	return true
end

local function RemoteDisplay(sender, guid)
	if GetPlayerInfoByGUID and guid then
		local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, guid)
		name = ok and ns.SafeString(name) or nil
		if name and name ~= "" then
			return name
		end
	end
	return sender
end

local function OutName(o)
	if o.remote then
		return o.display or o.remote
	end
	return ns.DisplayName(o.unit)
end
ns.OutName = OutName

-- Finished remote matches are kept for a while to answer the opponent's late messages.
local function Archive(g)
	if not g or not g.remote then
		return
	end
	ns.db.closed = ns.db.closed or {}
	ns.db.closed[g.id] = g
	local list = {}
	for id, c in pairs(ns.db.closed) do
		list[#list + 1] = { id = id, t = c.endedAt or c.turnStarted or 0 }
	end
	table.sort(list, function(a, b) return a.t > b.t end)
	for i = 11, #list do
		ns.db.closed[list[i].id] = nil
	end
end

local function FindGame(id)
	if ns.game and ns.game.id == id then
		return ns.game
	end
	return ns.db and ns.db.closed and ns.db.closed[id]
end

-- ---------------------------------------------------------------------------
-- Starting a match
-- ---------------------------------------------------------------------------
local function NewMatch(id, opp, o)
	local g = {
		id = id,
		practice = o.practice,
		remote = o.remote and true or nil,
		state = "playing",
		startMax = o.startMax,
		max = o.startMax,
		wager = o.amount,
		unit = o.wunit,
		bestOf = o.bestOf,
		need = ns.Need(o.bestOf),
		timeout = o.timeout,
		challengerIsMe = o.challengerIsMe,
		tableTag = o.tableTag,  -- set when the group's table (Table.lua) made this match
		round = 1,
		score = { me = 0, opp = 0 },
		turnStarted = ns.Now(),
		opp = opp,
		myNames = ns.UnitNames("player"),
		history = {},      -- rolls of the current round: { who, value, max, verified }
		rounds = {},       -- finished rounds: { winner, rolls }
		totalRolls = 0,
		claims = {},       -- grouped: ["round:seq"] = value claimed by the opponent's addon
		reveals = {},      -- remote: ["round:seq"] = { secret, t } for our own rolls, to answer late requests
		warnings = {},
		secretSeen = false,
	}
	g.turn = FirstOfRound(g)
	return g
end

local function Announce(g)
	if ns.OnLiveBegin then
		ns.OnLiveBegin(g)
	end
	if ns.ShowFrame then
		ns.ShowFrame("play")
	end
	if ns.OnGameStart then
		ns.OnGameStart(g)
	end
	ns.T.PlaySound("READY_CHECK")
	Refresh()
end

local function GroupOpp(unit, guid)
	local opp = { guid = guid, unit = unit, names = ns.UnitNames(unit), display = ns.DisplayName(unit) }
	local ok, full = pcall(GetUnitName, unit, true)
	opp.invite = ns.SafeString(ok and full or nil) or opp.display
	return opp
end

local function RemoteOpp(sender, guid)
	local display = RemoteDisplay(sender, guid)
	return { guid = guid, unit = ns.UnitByGUID(guid), names = { sender, display }, display = display, invite = sender }
end

local function BeginGame(id, opp, o)
	ns.outgoing = nil
	ns.incoming = nil
	local g = NewMatch(id, opp, o)
	ns.game = g
	ns.db.game = g -- saved, so the match survives /reload and logout
	ns.Ledger.SetName(opp.guid, opp.display)
	ns.Ledger.SetName(ns.Ledger.Me(), ns.DisplayName("player"))
	ns.Print(("%s on against %s: Rand %d, %s, for %s. Turn timer %s. %s"):format(
		g.remote and "Remote match" or "Match", opp.display, o.startMax, MatchText(o.bestOf),
		WagerText(o.amount, o.wunit), ns.TimerLabel(o.timeout):lower(),
		g.turn == "me" and "You roll first." or "They roll first."))
	if g.remote then
		ns.Print("Remote rolls are made by both addons together. Only grouped /roll is checked by the WoW server.")
	end
	Announce(g)
end

-- Practice: play against a Training Dummy. Your rolls are real (/roll, checked against the server's roll message),
-- so this tests the whole roll path. The dummy's rolls are simulated here. Practice is never recorded or saved.
local DUMMY = "Training Dummy"

function ns.StartPractice(startMax, amount, wunit, bestOf)
	if ns.game and ns.game.state == "playing" then
		ns.Print("Finish or forfeit the current match first.")
		return
	end
	startMax = math.floor(tonumber(startMax) or ns.db.startMax or 1000)
	if startMax < 2 or startMax > 1000000 then
		startMax = 1000
	end
	amount, wunit = ns.NormalizeWager(amount, wunit)
	ns.outgoing = nil
	Archive(ns.game)
	ns.db.game = nil -- a finished saved match is replaced; practice itself is never saved
	ns.game = NewMatch("P" .. tostring(ns.Now()), { guid = "PRACTICE", names = { DUMMY }, display = DUMMY, invite = DUMMY }, {
		practice = true, startMax = startMax, amount = amount, wunit = wunit,
		bestOf = ns.NormalizeBestOf(bestOf), timeout = nil, challengerIsMe = true,
	})
	ns.Print(("Practice against the %s: Rand %d, %s. Your rolls are real; the dummy's are simulated. Not recorded."):format(
		DUMMY, startMax, MatchText(ns.game.bestOf)))
	Announce(ns.game)
end

local function DummyTurn(g)
	C_Timer.After(1.6, function()
		if ns.game ~= g or g.state ~= "playing" or g.turn ~= "opp" then
			return
		end
		ns.ApplyRoll(g, "opp", math.random(1, g.max), g.max, true)
	end)
end

-- Tell the opponent our view of the match. A view that says "I lost" is a concession; that is how forfeits and
-- timeouts reach a remote opponent who was offline when they happened.
local function SendMatchState(g, isReply)
	if not g or g.practice then
		return
	end
	if not g.remote and not ns.UnitByGUID(g.opp.guid) then
		return
	end
	ToOpp(g, "MS", g.id, g.state, g.loser or "", g.round, g.score.me, g.score.opp, isReply and "1" or "")
end

-- loser: "me", "opp", or nil for a void match (no record).
local function EndGame(loser, reason)
	local g = ns.game
	if not g or g.state ~= "playing" then
		return
	end
	g.state = "over"
	g.loser = loser
	g.reason = reason
	g.endedAt = ns.Now()
	g.myRoll, g.theirRoll = nil, nil
	if g.practice then
		g.reason = (reason or "") .. "  Practice, not recorded."
		ns.Print(("Practice over: %s %s"):format(loser == "me" and "you lose." or "you win!", reason or ""))
	elseif loser then
		ns.Ledger.RecordGame(g)
		ns.Print(("%s %s"):format(loser == "me" and "You lose the match." or "You win the match!", reason or ""))
	else
		ns.Print("Match void. " .. (reason or ""))
	end
	if g.remote then
		SendMatchState(g)
	end
	if ns.OnLiveEnd then
		ns.OnLiveEnd(g)
	end
	if ns.OnGameOver then
		ns.OnGameOver(g)
	end
	Refresh()
end
ns.EndGame = EndGame

-- A round ended: `loser` rolled a 1. `t` is when (server time).
local function EndRound(g, loser, reason, t)
	local winner = (loser == "me") and "opp" or "me"
	g.score[winner] = g.score[winner] + 1
	g.rounds[#g.rounds + 1] = { winner = winner, rolls = #g.history }
	if g.score[winner] >= g.need then
		local score = ("%d-%d"):format(g.score[winner], g.score[loser])
		if g.bestOf > 1 then
			reason = reason .. ((" Match %s."):format(score))
		end
		EndGame(loser, reason)
		return
	end
	g.round = g.round + 1
	g.lastHistory = g.history
	g.history = {}
	g.claims = {}
	g.max = g.startMax
	g.turn = FirstOfRound(g)
	g.turnStarted = t or ns.Now()
	ns.Print(("Round %d to %s. Score: you %d - %d %s."):format(g.round - 1, winner == "me" and "you" or g.opp.display,
		g.score.me, g.score.opp, g.opp.display))
	if ns.OnRoundOver then
		ns.OnRoundOver(g, winner)
	end
	if g.practice and g.turn == "opp" then
		DummyTurn(g)
	end
	Refresh()
end

-- ---------------------------------------------------------------------------
-- Challenging
-- ---------------------------------------------------------------------------
-- o = { startMax, amount, wunit, bestOf, timeout }
local function ReadOptions(o)
	o = o or {}
	local startMax = math.floor(tonumber(o.startMax) or ns.db.startMax or 1000)
	local amount, wunit = ns.NormalizeWager(o.amount, o.wunit)
	return {
		startMax = startMax,
		amount = amount,
		wunit = wunit,
		bestOf = ns.NormalizeBestOf(o.bestOf or ns.db.bestOf),
		timeout = ns.NormalizeTimeout(o.timeout or ns.db.timeout),
		tableTag = o.tableTag,
	}
end

local function CanStart(o)
	if o.startMax < 2 or o.startMax > 1000000 then
		ns.Print("The start number must be between 2 and 1,000,000.")
		return false
	end
	if ns.game and ns.game.state == "playing" then
		ns.Print("Finish or forfeit the current match first.")
		return false
	end
	if ns.outgoing then
		ns.Print("You already have a challenge waiting for an answer.")
		return false
	end
	return true
end

local function ExpireOutgoing(id, seconds)
	C_Timer.After(seconds, function()
		if ns.outgoing and ns.outgoing.id == id then
			ns.outgoing = nil
			ns.Print("No answer to your challenge.")
			Refresh()
		end
	end)
end

function ns.Challenge(unit, opts)
	local o = ReadOptions(opts)
	if not CanStart(o) then
		return
	end
	if not unit or not UnitExists(unit) or UnitIsUnit(unit, "player") or not UnitIsPlayer(unit) then
		ns.Print("Target a player in your group, or challenge a friend by name.")
		return
	end
	if not (UnitInParty(unit) or UnitInRaid(unit)) then
		ns.Print("That player must be in your group first, or use REMOTE to play without a group.")
		return
	end
	local guid, myGUID = ns.UnitGUIDSafe(unit), ns.UnitGUIDSafe("player")
	if not guid or not myGUID then
		ns.Print("Cannot read player IDs here (instance or combat?). Try again outside.")
		return
	end
	ns.db.startMax, ns.db.bestOf, ns.db.timeout = o.startMax, o.bestOf, o.timeout
	local id = NewId()
	o.id, o.unit, o.guid, o.sent = id, unit, guid, GetTime()
	ns.outgoing = o
	ns.Send("INV", ns.PROTOCOL, id, o.startMax, guid, myGUID, o.amount, o.wunit, o.bestOf, o.timeout, o.tableTag or "")
	ns.Print(("Challenge sent to %s: Rand %d, %s, for %s."):format(ns.DisplayName(unit), o.startMax, MatchText(o.bestOf),
		WagerText(o.amount, o.wunit)))
	ExpireOutgoing(id, INVITE_TIMEOUT)
	Refresh()
end

-- Challenge a player by name without grouping. Rolls are made by both addons (commit-reveal), not by /roll.
function ns.ChallengeRemote(name, opts)
	name = ns.Clean(name, 64):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then
		ns.Print("Type the name of the player to challenge.")
		return
	end
	if ns.NameMatchesUnit(name, "player") then
		ns.Print("You cannot challenge yourself.")
		return
	end
	local o = ReadOptions(opts)
	if not CanStart(o) then
		return
	end
	local myGUID = ns.UnitGUIDSafe("player")
	if not myGUID then
		ns.Print("Cannot read your player ID here. Try again outside.")
		return
	end
	ns.db.startMax, ns.db.bestOf, ns.db.timeout = o.startMax, o.bestOf, o.timeout
	local id = NewId()
	o.id, o.remote, o.display, o.sent = id, name, name, GetTime()
	ns.outgoing = o
	ns.Whisper(name, "RINV", ns.PROTOCOL, id, o.startMax, myGUID, o.amount, o.wunit, o.bestOf, o.timeout)
	ns.Print(("Remote challenge sent to %s: Rand %d, %s, for %s."):format(name, o.startMax, MatchText(o.bestOf),
		WagerText(o.amount, o.wunit)))
	ExpireOutgoing(id, REMOTE_INVITE_TIMEOUT)
	Refresh()
end

function ns.CancelChallenge()
	local o = ns.outgoing
	if o then
		Reply(o.remote, "CAN", o.id)
		ns.outgoing = nil
		Refresh()
	end
end

local function Options(g)
	return { startMax = g.startMax, amount = g.wager, wunit = g.unit, bestOf = g.bestOf, timeout = g.timeout }
end

function ns.Rematch()
	local g = ns.game
	if not g then
		return
	end
	if g.practice then
		ns.game = nil
		ns.StartPractice(g.startMax, g.wager, g.unit, g.bestOf)
		return
	end
	if g.remote then
		Archive(g)
		ns.game = nil
		ns.db.game = nil
		ns.ChallengeRemote(g.opp.invite, Options(g))
		return
	end
	local unit = ns.UnitByGUID(g.opp.guid)
	if not unit then
		ns.Print("Your opponent is no longer in your group.")
		return
	end
	ns.game = nil
	ns.db.game = nil
	ns.Challenge(unit, Options(g))
end

function ns.CloseGame()
	if ns.game and ns.game.state ~= "playing" then
		Archive(ns.game)
		ns.game = nil
		ns.db.game = nil
		Refresh()
	end
end

local function InviteToGroup(name)
	local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
	return invite and pcall(invite, name)
end

-- Invite the current opponent back to the group (they left a grouped match).
function ns.InviteOpponent()
	local g = ns.game
	if g and not g.practice and g.opp.invite then
		if InviteToGroup(g.opp.invite) then
			ns.Print(("Group invite sent to %s."):format(g.opp.display))
		else
			ns.Print("Could not send a group invite. Invite them by hand.")
		end
	end
end

-- Invite a friend by name to the group; the challenge is sent when they join.
function ns.InviteByName(name, opts)
	name = ns.Clean(name, 64):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then
		return
	end
	local unit = ns.UnitByName(name)
	if unit then
		ns.Challenge(unit, opts)
		return
	end
	ns.pendingName = { name = name, opts = opts }
	if InviteToGroup(name) then
		ns.Print(("Group invite sent to %s. The challenge goes out when they join."):format(name))
		return
	end
	ns.Print("Could not send a group invite. Invite them by hand; the challenge goes out when they join.")
end

-- The server said a whisper could not be delivered: that player is offline.
function ns.OnWhisperFailed(name)
	local o = ns.outgoing
	if o and o.remote and SameName(name, o.remote) then
		ns.outgoing = nil
		ns.Print(("%s is not online (or the name is wrong). Remote challenges need both players online."):format(o.remote))
		Refresh()
		return
	end
	local g = ns.game
	if g and g.remote and SameName(name, g.opp.invite) and not g.oppOffline then
		g.oppOffline = true
		Refresh()
	end
end

-- ---------------------------------------------------------------------------
-- Answering a challenge
-- ---------------------------------------------------------------------------
local function OptionsFromData(d, amount, wunit)
	return {
		startMax = d.startMax, amount = amount or d.amount, wunit = wunit or d.wunit,
		bestOf = d.bestOf, timeout = d.timeout, challengerIsMe = false, remote = d.remote, tableTag = d.tableTag,
	}
end

function ns.AcceptInvite(data)
	if not data then
		return
	end
	if ns.game and ns.game.state == "playing" then
		ns.Print("Finish or forfeit the current match first.")
		return
	end
	local myGUID = ns.UnitGUIDSafe("player") or ""
	if data.remote then
		ns.Whisper(data.remote, "ACC", data.id, myGUID, data.amount, data.wunit, data.bestOf, data.timeout)
		Archive(ns.game)
		BeginGame(data.id, RemoteOpp(data.remote, data.guid), OptionsFromData(data))
		return
	end
	local unit = ns.UnitByGUID(data.guid)
	if not unit then
		ns.Print("That player is no longer in your group.")
		return
	end
	ns.Send("ACC", data.id, myGUID, data.amount, data.wunit, data.bestOf, data.timeout)
	Archive(ns.game)
	BeginGame(data.id, GroupOpp(unit, data.guid), OptionsFromData(data))
end

function ns.CounterInvite(data, newAmount)
	local amount, wunit = ns.NormalizeWager(newAmount, data.wunit)
	if amount == data.amount then
		ns.AcceptInvite(data)
		return
	end
	data.counter = amount
	data.counterUnit = wunit
	ns.incoming = data
	Reply(data.remote, "CTR", data.id, ns.UnitGUIDSafe("player") or "", amount, wunit)
	ns.Print(("Counter-offer sent: %s."):format(WagerText(amount, wunit)))
	Refresh()
end

function ns.DeclineInvite(data)
	if data then
		Reply(data.remote, "DEC", data.id)
		if ns.incoming and ns.incoming.id == data.id then
			ns.incoming = nil
		end
	end
end

-- ---------------------------------------------------------------------------
-- Rolling
-- ---------------------------------------------------------------------------
-- Remote roll, step 1: lock in a secret by sending only its hash. Pressing ROLL again re-sends the same lock.
local function RemoteRoll(g)
	local seq = #g.history + 1
	local m = g.myRoll
	if not (m and m.round == g.round and m.seq == seq) then
		local secret = ns.RandomSecret()
		m = { round = g.round, seq = seq, max = g.max, secret = secret, commit = ns.Commit(secret) }
		g.myRoll = m
	end
	m.lastSent = ns.Now()
	ns.Whisper(g.opp.invite, "RC", g.id, m.round, m.seq, m.max, m.commit)
	Refresh()
end

function ns.RollNow()
	local g = ns.game
	if not g or g.state ~= "playing" then
		return
	end
	if g.turn ~= "me" then
		ns.Print("It is not your turn.")
		return
	end
	if g.remote then
		RemoteRoll(g)
		return
	end
	if not ns.OpponentInGroup(g) then
		ns.Print(("%s must be in your group for the roll to count."):format(g.opp.display))
		return
	end
	if g.rolling then
		return
	end
	g.rolling = true
	C_Timer.After(3, function()
		if ns.game == g and g.rolling then
			g.rolling = false
			Refresh()
		end
	end)
	local ok = RandomRoll and pcall(RandomRoll, 1, g.max)
	if not ok then
		g.rolling = false
		ns.Print(("Could not roll from the addon. Type /rand %d"):format(g.max))
	end
	Refresh()
end

function ns.Forfeit()
	local g = ns.game
	if not g or g.state ~= "playing" then
		return
	end
	if not g.practice then
		ToOpp(g, "QUIT", g.id)
	end
	EndGame("me", "You forfeited.")
end

-- Who a roll message belongs to: "me", "opp" or nil.
local function WhoRolled(g, name)
	if ns.NameMatchesUnit(name, "player") or ns.NameMatchesList(name, g.myNames) then
		return "me"
	end
	if (g.opp.unit and ns.NameMatchesUnit(name, g.opp.unit)) or ns.NameMatchesList(name, g.opp.names) then
		return "opp"
	end
	-- First-name fallback, only when the two players' first names differ.
	local first = ns.FirstToken(name)
	local mine = ns.FirstToken(g.myNames[1])
	local theirs = ns.FirstToken(g.opp.names[1])
	if first and mine ~= theirs then
		if first == mine then
			return "me"
		end
		if first == theirs then
			return "opp"
		end
	end
	return nil
end

-- t: server time of the roll. Remote matches pass the time both players agreed on, so both turn timers match.
local function ApplyRoll(g, who, value, high, verified, t)
	g.rolling = false
	local entry = { who = who, value = value, max = high, verified = verified }
	g.history[#g.history + 1] = entry
	g.totalRolls = (g.totalRolls or 0) + 1
	local seq = #g.history

	if g.practice then
		-- no messages in practice
	elseif g.remote then
		ns.Print(("%s rolled %s (1-%s), made by both addons."):format(who == "me" and "You" or g.opp.display,
			ns.T.Num(value), ns.T.Num(high)))
	elseif who == "me" then
		ns.Send("ROLL", g.id, g.round, seq, value, high)
	else
		local claim = g.claims[g.round .. ":" .. seq]
		if claim and claim ~= value then
			Warn(("%s's addon claimed %d but the server says %d. Possible tampering."):format(g.opp.display, claim, value))
		end
	end

	if value ~= 1 then
		g.max = value
		g.turn = (who == "me") and "opp" or "me"
		g.turnStarted = t or ns.Now()
	end
	if ns.OnRoll then
		ns.OnRoll(g, entry) -- the UI animates the roll
	end
	if value == 1 then
		local pct = 100 / math.max(1, high)
		local odds = pct >= 10 and ("%.0f"):format(pct) or ("%.2f"):format(pct)
		if who == "me" then
			EndRound(g, "me", ("You rolled a 1 out of %s, a %s%% chance."):format(ns.T.Num(high), odds), t)
		else
			EndRound(g, "opp", ("%s rolled a 1 out of %s, a %s%% chance."):format(g.opp.display, ns.T.Num(high), odds), t)
		end
		return
	end
	if g.turn == "me" then
		ns.T.PlaySound("READY_CHECK")
	elseif g.practice then
		DummyTurn(g)
	end
	Refresh()
end
ns.ApplyRoll = ApplyRoll

ns.On("CHAT_MSG_SYSTEM", function(message)
	local g = ns.game
	if not g or g.state ~= "playing" then
		return
	end
	if ns.IsSecret(message) then
		if not g.secretSeen and not g.remote then
			g.secretSeen = true
			Warn("Roll messages are hidden here (instance or combat). Rolls cannot be checked until you leave.")
		end
		return
	end
	local name, value, low, high = ns.ParseRoll(message)
	if not name or low ~= 1 then
		return
	end
	local who = WhoRolled(g, name)
	if not who or (g.practice and who == "opp") then
		return
	end
	if g.remote then
		if who == "me" and g.turn == "me" then
			ns.Print("This is a remote match: /roll does not count here. Press ROLL in the Rand1000 window.")
		end
		return
	end
	local label = who == "me" and "You" or g.opp.display
	if who ~= g.turn then
		local last = g.history[#g.history]
		if high == g.max or (last and high == last.max) then
			Warn(("%s rolled out of turn (%d, 1-%d). Ignored."):format(label, value, high))
		end
		return
	end
	if high ~= g.max then
		Warn(("%s rolled 1-%d but the roll had to be 1-%d. Ignored."):format(label, high, g.max))
		return
	end
	if not ns.OpponentInGroup(g) then
		Warn(("That roll does not count: %s is not in your group."):format(g.opp.display))
		return
	end
	ApplyRoll(g, who, value, high, true)
end)

-- ---------------------------------------------------------------------------
-- Turn timer, remote retries, saved matches and regrouping
-- ---------------------------------------------------------------------------
local function CheckTimeout()
	local g = ns.game
	local left = ns.TimeLeft(g)
	if not left or left > -TIMER_GRACE then
		return
	end
	if g.turn == "me" then
		EndGame("me", ("You did not roll within %s."):format(ns.TimerLabel(g.timeout):lower()))
	else
		EndGame("opp", ("%s did not roll within %s."):format(g.opp.display, ns.TimerLabel(g.timeout):lower()))
	end
end
ns.CheckTimeout = CheckTimeout

-- Remote: re-send any unfinished roll step, and now and then tell the opponent where we are.
local function RemoteTick(force)
	local g = ns.game
	if not g or not g.remote then
		return
	end
	local now = ns.Now()
	if g.state == "playing" then
		local seq = #g.history + 1
		local m = g.myRoll
		if m and m.round == g.round and m.seq == seq and (force or now - (m.lastSent or 0) >= RESEND) then
			m.lastSent = now
			ns.Whisper(g.opp.invite, "RC", g.id, m.round, m.seq, m.max, m.commit)
		end
		local tr = g.theirRoll
		if tr and tr.round == g.round and tr.seq == seq and (force or now - (tr.lastSent or 0) >= RESEND) then
			tr.lastSent = now
			ns.Whisper(g.opp.invite, "RS", g.id, tr.round, tr.seq, tr.seed)
		end
	end
	if (g.state == "playing" or not g.synced)
		and (force or (now - (g.lastHello or 0) >= HELLO and now - (g.lastHeard or 0) >= HELLO)) then
		g.lastHello = now
		SendMatchState(g)
	end
end
ns.RemoteTick = RemoteTick

ns.On("PLAYER_LOGIN", function()
	local g = ns.db and ns.db.game
	if type(g) == "table" and g.id and not g.practice and g.state ~= "playing" then
		-- A finished match is not brought back: it is already in the history.
		Archive(g)
		ns.db.game = nil
	elseif type(g) == "table" and g.id and not g.practice then
		g.rolling = false
		g.warnings = g.warnings or {}
		g.claims = g.claims or {}
		g.reveals = g.reveals or {}
		g.opp.unit = ns.UnitByGUID(g.opp.guid)
		ns.game = g
		if g.state == "playing" then
			ns.Print(("%s against %s resumed: round %d, you %d - %d."):format(g.remote and "Remote match" or "Match",
				g.opp.display, g.round, g.score.me, g.score.opp))
		end
	end
	C_Timer.NewTicker(10, function()
		CheckTimeout()
		RemoteTick(false)
		if ns.game and ns.game.state == "playing" and ns.RefreshTimer then
			ns.RefreshTimer()
		end
	end)
	C_Timer.After(5, CheckTimeout)
	C_Timer.After(8, function()
		RemoteTick(true)
	end)
end)

ns.On("GROUP_ROSTER_UPDATE", function()
	if ns.pendingName then
		local unit = ns.UnitByName(ns.pendingName.name)
		if unit then
			local p = ns.pendingName
			ns.pendingName = nil
			C_Timer.After(2, function()
				ns.Challenge(ns.UnitByName(p.name) or unit, p.opts)
			end)
		end
	end
	local g = ns.game
	if g and not g.practice then
		local unit = ns.UnitByGUID(g.opp.guid)
		local was = g.opp.unit
		g.opp.unit = unit
		if unit and not g.remote then
			g.opp.names = ns.UnitNames(unit)
			if not was then
				C_Timer.After(2, function()
					SendMatchState(g)
				end)
			end
		end
	end
	Refresh()
end)

-- ---------------------------------------------------------------------------
-- Addon messages: challenges
-- ---------------------------------------------------------------------------
local H = ns.Handle

local function ShowInviteCard(data, name)
	local buttons = {
		{ text = "ACCEPT", style = "gold", fn = function() ns.AcceptInvite(data) end },
	}
	if data.wunit ~= "f" then
		buttons[#buttons + 1] = { text = "COUNTER", style = "ghost", fn = function(value) ns.CounterInvite(data, value) end }
	end
	buttons[#buttons + 1] = { text = "DECLINE", style = "danger", fn = function() ns.DeclineInvite(data) end }

	local stakes = (data.wunit == "f") and "FRIENDLY" or ("WAGER  " .. ns.T.Amount(data.amount, data.wunit))
	local note
	if data.remote then
		note = "REMOTE MATCH: no group needed. Rolls are made by both addons together and cannot be changed by "
			.. "either player, but only grouped /roll is checked by the WoW server."
	elseif data.bestOf > 1 then
		note = ("First to %d round wins takes the match. Points are paid when the match ends."):format(ns.Need(data.bestOf))
	else
		note = "If you do not roll in time, you lose."
	end
	ns.Cards.Show({
		key = "inv" .. data.id,
		kind = "challenge",
		title = data.remote and "REMOTE CHALLENGE" or "CHALLENGE",
		text = ("%s challenges you to"):format(name),
		big = ("RAND %s"):format(ns.T.Num(data.startMax)),
		pill = ("%s  ·  %s  ·  %s TURNS"):format(stakes, data.bestOf > 1 and ("BEST OF " .. data.bestOf) or "1 ROUND",
			ns.TimerLabel(data.timeout)),
		note = note,
		input = (data.wunit ~= "f") and { default = tostring(data.amount), label = "Counter with" } or nil,
		timeout = data.remote and REMOTE_INVITE_TIMEOUT or INVITE_TIMEOUT,
		onTimeout = function() ns.DeclineInvite(data) end,
		buttons = buttons,
	})
end

local function ReadTerms(f, first, data)
	local amount, wunit = ns.NormalizeWager(f[first], f[first + 1])
	data.amount, data.wunit = amount, wunit
	data.bestOf = ns.NormalizeBestOf(f[first + 2])
	data.timeout = ns.NormalizeTimeout(f[first + 3])
	return data
end

-- INV protocol id startMax targetGUID senderGUID amount unit bestOf timeout tableTag   (to the group)
H.INV = function(sender, f)
	local protocol, id, startMax, targetGUID, senderGUID = tonumber(f[2]), f[3], tonumber(f[4]), f[5], f[6]
	if targetGUID ~= ns.UnitGUIDSafe("player") then
		return
	end
	local unit = ns.UnitByGUID(senderGUID)
	if not SenderIsUnit(sender, unit) then
		return -- the GUID in the message must belong to the player who sent it
	end
	local name = ns.DisplayName(unit)
	if protocol ~= ns.PROTOCOL then
		ns.Print(("%s uses a different Rand1000 version. Both players need the same version."):format(name))
		ns.Send("BUSY", id, "version")
		return
	end
	if not startMax or startMax < 2 then
		return
	end
	if ns.game and ns.game.state == "playing" then
		ns.Send("BUSY", id, "ingame")
		return
	end
	local data = ReadTerms(f, 7, { id = id, guid = senderGUID, startMax = startMax })
	data.tableTag = (f[11] and f[11] ~= "") and f[11] or nil
	ns.incoming = data
	if ns.TableAutoAccept and ns.TableAutoAccept(data, unit) then
		ns.AcceptInvite(data) -- our turn at the group's table: we joined the line on these terms
		return
	end
	ShowInviteCard(data, name)
end

-- RINV protocol id startMax senderGUID amount unit bestOf timeout   (by whisper, no group)
H.RINV = function(sender, f, channel)
	if channel ~= "WHISPER" then
		return
	end
	local protocol, id, startMax, senderGUID = tonumber(f[2]), f[3], tonumber(f[4]), f[5]
	if protocol ~= ns.PROTOCOL then
		ns.Print(("%s sent a remote challenge from a different Rand1000 version. Both players need the same version."):format(sender))
		ns.Whisper(sender, "BUSY", id, "version")
		return
	end
	if not id or not startMax or startMax < 2 or startMax > 1000000 then
		return
	end
	if not PlausibleGUID(senderGUID, sender) then
		ns.Print(("Ignored a remote challenge from %s: their player ID does not match their name."):format(sender))
		return
	end
	if (ns.game and ns.game.state == "playing") or (ns.incoming and ns.incoming.remote) then
		ns.Whisper(sender, "BUSY", id, "ingame")
		return
	end
	local data = ReadTerms(f, 6, { id = id, guid = senderGUID, startMax = startMax, remote = sender })
	ns.incoming = data
	ShowInviteCard(data, RemoteDisplay(sender, senderGUID))
	ns.T.PlaySound("READY_CHECK")
end

-- Is this answer from the player we challenged? Group: the GUID must be theirs. Remote: it must be a whisper (only
-- the player we whispered knows the challenge id), and the GUID must fit the sender.
local function FromChallenged(out, sender, channel, guid)
	if out.remote then
		return channel == "WHISPER" and PlausibleGUID(guid, sender) and (not out.guid or out.guid == guid)
	end
	return out.guid == guid and SenderIsUnit(sender, ns.UnitByGUID(guid))
end

local function StartFromOutgoing(out, sender)
	out.challengerIsMe = true
	if out.remote then
		Archive(ns.game)
		BeginGame(out.id, RemoteOpp(sender, out.guid), out)
		return
	end
	local unit = ns.UnitByGUID(out.guid)
	if unit then
		Archive(ns.game)
		BeginGame(out.id, GroupOpp(unit, out.guid), out)
	end
end

-- ACC id senderGUID amount unit bestOf timeout
H.ACC = function(sender, f, channel)
	local id, senderGUID, amount, wunit, bestOf, timeout = f[2], f[3], tonumber(f[4]), f[5], tonumber(f[6]), tonumber(f[7])
	local out = ns.outgoing
	if not out or out.id ~= id or not FromChallenged(out, sender, channel, senderGUID) then
		return
	end
	if amount ~= out.amount or wunit ~= out.wunit or bestOf ~= out.bestOf or timeout ~= out.timeout then
		ns.Print("The accepted terms did not match. No match started.")
		Reply(out.remote and sender or nil, "DEC", id)
		ns.outgoing = nil
		Refresh()
		return
	end
	out.guid = senderGUID
	StartFromOutgoing(out, sender)
end

-- Counter-offer from the player we challenged.
H.CTR = function(sender, f, channel)
	local id, senderGUID = f[2], f[3]
	local out = ns.outgoing
	if not out or out.id ~= id or not FromChallenged(out, sender, channel, senderGUID) then
		return
	end
	local amount, wunit = ns.NormalizeWager(f[4], f[5])
	if wunit ~= out.wunit then
		return
	end
	out.guid = senderGUID
	local name = out.remote and RemoteDisplay(sender, senderGUID) or ns.DisplayName(ns.UnitByGUID(senderGUID))
	local replyTo = out.remote and sender or nil
	out.sent = GetTime()
	ns.Cards.Show({
		key = "ctr" .. id,
		kind = "challenge",
		title = "COUNTER-OFFER",
		text = ("%s wants to play for"):format(name),
		big = ns.T.Amount(amount, wunit, false, 16),
		pill = ("YOUR OFFER  " .. ns.T.Amount(out.amount, out.wunit)),
		timeout = INVITE_TIMEOUT,
		onTimeout = function()
			Reply(replyTo, "DEC", id)
			ns.outgoing = nil
			Refresh()
		end,
		buttons = {
			{ text = "ACCEPT", style = "gold", fn = function()
				if not ns.outgoing or ns.outgoing.id ~= id then
					return
				end
				Reply(replyTo, "AGR", id, ns.UnitGUIDSafe("player") or "", amount, wunit)
				out.amount, out.wunit = amount, wunit
				StartFromOutgoing(out, sender)
			end },
			{ text = "DECLINE", style = "danger", fn = function()
				Reply(replyTo, "DEC", id)
				ns.outgoing = nil
				Refresh()
			end },
		},
	})
end

-- The challenger agreed to our counter-offer.
H.AGR = function(sender, f, channel)
	local id, senderGUID, amount, wunit = f[2], f[3], tonumber(f[4]), f[5]
	local inc = ns.incoming
	if not inc or inc.id ~= id or inc.guid ~= senderGUID or inc.counter ~= amount or inc.counterUnit ~= wunit then
		return
	end
	if inc.remote then
		if channel ~= "WHISPER" or not SameName(sender, inc.remote) then
			return
		end
		Archive(ns.game)
		BeginGame(id, RemoteOpp(inc.remote, senderGUID), OptionsFromData(inc, amount, wunit))
		return
	end
	local unit = ns.UnitByGUID(senderGUID)
	if unit then
		Archive(ns.game)
		BeginGame(id, GroupOpp(unit, senderGUID), OptionsFromData(inc, amount, wunit))
	end
end

H.DEC = function(sender, f)
	local id = f[2]
	if ns.outgoing and ns.outgoing.id == id then
		ns.Print(("%s declined."):format(OutName(ns.outgoing)))
		ns.outgoing = nil
		Refresh()
	end
	if ns.incoming and ns.incoming.id == id then
		ns.incoming = nil
		ns.Print("The challenge was withdrawn.")
		ns.Cards.Dismiss("inv" .. id)
		Refresh()
	end
end

H.CAN = function(sender, f)
	if ns.incoming and ns.incoming.id == f[2] then
		ns.incoming = nil
	end
	ns.Cards.Dismiss("inv" .. f[2])
end

H.BUSY = function(sender, f)
	local out = ns.outgoing
	if out and out.id == f[2] then
		ns.outgoing = nil
		ns.Print(f[3] == "version" and "They have a different Rand1000 version." or "They are already in a match.")
		Refresh()
	end
end

-- ---------------------------------------------------------------------------
-- Addon messages: grouped rolls (claims, checked against the server)
-- ---------------------------------------------------------------------------
-- ROLL id round seq value high
H.ROLL = function(sender, f, channel)
	local g = ns.game
	if not g or g.remote or g.id ~= f[2] or not FromOpp(g, sender, channel) then
		return
	end
	local round, seq, value, high = tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
	if not round or not seq or not value or not high or round ~= g.round then
		return
	end
	local entry = g.history[seq]
	if entry then
		if entry.who == "opp" and entry.value ~= value then
			Warn(("%s's addon claimed %d but the server says %d. Possible tampering."):format(g.opp.display, value, entry.value))
		end
		return
	end
	g.claims[round .. ":" .. seq] = value
	C_Timer.After(VERIFY_TIMEOUT, function()
		if ns.game ~= g or g.state ~= "playing" or g.round ~= round or g.history[seq] then
			return
		end
		if ns.db.trust and seq == #g.history + 1 and g.turn == "opp" and high == g.max and value >= 1 and value <= high then
			Warn(("%s's roll of %d could not be checked with the server. Accepted because trust mode is on."):format(g.opp.display, value))
			ApplyRoll(g, "opp", value, high, false)
		else
			Warn(("%s's addon says they rolled %d, but no server roll message arrived. Not accepted."):format(g.opp.display, value))
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Addon messages: remote rolls (commit-reveal, see Hash.lua)
-- ---------------------------------------------------------------------------
-- RC id round seq max commit   (roller -> us): the roller locked in a secret. We answer with our random seed.
H.RC = function(sender, f, channel)
	local g = ns.game
	if not g or not g.remote or g.id ~= f[2] or g.state ~= "playing" or not FromOpp(g, sender, channel) then
		return
	end
	local round, seq, max, commit = tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), f[6]
	if round ~= g.round or seq ~= #g.history + 1 or g.turn ~= "opp" or max ~= g.max or not ns.IsHex(commit, 64) then
		return
	end
	local tr = g.theirRoll
	if tr and tr.round == round and tr.seq == seq then
		if tr.commit ~= commit then
			Warn(("%s's addon tried to swap a roll that was already locked in. Ignored."):format(g.opp.display))
			return
		end
	else
		tr = { round = round, seq = seq, max = max, commit = commit, seed = ns.RandomSecret(), sentAt = ns.Now() }
		g.theirRoll = tr
	end
	tr.lastSent = ns.Now()
	ns.Whisper(g.opp.invite, "RS", g.id, round, seq, tr.seed)
	Refresh()
end

-- RS id round seq seed   (other player -> roller): their seed. We reveal our secret and both sides get the roll.
H.RS = function(sender, f, channel)
	local g = FindGame(f[2])
	if not g or not g.remote or not FromOpp(g, sender, channel) then
		return
	end
	local round, seq, seed = tonumber(f[3]), tonumber(f[4]), f[5]
	local key = tostring(round) .. ":" .. tostring(seq)
	local rv = g.reveals and g.reveals[key]
	if rv then
		ns.Whisper(g.opp.invite, "RR", g.id, round, seq, rv.secret, rv.t) -- they missed our reveal: send it again
		return
	end
	if g ~= ns.game or g.state ~= "playing" then
		return
	end
	local m = g.myRoll
	if not (m and m.round == round and m.seq == seq and m.round == g.round and m.seq == #g.history + 1) then
		return
	end
	if not ns.IsHex(seed, 32) then
		return
	end
	local value = ns.DeriveRoll(m.secret, seed, g.id, round, seq, m.max)
	local t = ns.Now()
	g.reveals[key] = { secret = m.secret, t = t }
	g.myRoll = nil
	ns.Whisper(g.opp.invite, "RR", g.id, round, seq, m.secret, t)
	ApplyRoll(g, "me", value, m.max, true, t)
end

-- RR id round seq secret time   (roller -> us): the revealed secret. It must match the lock from RC.
H.RR = function(sender, f, channel)
	local g = ns.game
	if not g or not g.remote or g.id ~= f[2] or g.state ~= "playing" or not FromOpp(g, sender, channel) then
		return
	end
	local round, seq, secret, t = tonumber(f[3]), tonumber(f[4]), f[5], tonumber(f[6])
	local tr = g.theirRoll
	if not (tr and tr.round == round and tr.seq == seq and round == g.round and seq == #g.history + 1) then
		return
	end
	if not ns.IsHex(secret, 32) or ns.Commit(secret) ~= tr.commit then
		Warn(("%s's addon revealed a roll that does not match what it locked in. Possible tampering. Not accepted.")
			:format(g.opp.display))
		return
	end
	local value = ns.DeriveRoll(secret, tr.seed, g.id, round, seq, tr.max)
	-- The roll happened after we sent our seed and before now; keep the shared turn clock inside that window.
	local now = ns.Now()
	t = math.max((tr.sentAt or now) - 5, math.min(now, t or now))
	g.theirRoll = nil
	ApplyRoll(g, "opp", value, tr.max, true, t)
end

-- ---------------------------------------------------------------------------
-- Addon messages: forfeits and match state
-- ---------------------------------------------------------------------------
H.QUIT = function(sender, f, channel)
	local g = ns.game
	if g and g.id == f[2] and g.state == "playing" and FromOpp(g, sender, channel) then
		EndGame("opp", ("%s forfeited."):format(g.opp.display))
	end
end

-- MS id state loser(from the sender's view) round theirScore myScore isReply
-- Only a concession is accepted from the other side (they say they lost); anything else is just compared.
H.MS = function(sender, f, channel)
	local g = FindGame(f[2])
	if not g or g.practice or not FromOpp(g, sender, channel) then
		return
	end
	local state, loser, round, isReply = f[3], f[4], tonumber(f[5]), f[8] == "1"
	if g == ns.game and g.state == "playing" and state == "over" and loser == "me" then
		EndGame("opp", ("%s forfeited or ran out of time."):format(g.opp.display))
		g.synced = true
		return
	end
	if g.state == "over" and state == "over" then
		g.synced = true
		return
	end
	if g.state == "over" and state == "playing" and not isReply then
		SendMatchState(g, true) -- they missed how it ended
		return
	end
	if g == ns.game and state == "playing" and g.state == "playing" and not isReply then
		if g.remote then
			SendMatchState(g, true)
		elseif round ~= g.round then
			Warn(("Your match views differ (you: round %d, %s: round %s)."):format(g.round, g.opp.display, tostring(round)))
		end
	end
end
