-- tools/preview/scene.lua: loads the addon in the fake WoW (tests/fakewow.lua) with sample ninjas,
-- opens one screen, and writes everything drawn to a JSON scene for render.js.
--   lua5.1 tools/preview/scene.lua <screen> <out.json> [tall]
-- Screens (add @<look> for a look: @classic, @original, @sauce, @arcade, @hud, @forged, @veil):
--   alert:<kind>   an alert as it lands: the card, the callout and the flash (group, invite, applicant,
--                  nearby, whisper, denied, sense, invited)
--   page:<id>      a window page (home, list, loot, alerts, sharing, look, about)
--   report         the Mark a ninja dialog
--   tooltip        a ninja's tooltip and chat lines
--   stack          three cards at once
local screen, out, tall = arg[1] or "alert:group", arg[2] or "scene.json", arg[3] == "tall"
PREVIEW = {}
local W, H = 1366, tall and 1100 or 768
local function encode(v, ids)
	local t = type(v)
	if t == "nil" then return "null" end
	if t == "boolean" then return v and "true" or "false" end
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "0" end
		return string.format("%.4f", v):gsub("%.?0+$", "")
	end
	if t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
			return string.format("\\u%04x", c:byte())
		end) .. '"'
	end
	if t == "table" then
		if ids and ids[v] then return tostring(ids[v]) end -- (an object: its id)
		if #v > 0 or next(v) == nil then
			local parts = {}
			for i = 1, #v do parts[i] = encode(v[i], ids) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local parts = {}
		for k, val in pairs(v) do parts[#parts + 1] = encode(tostring(k)) .. ":" .. encode(val, ids) end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

local KEYS = { "__name", "__w", "__h", "__wset", "__hset", "__scale", "__alpha", "__hid", "__layer", "__sub", "__level",
	"__strata", "__color", "__tex", "__vc", "__grad", "__blend", "__bdc", "__bdb", "__text", "__font", "__fontSize",
	"__flags", "__template", "__tc", "__so", "__jh", "__jv", "__ww", "__round", "__clip", "__vscroll", "__isRoot",
	"__disabled", "__gname", "__nomouse", "__ftemplate", "__checked", "__value", "__min", "__max", "__rot" }

local function dump(path)
	local ids = {}
	for _, o in ipairs(OBJECTS) do ids[o] = o.__id end
	local list = {}
	for _, o in ipairs(OBJECTS) do
		local e = { id = o.__id, parent = o.__parent and ids[o.__parent] or nil, scrollParent = o.__scrollParent and ids[o.__scrollParent] }
		for _, k in ipairs(KEYS) do
			local v = rawget(o, k)
			if v ~= nil then e[k:sub(3)] = v end
		end
		if o.__backdrop then e.backdrop = { edgeSize = o.__backdrop.edgeSize or 0, bgFile = o.__backdrop.bgFile, edgeFile = o.__backdrop.edgeFile } end
		if o.__scripts and o.__scripts.OnClick then e.click = true end
		local points = {}
		for _, p in ipairs(o.__points or {}) do
			local rel = p.rel
			if type(rel) == "string" then rel = rawget(_G, rel) end
			points[#points + 1] = { point = p.point, rel = rel and ids[rel] or nil, relPoint = p.relPoint, x = p.x, y = p.y }
		end
		if #points > 0 then e.points = points end
		list[#list + 1] = e
	end
	local fh = assert(io.open(path, "w"))
	fh:write(encode({ width = W, height = H, screen = screen, objects = list }))
	fh:close()
end

-- Screens ------------------------------------------------------------------------------------
local env = dofile("tests/fakewow.lua")
UIParent.__w, UIParent.__h = W, H
local ns = env.ns
local units = {}
UnitExists = function(u) return units[u] ~= nil or u == "player" end
UnitIsPlayer = function(u) return units[u] ~= nil end
UnitGUID = function(u) if u == "player" then return "Player-1-0001" end return units[u] and units[u].guid end
UnitName = function(u) if u == "player" then return "Tester" end return units[u] and units[u].name end
GetUnitName = function(u) return UnitName(u) end
UnitClass = function(u) local c = units[u] and units[u].class or "WARRIOR" return c, c end
IsInGroup = function() return true end
math.randomseed(3)
env.load("SpicyNinjaAlerts")
local look = screen:match("@(%w+)$")
screen = screen:gsub("@%w+$", "")
SpicyNinjaAlertsDB = { cfg = { look = look or "original" } }
env.fire("ADDON_LOADED", "SpicyNinjaAlerts")

-- sample ninjas: ours, and a guildmate's
local day = 86400
ns.db().mine["Player-1-00AA"] = { guid = "Player-1-00AA", name = "Sly Fingerson", class = "ROGUE", itemID = 19019, zone = "Deadmines (Heroic)",
	reason = "Rolled Need on every drop, then left with the chest", when = time() - 3 * day, added = time() - 3 * day, updated = time() - 3 * day }
ns.db().mine["Player-1-00AB"] = { guid = "Player-1-00AB", name = "Gimme Moore", class = "PALADIN", itemID = 12345, zone = "Scholomance",
	reason = "Master looter kept it all", when = time() - 9 * day, added = time() - 9 * day, updated = time() - 9 * day }
ns.db().heard["Player-1-0777"] = { label = "Cora Nado", src = "guild", at = time(), guild = "Spice Guild", list = {
	["Player-1-00AA"] = { guid = "Player-1-00AA", name = "Sly Fingerson", class = "ROGUE", reason = "Ninja'd the Deadmines chest", zone = "Deadmines", when = time() - 5 * day, updated = time() - 5 * day },
	["Player-1-00CC"] = { guid = "Player-1-00CC", name = "Greedy Gus", class = "MAGE", itemID = 22222, reason = "Needed plate as a mage", zone = "Stratholme", when = time() - day, updated = time() - day },
} }
ns.db().heard["Player-1-0778"] = { label = "Brisk Ember", src = "guild", at = time(), guild = "Spice Guild", list = {
	["Player-1-00DD"] = { guid = "Player-1-00DD", name = "Quick Hands", class = "HUNTER", itemID = 33333, reason = "Kicked us before the last boss", zone = "Blackrock Depths", when = time() - 2 * day, updated = time() - 2 * day },
} }
ns.db().loot = {
	{ who = "Quick Hands", itemID = 33333, kind = "won", at = time() - 600, where = "Blackrock Depths (Normal)" },
	{ who = "Nice Person", itemID = 44444, kind = "loot", at = time() - 420, where = "Blackrock Depths (Normal)" },
	{ who = "Sly Fingerson", itemID = 19019, kind = "need", at = time() - 200, where = "Deadmines (Heroic)" },
}
ns.db().totals = { denied = 7, spotted = 23, marked = 2 }
ns.db().stats["Player-1-00AA"] = { denied = 3, spotted = 6 }
ns.list.touch()

local function settle(seconds) for _ = 1, math.floor(seconds / 0.05) do env.tick(0.05) end end

if screen:match("^alert:") then
	local kind = screen:match("^alert:(%w+)")
	ns.cfg().alerts[kind == "invited" and "invite" or kind].card = true
	ns.cards.demo(kind)
	settle(kind == "denied" and 1.1 or 0.9)
elseif screen == "stack" then
	ns.cfg().alerts.nearby.callout = false
	ns.cfg().alerts.sense.callout = false
	ns.cards.demo("sense")
	settle(0.6)
	ns.cards.demo("nearby")
	settle(0.6)
	ns.cards.demo("group")
	settle(0.9)
	SpicyNinjaAlertsCallout:Hide()
	if SpicyNinjaAlertsFlash then SpicyNinjaAlertsFlash:Hide() end
elseif screen:match("^page:") then
	ns.ui.show(screen:match("^page:(%w+)"))
	-- page:alerts+menu: with the second row's voice dropdown open
	if screen:match("%+menu$") then ns.ui.openDemoMenu() end
	if SpicyNinjaAlertsMinimapButton then SpicyNinjaAlertsMinimapButton:Hide() end
elseif screen == "report" then
	units.target = { name = "Quick Hands", guid = "Player-1-0BBB", class = "HUNTER" }
	ns.report.open({ unit = "target" })
	SpicyNinjaAlertsReport.reason:SetText("Needed, won, then left")
elseif screen == "tooltip" then
	-- a stand-in GameTooltip with our lines under the game's own
	local info = ns.list.lookup("Player-1-00AA", nil, nil, { shared = true })
	local tip = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	tip:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16 })
	tip:SetBackdropColor(0.03, 0.03, 0.06, 0.92)
	tip:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	tip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 120)
	local lines = { { "Sly Fingerson", 1, 0.96, 0.41, false, 14 }, { "Level 60 Human Rogue (Player)", 1, 1, 1 }, { "<Shady Dealings>", 0.25, 1, 0.25 } }
	for _, l in ipairs(ns.detect.tooltipLines(info)) do lines[#lines + 1] = l end
	local y = -10
	for _, l in ipairs(lines) do
		local fs = tip:CreateFontString(nil, "OVERLAY")
		fs:SetFont("Fonts\\FRIZQT__.TTF", l[6] or 12, "")
		fs:SetTextColor(l[2], l[3], l[4])
		fs:SetPoint("TOPLEFT", 10, y)
		fs:SetWidth(280)
		fs:SetJustifyH("LEFT")
		fs:SetText(l[1])
		y = y - ((l[5] and #l[1] > 40) and 30 or 17)
	end
	tip:SetSize(300, -y + 8)
	-- and a chat window with a tagged line
	local chat = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	chat:SetBackdrop({ bgFile = ns.look.WHITE })
	chat:SetBackdropColor(0, 0, 0, 0.35)
	chat:SetSize(470, 150)
	chat:SetPoint("BOTTOMLEFT", 30, 110)
	local filter = FAKE.filters.CHAT_MSG_CHANNEL
	local said = {
		{ "[2. Trade] [Nice Person]: ", "LFM Deadmines, need healer", "Nice Person", "Player-1-0AAA" },
		{ "[2. Trade] [Sly Fingerson]: ", "LF group Deadmines, rogue dps, will pump", "Sly Fingerson", "Player-1-00AA" },
		{ "[2. Trade] [Brisk Ember]: ", "WTS Copper Ore", "Brisk Ember", "Player-1-0AAB" },
	}
	local prev
	local function line(textOut, r, g, b)
		local fs = chat:CreateFontString(nil, "OVERLAY")
		fs:SetFont("Fonts\\ARIALN.TTF", 14, "")
		fs:SetTextColor(r or 1, g or 1, b or 1)
		if prev then fs:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -3) else fs:SetPoint("TOPLEFT", 8, -8) end
		fs:SetWidth(450)
		fs:SetJustifyH("LEFT")
		fs:SetText(textOut)
		prev = fs
	end
	for i, s in ipairs(said) do
		-- (the game's filter changes the message; the channel and name stay in front of it)
		local _, tagged = filter(nil, "CHAT_MSG_CHANNEL", s[2], s[3], "", "", "", "", 0, 0, "", 0, 100 + i, s[4])
		line(s[1] .. (tagged or s[2]), 1, 0.75, 0.75)
	end
	line(ns.CHAT_TAG .. "|cffff3322NEARBY:|r " .. ns.list.summary(info))
end
dump(out)
