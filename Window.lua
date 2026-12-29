-- The oRA2 window and its minimap button
local _, ns = ...
local win, pages, tabs, tankRows, setupRows = nil, {}, {}, {}, {}

local HELP = [[|cff7fbf7fTalking to 1.12|r
Checks, votes, ready checks, main tanks and cooldowns use the messages of oRA2 and CT_RaidAssist, so 1.12 raiders with either addon answer them. Only a raid leader or assistant can ask. Everything works in raids only, as on 1.12.

|cff7fbf7fMain tanks|r
Target a raid member and click a number to set that tank; click it without a target to remove the tank. The frames show the tank, his target and that one's target. Click one to target it, in combat too. Alt-drag moves the frames, or use "Show and move".
Name colour of a tank: white has no target, orange has one, green is attacked by it, red means it attacks someone else.
A tank set during combat appears when the fight ends.

|cff7fbf7fPlayer targets|r
The same frames for players only you want to watch. Nothing is sent.

|cff7fbf7fBoss fights|r
The client blocks all addon messages during a boss fight. Nobody's checks or cooldowns arrive then; your own cooldown is sent after the fight.

|cff7fbf7fKeys|r
Keys to target or assist a tank are in the game's key bindings under oRA2.
Shorthands: /rar /ravote /rs /radur /raresist /raitem /rareg /ralatency /razone /raver /rakw /rainvite /radisband]]

local function header(page, text, x, y)
	local t = ns.Text(page, text, "GameFontNormalSmall")
	t:SetPoint("TOPLEFT", x, y)
	return t
end
local function put(widget, x, y) widget:SetPoint("TOPLEFT", x, y); return widget end

local function drawTanks()
	if not win then return end
	for i = 1, 10 do
		for _, kind in ipairs({ "mt", "pt" }) do
			local name = (kind == "mt" and ns.db.tanks or ns.db.players)[i]
			local color = name and (ns.roster[name] and ns.OK or ns.IDLE) or ns.IDLE
			tankRows[kind][i].label:SetText(i .. ". " .. color .. (name or "not set") .. "|r")
		end
	end
end
ns.Listen("Tanks", drawTanks)
ns.Listen("Roster", drawTanks)

local function drawSetups()
	if not win then return end
	local names = {}
	for id in pairs(ns.db.setups) do names[#names + 1] = id end
	table.sort(names)
	for i, r in ipairs(setupRows) do
		r.id = names[i]
		r.load:SetShown(names[i] ~= nil)
		r.drop:SetShown(names[i] ~= nil)
		if names[i] then r.load.label:SetText(names[i]) end
	end
end
ns.Listen("Setups", drawSetups)

local function cycle(parent, prefix, values, get, set, width, tip)
	local b
	local function draw() b.label:SetText(prefix .. ": " .. tostring(get())) end
	b = ns.Button(parent, prefix, width, function(_, button)
		local at = 1
		for i, v in ipairs(values) do if v == get() then at = i end end
		at = (at - 1 + (button == "RightButton" and -1 or 1)) % #values + 1
		set(values[at])
		draw()
	end, tip)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnShow", draw)
	return b
end

local build = {}

function build.Raid(p)
	header(p, "Ask the raid", 10, -8)
	local list = {
		{ "Ready check", ns.ReadyCheck, "Asks everyone whether they are ready." },
		{ "Durability", ns.CheckDurability, "Durability of everyone's gear." },
		{ "Resistances", ns.CheckResists, "Fire, nature, frost, shadow and arcane resistance." },
		{ "Reagents", ns.CheckReagents, "How many class reagents everyone carries." },
		{ "Latency", ns.CheckLatency, "Everyone's connection delay." },
		{ "Zones", ns.CheckZone, "Who is not in your zone." },
		{ "Versions", ns.CheckVersion, "Who uses CT_RaidAssist or oRA2." },
		{ "Request status", function() if ns.Send("SR") then ns.Print("Requested a status update.") end end,
			"Everyone sends their version again, and the raid leader the main tank list." },
	}
	for i, e in ipairs(list) do
		put(ns.Button(p, e[1], 130, function() e[2]() end, e[3]), 10 + ((i - 1) % 3) * 138, -26 - math.floor((i - 1) / 3) * 25)
	end
	header(p, "Item check", 10, -112)
	local item = put(ns.Edit(p, 300, ns.CheckItem), 10, -128)
	put(ns.Button(p, "Check", 90, function() ns.CheckItem(item:GetText()) end, "Counts this item in everyone's bags. Part of the name is enough."), 318, -128)
	header(p, "Vote", 10, -158)
	local vote = put(ns.Edit(p, 300, ns.Vote), 10, -174)
	put(ns.Button(p, "Ask", 90, function() ns.Vote(vote:GetText()) end, "A yes or no question for the raid."), 318, -174)
	header(p, "Raid warning", 10, -204)
	local warn = put(ns.Edit(p, 300, ns.RaidWarning), 10, -220)
	put(ns.Button(p, "Send", 90, function() ns.RaidWarning(warn:GetText()) end, "%t becomes the name of your target."), 318, -220)
	header(p, "Assign your target", 10, -250)
	for i = 1, 10 do
		put(ns.Button(p, tostring(i), 30, function() ns.AssignTarget(i) end, "Asks this main tank to assist you."), 10 + (i - 1) * 33, -266)
	end
	put(ns.Button(p, "Free tank", 68, function() ns.AssignTarget() end, "Asks the first main tank without a target."), 340, -266)
end

function build.Tanks(p)
	for k, kind in ipairs({ "mt", "pt" }) do
		local x = 10 + (k - 1) * 210
		header(p, kind == "mt" and "Main tanks (whole raid)" or "Player targets (only you)", x, -8)
		tankRows[kind] = {}
		for i = 1, 10 do
			local b = put(ns.Button(p, "", 195, function() if kind == "mt" then ns.ClickTank(i) else ns.ClickPlayer(i) end end), x, -24 - (i - 1) * 21)
			b.label:ClearAllPoints(); b.label:SetPoint("LEFT", 6, 0)
			ns.Tip(b, "Set or remove", "With a raid member targeted: set. Without a target: remove.")
			tankRows[kind][i] = b
		end
	end
	put(ns.Button(p, "Send list to raid", 130, function() if ns.IsPromoted() then ns.BroadcastTanks() end end, "Sends all main tanks again, for people who joined late."), 10, -242)
	local show = put(ns.Button(p, "Show and move", 130, function(self)
		if InCombatLockdown() then ns.Print("Not in combat."); return end
		ns.Preview(not ns.preview)
		ns.UpdateMonitors()
		self.label:SetText(ns.preview and "Done moving" or "Show and move")
	end, "Shows all frames with yourself in them, so they can be dragged."), 148, -242)
	show:HookScript("OnHide", function(self)
		if ns.preview then ns.Preview(false); ns.UpdateMonitors(); self.label:SetText("Show and move") end
	end)
end

function build.Frames(p)
	local options = {
		{ "show1", "Player" }, { "show2", "Target" }, { "show3", "Target's target" }, { "classcolor", "Class colours" },
		{ "coloraggro", "Colour by aggro" }, { "highlight", "Mark your target" }, { "raidicon", "Raid icons" }, { "numbers", "Numbers" },
		{ "deficit", "Missing health text" }, { "inverse", "Bars show missing health" }, { "backdrop", "Background" }, { "tooltips", "Tooltips" },
		{ "horizontal", "Horizontal" }, { "growup", "Grow upwards" }, { "reverse", "Mirror" },
	}
	for k, kind in ipairs({ "mt", "pt" }) do
		local x = 10 + (k - 1) * 210
		local function db() return ns.db[kind] end
		header(p, kind == "mt" and "Main tank frames" or "Player target frames", x, -8)
		for i, o in ipairs(options) do put(ns.Toggle(p, o[2], db, o[1], ns.ApplyTanks), x, -26 - (i - 1) * 17) end
		local counts = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }
		put(cycle(p, "Rows", counts, function() return db().count end, function(v) db().count = v; ns.ApplyTanks() end, 62), x, -286)
		put(cycle(p, "Scale", { .7, .8, .9, 1, 1.1, 1.2, 1.4 }, function() return db().scale end, function(v) db().scale = v; ns.ApplyTanks() end, 66), x + 65, -286)
		put(cycle(p, "Alpha", { .4, .6, .8, 1 }, function() return db().alpha end, function(v) db().alpha = v; ns.ApplyTanks() end, 64), x + 134, -286)
	end
end

function build.Groups(p)
	header(p, "Invite by whispered keyword (empty = off)", 10, -8)
	local key = put(ns.Edit(p, 300, ns.SetKeyword), 10, -24)
	key:SetScript("OnShow", function(self) self:SetText(ns.db.keyword or "") end)
	put(ns.Button(p, "Set", 90, function() ns.SetKeyword(key:GetText()) end, "Whoever whispers you one of these words is invited."), 318, -24)
	header(p, "Autopromote to assistant", 10, -54)
	local name = put(ns.Edit(p, 300, ns.TogglePromote), 10, -70)
	put(ns.Button(p, "Add / remove", 90, function() ns.TogglePromote(name:GetText()) end, "Promoted whenever you lead the raid."), 318, -70)
	put(ns.Button(p, "List", 60, function()
		local names = {}
		for n in pairs(ns.db.promotes) do names[#names + 1] = n end
		ns.Print("Autopromote: " .. (#names > 0 and table.concat(names, " ") or "nobody"))
	end), 10, -95)
	header(p, "Raid", 10, -126)
	put(ns.Button(p, "Invite guild (level 60)", 160, function() ns.InviteGuild(60) end, "Announces it in guild chat and invites after 10 seconds."), 10, -142)
	put(ns.Button(p, "Disband raid", 110, ns.Disband, "Asks first, then removes everyone."), 178, -142)
	header(p, "Group setups", 10, -172)
	local id = put(ns.Edit(p, 300, ns.SaveSetup), 10, -188)
	put(ns.Button(p, "Save", 90, function() ns.SaveSetup(id:GetText()) end, "Remembers who is in which group."), 318, -188)
	for i = 1, 8 do
		local r = {}
		local x, y = 10 + ((i - 1) % 2) * 205, -214 - math.floor((i - 1) / 2) * 23
		r.load = put(ns.Button(p, "", 165, function() ns.RestoreSetup(r.id) end), x, y)
		ns.Tip(r.load, "Restore", "Moves everyone back to these groups. Not possible in combat.")
		r.drop = put(ns.Button(p, "x", 20, function() ns.DeleteSetup(r.id) end), x + 169, y)
		setupRows[i] = r
	end
end

function build.Settings(p)
	local function db() return ns.db end
	header(p, "General", 10, -8)
	local general = {
		{ "readySound", "Sound for ready checks" }, { "assistSound", "Sound when asked to assist" }, { "notifydeath", "Warn when a main tank dies" },
		{ "itemDisable", "Refuse item and reagent checks" }, { "bossblock", "Hide *** boss *** warnings" }, { "oldstyle", "Old CTRA raid warnings" },
		{ "toraid", "Raid warnings to raid chat too" }, { "useshorthands", "Shorthands (/rar, /rs ...)" }, { "tooltips", "Tooltips" },
	}
	for i, o in ipairs(general) do
		put(ns.Toggle(p, o[2], db, o[1], o[1] == "useshorthands" and ns.UpdateShorthands or nil,
			o[1] == "useshorthands" and "Switching them off takes a /reload." or nil), 10, -26 - (i - 1) * 18)
	end
	put(cycle(p, "Bars", ns.textures, function() return ns.db.bartexture end,
		function(v) ns.db.bartexture = v; ns.ApplyTanks(); ns.UpdateMonitors() end, 130, "Texture of all bars. Right-click goes back."), 10, -196)
	header(p, "Cooldown monitor", 220, -8)
	local function cd() return ns.db.cooldown end
	put(ns.Toggle(p, "Hidden", cd, "hidden", ns.UpdateMonitors), 220, -26)
	put(ns.Toggle(p, "Locked", cd, "locked", ns.UpdateMonitors), 220, -44)
	for i, text in ipairs(ns.cooldownKinds) do
		put(ns.Toggle(p, text, function() return ns.db.cooldown.kinds end, i, ns.UpdateMonitors), 220, -62 - (i - 1) * 18)
	end
	put(cycle(p, "Scale", { .7, .8, .9, 1, 1.1, 1.2, 1.4 }, function() return cd().scale end, function(v) cd().scale = v; ns.UpdateMonitors() end, 80), 220, -196)
	header(p, "Resurrection monitor", 220, -226)
	local function res() return ns.db.res end
	put(ns.Toggle(p, "Hidden", res, "hidden", ns.UpdateMonitors), 220, -244)
	put(ns.Toggle(p, "Locked", res, "locked", ns.UpdateMonitors), 220, -262)
end

function build.Help(p)
	local t = ns.Text(p, HELP)
	t:SetPoint("TOPLEFT", 10, -10)
	t:SetWidth(405)
	t:SetSpacing(2)
end

local function select_(name)
	for n, page in pairs(pages) do
		page:SetShown(n == name)
		tabs[n].label:SetTextColor(n == name and .5 or .8, n == name and .8 or .8, n == name and .5 or .8)
	end
end

function ns.ToggleWindow()
	if not win then
		win = ns.Panel("oRA2Window", 430, 430, "oRA2")
		table.insert(UISpecialFrames, "oRA2Window")
		for i, name in ipairs({ "Raid", "Tanks", "Frames", "Groups", "Settings", "Help" }) do
			tabs[name] = put(ns.Button(win, name, 66, function() select_(name) end), 8 + (i - 1) * 69, -28)
			local page = CreateFrame("Frame", nil, win)
			page:SetPoint("TOPLEFT", 0, -52)
			page:SetPoint("BOTTOMRIGHT")
			pages[name] = page
			build[name](page)
		end
		drawTanks(); drawSetups()
		select_("Raid")
	end
	win:SetShown(not win:IsShown())
end

ns.Listen("Ready", function()
	local b = CreateFrame("Button", "oRA2MinimapButton", Minimap)
	b:SetSize(24, 24)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:SetClampedToScreen(true)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\AddOns\\oRA2\\Textures\\core_enabled")
	icon:SetAllPoints()
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	local function place()
		local a = math.rad(ns.db.minimapAngle)
		b:ClearAllPoints()
		b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
	end
	b:SetScript("OnClick", function() ns.ToggleWindow() end)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local x, y = GetCursorPosition()
			local s, mx, my = Minimap:GetEffectiveScale(), Minimap:GetCenter()
			ns.db.minimapAngle = math.deg(math.atan2(y / s - my, x / s - mx))
			place()
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	ns.Tip(b, "oRA2", "Click: raid checks, main tanks and settings.", true)
	place()
end)
