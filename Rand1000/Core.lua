-- Rand1000 Core: shared helpers, secret-value guards, player names, roll parsing and the hidden comms channel.
--
-- Comms: addon messages (C_ChatInfo.SendAddonMessage) under the prefix "Rand1000". Players never see them in chat.
-- They carry invites and roll *claims* only. A claim never moves the game forward: only the server's own
-- "<Name> rolls N (1-M)" system message does (see Game.lua). The server sends that message to every group member,
-- so each client checks both players' rolls for itself.

local ADDON_NAME, ns = ...

ns.PREFIX = "Rand1000"
ns.PROTOCOL = 4
ns.SEP = "~"

-- ---------------------------------------------------------------------------
-- Secret values: in combat and in instances the client can hand out secret values. Touching one (compare,
-- concatenate, truth-test) throws, so every value from the game goes through Safe() first.
-- ---------------------------------------------------------------------------
local function IsSecret(v)
	if type(issecretvalue) ~= "function" then
		return false
	end
	local ok, r = pcall(issecretvalue, v)
	return ok and r and true or false
end
ns.IsSecret = IsSecret

function ns.Safe(v)
	if IsSecret(v) then
		return nil
	end
	return v
end

function ns.SafeString(v)
	v = ns.Safe(v)
	if type(v) == "string" and v ~= "" then
		return v
	end
	return nil
end

function ns.Print(msg)
	print("|cffffcc00R1k:|r " .. tostring(msg))
end

-- ---------------------------------------------------------------------------
-- Names. Forever characters have a surname and first names are not unique. Identity is the GUID; names are
-- only used to read the server's roll message, so we collect every form of a unit's name and compare loosely.
-- ---------------------------------------------------------------------------
local function Fold(s)
	return string.lower(s)
end

-- All lower-case forms of one name: as is, with "-" as a space, and with spaces as "-".
local function NameKeys(name, into)
	into = into or {}
	name = ns.SafeString(name)
	if not name then
		return into
	end
	local n = Fold(name)
	into[n] = true
	into[(n:gsub("%-", " "))] = true
	into[(n:gsub(" ", "-"))] = true
	return into
end

local function FirstToken(name)
	name = ns.SafeString(name)
	if not name then
		return nil
	end
	local t = name:match("^([^%s%-]+)")
	return t and Fold(t) or nil
end
ns.FirstToken = FirstToken

-- Every readable name form of a unit.
function ns.UnitNames(unit)
	local out = {}
	local function add(v)
		v = ns.SafeString(v)
		if v and v ~= UNKNOWNOBJECT then
			out[#out + 1] = v
		end
	end
	local function addPair(a, b)
		a, b = ns.SafeString(a), ns.SafeString(b)
		if a then
			add(a)
			if b then
				add(a .. "-" .. b)
			end
		end
	end
	local ok, a, b = pcall(UnitName, unit)
	if ok then
		addPair(a, b)
	end
	if GetUnitName then
		local ok2, n = pcall(GetUnitName, unit, false)
		if ok2 then
			add(n)
		end
		local ok3, f = pcall(GetUnitName, unit, true)
		if ok3 then
			add(f)
		end
	end
	if UnitFullName then
		local ok4, x, y = pcall(UnitFullName, unit)
		if ok4 then
			addPair(x, y)
		end
	end
	return out
end

function ns.DisplayName(unit)
	local names = ns.UnitNames(unit)
	return names[1] or "?"
end

function ns.UnitGUIDSafe(unit)
	local ok, g = pcall(UnitGUID, unit)
	if ok then
		return ns.SafeString(g)
	end
	return nil
end

-- Strong match: some full form of `name` equals some full form of the unit's name.
function ns.NameMatchesUnit(name, unit)
	local keys = NameKeys(name)
	for _, v in ipairs(ns.UnitNames(unit)) do
		for k in pairs(NameKeys(v)) do
			if keys[k] then
				return true
			end
		end
	end
	return false
end

-- Strong match against a list of names we stored earlier (for when the unit token is gone).
function ns.NameMatchesList(name, list)
	local keys = NameKeys(name)
	for _, v in ipairs(list or {}) do
		for k in pairs(NameKeys(v)) do
			if keys[k] then
				return true
			end
		end
	end
	return false
end

-- Group unit tokens, without "player".
function ns.GroupUnits()
	local units = {}
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local u = "raid" .. i
			if UnitExists(u) and not UnitIsUnit(u, "player") then
				units[#units + 1] = u
			end
		end
	elseif IsInGroup() then
		for i = 1, GetNumSubgroupMembers() do
			local u = "party" .. i
			if UnitExists(u) then
				units[#units + 1] = u
			end
		end
	end
	return units
end

function ns.UnitByGUID(guid)
	if not guid then
		return nil
	end
	for _, u in ipairs(ns.GroupUnits()) do
		if ns.UnitGUIDSafe(u) == guid then
			return u
		end
	end
	return nil
end

-- The group unit a name belongs to. Strong match first; then a first-name match, but only when exactly one
-- group member has that first name.
function ns.UnitByName(name)
	local units = ns.GroupUnits()
	for _, u in ipairs(units) do
		if ns.NameMatchesUnit(name, u) then
			return u
		end
	end
	local first = FirstToken(name)
	if not first then
		return nil
	end
	local found
	for _, u in ipairs(units) do
		for _, v in ipairs(ns.UnitNames(u)) do
			if FirstToken(v) == first then
				if found and found ~= u then
					return nil
				end
				found = u
			end
		end
	end
	return found
end

-- ---------------------------------------------------------------------------
-- Roll messages. Built from the client's own RANDOM_ROLL_RESULT ("%s rolls %d (%d-%d)") so other languages work,
-- and checked with a round trip at load. Names can hold spaces on Forever ("First Surname").
-- ---------------------------------------------------------------------------
local rollPattern

local function BuildRollPattern(fmt)
	if type(fmt) ~= "string" then
		return nil
	end
	local flat = fmt:gsub("%%%d+%$([sd])", "%%%1")
	local p = flat:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
	p = p:gsub("%%s", "(.+)")
	p = p:gsub("%%d", "(%%d+)")
	return "^" .. p .. "$"
end

local function TryPattern(p)
	if not p or not RANDOM_ROLL_RESULT then
		return false
	end
	local ok, sample = pcall(string.format, RANDOM_ROLL_RESULT, "Test Name", 73, 1, 643)
	if not ok then
		return false
	end
	local name, v, lo, hi = sample:match(p)
	return name == "Test Name" and v == "73" and lo == "1" and hi == "643"
end

function ns.InitRollPattern()
	local p = BuildRollPattern(RANDOM_ROLL_RESULT)
	if TryPattern(p) then
		rollPattern = p
	else
		rollPattern = "^(.+) rolls (%d+) %((%d+)%-(%d+)%)$"
	end
end

-- Remove player links and colour codes from a chat line.
local function Unwrap(text)
	if not text:find("|", 1, true) then
		return text
	end
	text = text:gsub("|Hplayer:[^|]*|h%[(.-)%]|h", "%1")
	text = text:gsub("|H.-|h(.-)|h", "%1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|r", "")
	return text
end

-- Returns name, value, low, high, or nil.
function ns.ParseRoll(message)
	message = ns.SafeString(message)
	if not message or not rollPattern then
		return nil
	end
	local name, v, lo, hi = Unwrap(message):match(rollPattern)
	if not name then
		return nil
	end
	return name, tonumber(v), tonumber(lo), tonumber(hi)
end

-- ---------------------------------------------------------------------------
-- Hidden comms channel.
-- ---------------------------------------------------------------------------
function ns.GroupChannel()
	if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
		return "INSTANCE_CHAT"
	end
	if IsInRaid() then
		return "RAID"
	end
	if IsInGroup() then
		return "PARTY"
	end
	return nil
end

-- Remove the field separator and escape characters from free text (names, league names).
function ns.Clean(s, maxLen)
	s = tostring(s or ""):gsub("[~|]", "")
	if maxLen and #s > maxLen then
		s = s:sub(1, maxLen)
	end
	return s
end

local function Encode(...)
	local parts = { ... }
	for i = 1, select("#", ...) do
		parts[i] = tostring(parts[i] == nil and "" or parts[i])
	end
	return table.concat(parts, ns.SEP)
end

local function RawSend(msg)
	local channel = ns.GroupChannel()
	if not channel then
		return false
	end
	return pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, msg, channel)
end

-- Game messages: sent at once.
function ns.Send(...)
	return RawSend(Encode(...))
end

-- Private messages to one player, in or out of the group (remote matches). The server stamps the sender's name on
-- every whisper, so the receiver always knows who really sent it. Whispering someone who is offline makes the
-- server print "No player named ... is currently playing"; that line is hidden for names we just whispered, and
-- reported to ns.OnWhisperFailed so the game can show the opponent as offline.
local recentWhispers = {}

function ns.Whisper(target, ...)
	target = ns.SafeString(target)
	if not target or target == "" then
		return false
	end
	recentWhispers[string.lower(target)] = GetTime()
	return pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, Encode(...), "WHISPER", target)
end

local function NotFoundName(message)
	if ns.IsSecret(message) or type(message) ~= "string" or not ERR_CHAT_PLAYER_NOT_FOUND_S then
		return nil
	end
	for name, t in pairs(recentWhispers) do
		if GetTime() - t < 5 then
			local ok, line = pcall(string.format, ERR_CHAT_PLAYER_NOT_FOUND_S, name)
			if ok and string.lower(message) == string.lower(line) then
				return name
			end
		else
			recentWhispers[name] = nil
		end
	end
	return nil
end

local function NotFoundFilter(_, _, message)
	local ok, name = pcall(NotFoundName, message)
	if ok and name then
		if ns.OnWhisperFailed then
			pcall(ns.OnWhisperFailed, name)
		end
		return true
	end
	return false
end

local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
if addFilter then
	pcall(addFilter, "CHAT_MSG_SYSTEM", NotFoundFilter)
end

-- Bulk messages (league sync): queued and paced so the server does not drop them.
local queue, ticker = {}, nil
local function Flush()
	for _ = 1, 3 do
		local msg = table.remove(queue, 1)
		if not msg then
			if ticker then
				ticker:Cancel()
				ticker = nil
			end
			return
		end
		RawSend(msg)
	end
end

function ns.SendLater(...)
	queue[#queue + 1] = Encode(...)
	if not ticker then
		ticker = C_Timer.NewTicker(0.2, Flush)
	end
end

function ns.QueueSize()
	return #queue
end

function ns.Now()
	if GetServerTime then
		local ok, t = pcall(GetServerTime)
		if ok and type(t) == "number" and not IsSecret(t) then
			return t
		end
	end
	return time()
end

-- Message handlers by message type, filled in by Game.lua and Ledger.lua.
ns.Handle = {}

function ns.Split(msg)
	local out = {}
	for field in (msg .. ns.SEP):gmatch("(.-)" .. ns.SEP) do
		out[#out + 1] = field
	end
	return out
end

-- ---------------------------------------------------------------------------
-- Events. Unknown event names throw on this client, so registration is guarded.
-- ---------------------------------------------------------------------------
local events = CreateFrame("Frame")
ns.handlers = {}

-- Several files can listen to the same event.
function ns.On(event, fn)
	if not ns.handlers[event] then
		ns.handlers[event] = {}
		local ok = pcall(events.RegisterEvent, events, event)
		if not ok then
			ns.Print("could not listen to " .. event)
		end
	end
	table.insert(ns.handlers[event], fn)
end

events:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(ns.handlers[event] or {}) do
		-- A secret payload throws on comparison; one bad event must not break the addon.
		local ok, err = pcall(fn, ...)
		if not ok and ns.debug then
			ns.Print("error in " .. event .. ": " .. tostring(err))
		end
	end
end)

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON_NAME then
		return
	end
	Rand1000DB = Rand1000DB or {}
	ns.db = Rand1000DB
	ns.db.startMax = ns.db.startMax or 1000
	ns.db.entries = ns.db.entries or {}   -- [id] = game or settlement record
	ns.db.leagues = ns.db.leagues or {}   -- [id] = { id, name, owner, created, members = { [guid] = { n, t, left } } }
	ns.db.names = ns.db.names or {}       -- [guid] = display name
	ns.db.wager = ns.db.wager or { amount = 0, unit = "p" }
	ns.db.bestOf = ns.db.bestOf or 1
	ns.db.timeout = ns.db.timeout or 86400  -- turn timer: 24 hours
	ns.InitRollPattern()
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, ns.PREFIX)
	end
	if ns.OnLoaded then
		ns.OnLoaded()
	end
end)

-- The hidden channel: every Rand1000 addon message lands here and goes to its handler.
ns.On("CHAT_MSG_ADDON", function(prefix, message, channel, sender)
	if ns.Safe(prefix) ~= ns.PREFIX then
		return
	end
	message, sender = ns.SafeString(message), ns.SafeString(sender)
	if not message or not sender then
		return
	end
	if ns.NameMatchesUnit(sender, "player") then
		return -- our own echo
	end
	local f = ns.Split(message)
	local fn = ns.Handle[f[1]]
	if fn then
		fn(sender, f, ns.Safe(channel))
	end
end)

-- Addon Compartment (the addon button by the minimap).
function Rand1000_Toggle()
	if ns.Toggle then
		ns.Toggle()
	end
end
