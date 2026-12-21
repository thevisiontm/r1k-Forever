-- Rand1000 Cards: the pop-up cards for challenges, counter-offers, league invites and settle requests.
-- One card shows at a time; others wait in a queue.
--
-- ns.Cards.Show{ key, kind, title, text, big, pill, note, input = { default, label }, timeout, onTimeout,
--                buttons = { { text, style, fn(inputValue), input = true }, ... } }

local _, ns = ...
local T = ns.T
local C = T.C

local Cards = {}
ns.Cards = Cards

local queue = {}
local current

local card = CreateFrame("Frame", "Rand1000Card", UIParent)
card:SetSize(400, 236)
card:SetPoint("TOP", 0, -150)
card:SetFrameStrata("FULLSCREEN_DIALOG")
card:SetToplevel(true)
card:EnableMouse(true)
card:SetMovable(true)
card:RegisterForDrag("LeftButton")
card:SetScript("OnDragStart", card.StartMoving)
card:SetScript("OnDragStop", card.StopMovingOrSizing)
card:SetClampedToScreen(true)
card:Hide()

T.Shadow(card, 40, 0.85)
local bg = T.Solid(card, C.bg, "BACKGROUND", -7)
bg:SetAllPoints()
local sheen = T.Tex(card, "BACKGROUND", -6)
sheen:SetPoint("TOPLEFT")
sheen:SetPoint("TOPRIGHT")
sheen:SetHeight(120)
T.Gradient(sheen, "VERTICAL", { 0.2, 0.15, 0.05, 0 }, { 0.30, 0.22, 0.07, 0.45 })
T.Border(card, { 1, 1, 1, 0.12 })
T.Dress(card, { corner = 22, edge = 18 })

local lineL, lineR = T.Hairline(card, C.gold, 2)
lineL:SetPoint("TOPLEFT")
lineL:SetPoint("TOPRIGHT", card, "TOP")
lineR:SetPoint("TOPLEFT", card, "TOP")
lineR:SetPoint("TOPRIGHT")

local iconGlow = T.Media(card, "glow", "ARTWORK", 1)
iconGlow:SetSize(110, 110)
iconGlow:SetPoint("TOPLEFT", -16, 18)
iconGlow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.35)
local iconGlowPulse = T.PulseAlpha(iconGlow, 0.35, 1, 0.9)

local icon = T.Media(card, "emblem", "ARTWORK", 2)
icon:SetSize(46, 46)
icon:SetPoint("TOPLEFT", 19, -17)

local title = T.Text(card, 20, T.FONT_TITLE, C.goldHi)
title:SetPoint("TOPLEFT", 74, -18)

local text = T.Text(card, 12, T.FONT_BODY, C.text)
text:SetPoint("TOPLEFT", 74, -44)
text:SetWidth(300)
text:SetJustifyH("LEFT")

local big = T.Text(card, 26, T.FONT_TITLE, C.text)
big:SetPoint("TOP", 0, -78)
big:SetWidth(360)
big:SetWordWrap(true)
big:SetJustifyH("CENTER")

local pill = T.Pill(card, 200, 26, C.gold)
pill:SetPoint("TOP", big, "BOTTOM", 0, -10)

local note = T.Text(card, 10, T.FONT_BODY, C.muted)
note:SetPoint("TOP", pill, "BOTTOM", 0, -6)
note:SetWidth(360)
note:SetWordWrap(true)

local inputLabel = T.Text(card, 10, T.FONT_BODY, C.muted)
local input = T.Input(card, 110, 24, true, 8, "amount")
inputLabel:SetPoint("BOTTOMLEFT", 22, 66)
input:SetPoint("LEFT", inputLabel, "RIGHT", 8, 0)

local buttons = {}
for i = 1, 3 do
	buttons[i] = T.Button(card, "", 112, 30, "ghost")
end

-- Timer bar along the bottom.
local timerBg = T.Solid(card, { 1, 1, 1, 0.06 }, "ARTWORK")
timerBg:SetPoint("BOTTOMLEFT", 1, 1)
timerBg:SetPoint("BOTTOMRIGHT", -1, 1)
timerBg:SetHeight(3)
local timer = T.Tex(card, "ARTWORK", 1)
timer:SetPoint("BOTTOMLEFT", 1, 1)
timer:SetHeight(3)
T.Gradient(timer, "HORIZONTAL", C.goldDim, C.goldHi)

local enter = T.SlideIn(card, 0, -18, 0.32)

local function Restyle(b, style)
	T.Restyle(b, style)
end

local function Close(runTimeout)
	local c = current
	current = nil
	card:Hide()
	iconGlowPulse:Stop()
	if runTimeout and c and c.onTimeout then
		c.onTimeout()
	end
	local nextCard = table.remove(queue, 1)
	if nextCard then
		Cards.Show(nextCard)
	end
end

local function Present(c)
	current = c
	c.shownAt = GetTime()
	title:SetText(c.title or "")
	text:SetText(c.text or "")
	-- Long text (settle details) uses a smaller body font; names and numbers use the big title font.
	if c.kind == "settle" then
		T.SetFont(big, T.FONT_BODY, 15)
	else
		T.SetFont(big, T.FONT_TITLE, 26)
	end
	big:SetText(c.big or "")
	if c.pill then
		pill.text:SetText(c.pill)
		pill:SetWidth(math.max(160, pill.text:GetStringWidth() + 36))
		pill:Show()
	else
		pill:Hide()
	end
	note:SetText(c.note or "")

	-- Challenges show the full-colour emblem; league and settle cards use a gold-tinted icon.
	local iconName = (c.kind == "league" and "crown") or (c.kind == "settle" and "star") or "emblem"
	icon:SetTexture(T.MEDIA .. iconName)
	if iconName == "emblem" then
		icon:SetVertexColor(1, 1, 1)
	else
		icon:SetVertexColor(C.goldHi[1], C.goldHi[2], C.goldHi[3])
	end

	if c.input then
		inputLabel:SetText(c.input.label or "")
		input:SetText(c.input.default or "")
		inputLabel:Show()
		input:Show()
	else
		inputLabel:Hide()
		input:Hide()
	end

	local n = #(c.buttons or {})
	local width = 112
	local gap = 10
	local total = n * width + (n - 1) * gap
	for i, b in ipairs(buttons) do
		local spec = c.buttons and c.buttons[i]
		if spec then
			b:SetLabel(spec.text)
			Restyle(b, spec.style)
			b:ClearAllPoints()
			b:SetPoint("BOTTOMLEFT", (400 - total) / 2 + (i - 1) * (width + gap), 18)
			b:SetScript("OnClick", function()
				local value = input:GetText()
				current = nil -- answered: no timeout callback
				Close(false)
				if spec.fn then
					spec.fn(value)
				end
			end)
			b:Show()
		else
			b:Hide()
		end
	end

	-- Size the card to its content.
	local height = 170 + (c.pill and 36 or 0) + ((c.note and c.note ~= "") and 20 or 0) + (c.input and 40 or 0)
	if c.big and c.big:find("\n") then
		height = height + 22
	end
	card:SetHeight(height)

	card:Show()
	T.RefreshFonts(card)
	enter:Play()
	iconGlowPulse:Play()
	T.PlaySound(c.kind == "challenge" and "READY_CHECK" or "IG_PLAYER_INVITE")
end

card:SetScript("OnUpdate", function()
	local c = current
	if not c or not c.timeout then
		timer:Hide()
		return
	end
	local left = c.timeout - (GetTime() - c.shownAt)
	if left <= 0 then
		Close(true)
		return
	end
	timer:Show()
	timer:SetWidth(math.max(1, (card:GetWidth() - 2) * left / c.timeout))
end)

function Cards.Show(c)
	if current then
		if current.key == c.key then
			return
		end
		queue[#queue + 1] = c
		return
	end
	Present(c)
end

function Cards.Dismiss(key)
	if current and current.key == key then
		current = nil
		Close(false)
		return
	end
	for i = #queue, 1, -1 do
		if queue[i].key == key then
			table.remove(queue, i)
		end
	end
end
