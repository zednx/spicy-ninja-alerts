-- Spicy Ninja Alerts: the core. Saved settings, helpers every file shares, events, the debug log
-- and the slash commands. The other files hang their tables off `ns` (ns.list, ns.sync, ns.loot,
-- ns.detect, ns.cards, ns.report, ns.look, ns.ui).
local ADDON, ns = ...

ns.VERSION = "0.1.1"
ns.PREFIX = "SpicyNinja" -- addon message prefix (16 characters at most)
ns.MEDIA = "Interface\\AddOns\\SpicyNinjaAlerts\\Media\\"
ns.ICON = ns.MEDIA .. "Art\\Icon"

-- ---------------------------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------------------------
local U = {}
ns.U = U

-- Secret values (restricted content) can't be compared, added or joined: test before touching
function U.secret(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
function U.str(v) return not U.secret(v) and type(v) == "string" and v ~= "" end
function U.num(v) return not U.secret(v) and type(v) == "number" and v == v end

-- Text from another player or a message, made safe to show: no escape codes or line breaks, capped
function U.safe(text, max)
	if not U.str(text) then return nil end
	text = text:gsub("[|\r\n\t]", "")
	text = strtrim(text)
	if text == "" then return nil end
	return strsub(text, 1, max or 60)
end

function U.isGUID(guid)
	return U.str(guid) and #guid <= 40 and guid:match("^Player%-[%w%-]+$") ~= nil
end

-- A player's name, cleaned: no realm, no escape codes, at most 40 characters ("Cora Nado")
function U.cleanName(name)
	if not U.str(name) then return nil end
	name = strtrim((name:gsub("[|\r\n\t]", "")))
	name = name:gsub("%-[^%s]*$", "")
	name = strtrim(name)
	if name == "" then return nil end
	return strsub(name, 1, 40)
end

-- Names are matched in lower case without spaces: "Cora Nado", "cora nado" and "CoraNado" are one.
-- WoW Forever characters have a family name and whole names are unique in the region.
function U.nameKey(name)
	local clean = U.cleanName(name)
	return clean and strlower((clean:gsub("%s", ""))) or nil
end
-- The first name alone, for senders and chat lines that come without the family name
function U.firstKey(name)
	local clean = U.cleanName(name)
	return clean and strlower(strmatch(clean, "^[^%s]+") or clean) or nil
end
function U.hasFamily(name)
	local clean = U.cleanName(name)
	return clean ~= nil and clean:find("%s") ~= nil
end

function U.classColor(classFile)
	local c = U.str(classFile) and type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[classFile]
	if c and c.r then return c.r, c.g, c.b end
	return 0.9, 0.85, 0.8
end
function U.hex(r, g, b) return string.format("ff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)) end
function U.colorName(name, classFile)
	return "|c" .. U.hex(U.classColor(classFile)) .. (name or "?") .. "|r"
end

-- An item's link from its ID (cached by the client), or nil while it loads
function U.itemLink(itemID)
	if not U.num(itemID) or itemID <= 0 then return nil end
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if type(get) ~= "function" then return nil end
	local ok, _, link = pcall(get, itemID)
	if ok and U.str(link) then return link end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
	return nil
end
function U.itemIcon(itemID)
	if not U.num(itemID) then return nil end
	local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	if type(get) ~= "function" then return nil end
	local ok, icon = pcall(get, itemID)
	return ok and icon or nil
end
function U.itemIDFromLink(link)
	if not U.str(link) then return nil end
	return tonumber(strmatch(link, "item:(%d+)"))
end
-- The item, as text to show: its link when the client has it, else "item 12345"
function U.itemText(itemID)
	if not U.num(itemID) or itemID <= 0 then return nil end
	return U.itemLink(itemID) or ("item " .. itemID)
end

-- "3 days ago", "2 hours ago", "just now"
function U.ago(when)
	if not U.num(when) then return "" end
	local d = time() - when
	if d < 90 then return "just now" end
	if d < 3600 then return math.floor(d / 60) .. " min ago" end
	if d < 86400 then local h = math.floor(d / 3600) return h .. (h == 1 and " hour ago" or " hours ago") end
	local days = math.floor(d / 86400)
	if days < 60 then return days .. (days == 1 and " day ago" or " days ago") end
	return date("%d %b %Y", when)
end

function U.copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = U.copy(v) end
	return out
end

-- Is the player in a battleground? (Addon messages are locked there for the whole match.)
function U.inPvP()
	if type(IsInInstance) ~= "function" then return false end
	local ok, inside, kind = pcall(IsInInstance)
	return ok and inside and kind == "pvp" or false
end

function U.myName()
	local ok, name = pcall(function() return (UnitNameUnmodified or UnitName)("player") end)
	return ok and U.str(name) and name or nil
end
function U.myGUID()
	local ok, guid = pcall(UnitGUID, "player")
	return ok and U.isGUID(guid) and guid or nil
end
function U.guildName()
	if type(IsInGuild) ~= "function" or not IsInGuild() or type(GetGuildInfo) ~= "function" then return nil end
	local ok, name = pcall(GetGuildInfo, "player")
	return ok and U.str(name) and name or nil
end

-- ---------------------------------------------------------------------------------------------
-- Settings (one set for the account; the lists are account-wide too)
-- ---------------------------------------------------------------------------------------------
-- Every alert kind has its own: card (the popup), callout (the big text on screen), sound, chat
-- (a line in your chat window), flash (the red screen edge).
ns.DEFAULTS = {
	enabled = true,
	look = "match",         -- match (Spicy Kill Streaks' look, if installed), classic, original, sauce, arcade, hud, forged, veil
	drama = "dramatic",     -- dramatic, subtle, custom (set by hand below)
	quiet = false,          -- the quieter copies of our sounds
	soundChannel = "Master",
	alerts = {
		group = { card = true, callout = true, sound = "alarm", chat = true, flash = true, voice = "none" },
		invite = { card = true, callout = true, sound = "alarm", chat = true, flash = true, voice = "none" },
		applicant = { card = true, callout = true, sound = "alarm", chat = true, flash = false, voice = "none" },
		nearby = { card = true, callout = true, sound = "spotted", chat = true, flash = false, voice = "none" },
		whisper = { card = true, callout = false, sound = "sting", chat = true, flash = false, voice = "none" },
		denied = { card = true, callout = true, sound = "denied", chat = true, flash = true, voice = "random" },
		sense = { card = true, callout = false, sound = "sting", chat = true, flash = false, voice = "none" },
	},
	nearbyEvery = 300,      -- seconds before the same ninja nearby alerts again
	tagChat = true,         -- [NINJA] in front of a listed player's chat lines
	tagLFG = true,          -- marks in the Group Finder's lists
	tooltip = true,
	menu = true,            -- "Mark as ninja" in players' right-click menus
	sense = true,           -- "did they just ninja?" when someone leaves right after taking loot
	kickPostsDenied = true, -- Kick on the card also posts NINJA DENIED to the group
	lines = "dramatic",     -- the chat lines' wording: dramatic or plain
	-- sharing
	shareGuild = true,
	shareFriends = true,
	useShared = true,       -- guildmates' and friends' ninjas count for alerts (tooltips always show them)
	denyFeed = true,        -- "Cora DENIED a ninja" lines from the guild
	-- where things are
	cardPoint = nil, calloutPoint = nil,
	minimap = { hide = false, angle = 200 },
	debug = false,
}

-- The presets: what "Dramatic" and "Subtle" set (Silent is the master switch)
ns.PRESETS = {
	dramatic = ns.DEFAULTS.alerts,
	subtle = {
		group = { card = true, callout = false, sound = "sting", chat = true, flash = false, voice = "none" },
		invite = { card = true, callout = false, sound = "sting", chat = true, flash = false, voice = "none" },
		applicant = { card = true, callout = false, sound = "sting", chat = true, flash = false, voice = "none" },
		nearby = { card = false, callout = false, sound = "none", chat = true, flash = false, voice = "none" },
		whisper = { card = false, callout = false, sound = "none", chat = true, flash = false, voice = "none" },
		denied = { card = true, callout = false, sound = "sting", chat = true, flash = false, voice = "none" },
		sense = { card = true, callout = false, sound = "none", chat = true, flash = false, voice = "none" },
	},
}

local function fill(target, defaults)
	for k, v in pairs(defaults) do
		if target[k] == nil then
			target[k] = U.copy(v)
		elseif type(v) == "table" and type(target[k]) == "table" then
			fill(target[k], v)
		end
	end
end

function ns.db() return SpicyNinjaAlertsDB end
function ns.cfg() return SpicyNinjaAlertsDB and SpicyNinjaAlertsDB.cfg end

-- A preset sets each alert's card, callout, flash, chat line and sound; the voice lines you picked stay
function ns.applyPreset(name)
	local preset = ns.PRESETS[name]
	if not preset then return end
	local alerts = ns.cfg().alerts
	for kind, set in pairs(preset) do
		alerts[kind] = alerts[kind] or {}
		for k, v in pairs(set) do
			if k ~= "voice" then alerts[kind][k] = v end
		end
		if alerts[kind].voice == nil then alerts[kind].voice = set.voice end
	end
	ns.cfg().drama = name
end

local function initDB()
	SpicyNinjaAlertsDB = type(SpicyNinjaAlertsDB) == "table" and SpicyNinjaAlertsDB or {}
	local db = SpicyNinjaAlertsDB
	db.cfg = type(db.cfg) == "table" and db.cfg or {}
	fill(db.cfg, ns.DEFAULTS)
	db.mine = db.mine or {}       -- our own ninjas: key (GUID, or "name:<key>") -> entry
	db.heard = db.heard or {}     -- guildmates' and friends' lists: sender key -> { label, src, at, list }
	db.cleared = db.cleared or {} -- "not a ninja" (ours wins over what others report): key -> time
	db.loot = db.loot or {}       -- recent loot seen
	db.stats = db.stats or {}     -- per ninja key: { spotted, denied, last }
	-- (0.1.0 counted test alerts too: drop them, and count the totals again from real ninjas only)
	if not db.statsFixed then
		for key in pairs(db.stats) do if tostring(key):find("^sample:") then db.stats[key] = nil end end
		local marked = type(db.totals) == "table" and db.totals.marked or nil
		db.totals = { marked = marked }
		for _, st in pairs(db.stats) do
			for what, n in pairs(st) do if what ~= "last" and type(n) == "number" then db.totals[what] = (db.totals[what] or 0) + n end end
		end
		db.statsFixed = true
	end
	db.totals = db.totals or { denied = 0, spotted = 0, marked = 0 }
	db.friendsRun = db.friendsRun or {} -- friends who answered "do you run it?": key -> time
	db.version = ns.VERSION
end

-- ---------------------------------------------------------------------------------------------
-- Debug log and chat
-- ---------------------------------------------------------------------------------------------
ns.log = {}
function ns.debug(...)
	local parts = {}
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		parts[#parts + 1] = U.secret(v) and "<secret>" or tostring(v)
	end
	local line = date("%H:%M:%S") .. " " .. table.concat(parts, " ")
	ns.log[#ns.log + 1] = line
	if #ns.log > 400 then table.remove(ns.log, 1) end
	if ns.cfg() and ns.cfg().debug then print("|cff888888SNA|r " .. line) end
end

ns.CHAT_TAG = "|T" .. ns.ICON .. ":14:14|t |cffff4a2aNinja Alerts|r: "
function ns.chat(text)
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
		DEFAULT_CHAT_FRAME:AddMessage(ns.CHAT_TAG .. text)
	else
		print(ns.CHAT_TAG .. text)
	end
end

-- ---------------------------------------------------------------------------------------------
-- Events: ns.on("EVENT", fn) from any file
-- ---------------------------------------------------------------------------------------------
local handlers = {}
local frame = CreateFrame("Frame")
ns.eventFrame = frame
function ns.on(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		pcall(frame.RegisterEvent, frame, event)
	end
	table.insert(handlers[event], fn)
end
-- Each event's handlers are timed: /sna perf lists the slowest, and anything over 8 ms goes to the debug log
ns.perf = { worst = {}, count = {}, total = {} }
local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	local t0 = clock and clock()
	for i = 1, #list do
		local ok, err = pcall(list[i], ...)
		if not ok then ns.debug("error in", event, err) end
	end
	if t0 then
		local ms = clock() - t0
		local p = ns.perf
		p.count[event] = (p.count[event] or 0) + 1
		p.total[event] = (p.total[event] or 0) + ms
		if ms > (p.worst[event] or 0) then p.worst[event] = ms end
		if ms > 8 then ns.debug(("slow: %s took %.1f ms"):format(event, ms)) end
	end
end)
-- Times a piece of work that isn't an event (timers, scans): ns.timed("name", fn, ...)
function ns.timed(name, fn, ...)
	local t0 = clock and clock()
	local ok, err = pcall(fn, ...)
	if not ok then ns.debug("error in", name, err) end
	if t0 then
		local ms = clock() - t0
		local p = ns.perf
		p.count[name] = (p.count[name] or 0) + 1
		p.total[name] = (p.total[name] or 0) + ms
		if ms > (p.worst[name] or 0) then p.worst[name] = ms end
		if ms > 8 then ns.debug(("slow: %s took %.1f ms"):format(name, ms)) end
	end
end
function ns.perfReport()
	local rows = {}
	for name, worst in pairs(ns.perf.worst) do rows[#rows + 1] = { name = name, worst = worst } end
	table.sort(rows, function(a, b) return a.worst > b.worst end)
	if #rows == 0 then ns.chat("Nothing timed yet.") return end
	ns.chat("Slowest this session (worst, average, times):")
	for i = 1, math.min(8, #rows) do
		local r = rows[i]
		local n = ns.perf.count[r.name] or 1
		ns.chat(("  %s: %.1f ms, %.2f ms, %d"):format(r.name, r.worst, (ns.perf.total[r.name] or 0) / n, n))
	end
end

-- Other files add to this list to run once the saved variables are loaded
ns.onLoad = {}
ns.on("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	initDB()
	for _, fn in ipairs(ns.onLoad) do
		local ok, err = pcall(fn)
		if not ok then ns.debug("error at load", err) end
	end
	ns.loaded = true
end)

-- ---------------------------------------------------------------------------------------------
-- Sounds
-- ---------------------------------------------------------------------------------------------
-- Our own sounds, then some of the game's (by sound kit name, looked up in SOUNDKIT)
ns.SOUNDS = {
	{ key = "alarm", label = "Ninja alarm" },
	{ key = "spotted", label = "Blade and drum" },
	{ key = "denied", label = "DENIED stamp" },
	{ key = "sting", label = "Blade ring" },
	{ key = "vanish", label = "Smoke puff" },
	-- the game's own (by sound kit name, tried in order; a client without any of them plays the raid warning)
	{ key = "raidwarning", label = "Raid warning", kit = { "RAID_WARNING" } },
	{ key = "bosswarning", label = "Boss warning", kit = { "RAID_BOSS_EMOTE_WARNING" } },
	{ key = "pvpalert", label = "PvP alert", kit = "faction" },
	{ key = "pvpqueue", label = "PvP queue pop", kit = { "PVP_THROUGH_QUEUE" } },
	{ key = "readycheck", label = "Ready check", kit = { "READY_CHECK" } },
	{ key = "alarmclock", label = "Alarm clock", kit = { "ALARM_CLOCK_WARNING_3" } },
	{ key = "none", label = "No sound" },
}
local RAID_WARNING_FILE = 567397 -- sound/interface/raidwarning.ogg
-- The battleground's warning horn for your own side (the one that plays when a flag is taken)
local function factionKits()
	local f = type(UnitFactionGroup) == "function" and UnitFactionGroup("player")
	if f == "Alliance" then return { "PVP_WARNING_ALLIANCE", "PVP_WARNING_HORDE" } end
	return { "PVP_WARNING_HORDE", "PVP_WARNING_ALLIANCE" }
end
-- The sound kit id a sound resolves to on this client, or nil (then the raid warning file plays)
function ns.soundKit(entry)
	local kits = entry.kit == "faction" and factionKits() or entry.kit
	if type(SOUNDKIT) ~= "table" or type(kits) ~= "table" then return nil end
	for _, name in ipairs(kits) do
		if type(SOUNDKIT[name]) == "number" then return SOUNDKIT[name], name end
	end
	return nil
end
function ns.soundLabel(key)
	for _, s in ipairs(ns.SOUNDS) do if s.key == key then return s.label end end
	return key
end
function ns.playSound(key)
	if not key or key == "none" then return end
	local channel = ns.cfg() and ns.cfg().soundChannel or "Master"
	for _, s in ipairs(ns.SOUNDS) do
		if s.key == key then
			if s.kit then
				local id = ns.soundKit(s)
				local ok, played = false, false
				if id then ok, played = pcall(PlaySound, id, channel) end
				if not ok or played == false then pcall(PlaySoundFile, RAID_WARNING_FILE, channel) end
			else
				local folder = (ns.cfg() and ns.cfg().quiet) and "Sounds\\quiet\\" or "Sounds\\"
				pcall(PlaySoundFile, ns.MEDIA .. folder .. key .. ".ogg", channel)
			end
			return
		end
	end
end

-- Voice lines (Media/Voice): each alert can play one after its sound: none, a random one (never the
-- same twice running) or a set one
ns.VOICE = {
	{ key = "averted", label = "Averted" }, { key = "seeya", label = "Seeya" }, { key = "seeya2", label = "Seeya 2" },
	{ key = "loser", label = "Loser" }, { key = "loser1", label = "Loser 1" }, { key = "loser2", label = "Loser 2" },
	{ key = "loser3", label = "Loser 3" }, { key = "sucker", label = "Sucker" }, { key = "yousuck", label = "You suck" },
	{ key = "dirtbag", label = "Dirtbag" }, { key = "nomercy", label = "No mercy" }, { key = "friendlyfire", label = "Friendly fire" },
	{ key = "deathwarrant", label = "Death warrant" }, { key = "judgement", label = "Judgement" },
}
local lastVoice
function ns.playVoice(which)
	if not which or which == "none" then return nil end
	local key = which
	if which == "random" then
		local n = #ns.VOICE
		local i = math.random(n)
		if ns.VOICE[i].key == lastVoice then i = i % n + 1 end
		key = ns.VOICE[i].key
	end
	lastVoice = key
	local folder = (ns.cfg() and ns.cfg().quiet) and "Voice\\quiet\\" or "Voice\\"
	pcall(PlaySoundFile, ns.MEDIA .. folder .. key .. ".ogg", ns.cfg() and ns.cfg().soundChannel or "Master")
	return key
end

-- ---------------------------------------------------------------------------------------------
-- Posting to chat: only from a click or key press (WoW blocks posts from events)
-- ---------------------------------------------------------------------------------------------
-- Where a post to "the group" goes: the instance group, raid or party
function ns.groupChannel()
	local instance = type(LE_PARTY_CATEGORY_INSTANCE) == "number" and type(IsInGroup) == "function" and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
	if instance then return "INSTANCE_CHAT" end
	if type(IsInRaid) == "function" and IsInRaid() then return "RAID" end
	if type(IsInGroup) == "function" and IsInGroup() then return "PARTY" end
	return nil
end
function ns.post(line, channel)
	channel = channel or ns.groupChannel()
	if not channel then
		ns.chat("You're not in a group, so here it is just for you: " .. line)
		return false
	end
	line = strsub(line, 1, 255)
	local ok = pcall(SendChatMessage, line, channel)
	if not ok then
		-- (an item link can be refused in some content: try again without it)
		ok = pcall(SendChatMessage, (line:gsub("|c[^|]*|H.-|h(.-)|h|r", "%1")), channel)
	end
	if not ok then ns.chat("Couldn't post to chat.") end
	ns.debug("post", channel, ok and "ok" or "failed", line)
	return ok
end

-- ---------------------------------------------------------------------------------------------
-- Slash commands: /sna, /ninja
-- ---------------------------------------------------------------------------------------------
ns.HELP = {
	"|cffffd100/sna|r open the settings and your ninja list",
	"|cffffd100/sna mark [name]|r mark a ninja (your target if no name)",
	"|cffffd100/sna remove <name>|r take a ninja off your list",
	"|cffffd100/sna check <name>|r is this player on anyone's list?",
	"|cffffd100/sna loot|r recent loot, to mark a ninja from",
	"|cffffd100/sna test [group|nearby|invite|denied|sense]|r show an alert with a sample ninja",
	"|cffffd100/sna callout|r post the last ninja callout to your group",
	"|cffffd100/sna sync|r ask your guild and friends for their lists again",
	"|cffffd100/sna probe|r check which of the game's hooks this client offers",
	"|cffffd100/sna perf|r what took longest this session (for stutter reports)",
	"|cffffd100/sna debug|r the debug log",
}
function ns.slash(msg)
	msg = strtrim(msg or "")
	local cmd, rest = strmatch(msg, "^(%S*)%s*(.-)$")
	cmd = strlower(cmd or "")
	if cmd == "" then
		if ns.ui then ns.ui.toggle() end
	elseif cmd == "mark" or cmd == "add" then
		if ns.report then ns.report.open({ name = rest ~= "" and rest or nil, unit = rest == "" and "target" or nil }) end
	elseif cmd == "remove" or cmd == "del" then
		local key = ns.list and ns.list.findMine(rest)
		if key then ns.list.remove(key) ns.chat((U.cleanName(rest) or rest) .. " is off your ninja list.")
		else ns.chat("No one called " .. (rest ~= "" and rest or "that") .. " on your list.") end
	elseif cmd == "check" then
		local info = ns.list and ns.list.lookup(nil, rest ~= "" and rest or nil, rest == "" and "target" or nil)
		if info then ns.chat(ns.list.summary(info)) else ns.chat((rest ~= "" and rest or "Your target") .. " isn't on any ninja list you know of.") end
	elseif cmd == "loot" then
		if ns.ui then ns.ui.open("loot") end
	elseif cmd == "list" then
		if ns.ui then ns.ui.open("list") end
	elseif cmd == "test" or cmd == "demo" then
		if ns.cards then ns.cards.demo(rest ~= "" and strlower(rest) or "group") end
	elseif cmd == "callout" then
		if ns.cards then ns.cards.postLast() end
	elseif cmd == "sync" then
		if ns.sync then ns.sync.hello(true) end
		ns.chat("Asked your guild and friends for their ninja lists.")
	elseif cmd == "perf" then
		ns.perfReport()
	elseif cmd == "probe" then
		if ns.detect then for _, line in ipairs(ns.detect.probe()) do ns.chat(line) end end
	elseif cmd == "debug" then
		if rest == "on" then ns.cfg().debug = true ns.chat("Debug lines on.")
		elseif rest == "off" then ns.cfg().debug = false ns.chat("Debug lines off.")
		elseif ns.ui then ns.ui.showLog() end
	else
		for _, line in ipairs(ns.HELP) do ns.chat(line) end
	end
end
SLASH_SPICYNINJAALERTS1 = "/sna"
SLASH_SPICYNINJAALERTS2 = "/ninja"
SlashCmdList.SPICYNINJAALERTS = function(msg) ns.slash(msg) end

-- Key bindings (Bindings.xml): key presses may post to chat
BINDING_HEADER_SPICYNINJAALERTS = "Spicy Ninja Alerts"
BINDING_NAME_SPICYNINJAALERTS_CALLOUT = "Post the last ninja callout"
BINDING_NAME_SPICYNINJAALERTS_MARK = "Mark my target as a ninja"
function SpicyNinjaAlerts_Callout() if ns.cards then ns.cards.postLast() end end
function SpicyNinjaAlerts_Mark() if ns.report then ns.report.open({ unit = "target" }) end end
