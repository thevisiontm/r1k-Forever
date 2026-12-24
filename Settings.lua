-- Rand1000 Settings: the SETTINGS page behind the gear. Compact mode, themes (built-in presets and your own saved
-- ones), every palette colour, fonts, background opacity, texture, corner ornaments and the size of both windows.

local _, ns = ...
local T = ns.T
local C = T.C
local UI = ns.UI
local Compact = ns.Compact

local page = UI.NewPage("settings")
local LX, LW = 18, 268   -- left column
local RX, RW = 312, 270  -- right column

local widgets = {} -- everything with an Update() to run when the page refreshes
local function Track(w)
	widgets[#widgets + 1] = w
	return w
end

-- ===========================================================================
-- Theme state
-- ===========================================================================
-- ns.db.theme      the theme in use (every colour filled in)
-- ns.db.themeName  the preset or saved theme it came from; nil once you change something
-- ns.db.themeBase  the theme your changes started from (RESET goes back to it)
-- ns.db.themes     your saved themes, by name
local applyPending = false

local function ApplyNow()
	applyPending = false
	T.ApplyTheme(ns.db.theme)
	ns.Refresh()
end

-- Colour pickers fire many times a second while dragging; draw at most once per frame or so.
local function ApplySoon()
	if applyPending then
		return
	end
	applyPending = true
	C_Timer.After(0.03, ApplyNow)
end

local function IsPreset(name)
	for _, p in ipairs(T.PRESETS) do
		if p.name == name then
			return p
		end
	end
	return nil
end

-- Built-in themes first, then saved ones (A to Z).
local function ThemeList()
	local list = {}
	for _, p in ipairs(T.PRESETS) do
		list[#list + 1] = { name = p.name, src = p }
	end
	local saved = {}
	for name in pairs(ns.db.themes or {}) do
		if not IsPreset(name) then
			saved[#saved + 1] = name
		end
	end
	table.sort(saved, function(a, b)
		return a:lower() < b:lower()
	end)
	for _, name in ipairs(saved) do
		list[#list + 1] = { name = name, src = ns.db.themes[name], saved = true }
	end
	return list
end

local function SelectTheme(name)
	local src = IsPreset(name) or (ns.db.themes and ns.db.themes[name])
	if not src then
		name, src = T.PRESETS[1].name, T.PRESETS[1]
	end
	ns.db.theme = T.FullTheme(src)
	ns.db.themeName = name
	ns.db.themeBase = name
	ApplyNow()
end

-- Something on this page changed the theme: it is now a custom one until it is saved.
local function Edited(soon)
	if ns.db.themeName then
		ns.db.themeBase = ns.db.themeName
	end
	ns.db.themeName = nil
	if soon then
		ApplySoon()
	else
		ApplyNow()
	end
end

local function StepTheme(dir)
	local list = ThemeList()
	local cur = ns.db.themeName or ns.db.themeBase
	local idx = 0
	for i, it in ipairs(list) do
		if it.name == cur then
			idx = i
		end
	end
	if ns.db.themeName == nil and dir > 0 and idx > 0 then
		-- a changed theme sits "on" its base: the first step forward lands on the base itself
		dir = 0
	end
	idx = ((idx - 1 + dir) % #list) + 1
	SelectTheme(list[idx].name)
end

-- ===========================================================================
-- Small widgets
-- ===========================================================================
local function Check(x, y, w, label, get, set)
	local b = CreateFrame("Button", nil, page)
	b:SetSize(w, 20)
	b:SetPoint("TOPLEFT", x, y)
	local box = T.Panel(b, { 0, 0, 0, 0.5 }, { 1, 1, 1, 0.22 })
	box:SetSize(14, 14)
	box:SetPoint("LEFT", 0, 0)
	local mark = T.Media(box, "check", "OVERLAY")
	mark:SetSize(10, 10)
	mark:SetPoint("CENTER")
	T.Tint(mark, C.goldHi, 1)
	local fs = T.Text(b, 11, T.FONT_BODY, C.text)
	fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
	fs:SetText(label)
	local hl = T.Solid(b, { 1, 1, 1, 0.04 }, "HIGHLIGHT")
	hl:SetPoint("TOPLEFT", -4, 1)
	hl:SetPoint("BOTTOMRIGHT", 4, -1)
	function b.Update()
		mark:SetShown(get() and true or false)
	end
	b:SetScript("OnClick", function()
		local v = not get()
		T.PlaySound(v and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
		set(v)
		b.Update()
	end)
	return Track(b)
end

-- [<]  text  [>]
local function Stepper(x, y, w, getText, onStep)
	local f = CreateFrame("Frame", nil, page)
	f:SetSize(w, 24)
	f:SetPoint("TOPLEFT", x, y)
	local bg = T.Solid(f, { 0, 0, 0, 0.35 }, "BACKGROUND")
	bg:SetAllPoints()
	T.Border(f, C.lineStrong)
	local prev = T.Button(f, "<", 26, 24, "ghost", function()
		T.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
		onStep(-1)
	end, 12)
	prev:SetPoint("LEFT")
	local nextB = T.Button(f, ">", 26, 24, "ghost", function()
		T.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
		onStep(1)
	end, 12)
	nextB:SetPoint("RIGHT")
	local fs = T.Text(f, 11, T.FONT_BODY, C.goldHi)
	fs:SetPoint("CENTER")
	function f.Update()
		T.FitText(fs, getText(), w - 60, T.FONT_BODY, 11, nil, 9)
	end
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		onStep(delta > 0 and -1 or 1)
	end)
	return Track(f)
end

-- Label and value on one line, a slider under them. apply runs when the value changes (or on release, if late).
local function Slider(x, y, w, label, min, max, step, fmt, get, apply, late)
	local f = CreateFrame("Frame", nil, page)
	f:SetSize(w, 32)
	f:SetPoint("TOPLEFT", x, y)
	local l = T.Text(f, 10, T.FONT_BODY, C.muted)
	l:SetPoint("TOPLEFT")
	l:SetText(label)
	local v = T.Text(f, 10, T.FONT_BODY, C.goldHi)
	v:SetPoint("TOPRIGHT")
	local sl = CreateFrame("Slider", nil, f)
	sl:SetOrientation("HORIZONTAL")
	sl:SetSize(w, 14)
	sl:SetPoint("TOPLEFT", 0, -16)
	sl:SetMinMaxValues(min, max)
	sl:SetValueStep(step)
	if sl.SetObeyStepOnDrag then
		sl:SetObeyStepOnDrag(true)
	end
	sl:EnableMouse(true)
	local track = T.Solid(sl, { 1, 1, 1, 0.10 }, "BACKGROUND")
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	local thumb = T.Tex(sl, "OVERLAY")
	thumb:SetSize(8, 14)
	T.Fill(thumb, C.gold, 1)
	sl:SetThumbTexture(thumb)
	local fillBar = T.Tex(sl, "ARTWORK")
	fillBar:SetPoint("LEFT", track, "LEFT")
	fillBar:SetPoint("RIGHT", thumb, "CENTER")
	fillBar:SetHeight(4)
	T.Gradient(fillBar, "HORIZONTAL", C.goldDim, C.gold)
	local updating = false
	local function Show(val)
		v:SetText(fmt(val))
	end
	sl:SetScript("OnValueChanged", function(_, val)
		val = math.floor(val / step + 0.5) * step
		Show(val)
		if updating then
			return
		end
		if late then
			f.pending = val
		else
			apply(val)
		end
	end)
	sl:SetScript("OnMouseUp", function()
		if late and f.pending then
			local val = f.pending
			f.pending = nil
			apply(val)
		end
	end)
	sl:EnableMouseWheel(true)
	sl:SetScript("OnMouseWheel", function(self, delta)
		local val = math.max(min, math.min(max, (get() or min) + delta * step))
		updating = true
		self:SetValue(val)
		updating = false
		Show(val)
		apply(val)
	end)
	function f.Update()
		local val = get() or min
		updating = true
		sl:SetValue(val)
		updating = false
		Show(val)
	end
	return Track(f)
end

local function Percent(v)
	return ("%d%%"):format(math.floor(v * 100 + 0.5))
end

-- ===========================================================================
-- Left column: compact mode, theme, look
-- ===========================================================================
UI.SectionTitle(page, "COMPACT MODE", LX, -12)
local function DbCheck(y, key, label)
	return Check(LX, y, LW, label, function()
		return ns.db and ns.db[key]
	end, function(v)
		Compact.Set(key, v)
	end)
end
DbCheck(-28, "compact", "Compact mode")
DbCheck(-48, "compactDungeon", "Switch to compact in dungeons")
DbCheck(-68, "compactRaid", "Switch to compact in raids")
DbCheck(-88, "compactCombat", "Switch to compact in combat")
Check(LX, -108, LW, "Win and loss music", function()
	return ns.db and ns.db.stings ~= false
end, function(v)
	Compact.Set("stings", v)
end)

UI.SectionTitle(page, "THEME", LX, -140)
Stepper(LX, -156, LW, function()
	if ns.db.themeName then
		return ns.db.themeName
	end
	return (ns.db.themeBase or "Custom") .. "  (changed)"
end, StepTheme)

local nameInput = T.Input(page, 150, 22, false, 24, "Name your theme")
nameInput:SetPoint("TOPLEFT", LX, -186)
local status = T.Text(page, 9, T.FONT_BODY, C.dim)
status:SetPoint("TOPLEFT", LX, -216)
status:SetWidth(LW - 70)
status:SetJustifyH("LEFT")

local function SaveTheme()
	local name = (nameInput:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then
		name = ns.db.themeName and not IsPreset(ns.db.themeName) and ns.db.themeName or ""
	end
	if name == "" then
		ns.Print("Type a name for your theme, then press SAVE.")
		nameInput:SetFocus()
		return
	end
	if IsPreset(name) then
		ns.Print(("\"%s\" is a built-in theme. Pick another name."):format(name))
		return
	end
	ns.db.themes = ns.db.themes or {}
	local copy = T.CopyTheme(ns.db.theme)
	copy.name = nil
	ns.db.themes[name] = copy
	ns.db.themeName = name
	ns.db.themeBase = name
	nameInput:SetText("")
	nameInput:ClearFocus()
	ns.Print(("Theme \"%s\" saved."):format(name))
	ns.Refresh()
end
nameInput:SetScript("OnEnterPressed", SaveTheme)

local saveBtn = T.Button(page, "SAVE", 56, 22, "gold", SaveTheme, 9)
saveBtn:SetPoint("TOPLEFT", LX + 154, -186)
local deleteBtn = T.Button(page, "DELETE", 54, 22, "danger", function()
	local name = ns.db.themeName
	if name and ns.db.themes and ns.db.themes[name] then
		ns.db.themes[name] = nil
		ns.Print(("Theme \"%s\" deleted."):format(name))
		SelectTheme(T.PRESETS[1].name)
	end
end, 9)
deleteBtn:SetPoint("TOPLEFT", LX + 214, -186)
local resetBtn = T.Button(page, "RESET", 64, 20, "ghost", function()
	SelectTheme(ns.db.themeName or ns.db.themeBase or T.PRESETS[1].name)
end, 9)
resetBtn:SetPoint("TOPRIGHT", page, "TOPLEFT", LX + LW, -212)
Track({ Update = function()
	local name = ns.db.themeName
	local saved = name and ns.db.themes and ns.db.themes[name] and not IsPreset(name)
	if not name then
		status:SetText("Changed: name it and SAVE.")
		T.TextColor(status, C.gold, 1)
	elseif saved then
		status:SetText("Your own theme.")
		T.TextColor(status, C.dim, 1)
	else
		status:SetText("Built-in theme.")
		T.TextColor(status, C.dim, 1)
	end
	if saved then
		deleteBtn:Enable()
	else
		deleteBtn:Disable()
	end
	if name then
		resetBtn:Disable()
	else
		resetBtn:Enable()
	end
end })

UI.SectionTitle(page, "LOOK", LX, -244)
local function FontStepper(y, label, field)
	local l = T.Text(page, 10, T.FONT_BODY, C.muted)
	l:SetPoint("TOPLEFT", LX, y - 6)
	l:SetText(label)
	Stepper(LX + 88, y, LW - 88, function()
		return T.FontName(ns.db.theme[field])
	end, function(dir)
		local idx = 1
		for i, f in ipairs(T.FONTS) do
			if f.key == ns.db.theme[field] then
				idx = i
			end
		end
		idx = ((idx - 1 + dir) % #T.FONTS) + 1
		ns.db.theme[field] = T.FONTS[idx].key
		Edited()
	end)
end
FontStepper(-260, "Title font", "fontTitle")
FontStepper(-288, "Text font", "fontBody")
Check(LX, -316, LW, "Corner ornaments", function()
	return ns.db.theme.corners ~= false
end, function(v)
	ns.db.theme.corners = v
	Edited()
end)
Slider(LX, -342, LW, "Background opacity", 0.2, 1, 0.05, Percent, function()
	return ns.db.theme.bgAlpha
end, function(v)
	ns.db.theme.bgAlpha = v
	Edited(true)
end)
Slider(LX, -378, LW, "Texture", 0, 2, 0.1, Percent, function()
	return ns.db.theme.grain
end, function(v)
	ns.db.theme.grain = v
	Edited(true)
end)

-- ===========================================================================
-- Right column: colours and window sizes
-- ===========================================================================
UI.SectionTitle(page, "COLOURS", RX, -12)
local backBtn = T.Button(page, "BACK", 74, 22, "ghost", function()
	ns.BackFromExtraPage()
end, 9)
backBtn:SetPoint("TOPRIGHT", -16, -8)

local function ToHex(c)
	return ("%02X%02X%02X"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end
local function FromHex(text)
	local h = (text or ""):gsub("^%s*#?", ""):gsub("%s+$", "")
	if not h:match("^%x%x%x%x%x%x$") then
		return nil
	end
	return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end

local function SetColor(key, c)
	ns.db.theme.colors[key] = { T.Clamp01(c[1]), T.Clamp01(c[2]), T.Clamp01(c[3]) }
	Edited(true)
end

local function OpenPicker(key)
	local c = ns.db.theme.colors[key]
	local old = { c[1], c[2], c[3] }
	local function Picked()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		SetColor(key, { r, g, b })
	end
	local function Cancel()
		SetColor(key, old)
	end
	if not ColorPickerFrame then
		ns.Print("Type the colour as a hex code (like F5C452) in the box and press Enter.")
		return
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({
			r = c[1], g = c[2], b = c[3], hasOpacity = false,
			swatchFunc = Picked, cancelFunc = Cancel,
		})
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func = Picked
		ColorPickerFrame.cancelFunc = Cancel
		ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
		ColorPickerFrame:Show()
	end
end

local ROW_H = 22
for i, kv in ipairs(T.COLOR_KEYS) do
	local key, label = kv[1], kv[2]
	local y = -30 - (i - 1) * ROW_H
	local row = CreateFrame("Button", nil, page)
	row:SetSize(RW - 72, ROW_H - 2)
	row:SetPoint("TOPLEFT", RX, y)
	local frameBox = T.Panel(row, { 0, 0, 0, 0.6 }, { 1, 1, 1, 0.30 })
	frameBox:SetSize(28, 14)
	frameBox:SetPoint("LEFT")
	local swatch = T.Tex(frameBox, "ARTWORK")
	swatch:SetPoint("TOPLEFT", 2, -2)
	swatch:SetPoint("BOTTOMRIGHT", -2, 2)
	T.Fill(swatch, C[key], 1) -- the palette colour itself, so it repaints with the theme
	local fs = T.Text(row, 10, T.FONT_BODY, C.text)
	fs:SetPoint("LEFT", frameBox, "RIGHT", 8, 0)
	fs:SetText(label)
	local hl = T.Solid(row, { 1, 1, 1, 0.04 }, "HIGHLIGHT")
	hl:SetAllPoints()
	row:SetScript("OnClick", function()
		T.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
		OpenPicker(key)
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(label)
		GameTooltip:AddLine("Click to pick a colour, or type a hex code in the box.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	local hex = T.Input(page, 66, 18, false, 7)
	hex:SetPoint("TOPLEFT", RX + RW - 66, y - 1)
	pcall(T.SetFont, hex, T.FONT_BODY, 10)
	hex:SetScript("OnEnterPressed", function(self)
		local c = FromHex(self:GetText())
		self:ClearFocus()
		if c then
			SetColor(key, c)
		else
			ns.Print("Colours are six hex digits, like F5C452.")
			self:SetText(ToHex(ns.db.theme.colors[key]))
		end
	end)
	Track({ Update = function()
		if not hex:HasFocus() then
			hex:SetText(ToHex(ns.db.theme.colors[key]))
		end
	end })
end

local sizeY = -30 - #T.COLOR_KEYS * ROW_H - 12
UI.SectionTitle(page, "SIZE", RX, sizeY)
local function ScaleText(v)
	return ("%d%%"):format(math.floor(v * 100 + 0.5))
end
local function ApplyScales()
	UI.main:SetScale(ns.db.scale or 1)
	if Compact.frame then
		Compact.frame:SetScale(ns.db.compactScale or 1)
	end
end
Slider(RX, sizeY - 18, RW, "Full window", 0.6, 1.4, 0.05, ScaleText, function()
	return ns.db.scale or 1
end, function(v)
	ns.db.scale = v
	ApplyScales()
end, true)
Slider(RX, sizeY - 54, RW, "Compact window", 0.6, 1.6, 0.05, ScaleText, function()
	return ns.db.compactScale or 1
end, function(v)
	ns.db.compactScale = v
	ApplyScales()
end, true)

-- ===========================================================================
-- Refresh and load
-- ===========================================================================
function ns.RefreshSettings()
	if not ns.db or not ns.db.theme then
		return
	end
	for _, w in ipairs(widgets) do
		w.Update()
	end
end
Compact.onChange = function()
	if page:IsShown() then
		ns.RefreshSettings()
	end
end

local origOnLoaded = ns.OnLoaded
function ns.OnLoaded()
	origOnLoaded()
	if type(ns.db.themes) ~= "table" then
		ns.db.themes = {}
	end
	if type(ns.db.theme) == "table" then
		ns.db.theme = T.FullTheme(ns.db.theme)
	else
		ns.db.theme = T.FullTheme(T.PRESETS[1])
		ns.db.themeName = T.PRESETS[1].name
	end
	if ns.db.themeName and not (IsPreset(ns.db.themeName) or ns.db.themes[ns.db.themeName]) then
		ns.db.themeName = nil
	end
	local ok, err = pcall(T.ApplyTheme, ns.db.theme)
	if not ok then
		ns.Print("Could not apply your theme, so the default is back: " .. tostring(err))
		ns.db.theme = T.FullTheme(T.PRESETS[1])
		ns.db.themeName = T.PRESETS[1].name
		T.ApplyTheme(ns.db.theme)
	end
	ApplyScales()
end

-- /r1k theme [name]: list the themes, or switch to one.
local origSlash = SlashCmdList.RANDONEK
SlashCmdList.RANDONEK = function(input)
	local cmd, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
	if string.lower(cmd or "") == "theme" then
		if rest == "" then
			local names = {}
			for _, it in ipairs(ThemeList()) do
				names[#names + 1] = it.name
			end
			ns.Print("Themes: " .. table.concat(names, ", ") .. ". /r1k theme <name> switches.")
			return
		end
		for _, it in ipairs(ThemeList()) do
			if it.name:lower() == rest:lower() then
				SelectTheme(it.name)
				ns.Print(("Theme: %s."):format(it.name))
				return
			end
		end
		ns.Print(("No theme called \"%s\". /r1k theme lists them."):format(rest))
		return
	end
	origSlash(input)
end
