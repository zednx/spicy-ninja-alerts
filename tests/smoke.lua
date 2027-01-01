-- Headless smoke test: the fake WoW API (tests/fakewow.lua), the real addon, and every page, alert
-- and message path driven once. Run from the repo root:
--   lua5.1 tests/smoke.lua
-- It catches mistakes in our own code (nil fields, typos, bad calls). It can't show how anything
-- looks or sounds (tools/preview does the first), so test in game too.
local root = arg[1] or "SpicyNinjaAlerts"
local env = dofile("tests/fakewow.lua")
local ns = env.ns

-- Blizzard's Group Finder functions, so the hooks have something to hook
local hooked = {}
hooksecurefunc = function(a, b, c)
  local name = type(a) == "string" and a or b
  hooked[name] = c or b
end
LFGListApplicationViewer_UpdateApplicantMember = function() end
LFGListApplicantMember_OnEnter = function() end
LFGListSearchEntry_Update = function() end
LFGListUtil_SetSearchEntryTooltip = function() end
Menu = { ModifyMenu = function(tag, fn) hooked[tag] = fn end }
C_PartyInfo = { InviteUnit = function() end, UninviteUnit = function(name) FAKE.kicked = name end }
UISpecialFrames = {}

env.load(root)

local failed = 0
local function step(name, fn)
  stepClock = stepClock + STEP_GAP
  local ok, err = pcall(fn)
  io.write((ok and "ok   " or "FAIL ") .. name .. (ok and "" or (": " .. tostring(err))), "\n")
  if not ok then failed = failed + 1 end
end
local function printedHas(s)
  for _, line in ipairs(FAKE.printed) do if tostring(line):find(s, 1, true) then return true end end
  return false
end

-- a world with players in it
local units = {}
local function setUnit(unit, data) units[unit] = data end
UnitExists = function(u) return units[u] ~= nil or u == "player" end
UnitIsPlayer = function(u) return units[u] ~= nil and units[u].player ~= false end
UnitGUID = function(u) if u == "player" then return "Player-1-0001" end return units[u] and units[u].guid end
UnitName = function(u) if u == "player" then return "Tester" end return units[u] and units[u].name end
GetUnitName = function(u) return UnitName(u) end
UnitClass = function(u) local c = units[u] and units[u].class or "WARRIOR" return c, c end
local inGroup = false
IsInGroup = function() return inGroup end
IsInRaid = function() return false end

step("ADDON_LOADED", function()
  env.fire("ADDON_LOADED", "SpicyNinjaAlerts")
  assert(ns.loaded and ns.cfg(), "not loaded")
  assert(ns.cfg().shareGuild == true and ns.cfg().shareFriends == true, "sharing defaults")
  assert(ns.cfg().alerts.group.callout and ns.cfg().alerts.group.sound == "alarm", "dramatic by default")
end)
step("PLAYER_ENTERING_WORLD and the hello", function()
  env.fire("PLAYER_ENTERING_WORLD", true, false)
  env.runTimers()
  env.runTimers()
end)
step("hooks took", function()
  for _, name in ipairs({ "LFGListApplicationViewer_UpdateApplicantMember", "LFGListSearchEntry_Update", "LFGListUtil_SetSearchEntryTooltip", "MENU_UNIT_PLAYER", "InviteUnit" }) do
    assert(hooked[name], name .. " not hooked")
  end
end)

step("mark by name, link to their GUID on sight", function()
  local key = ns.list.add({ name = "Sly Fingerson", reason = "Rolled Need on everything", zone = "Deadmines", itemID = 19019 })
  assert(key == "name:slyfingerson", "key " .. tostring(key))
  assert(ns.list.lookup(nil, "sly fingerson"), "no lookup by name")
  assert(ns.list.lookup(nil, "Sly"), "a first name alone that means one ninja")
  ns.list.seen("Player-1-00AA", "Sly Fingerson", "ROGUE")
  assert(ns.db().mine["Player-1-00AA"] and not ns.db().mine[key], "not moved to the GUID")
  local info = ns.list.lookup("Player-1-00AA")
  assert(info and info.mine and info.class == "ROGUE", "lookup by GUID")
  assert(ns.list.summary(info):find("Rolled Need"), "summary")
end)

step("a GUID that disagrees isn't matched by name", function()
  assert(not ns.list.lookup("Player-1-00BB", "Sly Fingerson"), "another player with that name matched")
end)

step("sync: our mark goes to the guild, under 255 bytes", function()
  FAKE.sent = {}
  ns.list.add({ name = "Sly Fingerson", guid = "Player-1-00AA", class = "ROGUE", reason = string.rep("é", 60), zone = "Deadmines (Heroic)" })
  for _ = 1, 5 do env.runTimers() end
  assert(#FAKE.sent > 0, "nothing sent")
  for _, m in ipairs(FAKE.sent) do
    assert(#m[2] <= 255, "too long: " .. #m[2])
    assert(m[3] == "GUILD", "sent to " .. tostring(m[3]))
  end
  assert(not FAKE.sent[1][2]:find("|", 1, true), "a | in a message")
end)

local function receive(msg, channel, sender) env.fire("CHAT_MSG_ADDON", "SpicyNinja", msg, channel or "GUILD", sender or "Cora Nado") end
step("sync: a guildmate's mark arrives, with their name on it", function()
  receive(table.concat({ "N", "0.1.0", "+", "Spice Guild", "Player-1-00CC", "Greedy Gus", "PALADIN", "19019", tostring(time() - 100), "Stratholme", "Won the Need on a plate item as a mage|cffff0000", "Player-1-0777" }, "\t"))
  local info = ns.list.lookup("Player-1-00CC", nil, nil, { shared = true })
  assert(info and info.reports[1] and info.reports[1].by == "Cora Nado", "not stored by sender")
  assert(not info.best.reason:find("|", 1, true), "escape codes kept")
  assert(info.best.itemID == 19019 and info.best.zone == "Stratholme", "fields")
end)
step("sync: own echo, another guild and strangers' whispers are ignored", function()
  receive(table.concat({ "N", "0.1.0", "+", "Spice Guild", "Player-1-00DD", "Echo Me", "", "0", "0", "", "", "Player-1-0001" }, "\t"))
  assert(not ns.list.lookup("Player-1-00DD", nil, nil, { shared = true }), "own echo stored")
  receive(table.concat({ "N", "0.1.0", "+", "Other Guild", "Player-1-00DE", "Wrong Guild", "", "0", "0", "", "", "Player-1-0778" }, "\t"))
  assert(not ns.list.lookup("Player-1-00DE", nil, nil, { shared = true }), "another guild's stored")
  receive(table.concat({ "N", "0.1.0", "+", "f", "Player-1-00DF", "Whisper Stranger", "", "0", "0", "", "", "Player-1-0779" }, "\t"), "WHISPER", "Stranger")
  assert(not ns.list.lookup("Player-1-00DF", nil, nil, { shared = true }), "a stranger's whisper stored")
end)
step("sync: a sender's whole list replaces the old one; - takes one off", function()
  receive(table.concat({ "N", "0.1.0", "S", "Spice Guild", "1", "Player-1-0777" }, "\t"))
  assert(not ns.list.lookup("Player-1-00CC", nil, nil, { shared = true }), "old list kept")
  receive(table.concat({ "N", "0.1.0", "+", "Spice Guild", "Player-1-00CC", "Greedy Gus", "PALADIN", "0", "0", "", "", "Player-1-0777" }, "\t"))
  assert(ns.list.lookup("Player-1-00CC", nil, nil, { shared = true }), "not added back")
  receive(table.concat({ "N", "0.1.0", "-", "Spice Guild", "Player-1-00CC", "Player-1-0777" }, "\t"))
  assert(not ns.list.lookup("Player-1-00CC", nil, nil, { shared = true }), "not taken off")
  receive(table.concat({ "N", "0.1.0", "+", "Spice Guild", "Player-1-00CC", "Greedy Gus", "PALADIN", "19019", "0", "Stratholme", "Needed plate as a mage", "Player-1-0777" }, "\t"))
end)
step("sync: a guild hello is answered with our list (once per while)", function()
  FAKE.sent = {}
  receive(table.concat({ "N", "0.1.0", "L", "Spice Guild", "3", "Player-1-0780" }, "\t"), "GUILD", "New Person")
  for _ = 1, 8 do env.runTimers() end
  local starts = 0
  for _, m in ipairs(FAKE.sent) do if m[2]:find("^N\t[^\t]+\tS\t") then starts = starts + 1 end end
  assert(starts == 1, "list starts sent: " .. starts)
end)
step("sync: a flood from one sender is cut off", function()
  for i = 1, 200 do
    receive(table.concat({ "N", "0.1.0", "+", "Spice Guild", "Player-1-F" .. i, "Flood " .. i, "", "0", "0", "", "", "Player-1-0999" }, "\t"))
  end
  local n = 0
  for _ in pairs(ns.db().heard["Player-1-0999"].list) do n = n + 1 end
  assert(n <= ns.list.HEARD_MAX, "kept " .. n)
end)

step("tooltip lines", function()
  local info = ns.list.lookup("Player-1-00AA")
  local lines = ns.detect.tooltipLines(info)
  assert(lines[1][1]:find("LOOT NINJA"), "head line")
end)

step("chat: their lines get [NINJA]", function()
  local filter = FAKE.filters.CHAT_MSG_SAY
  local _, out = filter(nil, "CHAT_MSG_SAY", "selling boost", "Sly Fingerson", "", "", "", "", 0, 0, "", 0, 42, "Player-1-00AA")
  assert(type(out) == "string" and out:find("NINJA"), "not tagged")
  local skip, plain = filter(nil, "CHAT_MSG_SAY", "hi", "Nice Person", "", "", "", "", 0, 0, "", 0, 43, "Player-1-0AAA")
  assert(skip == false and plain == nil, "an innocent line changed")
end)

step("in the group: a ninja joins -> the loud card; they leave -> NINJA DENIED", function()
  inGroup = true
  setUnit("party1", { name = "Sly Fingerson", guid = "Player-1-00AA", class = "ROGUE" })
  setUnit("party2", { name = "Nice Person", guid = "Player-1-0AAA", class = "MAGE" })
  env.fire("GROUP_ROSTER_UPDATE")
  env.runTimers()
  assert(#ns.cards.stack == 1 and ns.cards.stack[1].kind == "group", "no group card")
  assert(ns.detect.pending["Player-1-00AA"], "not pending")
  -- the card's buttons: Call out, Kick, Not a ninja
  local labels = {}
  for _, b in ipairs(ns.cards.stack[1].buttons) do labels[#labels + 1] = b.label and b.label:GetText() or b:GetText() end
  assert(#labels == 3, "buttons: " .. table.concat(labels, ","))
  -- Kick (the card's second button): posts DENIED, kicks, and DENIED shows when they're gone
  ns.cards.stack[1].buttons[2].__scripts.OnClick()
  assert(FAKE.kicked == "Sly Fingerson", "not kicked")
  units.party1 = nil
  env.fire("GROUP_ROSTER_UPDATE")
  env.runTimers()
  local denied
  for _, c in ipairs(ns.cards.stack) do if c.kind == "denied" then denied = c end end
  assert(denied, "no DENIED card")
  assert(ns.db().totals.denied == 1, "denied not counted")
end)

step("ninja sense: took loot, then left", function()
  setUnit("party3", { name = "Quick Hands", guid = "Player-1-0BBB", class = "HUNTER" })
  env.fire("GROUP_ROSTER_UPDATE")
  env.runTimers()
  env.fire("CHAT_MSG_LOOT", "Quick Hands receives loot: |cffa335ee|Hitem:12345::::::::60:::::|h[Item 12345]|h|r.")
  assert(#ns.loot.forName("Quick Hands") == 1, "loot not logged")
  units.party3 = nil
  env.fire("GROUP_ROSTER_UPDATE")
  env.runTimers()
  local sense
  for _, c in ipairs(ns.cards.stack) do if c.kind == "sense" then sense = c end end
  assert(sense, "no ninja sense card")
end)

step("grey loot is left out", function()
  local before = #ns.db().loot
  env.fire("CHAT_MSG_LOOT", "Nice Person receives loot: |cff9d9d9d|Hitem:100::::::::60:::::|h[Junk]|h|r.")
  assert(#ns.db().loot == before, "grey kept")
end)

step("invites: a ninja invites us", function()
  inGroup = false
  units.party2 = nil
  env.fire("PARTY_INVITE_REQUEST", "Sly Fingerson", false, false, false, true, false, false, "Player-1-00AA")
  env.runTimers()
  local found
  for _, c in ipairs(ns.cards.stack) do if c.kind == "invite" then found = c end end
  assert(found, "no invite card")
  found.buttons[1].__scripts.OnClick() -- Decline
end)

step("nearby: a ninja on a nameplate, then not again straight away", function()
  setUnit("nameplate1", { name = "Greedy Gus", guid = "Player-1-00CC", class = "PALADIN" })
  local before = ns.db().totals.spotted
  env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
  assert(ns.db().totals.spotted == before + 1, "spotted " .. ns.db().totals.spotted - before)
end)

step("not a ninja hides other people's reports", function()
  ns.list.clear("Player-1-00CC", "Greedy Gus")
  assert(not ns.list.lookup("Player-1-00CC", nil, nil, { shared = true }), "still listed")
  ns.list.unclear("Player-1-00CC", "Greedy Gus")
  assert(ns.list.lookup("Player-1-00CC", nil, nil, { shared = true }), "undo")
end)

step("the right-click menu", function()
  local added = {}
  local root = setmetatable({}, { __index = function(_, k) return function(_, label) added[#added + 1] = label end end })
  hooked.MENU_UNIT_PLAYER(nil, root, { name = "Sly Fingerson" })
  local any = false
  for _, l in ipairs(added) do if l == "Update ninja mark" then any = true end end
  assert(any, "menu lines: " .. table.concat(added, ", "))
end)

step("every alert's demo, and the animations run to the end", function()
  for _, kind in ipairs({ "group", "invite", "applicant", "nearby", "whisper", "denied", "sense", "invited" }) do ns.cards.demo(kind) end
  for _ = 1, 400 do env.tick(0.25) end
  assert(#ns.cards.stack == 0, "cards left: " .. #ns.cards.stack)
end)

step("NINJA DENIED plays a voice line, never the same twice running", function()
  for _ = 1, 3 do env.runTimers() end -- (what earlier steps left waiting)
  local played = {}
  local orig = PlaySoundFile
  PlaySoundFile = function(path) played[#played + 1] = path return true end
  ns.cards.demo("denied")
  env.runTimers()
  ns.cards.demo("denied")
  env.runTimers()
  PlaySoundFile = orig
  local voices = {}
  for _, p in ipairs(played) do if p:find("Voice") then voices[#voices + 1] = p end end
  assert(#voices == 2, "voice lines: " .. #voices)
  assert(voices[1] ~= voices[2], "the same voice twice")
end)

step("every sound and voice line has its file and a quiet copy", function()
  local function exists(path) local f = io.open(path) if f then f:close() return true end return false end
  for _, snd in ipairs(ns.SOUNDS) do
    if not snd.kit and snd.key ~= "none" then
      assert(exists(root .. "/Media/Sounds/" .. snd.key .. ".ogg"), snd.key)
      assert(exists(root .. "/Media/Sounds/quiet/" .. snd.key .. ".ogg"), "quiet " .. snd.key)
    end
  end
  for _, v in ipairs(ns.VOICE) do
    assert(exists(root .. "/Media/Voice/" .. v.key .. ".ogg"), v.key)
    assert(exists(root .. "/Media/Voice/quiet/" .. v.key .. ".ogg"), "quiet " .. v.key)
  end
end)

step("test alerts don't count as spotted or denied", function()
  local before = (ns.db().totals.spotted or 0) + (ns.db().totals.denied or 0)
  ns.cards.demo("group"); ns.cards.demo("nearby"); ns.cards.demo("denied")
  local after = (ns.db().totals.spotted or 0) + (ns.db().totals.denied or 0)
  assert(after == before, "demo counted: " .. before .. " -> " .. after)
end)

step("a preset leaves the voices alone", function()
  ns.cfg().alerts.group.voice = "loser"
  ns.cfg().alerts.denied.voice = "nomercy"
  ns.applyPreset("subtle")
  assert(ns.cfg().alerts.group.voice == "loser" and ns.cfg().alerts.denied.voice == "nomercy", "voices kept")
  assert(ns.cfg().alerts.group.callout == false and ns.cfg().alerts.group.sound == "sting", "the rest set")
  ns.applyPreset("dramatic")
  assert(ns.cfg().alerts.group.voice == "loser" and ns.cfg().alerts.group.callout == true, "dramatic again")
  ns.cfg().alerts.group.voice = "none"
  ns.cfg().alerts.denied.voice = "random"
end)

step("the report dialog: open for a target, save", function()
  setUnit("target", { name = "New Ninja", guid = "Player-1-0CCC", class = "PRIEST" })
  ns.report.open({ unit = "target" })
  local d = SpicyNinjaAlertsReport
  assert(d and d.__shown, "not shown")
  d.reason:SetText("Took the chest")
  ns.report.save()
  assert(ns.db().mine["Player-1-0CCC"], "not saved")
  assert(ns.db().mine["Player-1-0CCC"].zone, "no place filled in")
end)

step("a pull's worth of nameplates and targets stays cheap", function()
  local t0 = os.clock()
  for i = 1, 3000 do
    ns.detect.sight("nameplate" .. (i % 40 + 1))
    ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "UNIT_TARGET", "party" .. (i % 4 + 1))
  end
  local ms = (os.clock() - t0) * 1000
  assert(ms < 400, ("3000 sightings took %.0f ms"):format(ms))
end)

step("friend events in a burst scan the friends list once", function()
  local scans = 0
  local orig = ns.sync.scanFriends
  ns.sync.scanFriends = function() scans = scans + 1 return orig() end
  for i = 1, 50 do ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "BN_FRIEND_INFO_CHANGED") end
  env.runTimers()
  ns.sync.scanFriends = orig
  assert(scans <= 1, "scanned " .. scans .. " times")
end)

step("slash commands", function()
  for _, cmd in ipairs({ "", "help", "check Sly Fingerson", "remove nobody", "test denied", "callout", "sync", "probe", "perf", "debug", "list", "loot", "mark" }) do
    ns.slash(cmd)
  end
end)

step("every page in every look, every button clicked", function()
  for _, look in ipairs(ns.look.ORDER) do
    ns.cfg().look = look
    ns.ui.rebuild()
    for _, id in ipairs({ "home", "list", "loot", "alerts", "sharing", "look", "about" }) do
      ns.ui.show(id)
    end
  end
  -- click everything (the window's pages, the dialog, cards)
  ns.cfg().look = "original"
  ns.ui.rebuild()
  for _, id in ipairs({ "home", "list", "loot", "alerts", "sharing", "about" }) do ns.ui.show(id) end
  local clicked = 0
  for _, f in ipairs(ALLFRAMES) do
    local fn = f.__scripts and f.__scripts.OnClick
    if fn and f.__shown ~= false then
      local ok, err = pcall(fn, f, "LeftButton")
      if not ok then env.errors[#env.errors + 1] = "click: " .. tostring(err) end
      clicked = clicked + 1
    end
  end
  env.runTimers()
  assert(clicked > 50, "clicked " .. clicked)
end)

step("no errors reported", function()
  for _, line in ipairs(ns.log) do if line:find("error") then env.errors[#env.errors + 1] = line end end
  assert(#env.errors == 0, table.concat(env.errors, "\n"))
end)

io.write(failed == 0 and "\nall passed\n" or ("\n" .. failed .. " failed\n"))
os.exit(failed == 0 and 0 or 1)
