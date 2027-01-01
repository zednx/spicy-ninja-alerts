-- Spicy Ninja Alerts: what you see and hear when a ninja turns up.
--
--   * The card (like Spicy Kill Streaks' Kudos cards, bigger): who, why, the item and where, who
--     reported them, and buttons: Call out (posts to the group), Kick / Decline, Not a ninja.
--     It slides in, a shuriken thunks into it, and it goes in a puff of smoke.
--   * The callout: big headline text over an ink brush stroke near the top of the screen, a blade
--     slash across it, and (for the loud kinds) the screen's edge flashing red.
--   * NINJA DENIED: when a ninja we were warned about leaves the group (kicked, or gone), or we
--     decline their invite or application: a stamp slams down, and its card can post it.
--   * Ninja sense: "Did they just ninja?" after someone leaves right after taking an item.
--
-- Chat posts only happen from a click or key press (WoW blocks them otherwise).
local ADDON, ns = ...
local U = ns.U

local cards = {}
ns.cards = cards

local W, PAD = 384, 12
local MAX_CARDS = 4
local ART = ns.MEDIA .. "Art\\"
local LIFETIME = { group = 45, invite = 60, applicant = 45, nearby = 20, whisper = 20, denied = 20, sense = 60 }

local HEADLINES = {
	group = "NINJA IN YOUR GROUP", invite = "A NINJA WANTS IN", applicant = "NINJA IN THE QUEUE",
	nearby = "NINJA SPOTTED", whisper = "A NINJA WHISPERS", denied = "NINJA DENIED", sense = "DID THEY JUST NINJA?",
	invited = "YOU INVITED A NINJA",
}
HEADLINES.denied = "LOOT SAVED"
-- (Classic WoW: the game writes titles in sentence case)
local CLASSIC_HEADLINES = {
	group = "Ninja in your group", invite = "A ninja wants in", applicant = "Ninja in the queue", nearby = "Ninja spotted",
	whisper = "A ninja whispers", denied = "Loot saved", sense = "Did they just ninja?", invited = "You invited a ninja",
}
local RAID_SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
-- The callout's big line (shorter, louder)
local CALLOUTS = {
	group = "NINJA IN THE GROUP!", invite = "A NINJA WANTS IN!", applicant = "NINJA IN THE QUEUE!",
	nearby = "NINJA SPOTTED!", whisper = "A NINJA WHISPERS...", denied = "NINJA DENIED!", sense = "NINJA?",
	invited = "YOU INVITED A NINJA!",
}
cards.HEADLINES, cards.CALLOUTS = HEADLINES, CALLOUTS

local function cfg() return ns.cfg() end
local function alertCfg(kind)
	local a = cfg().alerts
	if kind == "invited" then return a.invite end
	return a[kind] or a.nearby
end

-- ---------------------------------------------------------------------------------------------
-- The lines posted to chat
-- ---------------------------------------------------------------------------------------------
local CALLOUT_LINES = {
	"{skull} NINJA ALERT {skull} %s is on my ninja list%s. Roll with care.",
	"{skull} Heads up, group: %s is a known loot ninja%s. {skull}",
	"{skull} Keep one hand on the loot: %s is on my ninja list%s.",
}
local DENIED_LINES = {
	"{cross} NINJA DENIED {cross} %s is out. The loot stays with the worthy.",
	"{cross} %s tried to ninja this group. DENIED. {cross}",
	"{cross} No loot for you, %s. NINJA DENIED. {cross}",
	"{cross} The ninja %s vanished in a puff of smoke. DENIED. {cross}",
}
local pick = { callout = 0, denied = 0 }
local function nextLine(lines, which)
	pick[which] = pick[which] % #lines + 1
	return lines[pick[which]]
end

-- What they did, for a chat line: ": rolled need on everything ([Item], Deadmines)"
local function whyText(info)
	local e = info.best or {}
	local parts = {}
	local link = U.num(e.itemID) and U.itemLink(e.itemID)
	if link then parts[#parts + 1] = link end
	if e.zone then parts[#parts + 1] = (#parts > 0 and "in " or "") .. e.zone end
	local where = #parts > 0 and (" (" .. table.concat(parts, " ") .. ")") or ""
	if e.reason then return ": " .. e.reason .. where end
	return where
end

function cards.calloutLine(info)
	local name = info.name or "?"
	if cfg().lines == "plain" then
		return "Heads up: " .. name .. " is on my ninja list" .. whyText(info) .. "."
	end
	return string.format(nextLine(CALLOUT_LINES, "callout"), name, whyText(info))
end
function cards.deniedLine(info)
	local name = info.name or "?"
	if cfg().lines == "plain" then return name .. " has been removed from the group (on my loot ninja list)." end
	return string.format(nextLine(DENIED_LINES, "denied"), name)
end

local lastCallout
function cards.postLast()
	if not lastCallout then ns.chat("No ninja to call out yet.") return end
	cards.postToGroup(cards.calloutLine(lastCallout))
end

-- ---------------------------------------------------------------------------------------------
-- The screen edge flash (WoW's low-health texture, in red)
-- ---------------------------------------------------------------------------------------------
local flashFrame
function cards.flash(r, g, b)
	if not flashFrame then
		flashFrame = CreateFrame("Frame", "SpicyNinjaAlertsFlash", UIParent)
		flashFrame:SetAllPoints(UIParent)
		flashFrame:SetFrameStrata("FULLSCREEN_DIALOG")
		flashFrame.tex = flashFrame:CreateTexture(nil, "BACKGROUND")
		flashFrame.tex:SetAllPoints()
		flashFrame.tex:SetTexture("Interface\\FullScreenTextures\\LowHealth")
		flashFrame.tex:SetBlendMode("ADD")
		flashFrame:EnableMouse(false)
		flashFrame:SetScript("OnUpdate", function(self, elapsed)
			self.t = self.t + elapsed
			-- two pulses, then gone
			local t = self.t
			local a = t < 1.4 and math.abs(math.sin(t / 1.4 * math.pi * 2)) or 0
			self:SetAlpha(a)
			if t >= 1.4 then self:Hide() end
		end)
	end
	flashFrame.tex:SetVertexColor(r or 1, g or 0.1, b or 0.05, 1)
	flashFrame.t = 0
	flashFrame:SetAlpha(0)
	flashFrame:Show()
end

-- ---------------------------------------------------------------------------------------------
-- The callout: a headline over an ink brush stroke
-- ---------------------------------------------------------------------------------------------
local callout
local function buildCallout()
	local f = CreateFrame("Frame", "SpicyNinjaAlertsCallout", UIParent)
	f:SetSize(640, 150)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(false)
	f.brush = f:CreateTexture(nil, "BACKGROUND")
	f.brush:SetTexture(ART .. "Brush")
	f.brush:SetSize(680, 158)
	f.brush:SetPoint("CENTER", 0, -2)
	f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -1)
	f.glow:SetTexture(ART .. "Glow")
	f.glow:SetBlendMode("ADD")
	f.glow:SetSize(720, 220)
	f.glow:SetPoint("CENTER", 0, 4)
	f.slash = f:CreateTexture(nil, "ARTWORK", nil, 2)
	f.slash:SetTexture(ART .. "Slash")
	f.slash:SetBlendMode("ADD")
	f.slash:SetSize(620, 34)
	f.slash:SetPoint("CENTER", 0, 12)
	f.stamp = f:CreateTexture(nil, "OVERLAY", nil, 2)
	f.stamp:SetTexture(ART .. "Stamp")
	f.stamp:SetSize(240, 120)
	f.icon = f:CreateTexture(nil, "ARTWORK", nil, 3)
	f.icon:SetTexture(ns.ICON)
	f.icon:SetSize(62, 62)
	f.head = f:CreateFontString(nil, "OVERLAY")
	f.head:SetPoint("CENTER", 24, 14)
	f.icon:SetPoint("RIGHT", f.head, "LEFT", -10, 0)
	-- (anchored once the headline exists: anchored to nothing, it sat on the screen's right edge)
	f.stamp:SetPoint("CENTER", f.head, "RIGHT", -50, -4)
	f.sub = f:CreateFontString(nil, "OVERLAY")
	f.sub:SetPoint("TOP", f.head, "BOTTOM", -20, -6)
	f.sub:SetWidth(500)
	f:Hide()
	f:SetScript("OnUpdate", function(self, elapsed)
		self.t = self.t + elapsed
		local t = self.t
		-- the punch: big, then settling at full size
		local s = t < 0.16 and (1.9 - 0.9 * (t / 0.16)) or (t < 0.26 and (1 - 0.06 * math.sin((t - 0.16) / 0.1 * math.pi)) or 1)
		self.head:SetScale(s)
		-- the slash sweeps across in the first third of a second
		local sw = math.min(1, t / 0.32)
		self.slash:SetAlpha(sw < 1 and (1 - sw) * 0.95 or 0)
		self.slash:ClearAllPoints()
		self.slash:SetPoint("CENTER", -320 + 640 * sw, 12 + 30 * (0.5 - sw))
		-- the stamp (DENIED): slams down from big
		if self.denied then
			local st = math.max(0, t - 0.28)
			local ss = st < 0.14 and (3 - 2 * (st / 0.14)) or 1
			self.stamp:SetAlpha(t < 0.28 and 0 or math.min(1, st / 0.08))
			self.stamp:SetSize(240 * ss, 120 * ss)
			-- a shake when it lands
			local shake = (st > 0.14 and st < 0.5) and (1 - (st - 0.14) / 0.36) * 7 or 0
			self:ClearAllPoints()
			local p = self.anchor
			self:SetPoint(p[1], UIParent, p[2], p[3] + (math.random() - 0.5) * shake * 2, p[4] + (math.random() - 0.5) * shake)
		end
		-- hold, then fade
		local hold = self.hold or 2.8
		if t > hold then self:SetAlpha(math.max(0, 1 - (t - hold) / 0.6)) end
		if t > hold + 0.6 then self:Hide() end
	end)
	return f
end

-- Builds the callout ahead of time (after login), so the first alert only has to show it
function cards.prepare()
	if not callout then ns.timed("callout build", function() callout = buildCallout() end) end
end
ns.on("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	if not (isLogin or isReload) then return end
	C_Timer.After(6, function() if ns.cfg() then ns.look.preload() end end)
	C_Timer.After(9, function() if ns.cfg() then cards.prepare() end end)
end)

function cards.calloutAnchor()
	local p = cfg().calloutPoint
	if type(p) == "table" and p[1] then return p end
	return { "TOP", "TOP", 0, -130 }
end

function cards.showCallout(kind, info, ctx)
	callout = callout or buildCallout()
	local f = callout
	local s = ns.look.get()
	local danger = s.danger
	f.anchor = cards.calloutAnchor()
	f:ClearAllPoints()
	f:SetPoint(f.anchor[1], UIParent, f.anchor[2], f.anchor[3], f.anchor[4])
	-- the stroke in the look's ink (Hot sauce: cream, with dark letters); the glow in its red
	local ink = s.ink
	f.brush:SetVertexColor(ink[1], ink[2], ink[3], s.inkAlpha or 0.92)
	-- (Classic WoW: the raid warning's look: no brush, thick outlined lettering, a skull each side)
	f.brush:SetShown(not s.classic)
	f.icon:SetTexture(s.classic and RAID_SKULL or ns.ICON)
	f.icon:SetSize(s.classic and 40 or 62, s.classic and 40 or 62)
	f.icon2 = f.icon2 or f:CreateTexture(nil, "ARTWORK", nil, 3)
	f.icon2:SetTexture(RAID_SKULL)
	f.icon2:SetSize(40, 40)
	f.icon2:ClearAllPoints()
	f.icon2:SetPoint("LEFT", f.head, "RIGHT", 10, 0)
	f.glow:SetVertexColor(danger[1], danger[2], danger[3], s.classic and 0.25 or 0.38)
	f.slash:SetVertexColor(1, 0.95, 0.9, 1)
	ns.look.setFont(f.head, "head", math.floor(50 * (s.headScale or 1)), s.classic and "THICKOUTLINE" or ((s.veil or s.inkText) and "" or "OUTLINE"))
	local hc = kind == "denied" and danger or (s.inkText or s.headColor)
	if kind ~= "denied" and not s.inkText then hc = danger end
	if s.classic then hc = { 1, 0.28, 0 } end
	f.head:SetTextColor(hc[1], hc[2], hc[3])
	f.head:SetShadowOffset(2, -2)
	f.head:SetShadowColor(0, 0, 0, s.inkText and 0 or 0.9)
	-- (DENIED: the stamp is the headline, slammed over the ninja's name)
	if kind == "denied" then
		local t = s.inkText or s.text
		f.head:SetTextColor(t[1], t[2], t[3])
		f.head:SetText((s.prefix or "") .. strupper(info.name or "NINJA"))
	else
		f.head:SetText((s.prefix or "") .. (CALLOUTS[kind] or "NINJA!"))
	end
	ns.look.setFont(f.sub, "body", s.classic and 15 or 16, s.inkText and "" or "OUTLINE")
	local st = s.inkText or { 0.95, 0.92, 0.88 }
	f.sub:SetTextColor(st[1], st[2], st[3])
	-- (on a light stroke, the name in the look's red: class colours don't read on cream)
	local sub = s.inkText and ("|c" .. U.hex(s.danger[1], s.danger[2], s.danger[3]) .. (info.name or "?") .. "|r") or U.colorName(info.name, info.class)
	local e = info.best or {}
	if kind == "denied" then
		sub = (ctx and ctx.how) or "Gone from the group. The loot is safe."
	elseif kind == "sense" then
		sub = sub .. " left right after taking " .. (U.itemText(e.itemID) or "an item")
	elseif e.reason then
		sub = sub .. "  \"" .. e.reason .. "\""
	end
	f.sub:SetText(sub)
	do
		-- (the stroke's right end is thin streaks, so the text has to sit in its thick left three quarters)
		local hw = (f.head.GetUnboundedStringWidth and f.head:GetUnboundedStringWidth() or f.head:GetStringWidth() or 0) + 150
		local sw = math.min(500, f.sub.GetUnboundedStringWidth and f.sub:GetUnboundedStringWidth() or f.sub:GetStringWidth() or 0)
		local w = math.max(680, math.min(1200, math.max(hw, sw + 60) / 0.72))
		f.brush:SetWidth(w)
		f.brush:ClearAllPoints()
		f.brush:SetPoint("CENTER", w * 0.12, -2)
	end
	f.denied = kind == "denied"
	f.stamp:SetShown(f.denied)
	if f.denied then f.stamp:SetVertexColor(danger[1], danger[2], danger[3], 1) f.stamp:SetRotation(-0.2) end
	f.icon:SetShown(not f.denied)
	f.icon2:SetShown(s.classic and not f.denied)
	f.hold = (kind == "nearby" or kind == "whisper") and 2.2 or 3
	f.t = 0
	f:SetAlpha(1)
	f:Show()
end

-- ---------------------------------------------------------------------------------------------
-- Cards
-- ---------------------------------------------------------------------------------------------
local holder
local stack = {}
cards.stack = stack

function cards.anchor()
	local p = cfg().cardPoint
	if type(p) == "table" and p[1] then return p end
	return { "TOPRIGHT", "TOPRIGHT", -40, -300 }
end

local function layout()
	local y = 0
	for i = #stack, 1, -1 do
		local c = stack[i]
		c.targetY = -y
		y = y + c:GetHeight() + 8
	end
end

local function ensureHolder()
	if holder then return holder end
	holder = CreateFrame("Frame", "SpicyNinjaAlertsCards", UIParent)
	holder:SetSize(W, 10)
	holder:SetFrameStrata("HIGH")
	local p = cards.anchor()
	holder:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	holder:SetMovable(true)
	holder:SetClampedToScreen(true)
	return holder
end

local function font(parent, role, size, r, g, b, flags)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	ns.look.setFont(fs, role, size, flags)
	fs:SetTextColor(r or 1, g or 1, b or 1)
	fs:SetJustifyH("LEFT")
	fs:SetJustifyV("TOP")
	return fs
end

local function classIcon(classFile)
	if not U.str(classFile) then return nil end
	local special = { DEATHKNIGHT = "DeathKnight", DEMONHUNTER = "DemonHunter" }
	local name = special[classFile] or (classFile:sub(1, 1) .. strlower(classFile:sub(2)))
	return "Interface\\Icons\\ClassIcon_" .. name
end

-- The puff of smoke a card leaves in
local function puff(card)
	for i = 1, 4 do
		local t = card:CreateTexture(nil, "OVERLAY", nil, 6)
		t:SetTexture(ART .. "Smoke")
		local s = ns.look.get()
		t:SetVertexColor(s.classic and 0.7 or s.muted[1], s.classic and 0.7 or s.muted[2], s.classic and 0.75 or s.muted[3], 0.8)
		t:SetSize(80, 80)
		t:SetPoint("CENTER", card, "LEFT", 60 + i * 70, (i % 2 == 0) and 10 or -8)
		card.smoke = card.smoke or {}
		card.smoke[#card.smoke + 1] = t
	end
end

function cards.remove(card, quietly)
	if card.leaving then return end
	card.leaving, card.leaveT = true, 0
	if not quietly then puff(card) end
	for i, c in ipairs(stack) do if c == card then table.remove(stack, i) break end end
	layout()
end

local function step(card, elapsed)
	card.t = card.t + elapsed
	-- sliding in from the right, with a small shake where it lands
	local slideT = math.min(1, card.t / 0.28)
	local ease = 1 - (1 - slideT) ^ 3
	local x = (1 - ease) * 120
	if card.t > 0.28 and card.t < 0.55 then x = x + math.sin((card.t - 0.28) * 60) * (0.55 - card.t) * 14 end
	card.y = card.y + ((card.targetY or 0) - card.y) * math.min(1, elapsed * 12)
	card:ClearAllPoints()
	card:SetPoint("TOPRIGHT", holder, "TOPRIGHT", x, card.y)
	if not card.leaving then card:SetAlpha(math.min(1, card.t / 0.18)) end
	-- the shuriken flies in spinning and sticks
	if card.star and card.classicStar then
		-- (Classic: the skull marker pops on, as a raid icon would)
		local st = math.max(0, card.t - 0.25)
		local sc = st < 0.12 and (0.4 + 1.0 * (st / 0.12)) or (st < 0.2 and (1.4 - 0.4 * ((st - 0.12) / 0.08)) or 1)
		card.star:SetSize(22 * sc, 22 * sc)
		card.star:SetAlpha(card.t < 0.25 and 0 or 1)
	elseif card.star then
		local st = math.max(0, card.t - 0.25)
		local sf = math.min(1, st / 0.22)
		card.star:ClearAllPoints()
		card.star:SetPoint("CENTER", card.ring, "TOPRIGHT", -8 + (1 - sf) * 260, -6 + (1 - sf) * 90)
		card.star:SetRotation(sf < 1 and (st * 40) or 0.35)
		card.star:SetAlpha(card.t < 0.25 and 0 or 1)
	end
	-- the DENIED stamp slamming onto the card
	if card.stamp then
		local st = math.max(0, card.t - 0.3)
		local ss = st < 0.12 and (2.6 - 1.6 * (st / 0.12)) or 1
		card.stamp:SetSize(140 * ss, 70 * ss)
		card.stamp:SetAlpha(card.t < 0.3 and 0 or math.min(0.92, st / 0.06))
	end
	-- the timer (paused while the mouse is over it)
	if not card.leaving then
		local over = card.IsMouseOver and card:IsMouseOver()
		if not over then card.left = card.left - elapsed end
		if card.bar then card.bar:SetWidth(math.max(1, (card.barMax or (W - 8)) * math.max(0, card.left) / card.life)) end
		if card.left <= 0 then cards.remove(card, true) end
	else
		card.leaveT = card.leaveT + elapsed
		local a = math.max(0, 1 - card.leaveT / 0.45)
		card:SetAlpha(a)
		for i, t in ipairs(card.smoke or {}) do
			local g = 1 + card.leaveT * 2.2
			t:SetSize(80 * g, 80 * g)
			t:SetAlpha(math.max(0, 0.8 - card.leaveT / 0.6))
		end
		if card.leaveT > 0.6 then card:Hide() end
	end
end

-- Posts a line to the party or raid; out of a group (a test card), shows in chat what it would post
function cards.postToGroup(line)
	if ns.groupChannel() then ns.post(line) return end
	ns.chat("Not in a group, so nothing was posted. In a group, your party or raid would see:")
	ns.chat("|cffffd100" .. (line or "") .. "|r")
end

-- Buttons for a card, by kind: { label, fn, primary }
local function buttonsFor(card, kind, info, ctx)
	local list = {}
	local function add(label, fn, primary) list[#list + 1] = { label = label, fn = fn, primary = primary } end
	if kind == "group" or kind == "applicant" or kind == "nearby" or kind == "whisper" or kind == "invited" then
		add("Call out", function() cards.postToGroup(cards.calloutLine(info)) end, true)
	end
	if kind == "group" and ctx and ctx.canKick then
		add("Kick", function() cards.kick(info) cards.remove(card, true) end)
	elseif kind == "invite" then
		add("Decline", function() cards.declineInvite(info) cards.remove(card, true) end, true)
	elseif kind == "applicant" and ctx and ctx.applicantID then
		add("Decline", function() cards.declineApplicant(info, ctx.applicantID) cards.remove(card, true) end)
	elseif kind == "denied" then
		add("Post to group", function() cards.postToGroup(cards.deniedLine(info)) end, true)
		if U.guildName() then add("Tell guild", function() ns.post(cards.deniedLine(info), "GUILD") end) end
	elseif kind == "sense" then
		add("Mark as ninja", function()
			cards.remove(card, true)
			if ns.report then ns.report.open({ name = info.name, guid = info.guid, class = info.class, itemID = (info.best or {}).itemID,
				zone = (info.best or {}).zone, reason = "Took the loot and left the group" }) end
		end, true)
		add("Nah", function() cards.remove(card) end)
	end
	if kind ~= "denied" and kind ~= "sense" then
		add("Not a ninja", function()
			ns.list.clear(info.guid, info.name)
			ns.chat(info.name .. " is off your list, and other people's reports of them are hidden. (Undo on the Ninja list page.)")
			cards.remove(card)
		end)
	end
	return list
end

-- Build and show a card. info: from ns.list.lookup (or a stand-in for sense). ctx: { canKick, applicantID }
function cards.card(kind, info, ctx)
	ensureHolder()
	-- the same ninja already showing for the same reason: bring it back to full time
	for _, c in ipairs(stack) do
		if c.kind == kind and c.key == info.key then c.left = c.life return c end
	end
	while #stack >= MAX_CARDS do cards.remove(stack[1], true) end
	local s = ns.look.get()
	local danger = s.danger
	local card = CreateFrame("Frame", nil, holder, "BackdropTemplate")
	card:SetWidth(W)
	card:EnableMouse(true)
	card:SetFrameStrata("HIGH")
	ns.look.paint(card, { edge = (kind == "denied" and not s.classic) and danger or nil })
	card.kind, card.key, card.info = kind, info.key, info
	if s.classic then
		cards.classicFace(card, kind, info)
	else
		cards.modernFace(card, kind, info)
	end
	local x = card.textX
	local title = font(card, "title", s.classic and 14 or (s.titleSize or 18), card.titleColor[1], card.titleColor[2], card.titleColor[3])
	title:SetPoint("TOPLEFT", x, -PAD)
	title:SetPoint("RIGHT", -28, 0)
	if s.classic then title:SetShadowOffset(1, -1) title:SetShadowColor(0, 0, 0, 1) end
	title:SetText(s.classic and (CLASSIC_HEADLINES[kind] or "Ninja") or ((s.prefix or "") .. ns.look.upper(HEADLINES[kind] or "NINJA")))
	card.titleH = s.classic and 14 or (s.titleSize or 18)
	return cards.fillCard(card, kind, info, ctx, title)
end

-- The Modern looks: a red stripe, the class in an ink circle, a shuriken thunking in
function cards.modernFace(card, kind, info)
	local s = ns.look.get()
	local danger = s.danger
	local stripe = card:CreateTexture(nil, "ARTWORK")
	stripe:SetPoint("TOPLEFT", 1, -1)
	stripe:SetPoint("BOTTOMLEFT", 1, 1)
	stripe:SetWidth(3)
	stripe:SetColorTexture(danger[1], danger[2], danger[3], 1)
	card.ring = card:CreateTexture(nil, "ARTWORK", nil, 1)
	card.ring:SetTexture(ART .. "Enso")
	card.ring:SetSize(76, 76)
	card.ring:SetPoint("TOPLEFT", PAD - 2, -PAD + 2)
	card.ring:SetVertexColor(danger[1], danger[2], danger[3], 0.9)
	local portrait = card:CreateTexture(nil, "ARTWORK", nil, 0)
	portrait:SetSize(48, 48)
	portrait:SetPoint("CENTER", card.ring, "CENTER", 0, 0)
	local icon = classIcon(info.class)
	if icon then
		portrait:SetTexture(icon)
		local mask = card:CreateMaskTexture()
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(portrait)
		portrait:AddMaskTexture(mask)
	else
		portrait:SetTexture(ns.ICON)
	end
	if kind ~= "denied" and kind ~= "sense" then
		card.star = card:CreateTexture(nil, "OVERLAY", nil, 3)
		card.star:SetTexture(ART .. "Shuriken")
		card.star:SetSize(30, 30)
		card.star:SetPoint("CENTER", card.ring, "TOPRIGHT", -8, -6)
	end
	-- the timer: a thin line in the red
	card.bar = card:CreateTexture(nil, "ARTWORK", nil, 2)
	card.bar:SetPoint("BOTTOMLEFT", 4, 1)
	card.bar:SetHeight(2)
	card.bar:SetColorTexture(danger[1], danger[2], danger[3], 0.85)
	card.barMax = W - 8
	card.textX, card.titleColor, card.portraitH = PAD + 84, danger, 78
end

-- Classic WoW: a tooltip, a gold title, the class icon in a slot's grey edge, the skull raid
-- marker popping onto it, and WoW's own status bar for the timer
function cards.classicFace(card, kind, info)
	local slot = CreateFrame("Frame", nil, card, "BackdropTemplate")
	slot:SetSize(46, 46)
	slot:SetPoint("TOPLEFT", PAD, -PAD)
	slot:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	slot:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	local portrait = slot:CreateTexture(nil, "ARTWORK")
	portrait:SetPoint("TOPLEFT", 4, -4)
	portrait:SetPoint("BOTTOMRIGHT", -4, 4)
	portrait:SetTexture(classIcon(info.class) or ns.ICON)
	portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.ring = slot
	if kind ~= "sense" then
		card.star = card:CreateTexture(nil, "OVERLAY", nil, 3)
		card.star:SetTexture(RAID_SKULL)
		card.star:SetSize(22, 22)
		card.star:SetPoint("CENTER", slot, "TOPRIGHT", -4, -4)
		card.classicStar = true
	end
	-- the timer: a Blizzard status bar in a dark track with a grey edge
	card.barMax = W - PAD * 2
	local edge = card:CreateTexture(nil, "BORDER")
	edge:SetPoint("BOTTOMLEFT", PAD - 1, 8)
	edge:SetSize(card.barMax + 2, 8)
	edge:SetColorTexture(0.4, 0.4, 0.4, 1)
	local track = card:CreateTexture(nil, "BORDER", nil, 1)
	track:SetPoint("BOTTOMLEFT", PAD, 9)
	track:SetSize(card.barMax, 6)
	track:SetColorTexture(0, 0, 0, 1)
	card.bar = card:CreateTexture(nil, "ARTWORK")
	card.bar:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	card.bar:SetVertexColor(0.85, 0.12, 0.06)
	card.bar:SetPoint("BOTTOMLEFT", PAD, 9)
	card.bar:SetHeight(6)
	card.bar:SetWidth(card.barMax)
	card.textX, card.titleColor, card.portraitH = PAD + 58, { 1, 0.82, 0 }, 52
	card.classicBottom = 14
end

-- The name, the lines, the stamp, the buttons and the size: the same in every look
function cards.fillCard(card, kind, info, ctx, title)
	local s = ns.look.get()
	local danger = s.danger
	local x = card.textX
	local name = font(card, "body", s.classic and 13 or 15, 1, 1, 1)
	name:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	name:SetText(U.colorName(info.name, info.class) .. (kind ~= "denied" and info.count and info.count > 1 and ("  |cffffd100x" .. info.count .. " reports|r") or ""))
	local e = info.best or {}
	local lines = {}
	if kind == "sense" then
		lines[#lines + 1] = "Left the group right after taking " .. (U.itemText(e.itemID) or "an item") .. "."
	elseif kind == "denied" then
		lines[#lines + 1] = (ctx and ctx.how) or "Gone from the group. The loot is safe."
	end
	if e.reason and kind ~= "sense" and kind ~= "denied" then lines[#lines + 1] = "|cffe8dccb\"" .. e.reason .. "\"|r" end
	if kind ~= "sense" and kind ~= "denied" and U.num(e.itemID) then
		local ic = U.itemIcon(e.itemID)
		lines[#lines + 1] = (ic and ("|T" .. ic .. ":14:14|t ") or "") .. U.itemText(e.itemID)
	end
	local where = {}
	if e.zone and kind ~= "denied" then where[#where + 1] = e.zone end
	if e.when and kind ~= "sense" and kind ~= "denied" then where[#where + 1] = U.ago(e.when) end
	if #where > 0 then lines[#lines + 1] = "|cffb8aea4" .. table.concat(where, "  -  ") .. "|r" end
	local body = font(card, "body", 12, s.text[1], s.text[2], s.text[3])
	if s.classic then body:SetTextColor(1, 1, 1) end
	body:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -5)
	body:SetWidth(W - x - PAD)
	body:SetText(table.concat(lines, "\n"))
	local by = font(card, "body", 11, s.muted[1], s.muted[2], s.muted[3])
	if s.classic then by:SetTextColor(0.5, 0.5, 0.5) end
	by:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -5)
	by:SetWidth(W - x - PAD)
	if kind ~= "sense" then
		local st = ns.list.stats(info)
		local bits = { "Reported by " .. ns.list.byLine(info, 2) }
		if (st.denied or 0) > 0 then bits[#bits + 1] = "denied " .. st.denied .. (st.denied == 1 and " time" or " times") end
		by:SetText(table.concat(bits, "  |cff7a6f66-|r  "))
	else
		by:SetText("Ninja sense: they got it " .. U.ago((info.loot or {}).at) .. ".")
	end
	-- the stamp (DENIED)
	if kind == "denied" then
		card.stamp = card:CreateTexture(nil, "OVERLAY", nil, 4)
		card.stamp:SetTexture(ART .. "Stamp")
		card.stamp:SetVertexColor(danger[1], danger[2], danger[3], 1)
		card.stamp:SetSize(140, 70)
		card.stamp:SetPoint("CENTER", card, "TOPRIGHT", -84, -50)
		card.stamp:SetRotation(-0.22)
	end
	-- buttons
	local bx = x
	local buttons = buttonsFor(card, kind, info, ctx)
	card.buttons = {}
	for _, b in ipairs(buttons) do
		local btn = ns.look.button(card, b.label, b.primary and 96 or 88, 22, b.primary)
		btn:SetPoint("BOTTOMLEFT", bx, PAD + (card.classicBottom or 0))
		btn:SetScript("OnClick", b.fn)
		bx = bx + btn:GetWidth() + 6
		card.buttons[#card.buttons + 1] = btn
	end
	-- the close cross
	local close = CreateFrame("Button", nil, card)
	close:SetSize(18, 18)
	close:SetPoint("TOPRIGHT", -6, -6)
	close.text = font(close, "body", 13, s.muted[1], s.muted[2], s.muted[3])
	close.text:SetPoint("CENTER", 0, 0)
	close.text:SetJustifyH("CENTER")
	close.text:SetText("x")
	close:SetScript("OnClick", function() cards.remove(card) end)
	card.close = close
	-- the height: the text's, with room for the buttons
	local textH = 14 + card.titleH + 4 + 17 + 5 + (body:GetStringHeight() or 14) + 5 + (by:GetStringHeight() or 12)
	local h = math.max(PAD + card.portraitH, textH) + (#buttons > 0 and (22 + PAD + 8) or PAD) + (card.classicBottom or 0)
	card:SetHeight(math.floor(h + 0.5))
	card.life = LIFETIME[kind] or 30
	card.left = card.life
	card.t, card.y = 0, 0
	stack[#stack + 1] = card
	layout()
	card.y = card.targetY or 0
	card:SetScript("OnUpdate", step)
	card:SetAlpha(0)
	card:Show()
	step(card, 0)
	return card
end

-- ---------------------------------------------------------------------------------------------
-- Alerts: one place that decides what plays
-- ---------------------------------------------------------------------------------------------
function cards.alert(kind, info, ctx)
	if not cfg().enabled or not info then return end
	local a = alertCfg(kind)
	if not a then return end
	if kind ~= "denied" and kind ~= "sense" then lastCallout = info end
	if a.chat then
		local lead = ({ group = "in your group", invite = "is inviting you", applicant = "applied to your group", nearby = "nearby",
			whisper = "whispered you", invited = "invited by you", denied = "DENIED" })[kind]
		if kind == "sense" then
			ns.chat(U.colorName(info.name, info.class) .. " left the group right after taking " .. (U.itemText((info.best or {}).itemID) or "an item") .. ". Ninja? |cffffd100/sna mark " .. (info.name or "") .. "|r")
		elseif kind == "denied" then
			ns.chat("|cffff3322NINJA DENIED:|r " .. U.colorName(info.name, info.class) .. ((ctx and ctx.how) and (". " .. ctx.how) or "."))
		else
			ns.chat("|cffff3322" .. strupper(lead or "ninja") .. ":|r " .. ns.list.summary(info))
		end
	end
	if a.sound then ns.playSound(a.sound) end
	-- a voice line after the sound (DENIED: once the stamp has landed)
	if a.voice and a.voice ~= "none" then
		local which = a.voice
		C_Timer.After(kind == "denied" and 0.55 or 0.45, function() ns.playVoice(which) end)
	end
	if a.callout then cards.showCallout(kind, info, ctx) end
	if a.flash then local d = ns.look.get().danger cards.flash(d[1], d[2], d[3]) end
	if a.card then cards.card(kind, info, ctx) end
	if kind ~= "denied" and kind ~= "sense" then ns.list.bump(info, "spotted") end
end

-- ---------------------------------------------------------------------------------------------
-- Kick, decline, DENIED
-- ---------------------------------------------------------------------------------------------
-- The ninja's name as the game wants it for group actions
local function groupName(info) return info.unitName or info.name end

function cards.kick(info)
	if cfg().kickPostsDenied and ns.groupChannel() then ns.post(cards.deniedLine(info)) end
	local ok = false
	if C_PartyInfo and C_PartyInfo.UninviteUnit then
		ok = pcall(C_PartyInfo.UninviteUnit, groupName(info))
	elseif type(UninviteUnit) == "function" then
		ok = pcall(UninviteUnit, groupName(info))
	end
	if not ok then ns.chat("The game didn't let me kick them: use their portrait's menu.") end
	if ns.detect then ns.detect.expectDenied(info, "Kicked. The loot is safe.") end
end

function cards.declineInvite(info)
	pcall(function() if type(DeclineGroup) == "function" then DeclineGroup() end end)
	pcall(function() if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end end)
	cards.denied(info, "Invite declined. Not today, ninja.")
end

function cards.declineApplicant(info, applicantID)
	local ok = C_LFGList and C_LFGList.DeclineApplicant and pcall(C_LFGList.DeclineApplicant, applicantID)
	if not ok then ns.chat("The game didn't let me decline them: use the Group Finder.") return end
	cards.denied(info, "Application declined. Not in this group.")
end

function cards.denied(info, how)
	ns.list.bump(info, "denied")
	if ns.sync then ns.sync.denied(info) end
	cards.alert("denied", info, { how = how })
end

function cards.sense(data)
	local info = { name = data.name, guid = data.guid, class = data.class, key = "sense:" .. (U.nameKey(data.name) or "?"),
		best = { itemID = data.itemID, zone = data.zone }, reports = {}, loot = data.loot }
	cards.alert("sense", info)
end

-- ---------------------------------------------------------------------------------------------
-- Moving things, and the demo (/sna test, the settings' Try it buttons)
-- ---------------------------------------------------------------------------------------------
function cards.unlock()
	ensureHolder()
	if not cards.mover then
		local m = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
		m:SetFrameStrata("DIALOG")
		m:SetBackdrop({ bgFile = ns.look.WHITE, edgeFile = ns.look.WHITE, edgeSize = 1 })
		m:SetBackdropColor(0.9, 0.2, 0.1, 0.25)
		m:SetBackdropBorderColor(1, 0.4, 0.2, 1)
		m:SetSize(W, 130)
		m:EnableMouse(true)
		m:SetMovable(true)
		m:RegisterForDrag("LeftButton")
		m.text = m:CreateFontString(nil, "OVERLAY")
		m.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
		m.text:SetPoint("CENTER")
		m.text:SetText("Ninja cards go here\nDrag me, right-click when done")
		m:SetScript("OnDragStart", function(self) self:StartMoving() end)
		m:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			local point, _, relPoint, x, y = self:GetPoint()
			cfg().cardPoint = { point, relPoint, x, y }
			holder:ClearAllPoints()
			holder:SetPoint(point, UIParent, relPoint, x, y)
		end)
		m:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then self:Hide() end end)
		cards.mover = m
	end
	local p = cards.anchor()
	cards.mover:ClearAllPoints()
	cards.mover:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	cards.mover:Show()
end
function cards.resetPlace()
	cfg().cardPoint = nil
	if holder then local p = cards.anchor() holder:ClearAllPoints() holder:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
end

cards.SAMPLE = { name = "Sly Fingerson", class = "ROGUE", guid = "Player-0000-SAMPLE01",
	best = { reason = "Rolled Need on every drop, then left with the chest", itemID = 19019, zone = "Deadmines (Heroic)", when = time() - 3 * 86400 } }
function cards.demo(kind)
	local info = U.copy(cards.SAMPLE)
	info.key = "sample:" .. kind
	info.reports = { { by = "Cora Nado", src = "guild", e = info.best } }
	info.mine = info.best
	info.count = 2
	if kind == "denied" then
		cards.alert("denied", info, { how = "Kicked. The loot is safe." })
	elseif kind == "sense" then
		cards.sense({ name = info.name, class = info.class, itemID = 19019, zone = "Deadmines (Heroic)", loot = { at = time() - 40 } })
	else
		if not HEADLINES[kind] then kind = "group" end
		cards.alert(kind, info, { canKick = false })
	end
end
