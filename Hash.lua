-- Rand1000 Hash: SHA-256 and the shared-roll helpers for remote (out-of-group) matches.
--
-- Remote rolls use commit-reveal, so neither player can steer the result:
--   1. The roller picks a secret and sends only its SHA-256 (the "commit").
--   2. The other player answers with a random seed of their own.
--   3. The roller reveals the secret. Both addons check it against the commit and derive the same number.
-- The roller cannot change the secret after seeing the seed (the commit would not match), and the other player
-- picks the seed without knowing the secret. Refusing to reveal only runs out the turn timer, which loses.
--
-- Lua 5.1 safe: shifts and rotations are plain arithmetic, and the bit library only gets signed 32-bit inputs, so it
-- behaves the same whether the client's bit library returns signed or unsigned results.

local _, ns = ...

local MOD = 4294967296
local floor = math.floor

local function s32(x)
	x = x % MOD
	if x >= 2147483648 then
		x = x - MOD
	end
	return x
end

local bband, bbxor = bit.band, bit.bxor
local function band(a, b)
	return bband(s32(a), s32(b)) % MOD
end
local function bxor(a, b)
	return bbxor(s32(a), s32(b)) % MOD
end
local function bnot(a)
	return MOD - 1 - a
end
local function rshift(a, n)
	return floor(a / 2 ^ n)
end
local function rrot(a, n)
	-- low n bits move to the top
	return floor(a / 2 ^ n) + (a % 2 ^ n) * 2 ^ (32 - n)
end

local K = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

-- Keep every constant a non-negative double (WoW's Lua 5.1 already does; this also holds on 32-bit-integer Luas).
for i = 1, #K do
	K[i] = K[i] % MOD
end
local H0 = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
for i = 1, 8 do
	H0[i] = H0[i] % MOD
end

local function Hex32(v)
	return ("%04x%04x"):format(floor(v / 65536), v % 65536)
end

function ns.SHA256(msg)
	msg = tostring(msg)
	local bitLen = #msg * 8
	msg = msg .. "\128" .. string.rep("\0", (55 - #msg) % 64)
	-- 64-bit big-endian length (messages here are tiny, so the high word is 0)
	local lenBytes = {}
	local l = bitLen
	for i = 8, 1, -1 do
		lenBytes[i] = string.char(l % 256)
		l = floor(l / 256)
	end
	msg = msg .. table.concat(lenBytes)

	local H = { H0[1], H0[2], H0[3], H0[4], H0[5], H0[6], H0[7], H0[8] }
	local w = {}
	for chunk = 1, #msg, 64 do
		for i = 1, 16 do
			local p = chunk + (i - 1) * 4
			local b1, b2, b3, b4 = msg:byte(p, p + 3)
			w[i] = b1 * 16777216.0 + b2 * 65536 + b3 * 256 + b4
		end
		for i = 17, 64 do
			local x, y = w[i - 15], w[i - 2]
			local s0 = bxor(bxor(rrot(x, 7), rrot(x, 18)), rshift(x, 3))
			local s1 = bxor(bxor(rrot(y, 17), rrot(y, 19)), rshift(y, 10))
			w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % MOD
		end
		local a, b, c, d, e, f, g, h = H[1], H[2], H[3], H[4], H[5], H[6], H[7], H[8]
		for i = 1, 64 do
			local S1 = bxor(bxor(rrot(e, 6), rrot(e, 11)), rrot(e, 25))
			local ch = bxor(band(e, f), band(bnot(e), g))
			local t1 = (h + S1 + ch + K[i] + w[i]) % MOD
			local S0 = bxor(bxor(rrot(a, 2), rrot(a, 13)), rrot(a, 22))
			local maj = bxor(bxor(band(a, b), band(a, c)), band(b, c))
			local t2 = (S0 + maj) % MOD
			h, g, f, e, d, c, b, a = g, f, e, (d + t1) % MOD, c, b, a, (t1 + t2) % MOD
		end
		H[1] = (H[1] + a) % MOD
		H[2] = (H[2] + b) % MOD
		H[3] = (H[3] + c) % MOD
		H[4] = (H[4] + d) % MOD
		H[5] = (H[5] + e) % MOD
		H[6] = (H[6] + f) % MOD
		H[7] = (H[7] + g) % MOD
		H[8] = (H[8] + h) % MOD
	end
	local out = {}
	for i = 1, 8 do
		out[i] = Hex32(H[i])
	end
	return table.concat(out)
end

-- A fresh random secret: 32 hex characters, mixed through SHA-256 with the clock.
local counter = 0
function ns.RandomSecret()
	counter = counter + 1
	local parts = { tostring(counter), tostring(ns.Now()), tostring(GetTime and GetTime() or 0) }
	if debugprofilestop then
		local ok, t = pcall(debugprofilestop)
		if ok then
			parts[#parts + 1] = tostring(t)
		end
	end
	for i = 1, 16 do
		parts[#parts + 1] = ("%04x"):format(math.random(0, 65535))
	end
	return ns.SHA256(table.concat(parts, ":")):sub(1, 32)
end

function ns.Commit(secret)
	return ns.SHA256("R1K-COMMIT:" .. tostring(secret))
end

-- The roll both addons agree on: 1..max, from the roller's secret and the other player's seed.
function ns.DeriveRoll(secret, seed, gameId, round, seq, max)
	local h = ns.SHA256(table.concat({ "R1K-ROLL", tostring(gameId), tostring(round), tostring(seq), tostring(max),
		tostring(secret), tostring(seed) }, ":"))
	local n = 0.0
	for i = 1, 12 do -- 48 bits: exact in a double, and the modulo bias is negligible
		n = n * 16 + tonumber(h:sub(i, i), 16)
	end
	return math.floor(n % max) + 1
end

function ns.IsHex(s, len)
	return type(s) == "string" and #s == len and not s:find("[^0-9a-f]")
end
