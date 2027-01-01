-- Spicy Ninja Alerts: the look. The same looks as Spicy Kill Streaks, so the two sit together:
-- Classic WoW (the game's tooltips and gold text) and the Modern styles (Original, Hot sauce label,
-- Synthwave arcade, War room HUD, Forged in Azeroth, Veil). "Match Spicy Kill Streaks" (the
-- default) reads SKS's saved choice for this character when SKS is installed, else the Original.
local ADDON, ns = ...
local U = ns.U

local look = {}
ns.look = look

local FONTS = ns.MEDIA .. "Fonts\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
look.WHITE = WHITE

look.ORDER = { "match", "classic", "original", "sauce", "arcade", "hud", "forged", "veil" }
look.LABELS = {
	match = "Match Spicy Kill Streaks", classic = "Classic WoW", original = "Original", sauce = "Hot sauce label",
	arcade = "Synthwave arcade", hud = "War room HUD", forged = "Forged in Azeroth", veil = "Veil",
}
look.BLURBS = {
	match = "Whatever look you picked in Spicy Kill Streaks (the Original if it isn't installed).",
	classic = "WoW's own tooltips, gold lettering and buttons.",
	original = "Flat and dark with chilli orange and Bangers headings. Ink brush callouts.",
	sauce = "A hot sauce label after dark: ink, cream, chilli red and slab type.",
	arcade = "A neon night drive: indigo, pink and orange, with Teko lettering.",
	hud = "An amber war-room terminal with monospaced readouts.",
	forged = "Iron, carved stone and gold trim with a blood-red banner.",
	veil = "See-through, WoW's quest font in gold, the world left in view.",
}

-- Colours per style (the same as Spicy Kill Streaks' ST.STYLES) and what the ninja pieces use:
-- ink (the brush stroke behind callouts), danger (the ninja's red), head/title/label/body fonts.
local STYLES = {
	original = {
		head = "Bangers", title = "Bangers", label = "BebasNeue", titleSize = 20, headScale = 1, labelSize = 13,
		bg = { 0.086, 0.071, 0.059 }, panel = { 0.125, 0.10, 0.085 }, field = { 0.07, 0.06, 0.05 }, border = { 0.29, 0.24, 0.20 },
		accent = { 0.91, 0.33, 0.16 }, gold = { 0.95, 0.76, 0.31 }, text = { 0.93, 0.90, 0.87 }, muted = { 0.66, 0.61, 0.56 },
		on = { 0.35, 1, 0.48 }, hot = { 0.91, 0.33, 0.16 }, violet = { 0.69, 0.32, 0.87 }, deep = { 0.66, 0.13, 0.08 },
		ink = { 0.05, 0.035, 0.035 }, danger = { 0.93, 0.18, 0.12 }, headColor = { 1, 0.93, 0.82 },
	},
	sauce = {
		head = "AlfaSlabOne", title = "AlfaSlabOne", label = "BebasNeue", titleSize = 16, headScale = 0.66, headerSize = 26, labelSize = 13, caps = true, edge = 2, shadow = { 0.78, 0.16, 0.12 },
		bg = { 0.075, 0.055, 0.045 }, panel = { 0.13, 0.095, 0.075 }, field = { 0.06, 0.045, 0.035 }, border = { 0.80, 0.70, 0.52 },
		accent = { 0.86, 0.20, 0.14 }, gold = { 0.93, 0.70, 0.20 }, text = { 0.95, 0.90, 0.79 }, muted = { 0.72, 0.62, 0.48 },
		on = { 0.40, 0.85, 0.40 }, hot = { 0.93, 0.70, 0.20 }, violet = { 0.86, 0.20, 0.14 }, deep = { 0.55, 0.10, 0.07 },
		ink = { 0.945, 0.89, 0.77 }, inkText = { 0.10, 0.07, 0.06 }, danger = { 0.86, 0.20, 0.14 }, headColor = { 0.95, 0.89, 0.77 }, onAccent = { 0.98, 0.94, 0.85 },
	},
	arcade = {
		head = "Teko", title = "Teko", label = "Teko", titleSize = 24, headScale = 1.2, labelSize = 16, neon = true,
		bg = { 0.055, 0.05, 0.13 }, panel = { 0.085, 0.075, 0.175 }, field = { 0.04, 0.035, 0.10 }, border = { 0.25, 0.23, 0.48 },
		accent = { 1, 0.48, 0.10 }, gold = { 1, 0.62, 0.18 }, text = { 0.95, 0.94, 1 }, muted = { 0.68, 0.66, 0.86 },
		on = { 0.30, 0.85, 1 }, hot = { 1, 0.27, 0.62 }, violet = { 0.32, 0.47, 1 }, deep = { 0.62, 0.14, 0.42 },
		ink = { 0.12, 0.04, 0.22 }, danger = { 1, 0.27, 0.62 }, headColor = { 1, 0.82, 0.38 }, glow = { 1, 0.27, 0.62 },
	},
	hud = {
		head = "ShareTechMono", title = "ShareTechMono", label = "ShareTechMono", body = "ShareTechMono", titleSize = 15, headScale = 0.72, labelSize = 12, caps = true, corners = true,
		bg = { 0.043, 0.039, 0.027 }, panel = { 0.062, 0.054, 0.032 }, field = { 0.025, 0.022, 0.012 }, border = { 0.42, 0.29, 0 },
		accent = { 1, 0.69, 0 }, gold = { 1, 0.79, 0.29 }, text = { 1, 0.80, 0.42 }, muted = { 0.70, 0.52, 0.16 },
		on = { 1, 0.69, 0 }, hot = { 1, 0.23, 0.19 }, violet = { 1, 0.69, 0 }, deep = { 0.50, 0.33, 0 },
		ink = { 0.03, 0.027, 0.018 }, danger = { 1, 0.23, 0.19 }, headColor = { 1, 0.80, 0.42 }, prefix = "> ",
	},
	forged = {
		head = "CinzelDecorative", title = "CinzelDecorative", label = "CinzelDecorative", titleSize = 16, headScale = 0.78, labelSize = 10, edge = 2, trim = true,
		bg = { 0.067, 0.055, 0.047 }, panel = { 0.114, 0.098, 0.082 }, field = { 0.055, 0.047, 0.04 }, border = { 0.43, 0.38, 0.32 },
		accent = { 0.62, 0.15, 0.09 }, gold = { 0.91, 0.78, 0.43 }, text = { 0.87, 0.80, 0.66 }, muted = { 0.66, 0.59, 0.46 },
		on = { 0.55, 0.85, 0.40 }, hot = { 0.79, 0.64, 0.29 }, violet = { 0.79, 0.64, 0.29 }, deep = { 0.35, 0.07, 0.05 },
		ink = { 0.35, 0.07, 0.05 }, danger = { 0.85, 0.22, 0.14 }, headColor = { 0.91, 0.78, 0.43 },
	},
	veil = {
		head = "Fonts\\MORPHEUS.TTF", title = "Fonts\\MORPHEUS.TTF", titleSize = 21, headScale = 0.9, veil = true,
		bg = { 0.03, 0.025, 0.035 }, panel = { 0.06, 0.05, 0.06 }, field = { 0.02, 0.018, 0.025 }, border = { 0.55, 0.45, 0.26 },
		accent = { 0.85, 0.66, 0.30 }, gold = { 1, 0.84, 0.48 }, text = { 0.94, 0.91, 0.85 }, muted = { 0.76, 0.71, 0.62 },
		on = { 0.55, 0.85, 0.45 }, hot = { 1, 0.84, 0.48 }, violet = { 0.85, 0.66, 0.30 }, deep = { 0.45, 0.33, 0.12 },
		ink = { 0, 0, 0 }, inkAlpha = 0.55, danger = { 0.95, 0.35, 0.25 }, headColor = { 1, 0.84, 0.48 },
	},
	classic = {
		head = "Fonts\\FRIZQT__.TTF", title = "Fonts\\FRIZQT__.TTF", titleSize = 15, headScale = 0.8, classic = true,
		bg = { 0, 0, 0 }, panel = { 0.06, 0.06, 0.08 }, field = { 0, 0, 0 }, border = { 0.6, 0.6, 0.6 },
		accent = { 1, 0.82, 0 }, gold = { 1, 0.82, 0 }, text = { 1, 1, 1 }, muted = { 0.75, 0.75, 0.75 },
		on = { 0.12, 1, 0 }, hot = { 1, 0.82, 0 }, violet = { 1, 0.82, 0 }, deep = { 0.5, 0.05, 0.02 },
		ink = { 0, 0, 0 }, inkAlpha = 0.7, danger = { 1, 0.13, 0.13 }, headColor = { 1, 0.82, 0 },
	},
}
look.STYLES = STYLES

-- Spicy Kill Streaks' choice for this character: its AceDB profile's theme ("spicy" = Modern) and style
function look.fromSKS()
	local db = rawget(_G, "SpicyKillStreaksDB")
	if type(db) ~= "table" or type(db.profiles) ~= "table" then return nil end
	local profileName = "Default"
	if type(db.profileKeys) == "table" then
		local realm = type(GetRealmName) == "function" and GetRealmName() or ""
		for _, n in ipairs({ U.myName(), (type(UnitName) == "function" and UnitName("player")) }) do
			if U.str(n) and db.profileKeys[n .. " - " .. realm] then profileName = db.profileKeys[n .. " - " .. realm] break end
		end
	end
	local p = db.profiles[profileName]
	if type(p) ~= "table" then return nil end
	if p.theme ~= "spicy" then return "classic" end
	local s = p.uistyle
	if type(s) == "string" and STYLES[s] then return s end
	return "original"
end

function look.key()
	local want = ns.cfg() and ns.cfg().look or "match"
	if want == "match" then return look.fromSKS() or "original" end
	return STYLES[want] and want or "original"
end
function look.get() return STYLES[look.key()] end
function look.isClassic() return look.key() == "classic" end

-- Fonts with no lower case: fine on callouts and cards, but the window's menus, buttons and labels
-- stay in normal case, so those use the look's own font only when it has lower case.
local CAPS_ONLY = { Bangers = true, BebasNeue = true, CinzelDecorative = true }

-- A font path for a role: head (callouts, the window's name), title (card titles), label, body,
-- menu (the window's menus, buttons and labels), heading (the window's page headings)
function look.font(role)
	local s = look.get()
	local name
	if role == "menu" then
		name = s.label and not CAPS_ONLY[s.label] and s.label or nil
	elseif role == "heading" then
		name = s.title and not CAPS_ONLY[s.title] and s.title or (s.title == "CinzelDecorative" and "Fonts\\MORPHEUS.TTF") or nil
	else
		name = s[role] or (role == "label" and s.title) or nil
	end
	if not name then return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" end
	if name:find("\\", 1, true) then return name end
	return FONTS .. name .. ".ttf"
end

-- The look's fonts, loaded a little after login, one at a time: loading a font file the first time
-- takes a moment, and it shouldn't be the moment a ninja shows up
function look.preload()
	local s = look.get()
	local fs = UIParent:CreateFontString(nil, "OVERLAY")
	fs:Hide()
	local roles, i = { "head", "title", "label", "body", "menu", "heading" }, 0
	local function nextOne()
		i = i + 1
		if not roles[i] then return end
		ns.timed("font preload", function() fs:SetFont(look.font(roles[i]), 14, "") fs:SetText("Ninja") end)
		C_Timer.After(0.4, nextOne)
	end
	nextOne()
end

-- Set a font string's font, falling back to the game's if ours doesn't load
function look.setFont(fs, role, size, flags)
	local path = look.font(role)
	local ok = fs:SetFont(path, size, flags or "")
	if not ok then fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, flags or "") end
end

function look.color(key) return unpack(look.get()[key] or { 1, 1, 1 }) end
function look.upper(text) return look.get().caps and strupper(text or "") or text end
-- The size for the menu font: Teko is narrow, so it gets a few points more
function look.menuSize(size)
	local s = look.get()
	if s.label == "Teko" then return size + 4 end
	return size
end

-- ---------------------------------------------------------------------------------------------
-- Painting a card (the alerts, the DENIED card, the dialog): the look's own
-- ---------------------------------------------------------------------------------------------
-- Pieces we add are kept on f.lookParts so a restyle can take them off again
local function part(f, t) f.lookParts = f.lookParts or {} table.insert(f.lookParts, t) return t end
function look.clear(f)
	for _, t in ipairs(f.lookParts or {}) do t:Hide() end
	f.lookParts = {}
end

-- Stretches a brush stroke to the text on it, so wide fonts (Alfa Slab, Cinzel) never run off the end.
-- `lead` is the space before the text (an icon), `pad` the ink left after it.
function look.fitBrush(tex, fs, minW, lead, pad)
	local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0
	tex:SetWidth(math.max(minW, (lead or 0) + w + (pad or 90)))
end

function look.paint(f, opts)
	opts = opts or {}
	look.clear(f)
	local s = look.get()
	if not f.SetBackdrop then return end
	if s.classic then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0.03, 0.03, 0.05, opts.alpha or 0.94)
		f:SetBackdropBorderColor(opts.edge and opts.edge[1] or 0.6, opts.edge and opts.edge[2] or 0.6, opts.edge and opts.edge[3] or 0.6, 1)
		return
	end
	f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = s.edge or 1 })
	local bg = opts.window and s.bg or s.panel
	f:SetBackdropColor(bg[1], bg[2], bg[3], s.veil and 0.72 or (opts.alpha or 0.95))
	local e = opts.edge or s.border
	f:SetBackdropBorderColor(e[1], e[2], e[3], s.veil and 0.4 or 1)
	-- a soft lighter band at the top
	local sheen = part(f, f:CreateTexture(nil, "BACKGROUND", nil, 1))
	sheen:SetPoint("TOPLEFT", 1, -1)
	sheen:SetPoint("TOPRIGHT", -1, -1)
	sheen:SetHeight(18)
	sheen:SetColorTexture(1, 1, 1, 0.035)
	if s.shadow then
		local r = part(f, f:CreateTexture(nil, "BACKGROUND", nil, -8))
		r:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -4)
		r:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 4, -4)
		local u = part(f, f:CreateTexture(nil, "BACKGROUND", nil, -8))
		u:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 4, 0)
		u:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -4)
		for _, t in ipairs({ r, u }) do t:SetColorTexture(s.shadow[1], s.shadow[2], s.shadow[3], 1) end
	end
	if s.neon then
		local top = part(f, f:CreateTexture(nil, "ARTWORK", nil, 1))
		top:SetPoint("TOPLEFT", 1, -1)
		top:SetPoint("TOPRIGHT", -1, -1)
		top:SetHeight(2)
		top:SetTexture(WHITE)
		top:SetGradient("HORIZONTAL", CreateColor(s.violet[1], s.violet[2], s.violet[3], 1), CreateColor(s.hot[1], s.hot[2], s.hot[3], 1))
	end
	if s.corners then
		for _, p in ipairs({ { "TOPLEFT", -1, 1 }, { "TOPRIGHT", 1, 1 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOMRIGHT", 1, -1 } }) do
			for _, size in ipairs({ { 12, 2 }, { 2, 12 } }) do
				local t = part(f, f:CreateTexture(nil, "OVERLAY"))
				t:SetColorTexture(s.accent[1], s.accent[2], s.accent[3], 1)
				t:SetSize(size[1], size[2])
				t:SetPoint(p[1], p[2], p[3])
			end
		end
	end
	if s.trim then
		for _, at in ipairs({ { "TOPLEFT", "TOPRIGHT", 3, -3 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 3, 3 } }) do
			local t = part(f, f:CreateTexture(nil, "BORDER", nil, 6))
			t:SetColorTexture(s.gold[1], s.gold[2], s.gold[3], 0.3)
			t:SetPoint(at[1], at[3], at[4])
			t:SetPoint(at[2], -at[3], at[4])
			t:SetHeight(1)
		end
	end
end

-- A button in the look: classic uses Blizzard's red button; Modern a flat one in the accent
function look.button(parent, text, w, h, primary)
	local s = look.get()
	local b
	if s.classic then
		b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		b:SetSize(w, h or 22)
		b:SetText(text)
		b.SetLabel = function(self, t) self:SetText(t) end
		return b
	end
	b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(w, h or 22)
	b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	local base = primary and s.accent or s.field
	local edge = primary and s.accent or s.border
	b:SetBackdropColor(base[1], base[2], base[3], primary and 0.92 or 0.9)
	b:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
	b.label = b:CreateFontString(nil, "OVERLAY")
	look.setFont(b.label, "menu", look.menuSize(11))
	b.label:SetPoint("CENTER", 0, 0)
	local tc = primary and (s.onAccent or { 1, 1, 1 }) or s.text
	if primary and look.key() == "hud" then tc = { 0.05, 0.04, 0.02 } end
	b.label:SetTextColor(tc[1], tc[2], tc[3])
	b.label:SetText(text)
	b.SetLabel = function(self, t) self.label:SetText(t) end
	b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(s.gold[1], s.gold[2], s.gold[3], 1) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1) end)
	return b
end
