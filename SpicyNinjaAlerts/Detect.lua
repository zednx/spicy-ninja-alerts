-- Spicy Ninja Alerts: finding ninjas.
--
--   * In the group: every roster change is checked. A ninja joining (or there when we join) is
--     the loud alert; a ninja we were warned about leaving is NINJA DENIED.
--   * Invites: a ninja inviting us (PARTY_INVITE_REQUEST, with a line on the invite dialog), and us
--     inviting one (C_PartyInfo.InviteUnit).
--   * The Group Finder: a ninja applying to our listing (the applicant list, marked in red, with a
--     tooltip), and listings led by a ninja in the search results.
--   * Nearby: nameplates, our target, mouseover and the group's targets.
--   * Chat: [NINJA] in front of a listed player's lines, and an alert when one whispers us.
--   * Tooltips and right-click menus ("Mark as ninja").
-- Anything the client doesn't have (a Blizzard function that isn't there) is skipped; /sna probe
-- says which hooks took.
local ADDON, ns = ...
local U = ns.U

local detect = {}
ns.detect = detect

local hooks = {} -- what took, for /sna probe
local function cfg() return ns.cfg() end
local function enabled() return ns.loaded and cfg().enabled end
detect.TAG = "|T" .. ns.ICON .. ":14:14|t"

local function alert(kind, info, ctx) ns.cards.alert(kind, info, ctx) end

local function lookup(guid, name, unit, opts)
	local info = ns.list.lookup(guid, name, unit, opts)
	if info and guid and U.isGUID(guid) then info.guid = info.guid or guid end
	return info
end

-- ---------------------------------------------------------------------------------------------
-- The group
-- ---------------------------------------------------------------------------------------------
local members = {}   -- key -> { name, guid, class } (everyone in our group now)
local pending = {}   -- key -> info: ninjas we were warned about, still in the group
local expected = {}  -- key -> how they're leaving ("Kicked."), set by the card's Kick button
detect.members, detect.pending = members, pending

local function groupUnits()
	local units = {}
	if type(IsInRaid) == "function" and IsInRaid() then
		for i = 1, 40 do units[#units + 1] = "raid" .. i end
	elseif type(IsInGroup) == "function" and IsInGroup() then
		for i = 1, 4 do units[#units + 1] = "party" .. i end
	end
	return units
end

local function amLeader()
	local ok, lead = pcall(function() return UnitIsGroupLeader("player") or (IsInRaid() and UnitIsGroupAssistant and UnitIsGroupAssistant("player")) end)
	return ok and lead and true or false
end

function detect.expectDenied(info, how) if info and info.key then expected[info.key] = how end end

function detect.roster()
	if not enabled() then return end
	local now = {}
	for _, unit in ipairs(groupUnits()) do
		local guid, name, classFile = ns.list.unitInfo(unit)
		if guid or name then
			local key = guid or U.nameKey(name)
			if key and guid ~= U.myGUID() then
				now[key] = { name = name, guid = guid, class = classFile, unit = unit }
				ns.list.seen(guid, name, classFile)
			end
		end
	end
	-- a ninja in the group we haven't been warned about (joined, or just marked)
	for key, m in pairs(now) do
		local info = lookup(m.guid, m.name)
		if info and not pending[info.key] then
			info.class = info.class or m.class
			info.unitName = m.name
			info.memberKey = key
			pending[info.key] = info
			alert("group", info, { canKick = amLeader() })
		end
	end
	-- who left
	for key, m in pairs(members) do
		if not now[key] then
			local gone
			for pkey, info in pairs(pending) do
				if info.memberKey == key then gone = pkey break end
			end
			if gone then
				local info = pending[gone]
				pending[gone] = nil
				ns.cards.denied(info, expected[gone] or "Gone from the group. The loot is safe.")
				expected[gone] = nil
			elseif ns.loot then
				ns.loot.memberLeft(m.name, m.guid, m.class)
			end
		end
	end
	wipe(members)
	for k, v in pairs(now) do members[k] = v end
end
local rosterQueued = false
ns.on("GROUP_ROSTER_UPDATE", function()
	if rosterQueued then return end
	rosterQueued = true
	C_Timer.After(0.6, function() rosterQueued = false detect.roster() end)
end)
ns.on("GROUP_LEFT", function()
	-- (we left: nobody was denied)
	wipe(members) wipe(pending) wipe(expected)
end)
ns.on("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, detect.roster) end)

-- ---------------------------------------------------------------------------------------------
-- Nearby: nameplates, target, mouseover, the group's targets
-- ---------------------------------------------------------------------------------------------
local lastNearby = {}
-- (the same player is looked at again at most every 20 seconds: nameplates, targets and mouseover
-- fire constantly in a pull, and most of them aren't players at all)
local checked, checkedCount = {}, 0
local CHECK_EVERY = 20
function detect.sight(unit)
	if not enabled() then return end
	local okP, isPlayer = pcall(UnitIsPlayer, unit)
	if not okP or U.secret(isPlayer) or not isPlayer then return end
	local okG, g = pcall(UnitGUID, unit)
	if okG and U.str(g) then
		local now = GetTime()
		local at = checked[g]
		if at and now - at < CHECK_EVERY then return end
		if not at then
			checkedCount = checkedCount + 1
			if checkedCount > 400 then wipe(checked) checkedCount = 0 end
		end
		checked[g] = now
	end
	if U.inPvP() then return end
	local guid, name, classFile = ns.list.unitInfo(unit)
	if not guid and not name then return end
	if guid == U.myGUID() then return end
	ns.list.seen(guid, name, classFile)
	local info = lookup(guid, name)
	if not info then return end
	-- in our group: the group alert covers them
	for _, p in pairs(pending) do if p.key == info.key then return end end
	local now = GetTime()
	if lastNearby[info.key] and now - lastNearby[info.key] < (cfg().nearbyEvery or 300) then return end
	lastNearby[info.key] = now
	info.class = info.class or classFile
	alert("nearby", info)
end
ns.on("NAME_PLATE_UNIT_ADDED", function(unit) if U.str(unit) then detect.sight(unit) end end)
ns.on("PLAYER_TARGET_CHANGED", function() detect.sight("target") end)
ns.on("UPDATE_MOUSEOVER_UNIT", function() detect.sight("mouseover") end)
local TARGET_OF = {}
for i = 1, 4 do TARGET_OF["party" .. i] = "party" .. i .. "target" end
for i = 1, 40 do TARGET_OF["raid" .. i] = "raid" .. i .. "target" end
ns.on("UNIT_TARGET", function(unit)
	local t = TARGET_OF[unit]
	if t then detect.sight(t) end
end)

-- ---------------------------------------------------------------------------------------------
-- Invites
-- ---------------------------------------------------------------------------------------------
function detect.invite(name, guid)
	if not enabled() then return end
	local info = lookup(U.isGUID(guid) and guid or nil, name)
	if not info then return end
	info.unitName = name
	alert("invite", info)
	-- a warning line on the invite dialog itself
	C_Timer.After(0.1, function()
		pcall(function()
			local dialog = StaticPopup_FindVisible and StaticPopup_FindVisible("PARTY_INVITE")
			local text = dialog and (dialog.text or dialog.Text)
			if text and text.GetText then
				local e = info.best or {}
				text:SetText((text:GetText() or "") .. "\n\n" .. detect.TAG .. " |cffff3322NINJA|r" .. (e.reason and (": " .. e.reason) or ""))
				if StaticPopup_Resize then pcall(StaticPopup_Resize, dialog, dialog.which) end
			end
		end)
	end)
end
ns.on("PARTY_INVITE_REQUEST", function(name, ...)
	local inviterGUID
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if U.isGUID(v) then inviterGUID = v break end
	end
	detect.invite(name, inviterGUID)
end)

local function onInviteSent(name)
	if not enabled() or not U.str(name) then return end
	local info = lookup(nil, name)
	if info then info.unitName = name alert("invited", info) end
end

-- ---------------------------------------------------------------------------------------------
-- Tooltips
-- ---------------------------------------------------------------------------------------------
-- The lines a listed player's tooltip gets
function detect.tooltipLines(info)
	local e = info.best or {}
	local out = {}
	local head = detect.TAG .. " |cffff3322LOOT NINJA|r"
	if info.count > 1 then head = head .. "  |cffffd100x" .. info.count .. "|r" end
	out[#out + 1] = { head, 1, 0.2, 0.15 }
	if e.reason then out[#out + 1] = { "\"" .. e.reason .. "\"", 0.95, 0.88, 0.78, true } end
	local where = {}
	if U.num(e.itemID) then where[#where + 1] = U.itemText(e.itemID) end
	if e.zone then where[#where + 1] = e.zone end
	if e.when then where[#where + 1] = U.ago(e.when) end
	if #where > 0 then out[#out + 1] = { table.concat(where, ", "), 0.75, 0.7, 0.65, true } end
	out[#out + 1] = { "Reported by " .. ns.list.byLine(info, 3), 0.6, 0.58, 0.55 }
	return out
end

function detect.addLines(tooltip, info)
	for _, l in ipairs(detect.tooltipLines(info)) do tooltip:AddLine(l[1], l[2], l[3], l[4], l[5]) end
end

local function onUnitTooltip(tooltip)
	if not enabled() or not cfg().tooltip then return end
	local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
	if not ok or not U.str(unit) then return end
	local guid, name, classFile = ns.list.unitInfo(unit)
	if not guid and not name then return end
	local info = lookup(guid, name, nil, { shared = true })
	if not info then return end
	detect.addLines(tooltip, info)
	pcall(tooltip.Show, tooltip)
end
pcall(function()
	local unitType = type(Enum) == "table" and type(Enum.TooltipDataType) == "table" and Enum.TooltipDataType.Unit
	if type(TooltipDataProcessor) == "table" and type(TooltipDataProcessor.AddTooltipPostCall) == "function" and unitType then
		TooltipDataProcessor.AddTooltipPostCall(unitType, function(tooltip)
			if tooltip == GameTooltip then pcall(onUnitTooltip, tooltip) end
		end)
		hooks.tooltip = "TooltipDataProcessor"
	elseif GameTooltip and GameTooltip.HookScript then
		GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip) pcall(onUnitTooltip, tooltip) end)
		hooks.tooltip = "OnTooltipSetUnit"
	end
end)

-- ---------------------------------------------------------------------------------------------
-- The Group Finder (Blizzard_GroupFinder may load later: hooked when it does)
-- ---------------------------------------------------------------------------------------------
local seenApplicants = {}
function detect.scanApplicants()
	if not enabled() or not (C_LFGList and C_LFGList.GetApplicants and C_LFGList.GetApplicantMemberInfo) then return end
	local ok, ids = pcall(C_LFGList.GetApplicants)
	if not ok or type(ids) ~= "table" then return end
	for _, id in ipairs(ids) do
		local okI, appInfo = pcall(C_LFGList.GetApplicantInfo, id)
		local n = okI and type(appInfo) == "table" and appInfo.numMembers or 1
		for i = 1, n do
			local okM, name = pcall(C_LFGList.GetApplicantMemberInfo, id, i)
			if okM and U.str(name) then
				local info = lookup(nil, name)
				local k = id .. ":" .. i
				if info and not seenApplicants[k] then
					seenApplicants[k] = true
					info.unitName = name
					alert("applicant", info, { applicantID = id })
				end
			end
		end
	end
end
ns.on("LFG_LIST_APPLICANT_LIST_UPDATED", function() detect.scanApplicants() end)
ns.on("LFG_LIST_APPLICANT_UPDATED", function() detect.scanApplicants() end)
ns.on("LFG_LIST_ACTIVE_ENTRY_UPDATE", function() wipe(seenApplicants) end)

local function markFontString(fs, info)
	if not fs or not fs.GetText then return end
	local text = fs:GetText()
	if not U.str(text) or text:find(ns.ICON, 1, true) then return end
	fs:SetText(detect.TAG .. " " .. text)
	if fs.SetTextColor then fs:SetTextColor(1, 0.25, 0.2) end
	if fs.SetWidth then fs:SetWidth(0) end
end

function detect.hookLFG()
	if type(hooksecurefunc) ~= "function" then return end
	if not hooks.applicantRow and type(LFGListApplicationViewer_UpdateApplicantMember) == "function" then
		hooksecurefunc("LFGListApplicationViewer_UpdateApplicantMember", function(member, appID, memberIdx)
			if not enabled() or not cfg().tagLFG then return end
			local ok, name = pcall(C_LFGList.GetApplicantMemberInfo, appID, memberIdx)
			if not ok or not U.str(name) then return end
			local info = lookup(nil, name, nil, { shared = true })
			if info then markFontString(member and member.Name, info) end
		end)
		hooks.applicantRow = true
	end
	if not hooks.applicantTip and type(LFGListApplicantMember_OnEnter) == "function" then
		hooksecurefunc("LFGListApplicantMember_OnEnter", function(self)
			if not enabled() or not cfg().tagLFG then return end
			local parent = self and self.GetParent and self:GetParent()
			local appID, idx = parent and parent.applicantID, self and self.memberIdx
			if not appID or not idx then return end
			local ok, name = pcall(C_LFGList.GetApplicantMemberInfo, appID, idx)
			local info = ok and U.str(name) and lookup(nil, name, nil, { shared = true })
			if info then detect.addLines(GameTooltip, info) GameTooltip:Show() end
		end)
		hooks.applicantTip = true
	end
	if not hooks.searchRow and type(LFGListSearchEntry_Update) == "function" then
		hooksecurefunc("LFGListSearchEntry_Update", function(self)
			if not enabled() or not cfg().tagLFG or not self or not self.resultID then return end
			local ok, r = pcall(C_LFGList.GetSearchResultInfo, self.resultID)
			local leader = ok and type(r) == "table" and r.leaderName
			local info = U.str(leader) and lookup(nil, leader, nil, { shared = true })
			if info then markFontString(self.Name, info) end
		end)
		hooks.searchRow = true
	end
	if not hooks.searchTip and type(LFGListUtil_SetSearchEntryTooltip) == "function" then
		hooksecurefunc("LFGListUtil_SetSearchEntryTooltip", function(tooltip, resultID)
			if not enabled() or not cfg().tagLFG then return end
			local ok, r = pcall(C_LFGList.GetSearchResultInfo, resultID)
			local leader = ok and type(r) == "table" and r.leaderName
			local info = U.str(leader) and lookup(nil, leader, nil, { shared = true })
			if info then
				tooltip:AddLine(" ")
				tooltip:AddLine("Group leader " .. U.colorName(info.name, info.class) .. ":")
				detect.addLines(tooltip, info)
				tooltip:Show()
			end
		end)
		hooks.searchTip = true
	end
end

-- ---------------------------------------------------------------------------------------------
-- Chat: [NINJA] in front of their lines; an alert when one whispers us
-- ---------------------------------------------------------------------------------------------
local CHAT_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
	"CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_EMOTE" }
local lineCache = {} -- lineID -> tagged text (the filter runs once per chat window)
local function chatFilter(_, event, msg, author, ...)
	if not enabled() or not cfg().tagChat or not U.str(msg) or not U.str(author) then return false end
	local lineID, guid = select(9, ...), select(10, ...)
	if U.num(lineID) and lineCache[lineID] ~= nil then
		if lineCache[lineID] == false then return false end
		return false, lineCache[lineID], author, ...
	end
	local info = lookup(U.isGUID(guid) and guid or nil, author, nil, { shared = true })
	local out = info and ("|cffff3322[" .. detect.TAG .. "NINJA]|r " .. msg) or false
	if U.num(lineID) then
		lineCache[lineID] = out
		lineCache.n = (lineCache.n or 0) + 1
		if lineCache.n > 300 then wipe(lineCache) end
	end
	if not out then return false end
	return false, out, author, ...
end
if type(ChatFrame_AddMessageEventFilter) == "function" then
	for _, e in ipairs(CHAT_EVENTS) do pcall(ChatFrame_AddMessageEventFilter, e, chatFilter) end
	hooks.chat = true
end

local lastWhisper = {}
ns.on("CHAT_MSG_WHISPER", function(_, author, ...)
	if not enabled() or not U.str(author) then return end
	local guid = select(10, ...)
	local info = lookup(U.isGUID(guid) and guid or nil, author)
	if not info then return end
	local now = GetTime()
	if lastWhisper[info.key] and now - lastWhisper[info.key] < 600 then return end
	lastWhisper[info.key] = now
	info.unitName = author
	alert("whisper", info)
end)

-- ---------------------------------------------------------------------------------------------
-- Right-click menus: "Mark as ninja"
-- ---------------------------------------------------------------------------------------------
local MENU_TAGS = { "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_ENEMY_PLAYER",
	"MENU_UNIT_TARGET", "MENU_UNIT_FOCUS", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_COMMUNITIES_WOW_MEMBER", "MENU_UNIT_GUILD" }
function detect.menuTarget(context)
	if type(context) ~= "table" then return nil end
	local unit = U.str(context.unit) and context.unit or nil
	local guid, name, classFile
	if unit then guid, name, classFile = ns.list.unitInfo(unit) end
	if not name and U.str(context.name) then name = context.name end
	if not guid and U.isGUID(context.playerGUID) then guid = context.playerGUID end
	if not guid and U.isGUID(context.guid) then guid = context.guid end
	if not name then return nil end
	if guid == U.myGUID() or U.nameKey(name) == U.nameKey(U.myName()) then return nil end
	return { name = name, guid = guid, class = classFile, unit = unit }
end
local function modifyMenu(_, root, context)
	if not enabled() or not cfg().menu then return end
	local who = detect.menuTarget(context)
	if not who then return end
	local info = lookup(who.guid, who.name, nil, { all = true, shared = true })
	root:CreateDivider()
	root:CreateTitle("Spicy Ninja Alerts")
	root:CreateButton(info and info.mine and "Update ninja mark" or "Mark as ninja", function()
		ns.report.open({ name = who.name, guid = who.guid, class = who.class, unit = who.unit })
	end)
	if info and info.mine then
		root:CreateButton("Take off my ninja list", function() ns.list.remove(info.mineKey) ns.chat(info.name .. " is off your ninja list.") end)
	elseif info and not info.cleared then
		root:CreateButton("Not a ninja (hide reports)", function() ns.list.clear(who.guid, who.name) end)
	end
end
function detect.hookMenus()
	if hooks.menu or not (type(Menu) == "table" and type(Menu.ModifyMenu) == "function") then return end
	for _, tag in ipairs(MENU_TAGS) do pcall(Menu.ModifyMenu, tag, modifyMenu) end
	hooks.menu = true
end

-- ---------------------------------------------------------------------------------------------
-- Hooking up, and /sna probe
-- ---------------------------------------------------------------------------------------------
table.insert(ns.onLoad, function()
	detect.hookMenus()
	detect.hookLFG()
	if type(hooksecurefunc) == "function" then
		if C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" then
			hooksecurefunc(C_PartyInfo, "InviteUnit", onInviteSent)
			hooks.invite = true
		end
		if type(InviteUnit) == "function" then pcall(hooksecurefunc, "InviteUnit", onInviteSent) hooks.invite = true end
	end
end)
ns.on("ADDON_LOADED", function(name)
	if ns.loaded and U.str(name) and name:find("^Blizzard_") then detect.hookLFG() detect.hookMenus() end
end)

function detect.probe()
	local function yes(v) return v and "|cff33ff55yes|r" or "|cffff5533no|r" end
	local out = {
		"Tooltips: " .. (hooks.tooltip and ("|cff33ff55" .. hooks.tooltip .. "|r") or yes(false)),
		"Right-click menus (Menu.ModifyMenu): " .. yes(hooks.menu),
		"Chat tags: " .. yes(hooks.chat),
		"Invites you send: " .. yes(hooks.invite),
		"Group Finder applicants (rows / tooltips): " .. yes(hooks.applicantRow) .. " / " .. yes(hooks.applicantTip),
		"Group Finder search results (rows / tooltips): " .. yes(hooks.searchRow) .. " / " .. yes(hooks.searchTip),
		"Applicant list API: " .. yes(C_LFGList and C_LFGList.GetApplicants),
		"Kick (C_PartyInfo.UninviteUnit): " .. yes(C_PartyInfo and C_PartyInfo.UninviteUnit),
		"Friendly nameplates shown: " .. yes(GetCVarBool and GetCVarBool("nameplateShowFriends")) .. " (nearby ninjas on nameplates need them)",
		"Loot lines seen this session: " .. tostring(#(ns.db().loot or {})),
	}
	-- the game's sounds: which sound kit each plays here (or the raid warning, when none is there)
	local kits = {}
	for _, snd in ipairs(ns.SOUNDS) do
		if snd.kit then
			local id, name = ns.soundKit(snd)
			kits[#kits + 1] = snd.label .. " " .. (id and ("|cff33ff55" .. name .. "|r") or "|cffff5533raid warning instead|r")
		end
	end
	out[#out + 1] = "Game sounds: " .. table.concat(kits, ", ")
	if not (hooks.applicantRow or hooks.searchRow) then out[#out + 1] = "(Open the Group Finder once, then probe again: it loads on first use.)" end
	return out
end
