-- Spicy Ninja Alerts: the "Mark a ninja" dialog. The name, the item and the place fill in by
-- themselves where they can (the player's recent loot, the dungeon we're in or just left); the
-- reason is one click from a list of the usual crimes, or typed. Shift-click an item to put it in.
local ADDON, ns = ...
local U = ns.U

local report = {}
ns.report = report

report.REASONS = {
	"Rolled Need on everything", "Needed, won, then left", "Looted the chest and ran", "Master looter kept it all",
	"Kicked us before the last boss", "Stole my node while I fought", "Needed gear for another spec",
}

local dialog
local state = {}

local function editBox(parent, w, maxLetters)
	local s = ns.look.get()
	local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	box:SetSize(w, 24)
	box:SetAutoFocus(false)
	box:SetMaxLetters(maxLetters or 90)
	box:SetBackdrop({ bgFile = ns.look.WHITE, edgeFile = ns.look.WHITE, edgeSize = 1 })
	box:SetBackdropColor(s.field[1], s.field[2], s.field[3], 0.95)
	box:SetBackdropBorderColor(s.border[1], s.border[2], s.border[3], 1)
	box:SetTextInsets(8, 8, 0, 0)
	box:SetFont(ns.look.font("body"), 13, "")
	box:SetTextColor(s.text[1], s.text[2], s.text[3])
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(s.accent[1], s.accent[2], s.accent[3], 1) end)
	box:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(s.border[1], s.border[2], s.border[3], 1) end)
	return box
end

local function label(parent, text, size)
	local s = ns.look.get()
	local fs = parent:CreateFontString(nil, "OVERLAY")
	ns.look.setFont(fs, "menu", ns.look.menuSize(size and math.max(11, size - 2) or 11))
	fs:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
	fs:SetJustifyH("LEFT")
	fs:SetText(text)
	return fs
end

-- The item choices: this player's recent loot, then everyone's, then none
local function itemChoices(name)
	local out, seen = {}, {}
	for _, e in ipairs(ns.loot.forName(name)) do
		if not seen[e.itemID] then seen[e.itemID] = true out[#out + 1] = { itemID = e.itemID, where = e.where, at = e.at, theirs = true } end
	end
	local log = ns.loot.entries()
	for i = #log, math.max(1, #log - 20), -1 do
		local e = log[i]
		if not seen[e.itemID] then seen[e.itemID] = true out[#out + 1] = { itemID = e.itemID, where = e.where, at = e.at, who = e.who } end
	end
	out[#out + 1] = { none = true }
	return out
end

local function showItem()
	local c = state.items[state.itemIndex]
	if not c or c.none then
		dialog.itemIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
		dialog.itemText:SetText("|cff8a7f76No item (or shift-click one in)|r")
		return
	end
	dialog.itemIcon:SetTexture(U.itemIcon(c.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
	local note = c.theirs and ("|cff9a8f86  they got it " .. U.ago(c.at) .. "|r") or (c.who and ("|cff9a8f86  " .. c.who .. " got it|r") or "")
	dialog.itemText:SetText((U.itemText(c.itemID) or "?") .. note)
	if c.where and state.autoWhere then dialog.where:SetText(c.where) end
end

local function build()
	local s = ns.look.get()
	local f = CreateFrame("Frame", "SpicyNinjaAlertsReport", UIParent, "BackdropTemplate")
	f:SetSize(470, 424)
	f:SetPoint("CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetClampedToScreen(true)
	ns.look.paint(f, { window = true })
	table.insert(UISpecialFrames, "SpicyNinjaAlertsReport")
	-- the header: an ink stroke with the title on it
	local brush = f:CreateTexture(nil, "ARTWORK")
	brush:SetTexture(ns.MEDIA .. "Art\\Brush")
	brush:SetSize(330, 66)
	brush:SetPoint("TOPLEFT", 4, -4)
	brush:SetVertexColor(s.danger[1], s.danger[2], s.danger[3], 0.85)
	brush:SetShown(not s.classic)
	local icon = f:CreateTexture(nil, "OVERLAY")
	icon:SetTexture(ns.ICON)
	icon:SetSize(44, 44)
	icon:SetPoint("TOPLEFT", 16, -12)
	f.title = f:CreateFontString(nil, "OVERLAY")
	ns.look.setFont(f.title, "head", s.classic and 20 or 28, s.classic and "" or "OUTLINE")
	local hc = s.headColor
	f.title:SetTextColor(hc[1], hc[2], hc[3])
	f.title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
	f.title:SetText("Mark a ninja")
	ns.look.fitBrush(brush, f.title, 330, 66, 90)
	local close = ns.look.button(f, "x", 24, 22)
	close:SetPoint("TOPRIGHT", -10, -10)
	close:SetScript("OnClick", function() f:Hide() end)

	local x, y = 20, -78
	local l1 = label(f, "Who")
	l1:SetPoint("TOPLEFT", x, y)
	f.name = editBox(f, 300, 40)
	f.name:SetPoint("TOPLEFT", x, y - 18)
	f.classIcon = f:CreateTexture(nil, "OVERLAY")
	f.classIcon:SetSize(22, 22)
	f.classIcon:SetPoint("LEFT", f.name, "RIGHT", 8, 0)
	f.known = f:CreateFontString(nil, "OVERLAY")
	ns.look.setFont(f.known, "body", 11)
	f.known:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
	f.known:SetPoint("LEFT", f.classIcon, "RIGHT", 6, 0)
	f.known:SetWidth(110)
	f.known:SetJustifyH("LEFT")

	y = y - 56
	local l2 = label(f, "What did they take?")
	l2:SetPoint("TOPLEFT", x, y)
	f.itemRow = CreateFrame("Frame", nil, f, "BackdropTemplate")
	f.itemRow:SetSize(430, 30)
	f.itemRow:SetPoint("TOPLEFT", x, y - 18)
	f.itemRow:SetBackdrop({ bgFile = ns.look.WHITE, edgeFile = ns.look.WHITE, edgeSize = 1 })
	f.itemRow:SetBackdropColor(s.field[1], s.field[2], s.field[3], 0.95)
	f.itemRow:SetBackdropBorderColor(s.border[1], s.border[2], s.border[3], 1)
	f.itemIcon = f.itemRow:CreateTexture(nil, "OVERLAY")
	f.itemIcon:SetSize(24, 24)
	f.itemIcon:SetPoint("LEFT", 4, 0)
	f.itemText = f.itemRow:CreateFontString(nil, "OVERLAY")
	ns.look.setFont(f.itemText, "body", 12)
	f.itemText:SetPoint("LEFT", f.itemIcon, "RIGHT", 8, 0)
	f.itemText:SetPoint("RIGHT", -64, 0)
	f.itemText:SetJustifyH("LEFT")
	f.itemText:SetWordWrap(false)
	local prev = ns.look.button(f.itemRow, "<", 26, 22)
	prev:SetPoint("RIGHT", -32, 0)
	prev:SetScript("OnClick", function() state.itemIndex = (state.itemIndex - 2) % #state.items + 1 showItem() end)
	local nxt = ns.look.button(f.itemRow, ">", 26, 22)
	nxt:SetPoint("RIGHT", -4, 0)
	nxt:SetScript("OnClick", function() state.itemIndex = state.itemIndex % #state.items + 1 showItem() end)
	f.itemRow:EnableMouse(true)
	f.itemRow:SetScript("OnEnter", function(self)
		local c = state.items and state.items[state.itemIndex]
		if c and not c.none and GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetItemByID, GameTooltip, c.itemID)
			GameTooltip:Show()
		end
	end)
	f.itemRow:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

	y = y - 60
	local l3 = label(f, "Where")
	l3:SetPoint("TOPLEFT", x, y)
	f.where = editBox(f, 430, 40)
	f.where:SetPoint("TOPLEFT", x, y - 18)
	f.where:SetScript("OnTextChanged", function(_, byUser) if byUser then state.autoWhere = false end end)

	y = y - 56
	local l4 = label(f, "What happened")
	l4:SetPoint("TOPLEFT", x, y)
	f.reason = editBox(f, 430, ns.list.REASON_MAX)
	f.reason:SetPoint("TOPLEFT", x, y - 18)
	-- the usual crimes, one click each
	local cx, cy = x, y - 48
	f.chips = {}
	for _, r in ipairs(report.REASONS) do
		local chip = ns.look.button(f, r, 10, 20)
		local w = ((chip.label and chip.label:GetStringWidth()) or (#r * 6)) + 16
		chip:SetWidth(math.min(w, 430))
		if cx + chip:GetWidth() > 450 then cx, cy = x, cy - 24 end
		chip:SetPoint("TOPLEFT", cx, cy)
		cx = cx + chip:GetWidth() + 5
		chip:SetScript("OnClick", function() f.reason:SetText(r) end)
		f.chips[#f.chips + 1] = chip
	end

	-- the dialog grows to fit the chips
	f:SetHeight(-cy + 24 + 86)
	f.share = f:CreateFontString(nil, "OVERLAY")
	ns.look.setFont(f.share, "body", 11)
	f.share:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
	f.share:SetPoint("TOPLEFT", x, cy - 34)
	f.share:SetPoint("RIGHT", -20, 0)
	f.share:SetJustifyH("LEFT")

	f.save = ns.look.button(f, "Mark as ninja", 140, 26, true)
	f.save:SetPoint("BOTTOMRIGHT", -20, 14)
	f.save:SetScript("OnClick", function() report.save() end)
	f.cancel = ns.look.button(f, "Cancel", 90, 26)
	f.cancel:SetPoint("RIGHT", f.save, "LEFT", -8, 0)
	f.cancel:SetScript("OnClick", function() f:Hide() end)
	f.remove = ns.look.button(f, "Take off list", 110, 26)
	f.remove:SetPoint("BOTTOMLEFT", 20, 14)
	f.remove:SetScript("OnClick", function()
		if state.mineKey then ns.list.remove(state.mineKey) ns.chat((state.name or "They") .. " is off your ninja list.") end
		f:Hide()
	end)
	f.name:SetScript("OnTextChanged", function(self, byUser)
		if not byUser then return end
		state.name, state.guid, state.class = self:GetText(), nil, nil
		report.refreshWho()
	end)
	f.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() f.reason:SetFocus() end)
	f.reason:SetScript("OnEnterPressed", function() report.save() end)
	return f
end

-- Shift-click an item while the dialog is open: it's the item
local function onInsertLink(text)
	if not dialog or not dialog:IsShown() or not U.str(text) then return end
	local id = U.itemIDFromLink(text)
	if not id then return end
	-- (both hooks can fire for one shift-click)
	local top = state.items and state.items[1]
	if top and top.itemID == id and state.insertedAt and GetTime() - state.insertedAt < 0.5 then return end
	state.insertedAt = GetTime()
	table.insert(state.items, 1, { itemID = id })
	state.itemIndex = 1
	showItem()
	return true
end
if type(hooksecurefunc) == "function" then
	pcall(hooksecurefunc, "ChatEdit_InsertLink", onInsertLink)
	if type(HandleModifiedItemClick) == "function" then
		pcall(hooksecurefunc, "HandleModifiedItemClick", function(link) if IsModifiedClick and IsModifiedClick("CHATLINK") then onInsertLink(link) end end)
	end
end

function report.refreshWho()
	local info = ns.list.lookup(state.guid, state.name, nil, { all = true, shared = true })
	state.mineKey = info and info.mineKey or nil
	local icon = state.class and ("Interface\\Icons\\ClassIcon_" .. (state.class:sub(1, 1) .. strlower(state.class:sub(2))))
	dialog.classIcon:SetShown(icon ~= nil)
	if icon then dialog.classIcon:SetTexture(icon) end
	if info and info.mine then dialog.known:SetText("|cffff5533Already on your list|r")
	elseif info then dialog.known:SetText("|cffffd100Reported by " .. ns.list.byLine(info, 1) .. "|r")
	else dialog.known:SetText("") end
	dialog.remove:SetShown(state.mineKey ~= nil)
	dialog.save:SetLabel(state.mineKey and "Update mark" or "Mark as ninja")
end

-- Open the dialog. opts: { name, guid, class, unit, itemID, zone, reason }
function report.open(opts)
	opts = opts or {}
	if opts.unit then
		local guid, name, classFile = ns.list.unitInfo(opts.unit)
		if not name and not opts.name then
			ns.chat("Target a player first, or type |cffffd100/sna mark Their Name|r.")
			return
		end
		opts.guid, opts.name, opts.class = opts.guid or guid, opts.name or name, opts.class or classFile
	end
	if dialog and dialog.builtFor ~= ns.look.key() then dialog:Hide() dialog = nil end
	dialog = dialog or build()
	dialog.builtFor = ns.look.key()
	state = { name = opts.name, guid = opts.guid, class = opts.class, autoWhere = true }
	local existing = ns.list.lookup(opts.guid, opts.name, nil, { all = true, mineOnly = true })
	local e = existing and existing.mine or {}
	dialog.name:SetText(U.cleanName(opts.name) or "")
	state.items = itemChoices(opts.name)
	if opts.itemID or e.itemID then table.insert(state.items, 1, { itemID = opts.itemID or e.itemID, where = opts.zone or e.zone }) end
	state.itemIndex = 1
	dialog.where:SetText(opts.zone or e.zone or ns.loot.likelyPlace() or "")
	showItem()
	if opts.zone or e.zone then dialog.where:SetText(opts.zone or e.zone) end
	dialog.reason:SetText(opts.reason or e.reason or "")
	local where = {}
	if ns.cfg().shareGuild and U.guildName() then where[#where + 1] = "your guild" end
	if ns.cfg().shareFriends then where[#where + 1] = "friends who run it" end
	dialog.share:SetText(#where > 0 and ("Shared with " .. table.concat(where, " and ") .. ", with your name on it.")
		or "Kept to yourself (sharing is off under Sharing).")
	report.refreshWho()
	dialog:Show()
	if not U.str(opts.name) then dialog.name:SetFocus() end
end

function report.save()
	local name = U.cleanName(dialog.name:GetText())
	if not name then ns.chat("Who's the ninja? Type their name.") return end
	local c = state.items[state.itemIndex]
	local key = ns.list.add({
		name = name, guid = state.guid, class = state.class,
		itemID = c and not c.none and c.itemID or nil,
		zone = dialog.where:GetText(), reason = dialog.reason:GetText(),
	})
	if not key then ns.chat("Couldn't save that one.") return end
	dialog:Hide()
	ns.playSound("sting")
	ns.chat(U.colorName(name, state.class) .. " is on your ninja list" .. (U.isGUID(state.guid) and "." or " (linked to them the next time you see them)."))
	-- in the group with us now: the group card, so a call-out or kick is one click away
	if ns.detect then C_Timer.After(0.3, function() ns.detect.roster() end) end
end
