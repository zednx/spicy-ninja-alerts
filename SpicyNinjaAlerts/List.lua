-- Spicy Ninja Alerts: the ninja list.
--
--   * Ours (db.mine): players we marked, by GUID when we've seen them (a typed name is kept by name
--     until we see someone with that whole name, then it moves to their GUID by itself: whole names
--     are unique in WoW Forever's region).
--   * Heard (db.heard): the lists our guildmates and friends share, kept per sender, so every
--     report always says who made it. Nobody passes on someone else's report: each list comes
--     straight from the player who wrote it.
--   * Not a ninja (db.cleared): our own "they're fine" wins over anyone else's report.
--
-- Each entry: name, guid, class, itemID, zone, when (the ninja's day), reason, added, updated.
local ADDON, ns = ...
local U = ns.U

local list = {}
ns.list = list

local MINE_MAX = 300
list.HEARD_MAX = 80      -- entries kept per sender
list.SENDERS_MAX = 200   -- senders kept
list.REASON_MAX = 90
list.ZONE_MAX = 40

local function db() return ns.db() end

-- ---------------------------------------------------------------------------------------------
-- The index: GUID and whole-name lookups over ours and everyone's
-- ---------------------------------------------------------------------------------------------
local index, dirty = nil, true
function list.touch() dirty = true; if ns.ui and ns.ui.refresh then pcall(ns.ui.refresh) end end

local function build()
	index = { guid = {}, name = {}, first = {} }
	local function put(entry, key, by, src)
		local rec = { key = key, e = entry, by = by, src = src }
		if U.isGUID(entry.guid) then
			index.guid[entry.guid] = index.guid[entry.guid] or {}
			table.insert(index.guid[entry.guid], rec)
		end
		local nk = U.nameKey(entry.name)
		if nk then
			index.name[nk] = index.name[nk] or {}
			table.insert(index.name[nk], rec)
			local fk = U.firstKey(entry.name)
			if fk then
				index.first[fk] = index.first[fk] or {}
				index.first[fk][nk] = true
			end
		end
	end
	for key, e in pairs(db().mine) do put(e, key, nil, "me") end
	local guild = U.guildName()
	for sender, h in pairs(db().heard) do
		-- (a guild's lists count while we're in that guild; friends' always)
		local current = not (h.src == "guild" and guild and h.guild and h.guild ~= guild)
		for guid, e in pairs(current and h.list or {}) do
			if not e.guid then e.guid = guid end
			put(e, guid, h.label or sender, h.src)
		end
	end
	dirty = false
end
local function idx() if dirty or not index then build() end return index end

-- ---------------------------------------------------------------------------------------------
-- Looking a player up
-- ---------------------------------------------------------------------------------------------
-- A unit's GUID, whole name and class, when it's a player and they're readable
function list.unitInfo(unit)
	if not U.str(unit) then return nil end
	local ok, isPlayer, guid, name, classFile = pcall(function()
		if not UnitExists(unit) or not UnitIsPlayer(unit) then return false end
		local _, c = UnitClass(unit)
		return true, UnitGUID(unit), GetUnitName and GetUnitName(unit, true) or UnitName(unit), c
	end)
	if not ok or not isPlayer then return nil end
	if not U.isGUID(guid) then guid = nil end
	if not U.str(name) then name = nil end
	if not guid and not name then return nil end
	return guid, name, U.str(classFile) and classFile or nil
end

-- The ninja's record: who reported them and why. opts.all: include players we cleared; opts.mineOnly.
-- Returns nil when nobody we know lists them.
function list.lookup(guid, name, unit, opts)
	opts = opts or {}
	local class
	if unit then
		local g, n, c = list.unitInfo(unit)
		guid, name, class = guid or g, name or n, c
	end
	if not U.isGUID(guid) then guid = nil end
	local nk = name and U.nameKey(name)
	if not guid and not nk then return nil end
	local i = idx()
	local recs, seen = {}, {}
	local function take(t)
		for _, rec in ipairs(t or {}) do
			-- (a whole-name match only counts when the GUIDs don't disagree)
			if not seen[rec] and not (guid and rec.e.guid and rec.e.guid ~= guid) then
				seen[rec] = true
				recs[#recs + 1] = rec
			end
		end
	end
	if guid then take(i.guid[guid]) end
	if nk then
		take(i.name[nk])
		-- A first name alone (a sender without their family name): only when it can mean one ninja
		if not U.hasFamily(name) and #recs == 0 then
			local fk = U.firstKey(name)
			local names = fk and i.first[fk]
			if names then
				local only, count = nil, 0
				for full in pairs(names) do only, count = full, count + 1 end
				if count == 1 then take(i.name[only]) end
			end
		end
	end
	if #recs == 0 then return nil end
	local info = { guid = guid, reports = {}, count = 0 }
	for _, rec in ipairs(recs) do
		if rec.src == "me" then
			info.mine, info.mineKey = rec.e, rec.key
		elseif not opts.mineOnly then
			info.reports[#info.reports + 1] = rec
		end
		info.guid = info.guid or rec.e.guid
		info.name = info.name or rec.e.name
		info.class = info.class or rec.e.class
	end
	if opts.mineOnly and not info.mine then return nil end
	if not info.mine and not ns.cfg().useShared and not opts.shared then
		-- (shared lists switched off for alerts: callers that only show, like tooltips, pass shared)
		return nil
	end
	table.sort(info.reports, function(a, b) return (a.e.updated or a.e.when or 0) > (b.e.updated or b.e.when or 0) end)
	info.count = (info.mine and 1 or 0) + #info.reports
	info.best = info.mine or (info.reports[1] and info.reports[1].e)
	info.name = U.cleanName(name) and U.hasFamily(name) and U.cleanName(name) or info.name or U.cleanName(name)
	info.class = class or info.class
	info.key = info.mineKey or info.guid or ("name:" .. (U.nameKey(info.name) or "?"))
	info.cleared = list.isCleared(info.guid, info.name)
	if info.cleared and not opts.all then return nil end
	return info
end

-- Who reported them, as a short line: "you", "you, Bob", "Bob, Cara +2"
function list.byLine(info, max)
	max = max or 2
	local names = {}
	if info.mine then names[1] = "you" end
	for _, rec in ipairs(info.reports) do names[#names + 1] = rec.by or "?" end
	local shown = {}
	for i = 1, math.min(max, #names) do shown[i] = names[i] end
	local more = #names - #shown
	return table.concat(shown, ", ") .. (more > 0 and (" +" .. more) or "")
end

-- One line for chat: "Cora Nado: Needed on everything (Deadmines, 3 days ago). Reported by you, Bob."
function list.summary(info)
	local e = info.best or {}
	local bits = {}
	if e.reason then bits[#bits + 1] = e.reason end
	local where = {}
	if U.num(e.itemID) then where[#where + 1] = U.itemText(e.itemID) end
	if e.zone then where[#where + 1] = e.zone end
	if e.when then where[#where + 1] = U.ago(e.when) end
	return U.colorName(info.name, info.class) .. " is a ninja" .. (#bits > 0 and (": " .. table.concat(bits, " ")) or "")
		.. (#where > 0 and (" (" .. table.concat(where, ", ") .. ")") or "") .. ". Reported by " .. list.byLine(info, 3) .. "."
end

-- ---------------------------------------------------------------------------------------------
-- Our list
-- ---------------------------------------------------------------------------------------------
function list.findMine(name)
	local nk = U.nameKey(name)
	if not nk then return nil end
	for key, e in pairs(db().mine) do
		if U.nameKey(e.name) == nk then return key end
	end
	-- a first name alone: the one entry it can mean
	local fk, found, count = U.firstKey(name), nil, 0
	for key, e in pairs(db().mine) do
		if U.firstKey(e.name) == fk then found, count = key, count + 1 end
	end
	return count == 1 and found or nil
end

local function trim(entry)
	entry.reason = U.safe(entry.reason, list.REASON_MAX)
	entry.zone = U.safe(entry.zone, list.ZONE_MAX)
	entry.name = U.cleanName(entry.name)
	if not U.num(entry.itemID) or entry.itemID <= 0 then entry.itemID = nil end
	if not U.str(entry.class) or #entry.class > 15 then entry.class = nil end
	if not U.isGUID(entry.guid) then entry.guid = nil end
	return entry
end

-- Mark a ninja (or update the mark): { name, guid, class, itemID, zone, reason, when }
function list.add(data)
	local entry = trim({ name = data.name, guid = data.guid, class = data.class, itemID = data.itemID, zone = data.zone,
		reason = data.reason, when = data.when or time() })
	if not entry.name and not entry.guid then return nil, "no name" end
	local mine = db().mine
	-- the same player under another key (a typed name we now know by GUID, or the other way round)
	local key = entry.guid or ("name:" .. U.nameKey(entry.name))
	local old = list.findMine(entry.name)
	if old and old ~= key then
		local prev = mine[old]
		if not (prev.guid and entry.guid and prev.guid ~= entry.guid) then
			mine[old] = nil
			entry.added = prev.added
		end
	end
	local prev = mine[key]
	entry.added = entry.added or (prev and prev.added) or time()
	entry.updated = time()
	entry.name = entry.name or (prev and prev.name) or "?"
	entry.class = entry.class or (prev and prev.class)
	mine[key] = entry
	-- (and no longer "not a ninja")
	db().cleared[key] = nil
	if entry.name then db().cleared["name:" .. (U.nameKey(entry.name) or "")] = nil end
	if not prev then db().totals.marked = (db().totals.marked or 0) + 1 end
	-- too many: the oldest goes
	local count, oldestKey, oldestAt = 0, nil, math.huge
	for k, e in pairs(mine) do
		count = count + 1
		if (e.updated or 0) < oldestAt then oldestKey, oldestAt = k, e.updated or 0 end
	end
	if count > MINE_MAX and oldestKey ~= key then mine[oldestKey] = nil end
	list.touch()
	if ns.sync and entry.guid then ns.sync.changed("+", key) end
	return key, entry
end

function list.remove(key)
	local e = db().mine[key]
	if not e then return end
	db().mine[key] = nil
	list.touch()
	if ns.sync and U.isGUID(key) then ns.sync.changed("-", key) end
end

-- "Not a ninja": off our list, and other people's reports of them are hidden from us
function list.clear(guid, name)
	if U.isGUID(guid) then db().cleared[guid] = time() end
	local nk = U.nameKey(name)
	if nk then db().cleared["name:" .. nk] = time() end
	for key, e in pairs(db().mine) do
		if (guid and e.guid == guid) or (nk and U.nameKey(e.name) == nk) then list.remove(key) end
	end
	list.touch()
end
function list.unclear(guid, name)
	if U.isGUID(guid) then db().cleared[guid] = nil end
	local nk = U.nameKey(name)
	if nk then db().cleared["name:" .. nk] = nil end
	list.touch()
end
function list.isCleared(guid, name)
	local c = db().cleared
	if U.isGUID(guid) and c[guid] then return true end
	local nk = U.nameKey(name)
	return nk ~= nil and c["name:" .. nk] ~= nil
end

-- We've seen a player: a typed name of ours with no GUID moves to theirs (their whole name matched)
function list.seen(guid, name, classFile)
	if not U.isGUID(guid) or not U.hasFamily(name) then return end
	local key = "name:" .. U.nameKey(name)
	local e = db().mine[key]
	if not e then
		-- keep a known ninja's class fresh
		local known = db().mine[guid]
		if known and classFile and not known.class then known.class = classFile list.touch() end
		return
	end
	db().mine[key] = nil
	e.guid, e.class, e.name = guid, e.class or classFile, U.cleanName(name) or e.name
	db().mine[guid] = e
	ns.debug("list: linked", e.name, "to their GUID")
	list.touch()
	if ns.sync then ns.sync.changed("+", guid) end
end

-- Everything for the list page: { key, info } sorted newest first; filter "all", "mine", "shared"
function list.sorted(filter, search)
	local rows, done = {}, {}
	local q = search and search ~= "" and strlower(search) or nil
	local function add(guid, name)
		local info = list.lookup(guid, name, nil, { all = true, shared = true })
		if not info or done[info.key] then return end
		if filter == "mine" and not info.mine then return end
		if filter == "shared" and info.mine then return end
		if filter == "cleared" and not info.cleared then return end
		if filter ~= "cleared" and info.cleared then return end
		if q then
			local e = info.best or {}
			local hay = strlower((info.name or "") .. " " .. (e.reason or "") .. " " .. (e.zone or "") .. " " .. list.byLine(info, 9))
			if not hay:find(q, 1, true) then return end
		end
		done[info.key] = true
		rows[#rows + 1] = info
	end
	for _, e in pairs(db().mine) do add(e.guid, e.name) end
	for _, h in pairs(db().heard) do
		for guid, e in pairs(h.list or {}) do add(guid, e.name) end
	end
	table.sort(rows, function(a, b)
		local ea, eb = a.best or {}, b.best or {}
		return (ea.updated or ea.when or 0) > (eb.updated or eb.when or 0)
	end)
	return rows
end

function list.counts()
	local mine, heard, senders = 0, 0, 0
	for _ in pairs(db().mine) do mine = mine + 1 end
	local seen = {}
	for _, h in pairs(db().heard) do
		senders = senders + 1
		for guid in pairs(h.list or {}) do if not seen[guid] then seen[guid] = true heard = heard + 1 end end
	end
	return mine, heard, senders
end

-- ---------------------------------------------------------------------------------------------
-- Stats per ninja (spotted, denied) and in total
-- ---------------------------------------------------------------------------------------------
function list.bump(info, what)
	-- (test alerts don't count)
	if not info or not info.key or tostring(info.key):find("^sample:") then return end
	local s = db().stats[info.key] or {}
	s[what] = (s[what] or 0) + 1
	s.last = time()
	db().stats[info.key] = s
	db().totals[what] = (db().totals[what] or 0) + 1
end
function list.stats(info) return info and db().stats[info.key] or {} end
