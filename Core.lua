-- oRA2 for Forever: settings, roster and the CTRA/oRA message channel.
-- 1.12 raiders read these messages with fixed patterns, so the formats here must not change.
local ADDON, ns = ...
oRA2 = ns

local CTRA_VERSION, ORA_VERSION = "1.541", 20002
local RESULT = Enum.SendAddonMessageResult
local secret = issecretvalue
ns.secret = secret

local tankDefaults = {
	show1 = true, show2 = true, show3 = true, count = 10, scale = 1, alpha = 1,
	raidicon = true, growup = false, inverse = false, deficit = false, classcolor = true, coloraggro = true,
	backdrop = true, highlight = true, reverse = false, numbers = true, tooltips = true, horizontal = false,
}
local defaults = {
	bartexture = "BantoBar", useshorthands = true, tooltips = true, minimapAngle = 200,
	readySound = true, assistSound = true, bossblock = true, oldstyle = false, toraid = false,
	itemDisable = false, notifydeath = false,
	mt = tankDefaults, pt = tankDefaults, tanks = {}, players = {},
	cooldown = { hidden = false, locked = false, scale = 1, running = {},
		kinds = { true, true, true, true, true, true, true } },
	res = { hidden = true, locked = false },
	promotes = {}, setups = {},
}

ns.textures = { "BantoBar", "Charcoal", "glaze", "litestep", "Otravi", "Perl", "Smooth", "Smudge", "Striped" }

local function fill(t, d)
	for k, v in pairs(d) do
		if type(v) == "table" then
			if type(t[k]) ~= "table" then t[k] = {} end
			fill(t[k], v)
		elseif t[k] == nil then t[k] = v end
	end
end

function ns.Print(text, ...)
	if select("#", ...) > 0 then text = text:format(...) end
	DEFAULT_CHAT_FRAME:AddMessage("|cff7fbf7foRA2:|r " .. text)
end

function ns.Texture() return "Interface\\AddOns\\oRA2\\Textures\\" .. ns.db.bartexture:lower() end

-- internal events ---------------------------------------------------------------------------
local listeners = {}
function ns.Listen(name, func)
	listeners[name] = listeners[name] or {}
	table.insert(listeners[name], func)
end
function ns.Fire(name, ...)
	for _, func in ipairs(listeners[name] or {}) do func(...) end
end

local frame = CreateFrame("Frame")
local events = {}
function ns.Event(event, func)
	if not events[event] then events[event] = {}; frame:RegisterEvent(event) end
	table.insert(events[event], func)
end
frame:SetScript("OnEvent", function(_, event, ...)
	for _, func in ipairs(events[event]) do func(...) end
end)

-- Work on secure frames waits for the end of combat
local waiting = {}
function ns.OutOfCombat(key, func)
	if InCombatLockdown() then waiting[key] = func else func() end
end
ns.Event("PLAYER_REGEN_ENABLED", function()
	local todo = waiting
	waiting = {}
	for _, func in pairs(todo) do func() end
end)

-- roster ------------------------------------------------------------------------------------
-- 1.12 knows only the first name; Forever may add a surname or a realm.
function ns.Short(name)
	if secret(name) or not name then return nil end
	return (name:match("^[^%-%s]+"))
end

ns.roster = {}
function ns.UpdateRoster()
	local roster = {}
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local name, rank, group, level, _, class, zone, online = GetRaidRosterInfo(i)
			local short = ns.Short(name)
			if short then
				roster[short] = { name = short, fullName = name, index = i, unit = "raid" .. i, rank = rank or 0,
					group = group, level = level, class = class, zone = zone, online = online }
			end
		end
	end
	ns.roster = roster
	return roster
end

function ns.Me() return ns.Short((UnitName("player"))) end

function ns.IsPromoted(quiet)
	local me = ns.roster[ns.Me()]
	if me and me.rank > 0 then return true end
	if not quiet then ns.Print("You have to be raid leader or assistant to do that.") end
	return false
end
function ns.IsLeader()
	local me = ns.roster[ns.Me()]
	return me ~= nil and me.rank == 2
end

-- sending -----------------------------------------------------------------------------------
local queue, timer = {}, false

function ns.Locked() return C_ChatInfo.InChatMessagingLockdown() end

local function flush()
	while queue[1] do
		if not IsInRaid() or ns.Locked() then wipe(queue); return end
		local result = C_ChatInfo.SendAddonMessage(queue[1][1], queue[1][2], "RAID")
		if result == RESULT.AddonMessageThrottle or result == RESULT.ChannelThrottle then
			if not timer then
				timer = true
				C_Timer.After(1.1, function() timer = false; flush() end)
			end
			return
		end
		table.remove(queue, 1)
	end
end

-- Returns false when nothing can be sent now (no raid, or the client's lock during a boss fight)
function ns.Send(msg, ora)
	if not IsInRaid() or ns.Locked() then return false end
	msg = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|H.-|h", ""):gsub("|[hr]", ""):gsub("[|#\n]", "")
	table.insert(queue, { ora and "oRA" or "CTRA", msg:sub(1, 240) })
	flush()
	return true
end

function ns.Chat(text, channel, target)
	if ns.Locked() then return end
	C_ChatInfo.SendChatMessage(text, channel, nil, target)
end

-- receiving ---------------------------------------------------------------------------------
local checks = {}
-- func(message, author's roster entry); rank: only leader and assistants may send it
function ns.Check(command, func, rank) checks[command] = { func = func, rank = rank } end

local function clean(msg)
	msg = msg:gsub("%$", "s"):gsub("\194\167", "S")
	return (msg:gsub(" %.%.%.hic!$", ""))
end

function ns.Receive(prefix, text, channel, sender)
	if not ns.db or secret(prefix) or (prefix ~= "CTRA" and prefix ~= "oRA") then return end
	if secret(text) or secret(channel) or secret(sender) or channel ~= "RAID" then return end
	local author = ns.roster[ns.Short(sender) or ""]
	if not author then author = ns.UpdateRoster()[ns.Short(sender) or ""] end
	if not author then return end
	for part in text:gmatch("[^#]+") do
		local check = checks[part:match("^%S+") or ""]
		if check and (not check.rank or author.rank > 0) then check.func(clean(part), author) end
	end
end
ns.Event("CHAT_MSG_ADDON", ns.Receive)

-- versions and status -----------------------------------------------------------------------
ns.versions, ns.away = {}, {}
ns.Check("V", function(msg, author)
	ns.versions[author.name] = ns.versions[author.name] or {}
	ns.versions[author.name].ctra = msg:match("^V (.+)")
end)
ns.Check("oRAV", function(msg, author)
	ns.versions[author.name] = ns.versions[author.name] or {}
	ns.versions[author.name].ora = msg:match("^oRAV (.+)")
end)
for command, value in pairs({ AFK = "AFK", DND = "DND", UNAFK = false, UNDND = false }) do
	ns.Check(command, function(_, author) ns.away[author.name] = value or nil end)
end

local function sendVersion()
	ns.Send("V " .. CTRA_VERSION)
	ns.Send("oRAV " .. ORA_VERSION, true)
end
ns.Check("SR", function()
	sendVersion()
	if ns.IsLeader() then ns.BroadcastTanks() end
end)

local afk, dnd = false, false
ns.Event("PLAYER_FLAGS_CHANGED", function(unit)
	if unit ~= "player" or ns.Locked() then return end
	local a, d = UnitIsAFK("player"), UnitIsDND("player")
	if secret(a) or secret(d) then return end
	if a ~= afk then afk = a; ns.Send(a and "AFK" or "UNAFK") end
	if d ~= dnd then dnd = d; ns.Send(d and "DND" or "UNDND") end
end)

-- joining and leaving -----------------------------------------------------------------------
local inRaid = false
local function checkRaid()
	ns.UpdateRoster()
	local now = IsInRaid()
	if now ~= inRaid then
		inRaid = now
		if now then
			sendVersion()
			ns.Fire("Joined")
		else
			wipe(ns.db.tanks); wipe(ns.versions); wipe(ns.away)
			ns.Fire("Left")
			ns.Fire("Tanks")
		end
	end
	ns.Fire("Roster")
end

-- shorthands of CT_RaidAssist
local shorthands = {}
function ns.Shorthand(command, func) shorthands[command] = func end
function ns.UpdateShorthands()
	for command, func in pairs(shorthands) do
		local key = "ORA2_" .. command:upper()
		_G["SLASH_" .. key .. "1"] = ns.db.useshorthands and "/" .. command or nil
		SlashCmdList[key] = ns.db.useshorthands and func or nil
	end
end

ns.Event("PLAYER_LOGIN", function()
	oRA2DB = type(oRA2DB) == "table" and oRA2DB or {}
	fill(oRA2DB, defaults)
	ns.db = oRA2DB
	C_ChatInfo.RegisterAddonMessagePrefix("CTRA")
	C_ChatInfo.RegisterAddonMessagePrefix("oRA")
	ns.UpdateShorthands()
	SLASH_ORA2TOGGLE1, SLASH_ORA2TOGGLE2 = "/ora", "/ora2"
	SlashCmdList.ORA2TOGGLE = function() ns.ToggleWindow() end
	ns.Event("GROUP_ROSTER_UPDATE", checkRaid)
	ns.Fire("Ready")
	checkRaid()
	-- The tank list survives a /reload; it goes if the raid was left while logged out
	C_Timer.After(8, function()
		if not IsInRaid() and next(ns.db.tanks) then wipe(ns.db.tanks); ns.Fire("Tanks") end
	end)
end)
