-- Rand1000 Theme: colours, fonts, media and the widget kit (panels, buttons, inputs, tabs, animations).

local _, ns = ...

local T = {}
ns.T = T

T.MEDIA = "Interface\\AddOns\\Rand1000\\Media\\"
T.WHITE = "Interface\\Buttons\\WHITE8X8"
-- Fonts. Body text uses Roboto Condensed Medium; labels, buttons and tabs use Roboto Condensed SemiBold
-- (static instances cut from the variable font; Apache 2.0, see Media\Fonts\LICENSE-Roboto.txt).
-- Cinzel (SIL Open Font License, see Media\Fonts\LICENSE-OFL.txt) stays for titles; Barlow Condensed Bold
-- only for the big roll number. Friz Quadrata is the fallback if a bundled file will not load.
T.FONT_TITLE = T.MEDIA .. "Fonts\\Cinzel-Bold.ttf"
T.FONT_BODY = T.MEDIA .. "Fonts\\RobotoCondensed-Medium.ttf"
T.FONT_BOLD = T.MEDIA .. "Fonts\\RobotoCondensed-SemiBold.ttf"
T.FONT_NUM = T.MEDIA .. "Fonts\\BarlowCondensed-Bold.ttf"
T.FONT_NARROW = "Fonts\\ARIALN.TTF"
T.FONT_FALLBACK = "Fonts\\FRIZQT__.TTF"

-- Barlow Condensed (big numbers) is smaller at the same size, so its sizes map up a step.
local function BarlowSize(n)
	if n <= 9 then
		return 11
	elseif n <= 11 then
		return 12
	elseif n <= 13 then
		return 14
	elseif n <= 15 then
		return 16
	elseif n <= 18 then
		return 19
	elseif n <= 22 then
		return 22
	end
	return math.floor(n * 1.08 + 0.5)
end

-- The client does not always draw a bundled font at the point size asked for, so measure each body font once:
-- ten "0"s are 5.00 em wide in Roboto Condensed Medium (5.03 in SemiBold). The ratio between that and what
-- the client reports corrects every size in that font.
local ZERO_EM = {}
local fix = {}
ZERO_EM[T.FONT_BODY], ZERO_EM[T.FONT_BOLD] = 5.00, 5.03
local function SizeFix(font)
	if fix[font] then
		return fix[font]
	end
	local probe = UIParent and UIParent:CreateFontString(nil, "BACKGROUND")
	if not probe then
		return 1
	end
	probe:Hide()
	if probe:SetFont(font, 20, "") == false then
		fix[font] = 1
		return 1
	end
	probe:SetText("0000000000")
	local w = probe:GetStringWidth()
	if not w or w < 1 then
		return 1 -- not measurable yet; try again next time
	end
	fix[font] = math.min(2, math.max(0.5, (ZERO_EM[font] * 20) / w))
	return fix[font]
end

local function ScaledSize(font, size)
	size = size or 12
	if font == T.FONT_NUM then
		return BarlowSize(size)
	elseif font == T.FONT_TITLE then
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
		return math.max(10, math.floor(size * SizeFix(font) + 0.5))
	end
	return size
end
T.ScaledSize = ScaledSize

-- Set a font string's font through the type scale, falling back to a Blizzard font if the file won't load.
function T.SetFont(fs, font, size, flags)
	font = font or T.FONT_BODY
	if fs:SetFont(font, ScaledSize(font, size), flags or "") == false then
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
}
T.C = C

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
	return parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
end

function T.Solid(parent, c, layer, sub)
	local t = T.Tex(parent, layer, sub)
	t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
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
	if tex.SetGradient and CreateColor then
		tex:SetGradient(orient, CreateColor(c1[1], c1[2], c1[3], c1[4] or 1), CreateColor(c2[1], c2[2], c2[3], c2[4] or 1))
	else
		tex:SetVertexColor(c2[1], c2[2], c2[3], c2[4] or 1)
	end
end

-- A 1px border made of four textures.
function T.Border(f, c, size)
	size = size or 1
	c = c or C.line
	local b = { list = {} }
	local function edge()
		local t = T.Solid(f, c, "BORDER", 7)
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
	function b.SetColor(r, g, bl, a)
		for _, t in ipairs(b.list) do
			t:SetColorTexture(r, g, bl, a or 1)
		end
	end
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
	T.Gradient(l, "HORIZONTAL", { c[1], c[2], c[3], 0 }, { c[1], c[2], c[3], 1 })
	T.Gradient(r, "HORIZONTAL", { c[1], c[2], c[3], 1 }, { c[1], c[2], c[3], 0 })
	l:SetHeight(height)
	r:SetHeight(height)
	return l, r
end

-- ---------------------------------------------------------------------------
-- Fonts
-- ---------------------------------------------------------------------------
function T.Text(parent, size, font, color, flags, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFontObject(GameFontHighlight)
	T.SetFont(fs, font, size, flags)
	color = color or C.text
	fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
	fs:SetShadowColor(0, 0, 0, 0.6)
	fs:SetShadowOffset(1, -1)
	fs:SetWordWrap(false)
	return fs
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
	gold = { bg1 = { 0.66, 0.45, 0.12 }, bg2 = { 1, 0.86, 0.48 }, text = { 0.13, 0.08, 0.02 }, border = { 1, 0.92, 0.65, 0.9 }, shadowText = false, glow = { 0.96, 0.72, 0.25, 0.55 } },
	ghost = { bg1 = { 1, 1, 1, 0.025 }, bg2 = { 1, 1, 1, 0.075 }, text = C.text, border = { 1, 1, 1, 0.16 }, glow = { 1, 1, 1, 0.10 } },
	green = { bg1 = { 0.10, 0.40, 0.20 }, bg2 = { 0.24, 0.72, 0.38 }, text = { 1, 1, 1 }, border = { 0.55, 1, 0.65, 0.65 }, glow = { 0.33, 0.87, 0.49, 0.40 } },
	red = { bg1 = { 0.40, 0.09, 0.09 }, bg2 = { 0.75, 0.22, 0.22 }, text = { 1, 1, 1 }, border = { 1, 0.55, 0.55, 0.6 }, glow = { 0.96, 0.33, 0.33, 0.40 } },
	danger = { bg1 = { 1, 0.3, 0.3, 0.03 }, bg2 = { 1, 0.3, 0.3, 0.10 }, text = { 1, 0.55, 0.55 }, border = { 1, 0.4, 0.4, 0.35 }, glow = { 0.96, 0.33, 0.33, 0.22 } },
}

T.ButtonStyles = STYLES

-- Recolour an existing button to another style (cards reuse their buttons).
function T.Restyle(b, style)
	local s = STYLES[style] or STYLES.ghost
	T.Gradient(b.bg, "VERTICAL", s.bg1, s.bg2)
	b.label:SetTextColor(s.text[1], s.text[2], s.text[3])
	if s.shadowText == false then
		b.label:SetShadowColor(1, 1, 1, 0.25)
	else
		b.label:SetShadowColor(0, 0, 0, 0.85)
	end
	b.border.SetColor(s.border[1], s.border[2], s.border[3], s.border[4] or 1)
	local gc = s.glow or { 1, 1, 1, 0.10 }
	b.glow:SetVertexColor(gc[1], gc[2], gc[3], gc[4] or 1)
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
	local gc = s.glow or { 1, 1, 1, 0.10 }
	b.glow:SetVertexColor(gc[1], gc[2], gc[3], gc[4] or 1)
	b.glow:SetAlpha(0)
	b.label = T.Text(b, fontSize or (h >= 36 and 15 or 11), T.FONT_BOLD, s.text)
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
	b.labelFont = T.FONT_BOLD
	b.labelSize = fontSize or (h >= 36 and 15 or 11)
	function b.FitLabel(self)
		local size = self.labelSize
		T.SetFont(self.label, self.labelFont, size)
		while size > 9 and self.label:GetStringWidth() > w - 16 do
			size = size - 1
			T.SetFont(self.label, self.labelFont, size)
		end
	end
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
			self[i]:SetColorTexture(C.goldHi[1], C.goldHi[2], C.goldHi[3], 1)
		end
	end)
	b:SetScript("OnLeave", function(self)
		for i = 1, 2 do
			self[i]:SetColorTexture(C.muted[1], C.muted[2], C.muted[3], 1)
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
	e:SetTextColor(C.text[1], C.text[2], C.text[3])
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
		self.border.SetColor(C.gold[1], C.gold[2], C.gold[3], 0.8)
	end)
	e:SetScript("OnEditFocusLost", function(self)
		self.border.SetColor(C.lineStrong[1], C.lineStrong[2], C.lineStrong[3], C.lineStrong[4])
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
				b.label:SetTextColor(0.13, 0.08, 0.02)
				b.label:SetShadowColor(1, 1, 1, 0.2)
			else
				b.sel:Hide()
				b.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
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
	bar.glow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.22)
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
				self.label:SetTextColor(C.text[1], C.text[2], C.text[3])
			end
		end)
		b:SetScript("OnLeave", function(self)
			if bar.selected ~= i then
				self.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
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
				b.label:SetTextColor(C.goldHi[1], C.goldHi[2], C.goldHi[3])
			else
				b.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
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
	local p = T.Panel(parent, { 0, 0, 0, 0.45 }, { c[1], c[2], c[3], 0.55 })
	p:SetSize(w, h)
	p.text = T.Text(p, 11, T.FONT_BODY, C.text)
	p.text:SetPoint("CENTER")
	function p.SetAccent(self, col)
		self.border.SetColor(col[1], col[2], col[3], 0.55)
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
	grain:SetAlpha(opts.grain or 0.4)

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
	local glowC = { gold[1], gold[2], gold[3], a }
	local none = { gold[1], gold[2], gold[3], 0 }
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
		t:SetVertexColor(gold[1], gold[2], gold[3], opts.cornerAlpha or 0.85)
		corners[i] = t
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
