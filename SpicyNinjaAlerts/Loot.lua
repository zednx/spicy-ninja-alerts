-- Spicy Ninja Alerts: recent loot, so a ninja's item and where it happened fill in by themselves.
--
--   * Who got what: the loot lines in chat ("Cora receives loot: [Item].", "Cora won: [Item]",
--     "Cora has selected Need for: [Item]") and ENCOUNTER_LOOT_RECEIVED. Green items and better.
--   * Where: the zone, the dungeon and its difficulty at that moment. The last dungeon we were in is
--     remembered for a while after we leave it, since marks are usually made once the run is over.
--   * Ninja sense: someone in our group who takes an item and leaves the group within a few minutes
--     gets a "Did they just ninja?" card (off under Alerts).
local ADDON, ns = ...
local U = ns.U

local loot = {}
ns.loot = loot

local KEEP = 80          -- loot lines kept
local MIN_QUALITY = 2    -- green and better
local SENSE_WINDOW = 180 -- seconds: leaving this soon after taking an item is suspicious
local LAST_INSTANCE_FOR = 3600

-- ---------------------------------------------------------------------------------------------
-- Where we are
-- ---------------------------------------------------------------------------------------------
local lastInstance -- { name, difficulty, left }
function loot.instanceNow()
	local ok, name, kind, _, difficultyName = pcall(GetInstanceInfo)
	if ok and U.str(name) and (kind == "party" or kind == "raid" or kind == "scenario") then
		return name, U.str(difficultyName) and difficultyName or nil
	end
	return nil
end

-- "Deadmines (Heroic)", else the zone and subzone: "Elwynn Forest, Goldshire"
function loot.where()
	local inst, diff = loot.instanceNow()
	if inst then return inst .. (diff and (" (" .. diff .. ")") or "") end
	local zone = type(GetRealZoneText) == "function" and GetRealZoneText() or nil
	local sub = type(GetSubZoneText) == "function" and GetSubZoneText() or nil
	if U.str(zone) and U.str(sub) and sub ~= zone then return zone .. ", " .. sub end
	return U.str(zone) and zone or nil
end

-- The dungeon the mark is most likely about: the one we're in, or the last one left this past hour
function loot.likelyPlace()
	local inst, diff = loot.instanceNow()
	if inst then return inst .. (diff and (" (" .. diff .. ")") or "") end
	if lastInstance and time() - (lastInstance.left or time()) < LAST_INSTANCE_FOR then
		return lastInstance.name .. (lastInstance.difficulty and (" (" .. lastInstance.difficulty .. ")") or "")
	end
	return loot.where()
end

ns.on("PLAYER_ENTERING_WORLD", function()
	local inst, diff = loot.instanceNow()
	if inst then
		lastInstance = { name = inst, difficulty = diff }
	elseif lastInstance and not lastInstance.left then
		lastInstance.left = time()
	end
end)

-- ---------------------------------------------------------------------------------------------
-- Reading loot lines
-- ---------------------------------------------------------------------------------------------
local function toPattern(global, fallback)
	local s = type(global) == "string" and global or fallback
	s = s:gsub("%%%d%$", "%%")                  -- (numbered placeholders: %1$s)
	s = s:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
	s = s:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
	return "^" .. s .. "$"
end

local PATTERNS -- built on first use (the game's strings are all loaded by then)
local function patterns()
	if PATTERNS then return PATTERNS end
	PATTERNS = {
		{ kind = "loot", p = toPattern(LOOT_ITEM_MULTIPLE, "%s receives loot: %sx%d.") },
		{ kind = "loot", p = toPattern(LOOT_ITEM, "%s receives loot: %s.") },
		{ kind = "loot", p = toPattern(LOOT_ITEM_PUSHED, "%s receives item: %s.") },
		{ kind = "won", p = toPattern(LOOT_ROLL_WON, "%s won: %s") },
		{ kind = "need", p = toPattern(LOOT_ROLL_NEED, "%s has selected Need for: %s") },
	}
	return PATTERNS
end

local QUALITY_BY_COLOR = { ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6, ["00ccff"] = 7 }
function loot.quality(link)
	if not U.str(link) then return nil end
	local q = tonumber(strmatch(link, "|cnIQ(%d):"))
	if q then return q end
	local c = strmatch(link, "|c%x%x(%x%x%x%x%x%x)")
	if c then return QUALITY_BY_COLOR[strlower(c)] or 1 end
	return nil
end

function loot.entries() return ns.db().loot end

-- A loot line: who, the item's link, what happened ("loot", "won", "need")
function loot.add(who, link, kind)
	who = U.cleanName(who)
	local itemID = U.itemIDFromLink(link)
	if not who or not itemID then return end
	local q = loot.quality(link)
	if q and q < MIN_QUALITY then return end
	local log = ns.db().loot
	-- (the same item for the same player twice in a few seconds: a need, then the win: keep one, the win)
	local last = log[#log]
	if last and last.who == who and last.itemID == itemID and time() - last.at < 90 then
		if kind == "won" or kind == "loot" then last.kind = kind end
		return last
	end
	local e = { who = who, itemID = itemID, link = link, kind = kind, at = time(), where = loot.likelyPlace() }
	log[#log + 1] = e
	while #log > KEEP do table.remove(log, 1) end
	if ns.ui and ns.ui.refresh then pcall(ns.ui.refresh) end
	loot.watch(e)
	return e
end

function loot.parse(text)
	if not U.str(text) then return nil end
	for _, pat in ipairs(patterns()) do
		local who, link = strmatch(text, pat.p)
		if who and link then
			-- "You receive loot" lines have their own strings, so `who` is always someone else here
			if pat.kind == "need" then
				-- (this one names the player first in English; some languages swap the order)
				if who:find("|H") then who, link = link, who end
			end
			if who:find("|H") and not link:find("|H") then who, link = link, who end
			return who, link, pat.kind
		end
	end
	return nil
end

ns.on("CHAT_MSG_LOOT", function(text)
	local who, link, kind = loot.parse(text)
	if who then loot.add(who, link, kind) end
end)
ns.on("ENCOUNTER_LOOT_RECEIVED", function(_, itemID, link, _, playerName)
	if U.str(playerName) and U.str(link) then loot.add(playerName, link, "loot") end
end)

-- Recent loot for a player (newest first)
function loot.forName(name)
	local out = {}
	local key, first = U.nameKey(name), U.firstKey(name)
	if not key then return out end
	local log = ns.db().loot
	for i = #log, 1, -1 do
		local e = log[i]
		local ek = U.nameKey(e.who)
		if ek == key or (not U.hasFamily(e.who) and U.firstKey(e.who) == first) or (not U.hasFamily(name) and U.firstKey(e.who) == first) then
			out[#out + 1] = e
		end
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Ninja sense: took an item, left the group
-- ---------------------------------------------------------------------------------------------
local recent = {} -- name key -> loot entry, while they're in our group
function loot.watch(e)
	if not ns.cfg().sense then return end
	local key = U.nameKey(e.who)
	if key then recent[key] = e end
end

function loot.memberLeft(name, guid, classFile)
	local key = U.nameKey(name)
	local e = key and recent[key]
	if not e then
		-- (a sender's first name only)
		local first = U.firstKey(name)
		for k, v in pairs(recent) do if U.firstKey(v.who) == first then e, key = v, k break end end
	end
	if not e then return end
	recent[key] = nil
	if time() - e.at > SENSE_WINDOW then return end
	if ns.list.lookup(guid, name, nil, { mineOnly = true }) then return end -- (already marked)
	if ns.list.isCleared(guid, name) then return end
	if ns.cards then ns.cards.sense({ name = U.cleanName(name) or e.who, guid = guid, class = classFile, itemID = e.itemID, zone = e.where, loot = e }) end
end

ns.on("GROUP_LEFT", function() for k in pairs(recent) do recent[k] = nil end end)
