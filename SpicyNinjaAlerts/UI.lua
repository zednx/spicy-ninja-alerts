-- Spicy Ninja Alerts: the window (Home, Ninja list, Recent loot, Alerts, Sharing, Look, About),
-- the minimap button, the debug log and the page in WoW's Options > AddOns.
-- Pages are built once per window and update in place; changing the look rebuilds the window.
local ADDON, ns = ...
local U = ns.U

local ui = {}
ns.ui = ui

local WIN_W, WIN_H, NAV_W = 900, 560, 168
local window
local pages, current = {}, "home"

local function cfg() return ns.cfg() end
local function S() return ns.look.get() end

-- ---------------------------------------------------------------------------------------------
-- Small pieces
-- ---------------------------------------------------------------------------------------------
local function text(parent, role, size, color, flags)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	ns.look.setFont(fs, role, size, flags)
	local c = color or S().text
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetJustifyH("LEFT")
	fs:SetJustifyV("TOP")
	return fs
end

local function heading(parent, str, size)
	local s = S()
	local fs = text(parent, "heading", size or (s.titleSize or 18), s.gold)
	fs:SetText(str)
	return fs
end

local function panel(parent, w, h)
	local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	p:SetSize(w, h)
	ns.look.paint(p)
	return p
end

-- A switch: a box and its label; get/set read and write the setting
local function toggle(parent, label, get, set, tip)
	local s = S()
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(300, 22)
	local box = CreateFrame("Frame", nil, b, "BackdropTemplate")
	box:SetSize(16, 16)
	box:SetPoint("LEFT", 0, 0)
	box:SetBackdrop({ bgFile = ns.look.WHITE, edgeFile = ns.look.WHITE, edgeSize = 1 })
	box:SetBackdropColor(s.field[1], s.field[2], s.field[3], 1)
	box:SetBackdropBorderColor(s.border[1], s.border[2], s.border[3], 1)
	local tick = box:CreateTexture(nil, "OVERLAY")
	tick:SetPoint("TOPLEFT", 3, -3)
	tick:SetPoint("BOTTOMRIGHT", -3, 3)
	tick:SetColorTexture(s.accent[1], s.accent[2], s.accent[3], 1)
	local l = text(b, "body", 12)
	l:SetPoint("LEFT", box, "RIGHT", 8, 0)
	l:SetText(label)
	b.label = l
	local function show() tick:SetShown(get() and true or false) end
	b:SetScript("OnClick", function() set(not get()) show() end)
	if tip then
		b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetText(label, 1, 1, 1) GameTooltip:AddLine(tip, nil, nil, nil, true) GameTooltip:Show() end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	b.update = show
	show()
	return b
end

-- A dropdown: a button showing the choice, and a list under it to pick from. choices: { { value, label } }
local openMenu, catcher
local function closeMenu()
	if openMenu then openMenu:Hide() openMenu = nil end
	if catcher then catcher:Hide() end
end
ui.closeMenu = closeMenu
local ROW_H = 18
local function dropdown(parent, w, choices, get, set)
	local s = S()
	local b
	if s.classic then
		-- (Classic WoW: the game's own dropdown, a dark box with the yellow arrow button)
		b = CreateFrame("Button", nil, parent, "BackdropTemplate")
		b:SetSize(w, 22)
		b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		b:SetBackdropColor(0, 0, 0, 0.9)
		b:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.SetLabel = function(self, t) self.label:SetText(t) end
		local arrow = b:CreateTexture(nil, "OVERLAY")
		arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
		arrow:SetSize(22, 22)
		arrow:SetPoint("RIGHT", 1, 0)
		b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	else
		b = ns.look.button(parent, "", w, 22)
		local arrow = b:CreateTexture(nil, "OVERLAY")
		arrow:SetTexture(ns.MEDIA .. "Art\\Arrow")
		arrow:SetSize(12, 12)
		arrow:SetPoint("RIGHT", -7, 0)
		arrow:SetVertexColor(s.gold[1], s.gold[2], s.gold[3])
	end
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", 8, 0)
	b.label:SetPoint("RIGHT", -22, 0)
	b.label:SetJustifyH("LEFT")
	b.label:SetWordWrap(false)
	local function labelOf(v) for _, c in ipairs(choices) do if c[1] == v then return c[2] end end return tostring(v) end
	local function show() b:SetLabel(labelOf(get())) end
	local function build()
		local m = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
		m:SetFrameStrata("FULLSCREEN_DIALOG")
		m:SetClampedToScreen(true)
		m:EnableMouse(true)
		ns.look.paint(m)
		-- (solid, whatever the look: see-through looks let the buttons under it show)
		if s.classic then m:SetBackdropColor(0, 0, 0, 1) else m:SetBackdropColor(s.bg[1], s.bg[2], s.bg[3], 1) end
		m:SetSize(w, #choices * ROW_H + 8)
		m.rows = {}
		for i, c in ipairs(choices) do
			local r = CreateFrame("Button", nil, m)
			r:SetSize(w - 8, ROW_H)
			r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * ROW_H)
			local hl = r:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(s.accent[1], s.accent[2], s.accent[3], 0.35)
			r.text = r:CreateFontString(nil, "OVERLAY")
			ns.look.setFont(r.text, "body", 11)
			r.text:SetPoint("LEFT", 6, 0)
			r.text:SetPoint("RIGHT", -4, 0)
			r.text:SetJustifyH("LEFT")
			r.text:SetWordWrap(false)
			r.text:SetText(c[2])
			r.value = c[1]
			r:SetScript("OnClick", function()
				closeMenu()
				set(c[1])
				show()
			end)
			m.rows[i] = r
		end
		m:Hide()
		return m
	end
	b:SetScript("OnClick", function()
		if openMenu and openMenu == b.menu then closeMenu() return end
		closeMenu()
		b.menu = b.menu or build()
		local m = b.menu
		local now = get()
		for _, r in ipairs(m.rows) do
			local c = r.value == now and s.gold or s.text
			r.text:SetTextColor(c[1], c[2], c[3])
		end
		m:ClearAllPoints()
		m:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
		-- (a click anywhere else closes it)
		if not catcher then
			catcher = CreateFrame("Button", nil, UIParent)
			catcher:SetAllPoints(UIParent)
			catcher:SetFrameStrata("FULLSCREEN")
			catcher:RegisterForClicks("AnyUp")
			catcher:SetScript("OnClick", closeMenu)
		end
		catcher:Show()
		m:Show()
		openMenu = m
	end)
	b:SetScript("OnHide", closeMenu)
	b.update = show
	show()
	return b
end
-- Tabs in a row: { { value, label } }; picked one in the accent
local function segmented(parent, choices, get, set)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(10, 24)
	local x, btns = 0, {}
	local function show()
		local s = S()
		for _, b in ipairs(btns) do
			local on = get() == b.value
			if b.SetBackdropColor then
				local c = on and s.accent or s.field
				b:SetBackdropColor(c[1], c[2], c[3], 0.95)
				if b.label then local t = on and (s.onAccent or { 1, 1, 1 }) or s.text b.label:SetTextColor(t[1], t[2], t[3]) end
			end
			if b.LockHighlight then if on then b:LockHighlight() else b:UnlockHighlight() end end
		end
	end
	for _, c in ipairs(choices) do
		local b = ns.look.button(row, c[2], c[3] or 92, 22)
		b.value = c[1]
		b:SetPoint("LEFT", x, 0)
		x = x + b:GetWidth() + 4
		b:SetScript("OnClick", function() set(c[1]) show() end)
		btns[#btns + 1] = b
	end
	row:SetWidth(x)
	row.update = show
	show()
	return row
end

-- ---------------------------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------------------------
local NAV = {
	{ id = "home", label = "Home" },
	{ id = "list", label = "Ninja list" },
	{ id = "loot", label = "Recent loot" },
	{ id = "alerts", label = "Alerts" },
	{ id = "sharing", label = "Sharing" },
	{ id = "look", label = "Look" },
	{ id = "about", label = "About" },
}

local builders = {}

local function buildWindow()
	local s = S()
	local f = CreateFrame("Frame", "SpicyNinjaAlertsWindow", UIParent, "BackdropTemplate")
	f:SetSize(WIN_W, WIN_H)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if s.classic then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
	else
		ns.look.paint(f, { window = true })
	end
	tinsert(UISpecialFrames, "SpicyNinjaAlertsWindow")
	f:Hide()

	-- the header band: an ink stroke, the icon and the name
	local band = f:CreateTexture(nil, "ARTWORK")
	band:SetTexture(ns.MEDIA .. "Art\\Brush")
	band:SetSize(420, 84)
	band:SetPoint("TOPLEFT", 6, -2)
	band:SetVertexColor(s.danger[1], s.danger[2], s.danger[3], 0.8)
	band:SetShown(not s.classic)
	local icon = f:CreateTexture(nil, "OVERLAY")
	icon:SetTexture(ns.ICON)
	icon:SetSize(58, 58)
	icon:SetPoint("TOPLEFT", 18, -12)
	-- (the name sits on the red stroke, so it's always the light head colour, never the dark ink text)
	local name = text(f, "head", s.classic and 22 or (s.headerSize or 32), s.headColor, s.classic and "" or "OUTLINE")
	name:SetPoint("LEFT", icon, "RIGHT", 10, 6)
	name:SetText(ns.look.upper("Spicy Ninja Alerts"))
	ns.look.fitBrush(band, name, 420, 82, 110)
	local tag = text(f, "body", 11, { 0.95, 0.88, 0.80 })
	tag:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 2, -2)
	tag:SetText("Loot ninjas, marked, shared and called out.   v" .. ns.VERSION)
	local close = ns.look.button(f, "x", 26, 24)
	close:SetPoint("TOPRIGHT", -12, -12)
	close:SetScript("OnClick", function() f:Hide() end)

	-- the menu
	local nav = CreateFrame("Frame", nil, f, "BackdropTemplate")
	nav:SetPoint("TOPLEFT", s.classic and 14 or 1, -84)
	nav:SetPoint("BOTTOMLEFT", s.classic and 14 or 1, s.classic and 14 or 1)
	nav:SetWidth(NAV_W)
	if not s.classic then
		nav:SetBackdrop({ bgFile = ns.look.WHITE })
		nav:SetBackdropColor(s.bg[1] * 0.8, s.bg[2] * 0.8, s.bg[3] * 0.8, s.veil and 0.5 or 1)
	end
	f.navButtons = {}
	for i, item in ipairs(NAV) do
		local b = CreateFrame("Button", nil, nav, "BackdropTemplate")
		b:SetSize(NAV_W - 12, 30)
		b:SetPoint("TOPLEFT", 6, -8 - (i - 1) * 34)
		b:SetBackdrop({ bgFile = ns.look.WHITE })
		b:SetBackdropColor(0, 0, 0, 0)
		b.bar = b:CreateTexture(nil, "ARTWORK")
		b.bar:SetPoint("TOPLEFT")
		b.bar:SetPoint("BOTTOMLEFT")
		b.bar:SetWidth(3)
		b.bar:SetColorTexture(s.accent[1], s.accent[2], s.accent[3], 1)
		b.text = text(b, "menu", ns.look.menuSize(13))
		b.text:SetPoint("LEFT", 14, 0)
		b.text:SetText(item.label)
		b.id = item.id
		b:SetScript("OnClick", function() ui.show(item.id) end)
		f.navButtons[#f.navButtons + 1] = b
	end
	-- the page area
	f.body = CreateFrame("Frame", nil, f)
	f.body:SetPoint("TOPLEFT", nav, "TOPRIGHT", 20, -10)
	f.body:SetPoint("BOTTOMRIGHT", s.classic and -20 or -16, s.classic and 18 or 14)
	return f
end

local function styleNav()
	local s = S()
	for _, b in ipairs(window.navButtons) do
		local on = b.id == current
		b.bar:SetShown(on)
		b:SetBackdropColor(s.accent[1], s.accent[2], s.accent[3], on and 0.16 or 0)
		local c = on and s.text or s.muted
		b.text:SetTextColor(c[1], c[2], c[3])
	end
end

function ui.show(id)
	if not window then window = buildWindow() wipe(pages) end
	current = id or current
	for pid, p in pairs(pages) do p:SetShown(pid == current) end
	if not pages[current] then
		local p = CreateFrame("Frame", nil, window.body)
		p:SetAllPoints()
		builders[current](p)
		pages[current] = p
	end
	if pages[current].update then pages[current].update() end
	pages[current]:Show()
	styleNav()
	window:Show()
end
function ui.open(id) ui.show(id or "home") end
function ui.toggle()
	if window and window:IsShown() then window:Hide() else ui.show(current) end
end
function ui.rebuild()
	local was = window and window:IsShown()
	if window then window:Hide() end
	window = nil
	wipe(pages)
	if was then ui.show(current) end
end

local refreshQueued = false
function ui.refresh()
	if not window or not window:IsShown() or refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0.4, function()
		refreshQueued = false
		local p = pages[current]
		if window and window:IsShown() and p and p.update then p.update() end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- Rows (the list and loot pages): a pool of rows and pages of ROWS
-- ---------------------------------------------------------------------------------------------
local ROWS = 7
local function rowPool(p, top, rowH, fill)
	local s = S()
	local rows = {}
	for i = 1, ROWS do
		local r = CreateFrame("Frame", nil, p, "BackdropTemplate")
		r:SetPoint("TOPLEFT", 0, top - (i - 1) * (rowH + 4))
		r:SetPoint("RIGHT", 0, 0)
		r:SetHeight(rowH)
		r:SetBackdrop({ bgFile = ns.look.WHITE, edgeFile = ns.look.WHITE, edgeSize = 1 })
		r:SetBackdropColor(s.panel[1], s.panel[2], s.panel[3], s.veil and 0.5 or 0.9)
		r:SetBackdropBorderColor(s.border[1], s.border[2], s.border[3], 0.6)
		r.stripe = r:CreateTexture(nil, "ARTWORK")
		r.stripe:SetPoint("TOPLEFT", 1, -1)
		r.stripe:SetPoint("BOTTOMLEFT", 1, 1)
		r.stripe:SetWidth(3)
		r.stripe:SetColorTexture(s.danger[1], s.danger[2], s.danger[3], 1)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(rowH - 14, rowH - 14)
		r.icon:SetPoint("LEFT", 10, 0)
		r.title = text(r, "body", 13)
		r.title:SetPoint("TOPLEFT", rowH, -7)
		r.title:SetPoint("RIGHT", -200, 0)
		r.title:SetWordWrap(false)
		r.title:SetHeight(16)
		r.line = text(r, "body", 11, s.text)
		r.line:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3)
		r.line:SetPoint("RIGHT", -200, 0)
		r.line:SetWordWrap(false)
		r.line:SetHeight(14)
		r.meta = text(r, "body", 10, s.muted)
		r.meta:SetPoint("TOPLEFT", r.line, "BOTTOMLEFT", 0, -3)
		r.meta:SetPoint("RIGHT", -200, 0)
		r.meta:SetWordWrap(false)
		r.meta:SetHeight(13)
		r.b1 = ns.look.button(r, "", 92, 22)
		r.b1:SetPoint("RIGHT", -8, 0)
		r.b2 = ns.look.button(r, "", 92, 22)
		r.b2:SetPoint("RIGHT", r.b1, "LEFT", -6, 0)
		r:Hide()
		rows[i] = r
	end
	local pager = CreateFrame("Frame", nil, p)
	pager:SetSize(300, 24)
	pager:SetPoint("BOTTOMRIGHT", 0, 0)
	pager.prev = ns.look.button(pager, "<", 30, 22)
	pager.prev:SetPoint("RIGHT", -120, 0)
	pager.next = ns.look.button(pager, ">", 30, 22)
	pager.next:SetPoint("RIGHT", 0, 0)
	pager.text = text(pager, "body", 11, s.muted)
	pager.text:SetPoint("LEFT", pager.prev, "RIGHT", 8, 0)
	pager.text:SetPoint("RIGHT", pager.next, "LEFT", -8, 0)
	pager.text:SetJustifyH("CENTER")
	pager.text:SetJustifyV("MIDDLE")
	local state = { page = 1, items = {} }
	local function draw()
		local n = #state.items
		local pagesN = math.max(1, math.ceil(n / ROWS))
		state.page = math.min(math.max(1, state.page), pagesN)
		for i = 1, ROWS do
			local item = state.items[(state.page - 1) * ROWS + i]
			local r = rows[i]
			if item then fill(r, item) r:Show() else r:Hide() end
		end
		pager.text:SetText(n == 0 and "" or ("Page " .. state.page .. " of " .. pagesN .. "  (" .. n .. ")"))
		pager:SetShown(n > ROWS)
	end
	pager.prev:SetScript("OnClick", function() state.page = state.page - 1 draw() end)
	pager.next:SetScript("OnClick", function() state.page = state.page + 1 draw() end)
	return function(items) state.items = items draw() end, rows
end

local function classIcon(classFile)
	if not U.str(classFile) then return ns.ICON end
	local special = { DEATHKNIGHT = "DeathKnight", DEMONHUNTER = "DemonHunter" }
	return "Interface\\Icons\\ClassIcon_" .. (special[classFile] or (classFile:sub(1, 1) .. strlower(classFile:sub(2))))
end

-- ---------------------------------------------------------------------------------------------
-- Home
-- ---------------------------------------------------------------------------------------------
function builders.home(p)
	local s = S()
	local h = heading(p, "Your ninja watch")
	h:SetPoint("TOPLEFT", 0, 0)
	-- the numbers
	local tiles = {}
	local TILE_W = 134
	for i, t in ipairs({ { "mine", "Your ninjas" }, { "heard", "Shared with you" }, { "denied", "Ninjas denied" }, { "spotted", "Times spotted" } }) do
		local tile = panel(p, TILE_W, 74)
		tile:SetPoint("TOPLEFT", (i - 1) * (TILE_W + 10), -34)
		tile.value = text(tile, "head", s.classic and 26 or 32, i == 3 and s.danger or s.gold, s.classic and "" or "")
		tile.value:SetPoint("TOPLEFT", 12, -8)
		tile.label = text(tile, "menu", ns.look.menuSize(11), s.muted)
		tile.label:SetPoint("BOTTOMLEFT", 12, 10)
		tile.label:SetText(t[2])
		tiles[t[1]] = tile
	end
	-- what to do
	local mark = ns.look.button(p, "Mark a ninja", 150, 28, true)
	mark:SetPoint("TOPLEFT", 0, -124)
	mark:SetScript("OnClick", function() ns.report.open({ unit = UnitExists("target") and UnitIsPlayer("target") and "target" or nil }) end)
	local try = ns.look.button(p, "Try the alert", 130, 28)
	try:SetPoint("LEFT", mark, "RIGHT", 8, 0)
	try:SetScript("OnClick", function() ns.cards.demo("group") end)
	local tryD = ns.look.button(p, "Try NINJA DENIED", 150, 28)
	tryD:SetPoint("LEFT", try, "RIGHT", 8, 0)
	tryD:SetScript("OnClick", function() ns.cards.demo("denied") end)
	local hint = text(p, "body", 11, s.muted)
	hint:SetPoint("TOPLEFT", mark, "BOTTOMLEFT", 0, -8)
	hint:SetWidth(560)
	hint:SetText("Right-click a player (portrait, chat name, party frame) and pick Mark as ninja, or target them and type /sna mark. The item and the dungeon fill in from what they looted.")
	-- the newest marks
	local recent = heading(p, "Newest marks", 15)
	recent:SetPoint("TOPLEFT", 0, -202)
	local lines = {}
	for i = 1, 5 do
		local l = text(p, "body", 12)
		l:SetPoint("TOPLEFT", 0, -228 - (i - 1) * 22)
		l:SetWidth(570)
		l:SetWordWrap(false)
		lines[i] = l
	end
	local empty = text(p, "body", 12, s.muted)
	empty:SetPoint("TOPLEFT", 0, -228)
	empty:SetText("No ninjas yet. Lucky you. (Guildmates' lists arrive a little after you log in.)")
	p.update = function()
		local mine, heard, senders = ns.list.counts()
		local t = ns.db().totals
		tiles.mine.value:SetText(mine)
		tiles.heard.value:SetText(heard)
		tiles.heard.label:SetText(senders > 0 and ("Shared by " .. senders .. (senders == 1 and " player" or " players")) or "Shared with you")
		tiles.denied.value:SetText(t.denied or 0)
		tiles.spotted.value:SetText(t.spotted or 0)
		local rows = ns.list.sorted("all")
		empty:SetShown(#rows == 0)
		for i = 1, 5 do
			local info = rows[i]
			if info then
				local e = info.best or {}
				lines[i]:SetText("|T" .. classIcon(info.class) .. ":16:16|t " .. U.colorName(info.name, info.class)
					.. "  |cffd8cfc4" .. (e.reason or "no reason given") .. "|r  |cff8a7f76" .. (e.zone or "") .. "  " .. U.ago(e.updated or e.when) .. "  by " .. ns.list.byLine(info, 1) .. "|r")
				lines[i]:Show()
			else
				lines[i]:Hide()
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Ninja list
-- ---------------------------------------------------------------------------------------------
function builders.list(p)
	local s = S()
	local state = { filter = "all", search = "" }
	local h = heading(p, "Ninja list")
	h:SetPoint("TOPLEFT", 0, 0)
	local seg = segmented(p, { { "all", "All" }, { "mine", "Mine" }, { "shared", "Shared" }, { "cleared", "Not ninjas", 100 } },
		function() return state.filter end, function(v) state.filter = v p.update() end)
	seg:SetPoint("TOPLEFT", 0, -32)
	local search = CreateFrame("EditBox", nil, p, "BackdropTemplate")
	search:SetSize(220, 24)
	search:SetPoint("TOPRIGHT", 0, 0)
	search:SetAutoFocus(false)
	search:SetBackdrop({ bgFile = ns.look.WHITE, edgeFile = ns.look.WHITE, edgeSize = 1 })
	search:SetBackdropColor(s.field[1], s.field[2], s.field[3], 1)
	search:SetBackdropBorderColor(s.border[1], s.border[2], s.border[3], 1)
	search:SetTextInsets(8, 8, 0, 0)
	search:SetFont(ns.look.font("body"), 12, "")
	search:SetTextColor(s.text[1], s.text[2], s.text[3])
	local hintText = text(search, "body", 12, s.muted)
	hintText:SetPoint("LEFT", 8, 0)
	hintText:SetPoint("RIGHT", -8, 0)
	hintText:SetWordWrap(false)
	hintText:SetText("Search name, reason or place")
	search:SetScript("OnTextChanged", function(self)
		state.search = self:GetText() or ""
		hintText:SetShown(state.search == "")
		p.update()
	end)
	search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local add = ns.look.button(p, "+ Mark a ninja", 130, 24, true)
	add:SetPoint("RIGHT", search, "LEFT", -8, 0)
	add:SetScript("OnClick", function() ns.report.open({}) end)
	local empty = text(p, "body", 12, s.muted)
	empty:SetPoint("TOPLEFT", 0, -76)
	local set = rowPool(p, -66, 56, function(r, info)
		local e = info.best or {}
		r.icon:SetTexture(classIcon(info.class))
		r.title:SetText(U.colorName(info.name, info.class) .. (info.count > 1 and ("  |cffffd100x" .. info.count .. "|r") or ""))
		local where = {}
		if U.num(e.itemID) then where[#where + 1] = U.itemText(e.itemID) end
		if e.zone then where[#where + 1] = e.zone end
		r.line:SetText((e.reason and ("\"" .. e.reason .. "\"  ") or "") .. "|cffb8aea4" .. table.concat(where, ", ") .. "|r")
		local st = ns.list.stats(info)
		r.meta:SetText("By " .. ns.list.byLine(info, 3) .. "  -  " .. U.ago(e.updated or e.when)
			.. ((st.denied or 0) > 0 and ("  -  denied " .. st.denied .. "x") or "") .. ((st.spotted or 0) > 0 and ("  -  spotted " .. st.spotted .. "x") or ""))
		if info.cleared then
			r.b1:SetLabel("Undo") r.b1:SetScript("OnClick", function() ns.list.unclear(info.guid, info.name) end)
			r.b2:Hide()
		elseif info.mine then
			r.b1:SetLabel("Remove") r.b1:SetScript("OnClick", function() ns.list.remove(info.mineKey) end)
			r.b2:SetLabel("Edit") r.b2:Show()
			r.b2:SetScript("OnClick", function() ns.report.open({ name = info.name, guid = info.guid, class = info.class }) end)
		else
			r.b1:SetLabel("Not a ninja") r.b1:SetScript("OnClick", function() ns.list.clear(info.guid, info.name) end)
			r.b2:SetLabel("Mark too") r.b2:Show()
			r.b2:SetScript("OnClick", function() ns.report.open({ name = info.name, guid = info.guid, class = info.class, itemID = e.itemID, zone = e.zone }) end)
		end
		r.b1:Show()
	end)
	p.update = function()
		local rows = ns.list.sorted(state.filter, state.search)
		set(rows)
		empty:SetShown(#rows == 0)
		empty:SetText(state.filter == "cleared" and "Nobody you've cleared." or (state.search ~= "" and "No match." or "No ninjas here yet."))
		seg.update()
	end
end

-- ---------------------------------------------------------------------------------------------
-- Recent loot
-- ---------------------------------------------------------------------------------------------
function builders.loot(p)
	local s = S()
	local h = heading(p, "Recent loot")
	h:SetPoint("TOPLEFT", 0, 0)
	local sub = text(p, "body", 11, s.muted)
	sub:SetPoint("TOPLEFT", 0, -28)
	sub:SetWidth(580)
	sub:SetText("Green items and better that other players got while you were around. Ninja! marks them with the item and place filled in.")
	local empty = text(p, "body", 12, s.muted)
	empty:SetPoint("TOPLEFT", 0, -66)
	empty:SetText("Nothing yet: loot shows here as it drops in your group.")
	local KIND = { loot = "looted", won = "won", need = "rolled Need on" }
	local set = rowPool(p, -58, 56, function(r, e)
		r.icon:SetTexture(U.itemIcon(e.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
		local info = ns.list.lookup(nil, e.who, nil, { shared = true })
		r.title:SetText((info and (ns.detect.TAG .. " ") or "") .. "|cffffffff" .. e.who .. "|r |cffb8aea4" .. (KIND[e.kind] or "got") .. "|r " .. (U.itemText(e.itemID) or "?"))
		r.line:SetText(e.where or "")
		r.meta:SetText(U.ago(e.at))
		r.b1:SetLabel(info and info.mine and "Edit" or "Ninja!")
		r.b1:SetScript("OnClick", function() ns.report.open({ name = e.who, itemID = e.itemID, zone = e.where }) end)
		r.b1:Show()
		r.b2:Hide()
	end)
	p.update = function()
		local out = {}
		local log = ns.loot.entries()
		for i = #log, 1, -1 do out[#out + 1] = log[i] end
		set(out)
		empty:SetShown(#out == 0)
	end
end

-- ---------------------------------------------------------------------------------------------
-- Alerts
-- ---------------------------------------------------------------------------------------------
local KINDS = {
	{ "group", "In your group" }, { "invite", "Invites you" }, { "applicant", "Applies to your group" },
	{ "nearby", "Nearby" }, { "whisper", "Whispers you" }, { "denied", "NINJA DENIED" }, { "sense", "Ninja sense" },
}
function builders.alerts(p)
	local s = S()
	local h = heading(p, "Alerts")
	h:SetPoint("TOPLEFT", 0, 0)
	local presetLabel = text(p, "body", 11, s.muted)
	presetLabel:SetPoint("TOPLEFT", 0, -30)
	presetLabel:SetText("Preset:")
	local widgets = {}
	local seg = segmented(p, { { "dramatic", "Dramatic", 100 }, { "subtle", "Subtle" }, { "silent", "Silent" }, { "custom", "Custom" } },
		function() return not cfg().enabled and "silent" or cfg().drama end,
		function(v)
			if v == "silent" then cfg().enabled = false
			else
				cfg().enabled = true
				if v ~= "custom" then ns.applyPreset(v) end
				cfg().drama = v
			end
			p.update()
		end)
	seg:SetPoint("LEFT", presetLabel, "RIGHT", 10, 0)
	local presetHint = text(p, "body", 10, s.muted)
	presetHint:SetPoint("LEFT", seg, "RIGHT", 12, 0)
	presetHint:SetWidth(190)
	presetHint:SetText("Sets the cards, callouts, flashes, chat lines and sounds. Your voices stay.")
	-- the table: a row per kind, a column per piece
	local COLS = { { "card", "Card" }, { "callout", "Callout" }, { "flash", "Flash" }, { "chat", "Chat" } }
	local top, X0, CW = -66, 150, 54
	local SX = X0 + #COLS * CW
	for i, c in ipairs(COLS) do
		local l = text(p, "menu", ns.look.menuSize(11), s.muted)
		l:SetPoint("TOPLEFT", X0 + (i - 1) * CW, top)
		l:SetText(c[2])
	end
	for _, h in ipairs({ { "Sound", SX }, { "Voice", SX + 152 } }) do
		local l = text(p, "menu", ns.look.menuSize(11), s.muted)
		l:SetPoint("TOPLEFT", h[2], top)
		l:SetText(h[1])
	end
	local soundChoices = {}
	for _, snd in ipairs(ns.SOUNDS) do soundChoices[#soundChoices + 1] = { snd.key, snd.label } end
	local voiceChoices = { { "none", "No voice" }, { "random", "Random" } }
	for _, v in ipairs(ns.VOICE) do voiceChoices[#voiceChoices + 1] = { v.key, v.label } end
	for r, kind in ipairs(KINDS) do
		local y = top - 20 - (r - 1) * 28
		local name = text(p, "body", 12)
		name:SetPoint("TOPLEFT", 0, y - 4)
		name:SetText(kind[2])
		for i, c in ipairs(COLS) do
			local t = toggle(p, "", function() return cfg().alerts[kind[1]][c[1]] end, function(v)
				cfg().alerts[kind[1]][c[1]] = v
				cfg().drama = "custom"
				seg.update()
			end)
			t:SetSize(20, 20)
			t:SetPoint("TOPLEFT", X0 + 6 + (i - 1) * CW, y - 2)
			widgets[#widgets + 1] = t
		end
		local snd = dropdown(p, 146, soundChoices, function() return cfg().alerts[kind[1]].sound end, function(v)
			cfg().alerts[kind[1]].sound = v
			cfg().drama = "custom"
			seg.update()
			ns.playSound(v)
		end)
		snd:SetPoint("TOPLEFT", SX, y)
		widgets[#widgets + 1] = snd
		local voice = dropdown(p, 120, voiceChoices, function() return cfg().alerts[kind[1]].voice or "none" end, function(v)
			cfg().alerts[kind[1]].voice = v
			ns.playVoice(v)
		end)
		voice:SetPoint("LEFT", snd, "RIGHT", 6, 0)
		if r == 2 then ui.openDemoMenu = function() voice:GetScript("OnClick")(voice) end end
		widgets[#widgets + 1] = voice
		local try = ns.look.button(p, "Try", 44, 22)
		try:SetPoint("LEFT", voice, "RIGHT", 6, 0)
		try:SetScript("OnClick", function() ns.cards.demo(kind[1]) end)
	end
	-- the rest
	local y = top - 20 - #KINDS * 28 - 14
	local col2 = 300
	local rest = {
		{ "Tag their chat lines with [NINJA]", "tagChat" },
		{ "Mark them in the Group Finder", "tagLFG" },
		{ "Show on tooltips", "tooltip" },
		{ "\"Mark as ninja\" in right-click menus", "menu" },
		{ "Ninja sense (took loot, then left)", "sense", "When someone in your group leaves within three minutes of taking an item, a card asks if they just ninja'd it." },
		{ "Kick also posts NINJA DENIED", "kickPostsDenied" },
		{ "Quieter sounds", "quiet" },
	}
	for i, r in ipairs(rest) do
		local t = toggle(p, r[1], function() return cfg()[r[2]] end, function(v) cfg()[r[2]] = v end, r[3])
		t:SetPoint("TOPLEFT", (i - 1) % 2 == 0 and 0 or col2, y - math.floor((i - 1) / 2) * 24)
		widgets[#widgets + 1] = t
	end
	y = y - math.ceil(#rest / 2) * 24 - 8
	local lines = dropdown(p, 200, { { "dramatic", "Chat lines: dramatic" }, { "plain", "Chat lines: plain" } },
		function() return cfg().lines end, function(v) cfg().lines = v end)
	lines:SetPoint("TOPLEFT", 0, y)
	local every = dropdown(p, 220, { { 60, "Nearby again after 1 min" }, { 300, "Nearby again after 5 min" }, { 900, "Nearby again after 15 min" }, { 3600, "Nearby again after 1 hour" } },
		function() return cfg().nearbyEvery end, function(v) cfg().nearbyEvery = v end)
	every:SetPoint("LEFT", lines, "RIGHT", 8, 0)
	local move = ns.look.button(p, "Move cards", 100, 22)
	move:SetPoint("LEFT", every, "RIGHT", 8, 0)
	move:SetScript("OnClick", function() ns.cards.unlock() ns.cards.demo("nearby") end)
	local reset = ns.look.button(p, "Reset", 60, 22)
	reset:SetPoint("LEFT", move, "RIGHT", 6, 0)
	reset:SetScript("OnClick", function() ns.cards.resetPlace() end)
	widgets[#widgets + 1] = lines
	widgets[#widgets + 1] = every
	p.update = function()
		seg.update()
		for _, w in ipairs(widgets) do if w.update then w.update() end end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Sharing
-- ---------------------------------------------------------------------------------------------
function builders.sharing(p)
	local s = S()
	local h = heading(p, "Sharing")
	h:SetPoint("TOPLEFT", 0, 0)
	local intro = text(p, "body", 12, s.text)
	intro:SetPoint("TOPLEFT", 0, -30)
	intro:SetWidth(580)
	intro:SetText("Your marks go to guildmates and friends who run Spicy Ninja Alerts, and theirs come to you. Each player only shares their own marks, so every report shows who made it. Nothing is sent from battlegrounds.")
	local widgets = {}
	local opts = {
		{ "Share with my guild", "shareGuild", "On by default. Your marks go to guildmates who run it." },
		{ "Share with my friends", "shareFriends", "On by default. Friends (and Battle.net friends on your realm) who run it swap lists with you by whisper." },
		{ "Alert me for ninjas others reported", "useShared", "Off: their reports still show on tooltips and the list, but only your own marks set off alerts." },
		{ "Tell me when a guildmate denies a ninja", "denyFeed" },
	}
	for i, o in ipairs(opts) do
		local t = toggle(p, o[1], function() return cfg()[o[2]] end, function(v)
			cfg()[o[2]] = v
			if v and (o[2] == "shareGuild" or o[2] == "shareFriends") then ns.sync.hello(true) end
		end, o[3])
		t:SetPoint("TOPLEFT", 0, -92 - (i - 1) * 28)
		widgets[#widgets + 1] = t
	end
	local status = text(p, "body", 12, s.muted)
	status:SetPoint("TOPLEFT", 0, -214)
	status:SetWidth(580)
	local ask = ns.look.button(p, "Ask for lists again", 160, 24)
	ask:SetPoint("TOPLEFT", 0, -290)
	ask:SetScript("OnClick", function() ns.sync.hello(true) ns.chat("Asked your guild and friends for their ninja lists.") end)
	p.update = function()
		for _, w in ipairs(widgets) do w.update() end
		local guildSenders, friendSenders = 0, 0
		for _, hd in pairs(ns.db().heard) do
			if hd.src == "guild" then guildSenders = guildSenders + 1 else friendSenders = friendSenders + 1 end
		end
		local runs = 0
		for _ in pairs(ns.db().friendsRun) do runs = runs + 1 end
		local g = U.guildName()
		status:SetText((g and ("Guild: " .. g .. ". ") or "You're not in a guild. ") .. guildSenders .. " guildmates have shared lists with you.\n"
			.. "Friends: " .. friendSenders .. " shared lists, " .. runs .. " run it." .. (cfg().shareFriends and "" or " (Friends sharing is off.)"))
	end
end

-- ---------------------------------------------------------------------------------------------
-- Look
-- ---------------------------------------------------------------------------------------------
function builders.look(p)
	local s = S()
	local h = heading(p, "Look")
	h:SetPoint("TOPLEFT", 0, 0)
	local sub = text(p, "body", 11, s.muted)
	sub:SetPoint("TOPLEFT", 0, -28)
	sub:SetText("The same looks as Spicy Kill Streaks. Pick one, then Try it.")
	local TW, TH = 336, 62
	for i, key in ipairs(ns.look.ORDER) do
		local st = ns.look.STYLES[key == "match" and (ns.look.fromSKS() or "original") or key]
		local tile = CreateFrame("Button", nil, p, "BackdropTemplate")
		tile:SetSize(TW, TH)
		tile:SetPoint("TOPLEFT", ((i - 1) % 2) * (TW + 12), -52 - math.floor((i - 1) / 2) * (TH + 10))
		tile:SetBackdrop({ bgFile = ns.look.WHITE, edgeFile = ns.look.WHITE, edgeSize = cfg().look == key and 2 or 1 })
		tile:SetBackdropColor(st.panel[1], st.panel[2], st.panel[3], 1)
		local e = cfg().look == key and s.gold or st.border
		tile:SetBackdropBorderColor(e[1], e[2], e[3], 1)
		local sw = tile:CreateTexture(nil, "ARTWORK")
		sw:SetTexture(ns.MEDIA .. "Art\\Brush")
		sw:SetSize(90, 26)
		sw:SetPoint("TOPRIGHT", -8, -6)
		sw:SetVertexColor(st.danger[1], st.danger[2], st.danger[3], 1)
		local n = tile:CreateFontString(nil, "OVERLAY")
		local path = st.title and (st.title:find("\\", 1, true) and st.title or (ns.MEDIA .. "Fonts\\" .. st.title .. ".ttf")) or STANDARD_TEXT_FONT
		if not n:SetFont(path, math.min(18, st.titleSize or 16), "") then n:SetFont(STANDARD_TEXT_FONT, 14, "") end
		n:SetTextColor(st.gold[1], st.gold[2], st.gold[3])
		n:SetPoint("TOPLEFT", 10, -8)
		n:SetText(ns.look.LABELS[key])
		local b = tile:CreateFontString(nil, "OVERLAY")
		b:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "")
		b:SetTextColor(st.muted[1], st.muted[2], st.muted[3])
		b:SetPoint("TOPLEFT", n, "BOTTOMLEFT", 0, -4)
		b:SetWidth(TW - 20)
		b:SetJustifyH("LEFT")
		b:SetText(ns.look.BLURBS[key])
		tile:SetScript("OnClick", function()
			cfg().look = key
			current = "look"
			ui.rebuild()
			ui.show("look")
		end)
	end
	local try = ns.look.button(p, "Try it", 100, 26, true)
	try:SetPoint("TOPLEFT", 0, -52 - 4 * (TH + 10) - 4)
	try:SetScript("OnClick", function() ns.cards.demo("group") end)
	local tryD = ns.look.button(p, "Try DENIED", 110, 26)
	tryD:SetPoint("LEFT", try, "RIGHT", 8, 0)
	tryD:SetScript("OnClick", function() ns.cards.demo("denied") end)
end

-- ---------------------------------------------------------------------------------------------
-- About
-- ---------------------------------------------------------------------------------------------
function builders.about(p)
	local s = S()
	local h = heading(p, "About")
	h:SetPoint("TOPLEFT", 0, 0)
	local t = text(p, "body", 12, s.text)
	t:SetPoint("TOPLEFT", 0, -30)
	t:SetWidth(580)
	t:SetSpacing(3)
	t:SetText("Spicy Ninja Alerts " .. ns.VERSION .. " by Spicy Bubbletea, from the family of Spicy Kill Streaks.\n\n"
		.. "|cffffd100Commands|r\n" .. table.concat(ns.HELP, "\n") .. "\n\n"
		.. "|cffffd100What the game doesn't let an addon do|r\n"
		.. "- Posting to chat needs a click or a key press: that's what Call out (or the key binding) is for.\n"
		.. "- It can't block a ninja's invite or stop them joining: it warns you and gives you one-click Decline and Kick.\n"
		.. "- Nearby ninjas are seen on nameplates, your target, mouseover and your group's targets. Friendly nameplates are off in WoW by default.\n"
		.. "- Kicking can be refused in some groups (the Group Finder's vote kick). Use their portrait's menu then.\n"
		.. "- Sharing pauses in battlegrounds, where WoW locks addon messages.")
end

-- ---------------------------------------------------------------------------------------------
-- The debug log (/sna debug)
-- ---------------------------------------------------------------------------------------------
local logFrame
function ui.showLog()
	if not logFrame then
		logFrame = CreateFrame("Frame", "SpicyNinjaAlertsLog", UIParent, "BackdropTemplate")
		logFrame:SetSize(620, 380)
		logFrame:SetPoint("CENTER")
		logFrame:SetFrameStrata("DIALOG")
		ns.look.paint(logFrame, { window = true })
		logFrame:EnableMouse(true)
		logFrame:SetMovable(true)
		logFrame:RegisterForDrag("LeftButton")
		logFrame:SetScript("OnDragStart", logFrame.StartMoving)
		logFrame:SetScript("OnDragStop", logFrame.StopMovingOrSizing)
		tinsert(UISpecialFrames, "SpicyNinjaAlertsLog")
		local scroll = CreateFrame("ScrollFrame", nil, logFrame, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 12, -36)
		scroll:SetPoint("BOTTOMRIGHT", -32, 12)
		local box = CreateFrame("EditBox", nil, scroll)
		box:SetMultiLine(true)
		box:SetAutoFocus(false)
		box:SetWidth(560)
		box:SetFont("Fonts\\ARIALN.TTF", 12, "")
		box:SetScript("OnEscapePressed", function() logFrame:Hide() end)
		scroll:SetScrollChild(box)
		logFrame.box = box
		local title = text(logFrame, "heading", 16, S().gold)
		title:SetPoint("TOPLEFT", 12, -10)
		title:SetText("Debug log (select all and copy)")
		local close = ns.look.button(logFrame, "x", 24, 22)
		close:SetPoint("TOPRIGHT", -8, -8)
		close:SetScript("OnClick", function() logFrame:Hide() end)
	end
	logFrame.box:SetText(table.concat(ns.log, "\n"))
	logFrame:Show()
end

-- ---------------------------------------------------------------------------------------------
-- The minimap button
-- ---------------------------------------------------------------------------------------------
local mini
local function placeMini()
	local a = math.rad(cfg().minimap.angle or 200)
	mini:ClearAllPoints()
	mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 104, math.sin(a) * 104)
end
function ui.buildMinimap()
	if mini or not Minimap then return end
	mini = CreateFrame("Button", "SpicyNinjaAlertsMinimapButton", Minimap)
	mini:SetSize(32, 32)
	mini:SetFrameStrata("MEDIUM")
	mini:SetFrameLevel(8)
	mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	mini:RegisterForDrag("LeftButton")
	local bg = mini:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(24, 24)
	bg:SetPoint("CENTER")
	local icon = mini:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ns.ICON)
	icon:SetSize(22, 22)
	icon:SetPoint("CENTER")
	local border = mini:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(54, 54)
	border:SetPoint("TOPLEFT")
	mini:SetScript("OnClick", function(_, button)
		if button == "RightButton" then ns.report.open({ unit = "target" }) else ui.toggle() end
	end)
	mini:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local sc = Minimap:GetEffectiveScale()
			cfg().minimap.angle = math.deg(math.atan2(cy / sc - my, cx / sc - mx))
			placeMini()
		end)
	end)
	mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	mini:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Spicy Ninja Alerts")
		local mine, heard = ns.list.counts()
		GameTooltip:AddLine(mine .. " of yours, " .. heard .. " shared with you", 1, 1, 1)
		GameTooltip:AddLine("Click: open. Right-click: mark your target.", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
	placeMini()
	mini:SetShown(not cfg().minimap.hide)
end

-- ---------------------------------------------------------------------------------------------
-- WoW's Options > AddOns: a page that opens ours
-- ---------------------------------------------------------------------------------------------
function ui.registerSettings()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local f = CreateFrame("Frame")
	f:Hide()
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Spicy Ninja Alerts")
	local about = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	about:SetWidth(560)
	about:SetJustifyH("LEFT")
	about:SetText("Marks loot ninjas, shares the list with your guild and friends, and calls them out. Its settings, list and recent loot are in its own window.")
	local open = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	open:SetSize(200, 26)
	open:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -12)
	open:SetText("Open Spicy Ninja Alerts")
	open:SetScript("OnClick", function()
		pcall(HideUIPanel, SettingsPanel)
		ui.show("home")
	end)
	local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, f, "Spicy Ninja Alerts")
	if ok and cat then pcall(Settings.RegisterAddOnCategory, cat) end
end

table.insert(ns.onLoad, function()
	ui.buildMinimap()
	ui.registerSettings()
end)
