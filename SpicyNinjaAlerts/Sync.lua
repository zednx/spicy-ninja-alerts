-- Spicy Ninja Alerts: sharing ninja lists with the guild and with friends, the way Spicy Kill
-- Streaks shares its KOS list (the same rules: guild and friends on by default; nothing sent while
-- a switch is off, nothing from battlegrounds; everything received is checked and capped).
--
-- Each player shares only their own marks. A report always arrives from the player who made it, so
-- nobody can pass on a mark in someone else's name, and every tooltip says who reported them.
--
-- Messages (prefix "SpicyNinja"), tab-separated, the sender's GUID last:
--   N  ver  +  scope  guid  name  class  itemID  when  zone  reason  senderGUID   a mark (new or changed)
--   N  ver  -  scope  guid  senderGUID                                            a mark taken off
--   N  ver  S  scope  count  senderGUID          the start of a whole list: what we had from them is replaced
--   N  ver  L  scope  count  senderGUID          hello at login: "send me your lists" (answered with S and +)
--   N  ver  D  scope  guid  name  senderGUID     "I just DENIED this ninja" (a line in guildmates' chat)
--   N  ver  ?  f  share(1/0)  senderGUID         to a friend: do you run it? (answered with !)
--   N  ver  !  f  share(1/0)  senderGUID         the answer
-- scope: the guild's name for GUILD messages, "f" for whispers to friends.
local ADDON, ns = ...
local U = ns.U

local sync = {}
ns.sync = sync

local SEND_GAP = 0.35       -- seconds between our messages
local QUEUE_MAX = 250
local BUDGET, BUDGET_FOR = 120, 60 -- messages a sender may send us in BUDGET_FOR seconds
local REPLY_EVERY = 120     -- we answer a guild hello at most this often (one answer reaches the whole guild)
local SHARE_MAX = 80        -- our marks shared (the newest)

local function cfg() return ns.cfg() end
local function field(s, max) return strsub((tostring(s or ""):gsub("[\t|\r\n]", "")), 1, max or 60) end

-- Cut text to a byte length without splitting a multi-byte letter
local function cut(s, max)
	if #s <= max then return s end
	s = strsub(s, 1, max)
	while #s > 0 do
		local last = s:byte(#s)
		if last < 0x80 then break end
		if last >= 0xC0 then s = strsub(s, 1, #s - 1) break end
		s = strsub(s, 1, #s - 1)
	end
	return s
end

-- ---------------------------------------------------------------------------------------------
-- Sending
-- ---------------------------------------------------------------------------------------------
local registered = false
local function register()
	if registered then return true end
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		registered = pcall(C_ChatInfo.RegisterAddonMessagePrefix, ns.PREFIX) and true or false
	end
	return registered
end

local queue, sending = {}, false
sync.queue = queue
local function pump()
	local item = table.remove(queue, 1)
	if not item then sending = false return end
	if not U.inPvP() and register() then
		local ok, result = pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, item.msg, item.channel, item.target)
		ns.debug("sync: sent", item.channel, item.target or "", ok and tostring(result) or "failed", (item.msg:gsub("\t", " ")))
		-- (11: addon messages locked here for now: try again in a while)
		if ok and result == 11 and not item.retried then
			item.retried = true
			C_Timer.After(15, function() table.insert(queue, item) if not sending then sending = true pump() end end)
		end
	end
	C_Timer.After(SEND_GAP, pump)
end
function sync.send(msg, channel, target)
	if U.inPvP() or #queue >= QUEUE_MAX then return false end
	queue[#queue + 1] = { msg = msg, channel = channel, target = target }
	if not sending then
		sending = true
		pump()
	end
	return true
end

local function head(sub, scope) return table.concat({ "N", ns.VERSION, sub, field(scope, 30) }, "\t") end
local function tail() return "\t" .. (U.myGUID() or "") end

-- A mark as the message body (cut to fit 255 bytes)
local function markMsg(scope, guid, e)
	local base = table.concat({ head("+", scope), guid, field(e.name, 40), field(e.class, 15), tostring(e.itemID or 0),
		tostring(e.when or e.updated or 0), field(e.zone, 40) }, "\t")
	local reason = field(e.reason, 90)
	local room = 254 - #base - 1 - #tail()
	return base .. "\t" .. cut(reason, math.max(0, room)) .. tail()
end

-- Where our news goes: the guild (when sharing with it) and friends who run it (when sharing with them)
function sync.guildOn() return cfg().enabled and cfg().shareGuild and U.guildName() ~= nil end
function sync.friendsOn() return cfg().enabled and cfg().shareFriends end

local function toEveryone(build)
	if sync.guildOn() then sync.send(build(U.guildName()), "GUILD") end
	if sync.friendsOn() then
		for _, f in ipairs(sync.friendTargets()) do sync.send(build("f"), "WHISPER", f) end
	end
end

-- Our own marks, newest first, the ones known by GUID
function sync.myShared()
	local out = {}
	for key, e in pairs(ns.db().mine) do
		if U.isGUID(key) then out[#out + 1] = { guid = key, e = e } end
	end
	table.sort(out, function(a, b) return (a.e.updated or 0) > (b.e.updated or 0) end)
	while #out > SHARE_MAX do table.remove(out) end
	return out
end

-- One of our marks changed
function sync.changed(kind, key)
	if not U.isGUID(key) then return end
	if kind == "-" then
		toEveryone(function(scope) return table.concat({ head("-", scope), key }, "\t") .. tail() end)
	else
		local e = ns.db().mine[key]
		if e then toEveryone(function(scope) return markMsg(scope, key, e) end) end
	end
end

-- Our whole list: "S" then every mark
function sync.sendList(channel, target, scope)
	local items = sync.myShared()
	sync.send(table.concat({ head("S", scope), tostring(#items) }, "\t") .. tail(), channel, target)
	for _, it in ipairs(items) do sync.send(markMsg(scope, it.guid, it.e), channel, target) end
end

-- "I denied a ninja": a line for guildmates and friends
function sync.denied(info)
	if not info or not U.isGUID(info.guid) then return end
	toEveryone(function(scope) return table.concat({ head("D", scope), info.guid, field(info.name, 40) }, "\t") .. tail() end)
end

-- At login, or /sna sync: ask for everyone's lists
function sync.hello(force)
	if sync.guildOn() then sync.send(table.concat({ head("L", U.guildName()), tostring(#sync.myShared()) }, "\t") .. tail(), "GUILD") end
	if sync.friendsOn() then sync.askFriends(force) end
end

-- ---------------------------------------------------------------------------------------------
-- Friends (the friends list, and Battle.net friends in WoW on our realm and faction)
-- ---------------------------------------------------------------------------------------------
local function myRealm()
	local r = type(GetNormalizedRealmName) == "function" and GetNormalizedRealmName() or nil
	if not U.str(r) then r = (type(GetRealmName) == "function" and GetRealmName() or ""):gsub("%s", "") end
	return r or ""
end

-- Online friends we could whisper: { name, key }. Kept for a minute (Battle.net friend events come in
-- bursts, and going through every friend each time is what made the game stutter)
local friendsCache, friendsAt = nil, 0
function sync.friendsChanged() friendsCache = nil end
function sync.onlineFriends()
	if friendsCache and GetTime() - friendsAt < 60 then return friendsCache end
	friendsCache, friendsAt = sync.scanFriends(), GetTime()
	return friendsCache
end
function sync.scanFriends()
	local out, seen = {}, {}
	local function add(name)
		local key = U.nameKey(name)
		if key and not seen[key] then seen[key] = true out[#out + 1] = { name = name, key = key } end
	end
	if C_FriendList and C_FriendList.GetNumFriends then
		pcall(function()
			for i = 1, C_FriendList.GetNumFriends() or 0 do
				local info = C_FriendList.GetFriendInfoByIndex(i)
				if type(info) == "table" and info.connected == true and U.str(info.name) then add(info.name) end
			end
		end)
	end
	if C_BattleNet and C_BattleNet.GetFriendAccountInfo and type(BNGetNumFriends) == "function" then
		local faction = select(1, UnitFactionGroup("player"))
		pcall(function()
			for i = 1, BNGetNumFriends() or 0 do
				local a = C_BattleNet.GetFriendAccountInfo(i)
				local g = type(a) == "table" and a.gameAccountInfo
				if type(g) == "table" and g.isOnline and g.clientProgram == (BNET_CLIENT_WOW or "WoW") and U.str(g.characterName)
					and (not U.str(g.factionName) or g.factionName == faction)
					and (type(WOW_PROJECT_ID) ~= "number" or type(g.wowProjectID) ~= "number" or g.wowProjectID == WOW_PROJECT_ID) then
					local name = g.characterName
					if U.str(g.realmName) and strlower((g.realmName:gsub("%s", ""))) ~= strlower(myRealm()) then
						name = name .. "-" .. g.realmName:gsub("%s", "")
					end
					add(name)
				end
			end
		end)
	end
	return out
end

function sync.isFriend(sender)
	local key = U.nameKey(sender)
	local first = U.firstKey(sender)
	for _, f in ipairs(sync.onlineFriends()) do
		if f.key == key or (not U.hasFamily(sender) and U.firstKey(f.name) == first) then return true end
	end
	return false
end

-- Friends who answered that they run it and share with friends
function sync.friendTargets()
	local out = {}
	local runs = ns.db().friendsRun
	for _, f in ipairs(sync.onlineFriends()) do
		if runs[f.key] then out[#out + 1] = f.name end
	end
	return out
end

local asked = {}
function sync.askFriends(force)
	for _, f in ipairs(sync.onlineFriends()) do
		if force or not asked[f.key] then
			asked[f.key] = true
			sync.send(table.concat({ head("?", "f"), cfg().shareFriends and "1" or "0" }, "\t") .. tail(), "WHISPER", f.name)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Receiving
-- ---------------------------------------------------------------------------------------------
local budget = {}
local function overBudget(sender)
	local now = GetTime()
	local b = budget[sender]
	if not b or now - b.start > BUDGET_FOR then budget[sender] = { start = now, count = 1 } return false end
	b.count = b.count + 1
	return b.count > BUDGET
end

-- The sender's list, made when needed (at most SENDERS_MAX senders kept: the stalest goes)
local function heardFrom(guid, label, src)
	local heard = ns.db().heard
	local h = heard[guid]
	if not h then
		local count, stalest, stalestAt = 0, nil, math.huge
		for k, v in pairs(heard) do
			count = count + 1
			if (v.at or 0) < stalestAt then stalest, stalestAt = k, v.at or 0 end
		end
		if count >= ns.list.SENDERS_MAX and stalest then heard[stalest] = nil end
		h = { list = {} }
		heard[guid] = h
	end
	h.label, h.src, h.at = label, src, time()
	if src == "guild" then h.guild = U.guildName() end
	return h
end

local lastReply = 0
function sync.receive(prefix, msg, channel, sender)
	if prefix ~= ns.PREFIX then return end
	if not (U.str(msg) and U.str(sender)) or #msg > 255 then return end
	if not ns.loaded or not cfg().enabled then return end
	local f = { strsplit("\t", msg) }
	if f[1] ~= "N" then return end
	local senderGUID = f[#f]
	if not U.isGUID(senderGUID) or senderGUID == U.myGUID() then return end -- (our own echo)
	if overBudget(senderGUID) then return end
	local sub, scope = f[3], f[4]
	local src
	if channel == "GUILD" then
		if not sync.guildOn() or scope ~= field(U.guildName(), 30) then return end
		src = "guild"
	elseif channel == "WHISPER" then
		if not sync.friendsOn() or scope ~= "f" or not sync.isFriend(sender) then return end
		src = "friend"
	else
		return
	end
	local label = U.safe(U.cleanName(sender), 40) or "?"
	ns.debug("sync: got", sub, "from", label, "via", channel)

	if sub == "?" or sub == "!" then
		local key = U.nameKey(sender)
		if key then ns.db().friendsRun[key] = f[5] == "1" and time() or nil end
		if sub == "?" then
			sync.send(table.concat({ head("!", "f"), "1" }, "\t") .. tail(), "WHISPER", sender)
			C_Timer.After(2 + math.random() * 3, function() sync.sendList("WHISPER", sender, "f") end)
		elseif f[5] == "1" then
			C_Timer.After(1 + math.random() * 2, function() sync.sendList("WHISPER", sender, "f") end)
		end
		return
	end
	if sub == "L" then
		if src == "guild" then
			if GetTime() - lastReply < REPLY_EVERY then return end
			lastReply = GetTime()
			C_Timer.After(2 + math.random() * 6, function() sync.sendList("GUILD", nil, U.guildName()) end)
		end
		return
	end
	if sub == "S" then
		local h = heardFrom(senderGUID, label, src)
		h.list = {}
		ns.list.touch()
		return
	end
	if sub == "+" then
		local guid = f[5]
		if not U.isGUID(guid) or guid == U.myGUID() then return end
		local h = heardFrom(senderGUID, label, src)
		local n = 0
		for _ in pairs(h.list) do n = n + 1 end
		if not h.list[guid] and n >= ns.list.HEARD_MAX then return end
		local class = U.safe(f[7], 15)
		if class and not class:match("^%u+$") then class = nil end
		local itemID, when = tonumber(f[8]), tonumber(f[9])
		h.list[guid] = {
			guid = guid, name = U.cleanName(U.safe(f[6], 40)) or "?", class = class,
			itemID = itemID and itemID > 0 and itemID < 10000000 and math.floor(itemID) or nil,
			when = when and when > 0 and when <= time() + 86400 and math.floor(when) or nil,
			zone = U.safe(f[10], ns.list.ZONE_MAX), reason = U.safe(f[11], ns.list.REASON_MAX),
		}
		h.list[guid].updated = h.list[guid].when or time()
		ns.list.touch()
		return
	end
	if sub == "-" then
		local h = ns.db().heard[senderGUID]
		if h and U.isGUID(f[5]) then h.list[f[5]] = nil ns.list.touch() end
		return
	end
	if sub == "D" then
		if not cfg().denyFeed then return end
		local name = U.cleanName(U.safe(f[6], 40))
		if name then
			ns.chat("|cffffd100" .. label .. "|r just |cffff3322DENIED|r the ninja " .. name .. ".")
		end
		return
	end
end
ns.on("CHAT_MSG_ADDON", sync.receive)

-- At login and /reload: say hello once the guild is known
ns.on("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	if not (isLogin or isReload) then return end
	register()
	C_Timer.After(20, function() if ns.cfg() then sync.hello(false) end end)
end)
-- A friend came online: ask them (once things go quiet: these events come in bursts of dozens)
local friendsQueued = false
local function friendsUpdated()
	sync.friendsChanged()
	if not ns.loaded or not sync.friendsOn() or friendsQueued then return end
	friendsQueued = true
	C_Timer.After(8, function()
		friendsQueued = false
		if sync.friendsOn() then ns.timed("friends scan", sync.askFriends, false) end
	end)
end
ns.on("FRIENDLIST_UPDATE", friendsUpdated)
ns.on("BN_FRIEND_INFO_CHANGED", friendsUpdated)

-- The game says "No player named X is currently playing" for a friend on another realm we
-- whispered in the last few seconds: hide that one line
local whispered = {}
local origSend = sync.send
function sync.send(msg, channel, target)
	if channel == "WHISPER" and U.str(target) then whispered[strlower((strsplit("-", target)))] = GetTime() end
	return origSend(msg, channel, target)
end
if type(ChatFrame_AddMessageEventFilter) == "function" and type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" then
	local pattern = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1"):gsub("%%s", "(.+)") .. "$"
	pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_SYSTEM", function(_, _, text)
		if not U.str(text) then return false end
		local name = strmatch(text, pattern)
		local at = name and whispered[strlower((strsplit("-", name)))]
		return at ~= nil and GetTime() - at < 10
	end)
end
