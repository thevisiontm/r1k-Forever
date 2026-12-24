-- Rand1000 Theme: colours, fonts, media and the widget kit (panels, buttons, inputs, tabs, animations).

local _, ns = ...

local T = {}
ns.T = T

T.MEDIA = "Interface\\AddOns\\Rand1000\\Media\\"
T.WHITE = "Interface\\Buttons\\WHITE8X8"
-- Fonts. Body text, labels, buttons and tabs use the game's own UI font (STANDARD_TEXT_FONT, Friz Quadrata
-- in English clients), the same "Game font" Polestar uses; it also covers every client language.
-- Cinzel (SIL Open Font License, see Media\Fonts\LICENSE-OFL.txt) is the title font. Friz Quadrata is the
-- fallback if a font will not load.
T.FONT_TITLE = T.MEDIA .. "Fonts\\Cinzel-Bold.ttf"
T.FONT_BODY = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
T.FONT_BOLD = T.FONT_BODY
T.FONT_FALLBACK = "Fonts\\FRIZQT__.TTF"

local function ScaledSize(font, size)
	size = size or 12
	if font == T.FONT_TITLE then
		return math.max(11, math.floor(size * 0.9 + 0.5))
	elseif font == T.FONT_BODY or font == T.FONT_BOLD then
		-- small text is lifted so nothing renders below about 11px
		if size <= 9 then
			size = 11
		elseif size <= 11 then
			size = 12
		else
			size = size + 1
		end
		return size
	end
	return size
end
T.ScaledSize = ScaledSize

-- Set a font string's font through the type scale, falling back to a Blizzard font if the file won't load.
local RecordFont -- set by the theme engine below
function T.SetFont(fs, font, size, flags)
	font = font or T.FONT_BODY
	local px = ScaledSize(font, size)
	local ok = fs:SetFont(font, px, flags or "") ~= false
	if RecordFont then
		RecordFont(fs, font, px, flags)
	end
	if not ok then
		fs:SetFont(T.FONT_FALLBACK, size or 12, flags or "")
		-- WoW only picks up new font files at startup, so a /reload after an update can't load them.
		if not T.fontWarned and font ~= T.FONT_FALLBACK then
			T.fontWarned = true
			if ns.Print then
				ns.Print("Some of R1k's fonts could not load. Fully restart WoW (not /reload) to load them.")
			end
		end
	end
end

-- Redraw every font string under a frame. WoW applies the UI scale after addons load, and text set up before
-- that can stay drawn at the old scale: glyphs come out smaller than their spacing and look thin and spread out.
-- Setting each font again makes the client draw it fresh at the current scale.
local function RefreshFontsIn(frame, seen)
	if type(frame) ~= "table" or seen[frame] then
		return
	end
	seen[frame] = true
	if frame.GetRegions then
		for _, r in ipairs({ frame:GetRegions() }) do
			if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "FontString" then
				local f, size, flags = r:GetFont()
				if f and size and size > 0 then
					r:SetFont(T.FONT_FALLBACK, size, flags or "")
					r:SetFont(f, size, flags or "")
				end
			end
		end
	end
	if frame.GetChildren then
		for _, c in ipairs({ frame:GetChildren() }) do
			RefreshFontsIn(c, seen)
		end
	end
end

function T.RefreshFonts(frame)
	RefreshFontsIn(frame, {})
end

local C = {
	bg = { 0.043, 0.047, 0.063, 0.97 },
	panel = { 0.075, 0.082, 0.106, 1 },
	panel2 = { 0.102, 0.112, 0.141, 1 },
	line = { 1, 1, 1, 0.07 },
	lineStrong = { 1, 1, 1, 0.14 },
	gold = { 0.96, 0.77, 0.32 },
	goldHi = { 1, 0.89, 0.55 },
	goldDim = { 0.52, 0.39, 0.13 },
	green = { 0.33, 0.87, 0.49 },
	red = { 0.96, 0.33, 0.33 },
	blue = { 0.40, 0.64, 1 },
	text = { 0.93, 0.93, 0.96 },
	muted = { 0.72, 0.74, 0.80 },
	dim = { 0.52, 0.54, 0.60 },
	onAccent = { 0.13, 0.08, 0.02 }, -- text on gold buttons and the selected segment
}
T.C = C

-- ---------------------------------------------------------------------------
-- Theme engine. The windows are built while the files load, before saved settings exist, so every colour and font
-- set through this kit is remembered and can be painted again: a theme changes the palette tables above in place,
-- then T.Repaint() redraws every remembered texture, text, border and font. Direct SetTextColor, SetVertexColor,
-- SetColorTexture and SetFont calls on regions made here are remembered too (as fixed values), so a repaint never
-- brings back a colour that was changed since.
-- ---------------------------------------------------------------------------
local weak = { __mode = "k" }
local fills = setmetatable({}, weak)   -- texture -> { c, a } or a gradient { orient, c1, c2 }
local tints = setmetatable({}, weak)   -- texture -> { c, a } (vertex colour)
local texts = setmetatable({}, weak)   -- font string or edit box -> { c, a }
local borders = setmetatable({}, weak) -- border -> { c, a }
local fonts = setmetatable({}, weak)   -- font string or edit box -> { role, path, size, flags }
local grains = setmetatable({}, weak)  -- grain texture -> its base alpha
local corners = setmetatable({}, weak) -- corner ornament -> true
local buttons = setmetatable({}, weak) -- button -> true (labels refit after a font change)
local derived = setmetatable({}, weak) -- base colour -> { [key] = derived colour }
local RAW = {}
T.grain, T.corners = 1, true

local function Clamp01(v)
	v = tonumber(v) or 0
	return v < 0 and 0 or (v > 1 and 1 or v)
end
local function Derive(d)
	local b, s, m = d.base, d.scale or 1, d.mix or 0
	for i = 1, 3 do
		local v = Clamp01((b[i] or 0) * s)
		d[i] = v + (1 - v) * m
	end
	d[4] = d.alpha or b[4] or 1
end
-- A colour that follows another: same hue, its own alpha, optionally darker (scale < 1) or mixed towards white.
-- It updates whenever the theme changes, so it can be used anywhere a palette colour can.
function T.D(base, alpha, scale, mix)
	local byKey = derived[base]
	if not byKey then
		byKey = {}
		derived[base] = byKey
	end
	local key = tostring(alpha) .. ":" .. tostring(scale) .. ":" .. tostring(mix)
	local d = byKey[key]
	if not d then
		d = { base = base, alpha = alpha, scale = scale, mix = mix }
		byKey[key] = d
		Derive(d)
	end
	return d
end

local function Unpack(c, a)
	return c[1], c[2], c[3], a or c[4] or 1
end
-- Our regions carry their own copies of the colour methods; call the client's method under them.
local function Raw(obj, name, raw)
	if raw and rawget(obj, name) then
		return raw
	end
	return obj[name]
end

local function LitFill(self, r, g, b, a)
	fills[self] = { c = { r, g, b, a or 1 } }
	RAW.fill(self, r, g, b, a or 1)
end
local function LitTint(self, r, g, b, a)
	tints[self] = { c = { r, g, b, a or 1 } }
	RAW.tint(self, r, g, b, a or 1)
end
local function LitText(self, r, g, b, a)
	texts[self] = { c = { r, g, b, a or 1 } }
	RAW.text(self, r, g, b, a or 1)
end
local function FontRole(path)
	if path == T.FONT_TITLE then
		return "title"
	elseif path == T.FONT_BODY or path == T.FONT_BOLD then
		return "body"
	end
	return nil
end
function RecordFont(fs, path, size, flags)
	fonts[fs] = { role = FontRole(path), path = path, size = size, flags = flags }
end
local function LitFont(self, path, size, flags)
	RecordFont(self, path, size, flags)
	return RAW.font(self, path, size, flags)
end

local function WrapTexture(t)
	if not RAW.fill then
		RAW.fill, RAW.tint = t.SetColorTexture, t.SetVertexColor
	end
	t.SetColorTexture, t.SetVertexColor = LitFill, LitTint
	return t
end
local function WrapText(fs)
	if not RAW.text then
		RAW.text, RAW.font = fs.SetTextColor, fs.SetFont
	end
	fs.SetTextColor, fs.SetFont = LitText, LitFont
	return fs
end

function T.Fill(tex, c, a)
	fills[tex] = { c = c, a = a }
	Raw(tex, "SetColorTexture", RAW.fill)(tex, Unpack(c, a))
end
function T.Tint(tex, c, a)
	tints[tex] = { c = c, a = a }
	Raw(tex, "SetVertexColor", RAW.tint)(tex, Unpack(c, a))
end
function T.TextColor(fs, c, a)
	texts[fs] = { c = c, a = a }
	Raw(fs, "SetTextColor", RAW.text)(fs, Unpack(c, a))
end
function T.BorderColor(b, c, a)
	borders[b] = { c = c, a = a }
	b.Paint(Unpack(c, a))
end

local function PaintGradient(tex, orient, c1, c2)
	if tex.SetGradient and CreateColor then
		tex:SetGradient(orient, CreateColor(Unpack(c1)), CreateColor(Unpack(c2)))
	else
		Raw(tex, "SetVertexColor", RAW.tint)(tex, Unpack(c2))
	end
end

local function PaintFont(fs, r)
	local path = (r.role == "title" and T.FONT_TITLE) or (r.role == "body" and T.FONT_BODY) or r.path
	local set = Raw(fs, "SetFont", RAW.font)
	if set(fs, path, r.size, r.flags or "") == false then
		set(fs, T.FONT_FALLBACK, r.size, r.flags or "")
	end
	r.path = path
end

function T.Repaint()
	for _ = 1, 2 do -- twice, so a colour derived from a derived colour is current too
		for _, byKey in pairs(derived) do
			for _, d in pairs(byKey) do
				Derive(d)
			end
		end
	end
	for tex, r in pairs(fills) do
		if r.orient then
			PaintGradient(tex, r.orient, r.c1, r.c2)
		else
			Raw(tex, "SetColorTexture", RAW.fill)(tex, Unpack(r.c, r.a))
		end
	end
	for tex, r in pairs(tints) do
		Raw(tex, "SetVertexColor", RAW.tint)(tex, Unpack(r.c, r.a))
	end
	for fs, r in pairs(texts) do
		Raw(fs, "SetTextColor", RAW.text)(fs, Unpack(r.c, r.a))
	end
	for b, r in pairs(borders) do
		b.Paint(Unpack(r.c, r.a))
	end
	for fs, r in pairs(fonts) do
		PaintFont(fs, r)
	end
	for g, base in pairs(grains) do
		g:SetAlpha(base * T.grain)
	end
	for t in pairs(corners) do
		t:SetShown(T.corners)
	end
	for b in pairs(buttons) do
		if b.FitLabel then
			b:FitLabel()
		end
	end
end
T.Clamp01 = Clamp01
T.RememberButton = function(b) buttons[b] = true end
T.RememberGrain = function(g, base) grains[g] = base end
T.RememberCorner = function(t) corners[t] = true end
T.WrapTexture, T.WrapText = WrapTexture, WrapText

-- ---------------------------------------------------------------------------
-- Text and numbers
-- ---------------------------------------------------------------------------
function T.Hex(c)
	return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

function T.Color(text, c)
	return T.Hex(c) .. text .. "|r"
end

function T.Num(n)
	n = math.floor((tonumber(n) or 0) + 0.5)
	local s = tostring(math.abs(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (n < 0 and "-" or "") .. out
end

function T.Icon(name, size)
	size = size or 12
	return ("|T%s%s:%d:%d|t"):format(T.MEDIA, name, size, size)
end

-- 1250, "g" -> "1,250g" with a coin; signed adds "+" and colours it.
function T.Amount(n, unit, signed, size)
	n = tonumber(n) or 0
	local text
	if unit == "p" then
		text = T.Num(math.abs(n)) .. " pts " .. T.Icon("star", size or 11)
	elseif unit == "g" then
		text = T.Num(math.abs(n)) .. "g " .. T.Icon("coin", size or 11)
	else
		return T.Color("Friendly", C.muted)
	end
	if signed then
		if n > 0 then
			return T.Color("+" .. text, C.green)
		elseif n < 0 then
			return T.Color("-" .. text, C.red)
		end
		return T.Color(text, C.muted)
	end
	return text
end

-- ---------------------------------------------------------------------------
-- Textures
-- ---------------------------------------------------------------------------
function T.Tex(parent, layer, sub)
	return WrapTexture(parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0))
end

function T.Solid(parent, c, layer, sub)
	local t = T.Tex(parent, layer, sub)
	T.Fill(t, c)
	return t
end

function T.Media(parent, name, layer, sub)
	local t = T.Tex(parent, layer, sub)
	t:SetTexture(T.MEDIA .. name)
	return t
end

-- Vertical: c1 is the bottom colour, c2 the top. Horizontal: c1 left, c2 right.
function T.Gradient(tex, orient, c1, c2)
	tex:SetTexture(T.WHITE)
	fills[tex] = { orient = orient, c1 = c1, c2 = c2 }
	PaintGradient(tex, orient, c1, c2)
end

-- A 1px border made of four textures.
function T.Border(f, c, size)
	size = size or 1
	c = c or C.line
	local b = { list = {} }
	local function edge()
		local t = T.Tex(f, "BORDER", 7)
		b.list[#b.list + 1] = t
		return t
	end
	local top, bottom, left, right = edge(), edge(), edge(), edge()
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetHeight(size)
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT")
	bottom:SetHeight(size)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetWidth(size)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	right:SetWidth(size)
	function b.Paint(r, g, bl, a)
		for _, t in ipairs(b.list) do
			RAW.fill(t, r, g, bl, a or 1)
		end
	end
	function b.SetColor(r, g, bl, a)
		borders[b] = { c = { r, g, bl, a or 1 } }
		b.Paint(r, g, bl, a)
	end
	T.BorderColor(b, c)
	f.border = b
	return b
end

function T.Panel(parent, c, borderC)
	local f = CreateFrame("Frame", nil, parent)
	f.bg = T.Solid(f, c or C.panel, "BACKGROUND")
	f.bg:SetAllPoints()
	T.Border(f, borderC or C.line)
	return f
end

-- A soft drop shadow behind a frame.
function T.Shadow(f, spread, alpha)
	spread = spread or 30
	local s = T.Media(f, "glow", "BACKGROUND", -8)
	s:SetVertexColor(0, 0, 0, alpha or 0.7)
	s:SetPoint("TOPLEFT", -spread, spread)
	s:SetPoint("BOTTOMRIGHT", spread, -spread)
	return s
end

-- A gold hairline that fades out at both ends.
function T.Hairline(f, c, height)
	c = c or C.gold
	height = height or 1
	local l = T.Tex(f, "ARTWORK", 2)
	local r = T.Tex(f, "ARTWORK", 2)
	T.Gradient(l, "HORIZONTAL", T.D(c, 0), T.D(c, 1))
	T.Gradient(r, "HORIZONTAL", T.D(c, 1), T.D(c, 0))
	l:SetHeight(height)
	r:SetHeight(height)
	return l, r
end

-- ---------------------------------------------------------------------------
-- Fonts
-- ---------------------------------------------------------------------------
function T.Text(parent, size, font, color, flags, layer)
	local fs = WrapText(parent:CreateFontString(nil, layer or "OVERLAY"))
	fs:SetFontObject(GameFontHighlight)
	T.SetFont(fs, font, size, flags)
	T.TextColor(fs, color or C.text)
	fs:SetShadowColor(0, 0, 0, 0.6)
	fs:SetShadowOffset(1, -1)
	fs:SetWordWrap(false)
	return fs
end

-- Set text and shrink its font until it fits maxW (never below minSize), so long text never spills out.
function T.FitText(fs, text, maxW, font, size, flags, minSize)
	local cur = ScaledSize(font, size)
	local floor = math.min(cur, minSize or 9)
	fs:SetText(text)
	if fs:SetFont(font, cur, flags or "") == false then
		fs:SetFont(T.FONT_FALLBACK, cur, flags or "")
	end
	while cur > floor and (fs:GetStringWidth() or 0) > maxW do
		cur = cur - 1
		if fs:SetFont(font, cur, flags or "") == false then
			fs:SetFont(T.FONT_FALLBACK, cur, flags or "")
		end
	end	return (fs:GetStringWidth() or 0) <= maxW -- false: still too wide at the smallest size
end

function T.Label(parent, text, color)
	local fs = T.Text(parent, 9, T.FONT_BODY, color or C.muted)
	fs:SetText(text)
	return fs
end

-- ---------------------------------------------------------------------------
-- Animations
-- ---------------------------------------------------------------------------
function T.PulseAlpha(region, from, to, duration)
	local ag = region:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(from)
	a:SetToAlpha(to)
	a:SetDuration(duration or 0.8)
	a:SetSmoothing("IN_OUT")
	return ag
end

function T.Spin(region, seconds, clockwise)
	local ag = region:CreateAnimationGroup()
	ag:SetLooping("REPEAT")
	local a = ag:CreateAnimation("Rotation")
	a:SetDegrees(clockwise and -360 or 360)
	a:SetDuration(seconds or 10)
	return ag
end

-- Scale + fade in: for numbers landing.
function T.Pop(region, fromScale, duration)
	local ag = region:CreateAnimationGroup()
	local s = ag:CreateAnimation("Scale")
	fromScale = fromScale or 1.6
	if s.SetScaleFrom then
		s:SetScaleFrom(fromScale, fromScale)
		s:SetScaleTo(1, 1)
	else
		s:SetScale(1 / fromScale, 1 / fromScale)
	end
	s:SetDuration(duration or 0.28)
	s:SetSmoothing("OUT")
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(0.2)
	a:SetToAlpha(1)
	a:SetDuration((duration or 0.28) * 0.7)
	return ag
end

-- A pop for text: fade up from faint, no scaling.
function T.FadePop(region, duration)
	local ag = region:CreateAnimationGroup()
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(0.15)
	a:SetToAlpha(1)
	a:SetDuration(duration or 0.28)
	a:SetSmoothing("OUT")
	return ag
end

-- Slide + fade in from an offset.
function T.SlideIn(region, dx, dy, duration)
	local ag = region:CreateAnimationGroup()
	local t = ag:CreateAnimation("Translation")
	t:SetOffset(-(dx or 0), -(dy or 0))
	t:SetDuration(0)
	t:SetOrder(1)
	local back = ag:CreateAnimation("Translation")
	back:SetOffset(dx or 0, dy or 0)
	back:SetDuration(duration or 0.3)
	back:SetSmoothing("OUT")
	back:SetOrder(2)
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(0)
	a:SetToAlpha(1)
	a:SetDuration(duration or 0.3)
	a:SetOrder(2)
	return ag
end

-- A decaying shake. amp scales it; each step's offset is relative, so the frame ends where it started.
function T.Shake(frame, amp)
	amp = amp or 1
	local ag = frame:CreateAnimationGroup()
	local offsets = { { 9, 3 }, { -16, -6 }, { 13, 5 }, { -10, -4 }, { 6, 3 }, { -2, -1 } }
	for i, o in ipairs(offsets) do
		local t = ag:CreateAnimation("Translation")
		t:SetOffset(math.floor(o[1] * amp + 0.5), math.floor(o[2] * amp + 0.5))
		t:SetDuration(0.045)
		t:SetOrder(i)
	end
	return ag
end

-- ---------------------------------------------------------------------------
-- Buttons
-- ---------------------------------------------------------------------------
local STYLES = {
	-- Every style follows the palette, so buttons change with the theme.
	gold = { bg1 = T.D(C.gold, 1, 0.69), bg2 = T.D(C.goldHi, 1, 1, 0), text = C.onAccent, border = T.D(C.goldHi, 0.9, 1, 0.2), shadowText = false, glow = T.D(C.gold, 0.55) },
	ghost = { bg1 = { 1, 1, 1, 0.025 }, bg2 = { 1, 1, 1, 0.075 }, text = C.text, border = { 1, 1, 1, 0.16 }, glow = { 1, 1, 1, 0.10 } },
	green = { bg1 = T.D(C.green, 1, 0.45), bg2 = T.D(C.green, 1, 0.83), text = { 1, 1, 1 }, border = T.D(C.green, 0.65, 1, 0.3), glow = T.D(C.green, 0.40) },
	red = { bg1 = T.D(C.red, 1, 0.42), bg2 = T.D(C.red, 1, 0.78), text = { 1, 1, 1 }, border = T.D(C.red, 0.6, 1, 0.3), glow = T.D(C.red, 0.40) },
	danger = { bg1 = T.D(C.red, 0.03, 1, 0.1), bg2 = T.D(C.red, 0.10, 1, 0.1), text = T.D(C.red, 1, 1, 0.33), border = T.D(C.red, 0.35, 1, 0.1), glow = T.D(C.red, 0.22) },
}

T.ButtonStyles = STYLES

-- Recolour an existing button to another style (cards reuse their buttons).
function T.Restyle(b, style)
	local s = STYLES[style] or STYLES.ghost
	T.Gradient(b.bg, "VERTICAL", s.bg1, s.bg2)
	T.TextColor(b.label, s.text, 1)
	if s.shadowText == false then
		b.label:SetShadowColor(1, 1, 1, 0.25)
	else
		b.label:SetShadowColor(0, 0, 0, 0.85)
	end
	T.BorderColor(b.border, s.border)
	T.Tint(b.glow, s.glow or { 1, 1, 1, 0.10 })
end

function T.Button(parent, text, w, h, style, onClick, fontSize)
	local s = STYLES[style or "ghost"] or STYLES.ghost
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b.bg = T.Tex(b, "BACKGROUND")
	b.bg:SetAllPoints()
	T.Gradient(b.bg, "VERTICAL", s.bg1, s.bg2)
	b.shine = T.Tex(b, "ARTWORK")
	b.shine:SetPoint("TOPLEFT", 1, -1)
	b.shine:SetPoint("TOPRIGHT", -1, -1)
	b.shine:SetHeight(math.floor(h / 2))
	T.Gradient(b.shine, "VERTICAL", { 1, 1, 1, 0 }, { 1, 1, 1, 0.12 })
	b.hl = T.Solid(b, { 1, 1, 1, 0.07 }, "HIGHLIGHT")
	b.hl:SetAllPoints()
	-- a dark line along the bottom edge gives the face some depth
	b.lip = T.Solid(b, { 0, 0, 0, 0.35 }, "ARTWORK", 1)
	b.lip:SetPoint("BOTTOMLEFT", 1, 1)
	b.lip:SetPoint("BOTTOMRIGHT", -1, 1)
	b.lip:SetHeight(1)
	T.Border(b, s.border)
	-- hover glow: fades in behind the button
	b.glow = T.Media(b, "glow", "BACKGROUND", -2)
	local spread = math.min(28, math.floor(h * 0.7))
	b.glow:SetPoint("TOPLEFT", -spread, spread)
	b.glow:SetPoint("BOTTOMRIGHT", spread, -spread)
	T.Tint(b.glow, s.glow or { 1, 1, 1, 0.10 })
	b.glow:SetAlpha(0)
	b.label = T.Text(b, fontSize or (h >= 36 and 15 or 11), T.FONT_BOLD, s.text)
	T.TextColor(b.label, s.text, 1)
	b.label:SetPoint("CENTER")
	b.label:SetText(text)
	if s.shadowText == false then
		b.label:SetShadowColor(1, 1, 1, 0.25)
	end
	-- press: the button dips and springs back
	b.press = b:CreateAnimationGroup()
	local down = b.press:CreateAnimation("Scale")
	local up = b.press:CreateAnimation("Scale")
	if down.SetScaleFrom then
		down:SetScaleFrom(1, 1)
		down:SetScaleTo(0.95, 0.95)
		up:SetScaleFrom(0.95, 0.95)
		up:SetScaleTo(1, 1)
	else
		down:SetScale(0.95, 0.95)
		up:SetScale(1 / 0.95, 1 / 0.95)
	end
	down:SetDuration(0.05)
	down:SetOrder(1)
	up:SetDuration(0.12)
	up:SetSmoothing("OUT")
	up:SetOrder(2)
	b:SetScript("OnClick", function(self, ...)
		if onClick then
			onClick(self, ...)
		end
	end)
	b:SetScript("OnEnter", function(self)
		if self:IsEnabled() then
			T.FadeTo(self.glow, 1, 0.15)
		end
	end)
	b:SetScript("OnLeave", function(self)
		T.FadeTo(self.glow, 0, 0.25)
	end)
	b:SetScript("OnMouseDown", function(self)
		if self:IsEnabled() then
			self.press:Stop()
			self.press:Play()
		end
	end)
	b:SetScript("OnDisable", function(self)
		self.baseAlpha = 0.35
		self:SetAlpha(0.35)
		self.glow:SetAlpha(0)
	end)
	b:SetScript("OnEnable", function(self)
		self.baseAlpha = 1
		self:SetAlpha(1)
	end)
	-- Labels too long for the button step their font down until they fit (never below 9).
	b.labelSize = fontSize or (h >= 36 and 15 or 11)
	function b.FitLabel(self)
		local size = self.labelSize
		T.SetFont(self.label, T.FONT_BOLD, size)
		while size > 9 and self.label:GetStringWidth() > w - 16 do
			size = size - 1
			T.SetFont(self.label, T.FONT_BOLD, size)
		end
	end
	buttons[b] = true
	function b.SetLabel(self, t)
		self.label:SetText(t)
		self:FitLabel()
	end
	b:FitLabel()
	return b
end

-- A close "X" drawn from two rotated bars.
function T.CloseButton(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(24, 24)
	for _, deg in ipairs({ 45, -45 }) do
		local bar = T.Solid(b, C.muted, "ARTWORK")
		bar:SetSize(14, 2)
		bar:SetPoint("CENTER")
		bar:SetRotation(math.rad(deg))
		b[#b + 1] = bar
	end
	b:SetScript("OnEnter", function(self)
		for i = 1, 2 do
			T.Fill(self[i], C.goldHi, 1)
		end
	end)
	b:SetScript("OnLeave", function(self)
		for i = 1, 2 do
			T.Fill(self[i], C.muted, 1)
		end
	end)
	b:SetScript("OnClick", onClick)
	return b
end

-- ---------------------------------------------------------------------------
-- Inputs
-- ---------------------------------------------------------------------------
function T.Input(parent, w, h, numeric, maxLetters, placeholder)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w, h or 26)
	e:SetAutoFocus(false)
	e:SetFontObject(ChatFontNormal)
	pcall(T.SetFont, e, T.FONT_BODY, 12)
	T.TextColor(e, C.text, 1)
	e:SetTextInsets(9, 9, 0, 0)
	e:SetJustifyH("LEFT")
	if numeric then
		e:SetNumeric(true)
	end
	if maxLetters then
		e:SetMaxLetters(maxLetters)
	end
	e.bg = T.Solid(e, { 0, 0, 0, 0.35 }, "BACKGROUND")
	e.bg:SetAllPoints()
	T.Border(e, C.lineStrong)
	e.ph = T.Text(e, 11, T.FONT_BODY, C.dim)
	e.ph:SetPoint("LEFT", 9, 0)
	e.ph:SetText(placeholder or "")
	local function UpdatePlaceholder(self)
		if self:GetText() == "" then
			self.ph:Show()
		else
			self.ph:Hide()
		end
	end
	e:SetScript("OnTextChanged", UpdatePlaceholder)
	e:SetScript("OnEditFocusGained", function(self)
		T.BorderColor(self.border, C.gold, 0.8)
	end)
	e:SetScript("OnEditFocusLost", function(self)
		T.BorderColor(self.border, C.lineStrong)
	end)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	return e
end

-- Segmented control: options = { {text=, value=}, ... }.
function T.Segmented(parent, options, w, h, onChange)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	f.bg = T.Solid(f, { 0, 0, 0, 0.35 }, "BACKGROUND")
	f.bg:SetAllPoints()
	T.Border(f, C.lineStrong)
	f.buttons = {}
	local segW = w / #options
	for i, opt in ipairs(options) do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(segW, h)
		b:SetPoint("LEFT", (i - 1) * segW, 0)
		b.sel = T.Tex(b, "BACKGROUND", 1)
		b.sel:SetPoint("TOPLEFT", 2, -2)
		b.sel:SetPoint("BOTTOMRIGHT", -2, 2)
		T.Gradient(b.sel, "VERTICAL", C.goldDim, C.gold)
		b.hl = T.Solid(b, { 1, 1, 1, 0.06 }, "HIGHLIGHT")
		b.hl:SetAllPoints()
		b.label = T.Text(b, 9, T.FONT_BOLD, C.muted)
		b.label:SetPoint("CENTER")
		b.label:SetText(opt.text)
		-- shrink a label that doesn't fit its segment, but never below a readable 10
		local size = T.ScaledSize(T.FONT_BOLD, 9)
		while size > 10 and b.label:GetStringWidth() > segW - 6 do
			size = size - 1
			b.label:SetFont(T.FONT_BOLD, size, "")
		end
		b.value = opt.value
		b:SetScript("OnClick", function()
			f:SetValue(opt.value, true)
		end)
		f.buttons[i] = b
	end
	function f.SetValue(self, v, user)
		self.value = v
		for _, b in ipairs(self.buttons) do
			if b.value == v then
				b.sel:Show()
				T.TextColor(b.label, C.onAccent, 1)
				b.label:SetShadowColor(1, 1, 1, 0.2)
			else
				b.sel:Hide()
				T.TextColor(b.label, C.muted, 1)
				b.label:SetShadowColor(0, 0, 0, 0.85)
			end
		end
		if user and onChange then
			onChange(v)
		end
	end
	f:SetValue(options[1].value)
	return f
end

-- Text tabs with one gold underline that slides to the selected tab.
function T.Tabs(parent, names, onSelect)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(28)
	bar.tabs = {}
	bar.under = T.Solid(bar, C.gold, "ARTWORK", 2)
	bar.under:SetHeight(2)
	bar.glow = T.Media(bar, "glow", "BACKGROUND")
	T.Tint(bar.glow, C.gold, 0.22)
	bar.glow:SetHeight(26)
	local x = 0
	for i, name in ipairs(names) do
		local b = CreateFrame("Button", nil, bar)
		b.label = T.Text(b, 11, T.FONT_BOLD, C.muted)
		b.label:SetPoint("CENTER", 0, 1)
		b.label:SetText(name)
		local w = math.max(64, math.floor(b.label:GetStringWidth() + 32))
		b:SetSize(w, 28)
		b:SetPoint("LEFT", x, 0)
		b.x, b.w = x, w
		x = x + w
		b:SetScript("OnEnter", function(self)
			if bar.selected ~= i then
				T.TextColor(self.label, C.text, 1)
			end
		end)
		b:SetScript("OnLeave", function(self)
			if bar.selected ~= i then
				T.TextColor(self.label, C.muted, 1)
			end
		end)
		b:SetScript("OnClick", function()
			if bar.selected ~= i then
				T.PlaySound("IG_CHARACTER_INFO_TAB")
			end
			bar:Select(i)
		end)
		bar.tabs[i] = b
	end
	bar:SetWidth(x)
	local function PlaceUnder(ux, uw)
		bar.ux, bar.uw = ux, uw
		bar.under:ClearAllPoints()
		bar.under:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", ux + 12, 0)
		bar.under:SetWidth(math.max(1, uw - 24))
		bar.glow:ClearAllPoints()
		bar.glow:SetPoint("BOTTOM", bar, "BOTTOMLEFT", ux + uw / 2, -10)
		bar.glow:SetWidth(uw + 10)
	end
	function bar.Select(self, i)
		local changed = self.selected ~= i
		self.selected = i
		local target = self.tabs[i]
		self.under:Show()
		self.glow:Show()
		if target and changed then
			if self.ux then
				local fx, fw = self.ux, self.uw
				T.Tween(self.under, 0.24, function(p)
					PlaceUnder(fx + (target.x - fx) * p, fw + (target.w - fw) * p)
				end)
			else
				PlaceUnder(target.x, target.w)
			end
		end
		for j, b in ipairs(self.tabs) do
			if j == i then
				T.TextColor(b.label, C.goldHi, 1)
			else
				T.TextColor(b.label, C.muted, 1)
			end
		end
		if onSelect then
			onSelect(i)
		end
	end
	return bar
end

-- A rounded-feeling "pill": dark panel with a coloured border and centred text.
function T.Pill(parent, w, h, c)
	local p = T.Panel(parent, { 0, 0, 0, 0.45 }, T.D(c, 0.55))
	p:SetSize(w, h)
	p.text = T.Text(p, 11, T.FONT_BODY, C.text)
	p.text:SetPoint("CENTER")
	function p.SetAccent(self, col)
		T.BorderColor(self.border, T.D(col, 0.55))
	end
	return p
end

-- Plays the first sound key this client knows: T.PlaySound("LFG_REWARDS", "IG_QUEST_LIST_COMPLETE").
function T.PlaySound(...)
	if not SOUNDKIT then
		return
	end
	for i = 1, select("#", ...) do
		local id = SOUNDKIT[(select(i, ...))]
		if id then
			pcall(PlaySound, id)
			return
		end
	end
end

-- Win/loss stings: our own mp3s on the Master channel (so they play with music off).
-- Returns true if the file started; only one sting plays at a time.
local stingHandle
function T.StopSting()
	if stingHandle and StopSound then
		pcall(StopSound, stingHandle, 500)
	end
	stingHandle = nil
end

function T.PlaySting(file)
	T.StopSting()
	if not PlaySoundFile then
		return false
	end
	local ok, willPlay, handle = pcall(PlaySoundFile, T.MEDIA .. file, "Master")
	if ok and willPlay then
		stingHandle = handle
		return true
	end
	return false
end

-- ---------------------------------------------------------------------------
-- Window dressing: gold corner ornaments, an inner glow along the edges, film grain and a gold rim.
-- ---------------------------------------------------------------------------
function T.Dress(f, opts)
	opts = opts or {}
	local cs = opts.corner or 30
	local gold = opts.color or C.gold
	local grain = T.Tex(f, "BACKGROUND", -4)
	grain:SetAllPoints()
	grain:SetTexture(T.MEDIA .. "grain", "REPEAT", "REPEAT")
	if grain.SetHorizTile then
		grain:SetHorizTile(true)
		grain:SetVertTile(true)
	end
	grains[grain] = opts.grain or 0.4
	grain:SetAlpha((opts.grain or 0.4) * T.grain)

	local depth = opts.edge or 26
	local function edge(p1, p2, horiz, size)
		local t = T.Tex(f, "BACKGROUND", -3)
		t:SetPoint(p1)
		t:SetPoint(p2)
		if horiz then
			t:SetHeight(size)
		else
			t:SetWidth(size)
		end
		return t
	end
	local a = opts.edgeAlpha or 0.07
	local glowC = T.D(gold, a)
	local none = T.D(gold, 0)
	T.Gradient(edge("TOPLEFT", "TOPRIGHT", true, depth), "VERTICAL", none, glowC)
	T.Gradient(edge("BOTTOMLEFT", "BOTTOMRIGHT", true, depth), "VERTICAL", glowC, none)
	T.Gradient(edge("TOPLEFT", "BOTTOMLEFT", false, depth), "HORIZONTAL", glowC, none)
	T.Gradient(edge("TOPRIGHT", "BOTTOMRIGHT", false, depth), "HORIZONTAL", none, glowC)

	-- One top-left ornament, mirrored into the other corners with texture coordinates.
	local corners = {}
	local spots = {
		{ "TOPLEFT", 3, -3, 0, 1, 0, 1 },
		{ "TOPRIGHT", -3, -3, 1, 0, 0, 1 },
		{ "BOTTOMLEFT", 3, 3, 0, 1, 1, 0 },
		{ "BOTTOMRIGHT", -3, 3, 1, 0, 1, 0 },
	}
	for i, s in ipairs(spots) do
		local t = T.Media(f, "corner", "OVERLAY", 6)
		t:SetSize(cs, cs)
		t:SetPoint(s[1], s[2], s[3])
		t:SetTexCoord(s[4], s[5], s[6], s[7])
		T.Tint(t, gold, opts.cornerAlpha or 0.85)
		t:SetShown(T.corners)
		corners[i] = t
		T.RememberCorner(t)
	end
	f.corners = corners
	return corners
end

-- ---------------------------------------------------------------------------
-- Tweens: one shared OnUpdate drives every UI transition.
-- ---------------------------------------------------------------------------
local tweens = {}
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self)
	local now = GetTime()
	local any = false
	for key, tw in pairs(tweens) do
		any = true
		local t = (now - tw.start) / tw.dur
		if t >= 0 then
			if t >= 1 then
				tweens[key] = nil
				tw.step(1)
				if tw.done then
					tw.done()
				end
			else
				tw.step(tw.ease and tw.ease(t) or t)
			end
		end
	end
	if not any then
		self:Hide()
	end
end)

function T.EaseOut(t)
	local u = 1 - t
	return 1 - u * u * u
end

function T.EaseInOut(t)
	if t < 0.5 then
		return 4 * t * t * t
	end
	local u = -2 * t + 2
	return 1 - u * u * u / 2
end

-- A tween keyed by `key`: starting another with the same key replaces it. step(p) gets eased progress 0..1.
function T.Tween(key, dur, step, opts)
	opts = opts or {}
	tweens[key] = {
		start = GetTime() + (opts.delay or 0),
		dur = math.max(dur, 0.001),
		step = step,
		done = opts.done,
		ease = opts.ease == nil and T.EaseOut or opts.ease or nil,
	}
	driver:Show()
end

function T.StopTween(key)
	tweens[key] = nil
end

-- Fade a region to an alpha. A region's "resting" alpha can be set as region.baseAlpha (buttons do this).
function T.FadeTo(region, alpha, dur, delay)
	local from = region:GetAlpha()
	T.Tween(region, dur or 0.15, function(p)
		region:SetAlpha(from + (alpha - from) * p)
	end, { delay = delay })
end

-- Page entrance: the page drifts up a few pixels while its pieces fade in one after another.
-- A child with several children of its own (a list) cascades its rows instead of fading as one block.
local function Kids(f)
	local out = {}
	for _, k in ipairs({ f:GetChildren() }) do
		if k:IsShown() then
			out[#out + 1] = k
		end
	end
	return out
end

function T.Enter(page)
	if not page.enterAnim then
		page.enterAnim = T.SlideIn(page, 0, -10, 0.26)
	end
	page.enterAnim:Stop()
	page.enterAnim:Play()
	local list = {}
	for _, k in ipairs(Kids(page)) do
		local sub = Kids(k)
		if #sub >= 4 and not k:IsObjectType("Button") then
			for _, s in ipairs(sub) do
				list[#list + 1] = s
			end
		else
			list[#list + 1] = k
		end
	end
	local delay = 0
	for _, region in ipairs(list) do
		local target = region.baseAlpha or region:GetAlpha()
		region:SetAlpha(0)
		local r = region
		T.Tween(r, 0.22, function(p)
			r:SetAlpha((r.baseAlpha or target) * p)
		end, { delay = delay })
		delay = math.min(delay + 0.025, 0.35)
	end
end

-- ---------------------------------------------------------------------------
-- Themes: presets, fonts, and applying a theme (palette, background opacity, texture, corners, fonts).
-- ---------------------------------------------------------------------------
-- The colours a player can change, in the order the SETTINGS page lists them.
T.COLOR_KEYS = {
	{ "bg", "Window background" },
	{ "panel", "Panels and cards" },
	{ "line", "Lines and borders" },
	{ "gold", "Accent" },
	{ "goldHi", "Accent, light" },
	{ "goldDim", "Accent, dark" },
	{ "onAccent", "Text on accent buttons" },
	{ "text", "Text" },
	{ "muted", "Secondary text" },
	{ "dim", "Faint text" },
	{ "green", "Wins and gains" },
	{ "red", "Losses and busts" },
	{ "blue", "Remote and info" },
}

T.FONTS = {
	{ key = "cinzel", name = "Cinzel", path = T.MEDIA .. "Fonts\\Cinzel-Bold.ttf" },
	{ key = "game", name = "Game font", path = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" },
	{ key = "friz", name = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
	{ key = "arialn", name = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
	{ key = "morpheus", name = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
	{ key = "skurri", name = "Skurri", path = "Fonts\\SKURRI.TTF" },
}
local function FontPath(key)
	for _, f in ipairs(T.FONTS) do
		if f.key == key then
			return f.path
		end
	end
	return nil
end
function T.FontName(key)
	for _, f in ipairs(T.FONTS) do
		if f.key == key then
			return f.name
		end
	end
	return key or "?"
end

-- The palette as it ships, kept to fill in anything a theme leaves out.
local DEFAULT = {}
for k, c in pairs(C) do
	DEFAULT[k] = { c[1], c[2], c[3], c[4] }
end
T.DEFAULT_COLORS = DEFAULT

-- Presets list only what differs from the default palette.
T.PRESETS = {
	{ name = "Gaslight Gold", colors = {} },
	{ name = "Glass", bgAlpha = 0.72, grain = 0, corners = false, colors = {} },
	{ name = "Frost", colors = {
		bg = { 0.035, 0.050, 0.075 }, panel = { 0.060, 0.085, 0.120 },
		gold = { 0.45, 0.78, 1.00 }, goldHi = { 0.75, 0.92, 1.00 }, goldDim = { 0.18, 0.36, 0.55 },
		onAccent = { 0.02, 0.06, 0.12 }, blue = { 0.72, 0.58, 1.00 },
		text = { 0.92, 0.95, 1.00 }, muted = { 0.68, 0.76, 0.86 }, dim = { 0.47, 0.54, 0.64 },
	} },
	{ name = "Blood Moon", fontTitle = "morpheus", colors = {
		bg = { 0.060, 0.030, 0.035 }, panel = { 0.100, 0.050, 0.055 },
		gold = { 0.92, 0.30, 0.30 }, goldHi = { 1.00, 0.62, 0.55 }, goldDim = { 0.48, 0.12, 0.12 },
		onAccent = { 0.12, 0.02, 0.02 }, red = { 1.00, 0.52, 0.18 },
		text = { 0.96, 0.92, 0.92 }, muted = { 0.80, 0.70, 0.70 }, dim = { 0.58, 0.48, 0.48 },
	} },
	{ name = "Fel Fire", colors = {
		bg = { 0.030, 0.050, 0.035 }, panel = { 0.050, 0.085, 0.060 },
		gold = { 0.55, 0.95, 0.30 }, goldHi = { 0.80, 1.00, 0.60 }, goldDim = { 0.22, 0.45, 0.12 },
		onAccent = { 0.04, 0.10, 0.02 }, green = { 0.35, 0.85, 0.95 },
		text = { 0.92, 0.97, 0.92 }, muted = { 0.70, 0.80, 0.72 }, dim = { 0.48, 0.58, 0.50 },
	} },
	{ name = "Arcane", colors = {
		bg = { 0.045, 0.035, 0.070 }, panel = { 0.075, 0.060, 0.110 },
		gold = { 0.75, 0.55, 1.00 }, goldHi = { 0.90, 0.80, 1.00 }, goldDim = { 0.35, 0.22, 0.55 },
		onAccent = { 0.08, 0.03, 0.14 }, blue = { 0.40, 0.80, 1.00 },
		text = { 0.94, 0.92, 0.98 }, muted = { 0.76, 0.72, 0.84 }, dim = { 0.54, 0.50, 0.62 },
	} },
	{ name = "Silver", fontTitle = "friz", colors = {
		bg = { 0.060, 0.060, 0.065 }, panel = { 0.090, 0.090, 0.100 },
		gold = { 0.80, 0.82, 0.86 }, goldHi = { 0.96, 0.97, 1.00 }, goldDim = { 0.40, 0.42, 0.46 },
		onAccent = { 0.06, 0.06, 0.07 },
	} },
}

local function Copy3(c)
	return { tonumber(c[1]) or 0, tonumber(c[2]) or 0, tonumber(c[3]) or 0 }
end

-- A complete theme (every colour filled in) from a preset or a saved theme.
function T.FullTheme(src)
	src = src or T.PRESETS[1]
	local th = {
		colors = {},
		bgAlpha = tonumber(src.bgAlpha) or DEFAULT.bg[4],
		grain = tonumber(src.grain) or 1,
		corners = src.corners ~= false,
		fontTitle = FontPath(src.fontTitle) and src.fontTitle or "cinzel",
		fontBody = FontPath(src.fontBody) and src.fontBody or "game",
	}
	for _, kv in ipairs(T.COLOR_KEYS) do
		local key = kv[1]
		local c = src.colors and src.colors[key]
		th.colors[key] = (type(c) == "table") and Copy3(c) or Copy3(DEFAULT[key])
	end
	return th
end

function T.CopyTheme(th)
	local out = T.FullTheme(th)
	out.name = th.name
	return out
end

-- Change the palette in place and redraw everything.
function T.ApplyTheme(th)
	th = T.FullTheme(th)
	for _, kv in ipairs(T.COLOR_KEYS) do
		local key = kv[1]
		local c, src = C[key], th.colors[key]
		c[1], c[2], c[3] = Clamp01(src[1]), Clamp01(src[2]), Clamp01(src[3])
	end
	C.bg[4] = math.max(0.15, Clamp01(th.bgAlpha))
	-- the second panel tone and the strong line follow the ones you pick
	for i = 1, 3 do
		C.panel2[i] = Clamp01(C.panel[i] * 1.33 + 0.003)
		C.lineStrong[i] = C.line[i]
	end
	C.lineStrong[4] = math.min(1, (C.line[4] or 0.07) * 2)
	T.grain = math.max(0, math.min(2, th.grain))
	T.corners = th.corners
	-- Fonts. The engine tells title text from body text by its font path, so the two paths must differ even when the
	-- same font is picked for both; WoW's file paths ignore case, so the title path is upper-cased in that case.
	local title, body = FontPath(th.fontTitle), FontPath(th.fontBody)
	if title:lower() == body:lower() then
		title = title:upper()
	end
	T.FONT_TITLE, T.FONT_BODY, T.FONT_BOLD = title, body, body
	T.Repaint()
end

-- Swap the shipped palette's colour codes in a string for the current theme's (for text coloured at load time).
function T.Recolor(text)
	if type(text) ~= "string" then
		return text
	end
	return (text:gsub("|c(%x%x%x%x%x%x%x%x)", function(code)
		code = code:lower()
		for key, d in pairs(DEFAULT) do
			if C[key] and T.Hex(d):sub(3):lower() == code then
				return T.Hex(C[key])
			end
		end
		return "|c" .. code
	end))
end
