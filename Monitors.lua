-- Cooldown and resurrection monitor, and the messages about our own casts
local _, ns = ...

local KIND = { "Rebirth", "Reincarnation", "Soulstone", "Divine Intervention", "Innervate", "Shield Wall", "Mass taunt" }
ns.cooldownKinds = KIND
local SECONDS = { [5] = true, [7] = true } -- sent in seconds, the others in minutes
local COLOR = { { .8, .4, .1 }, { .2, .4, .7 }, { .45, .4, .65 }, { .7, .45, .55 }, { .3, .6, .7 }, { .6, .45, .3 }, { .65, .25, .2 } }

local monitor, bars
local function layout()
	if not monitor then return end
	local db, now, list = ns.db.cooldown, time(), {}
	for key, cd in pairs(db.running) do
		if cd.ends <= now then db.running[key] = nil
		elseif db.kinds[cd.kind] and ns.roster[cd.name] then list[#list + 1] = cd end
	end
	table.sort(list, function(a, b) return a.ends < b.ends end)
	for i, bar in ipairs(bars) do
		local cd = list[i]
		bar:SetShown(cd ~= nil)
		if cd then
			local rest = cd.ends - now
			bar:SetStatusBarTexture(ns.Texture())
			bar:SetStatusBarColor(unpack(COLOR[cd.kind]))
			bar:SetMinMaxValues(0, cd.length)
			bar:SetValue(rest)
			bar.name:SetText(cd.name .. " - " .. KIND[cd.kind])
			bar.time:SetText(rest >= 60 and ("%d:%02d"):format(rest / 60, rest % 60) or rest)
		end
	end
	monitor:SetShown(not db.hidden and (IsInRaid() or ns.preview) and true or false)
	monitor.title:SetShown(not db.locked)
	monitor:EnableMouse(not db.locked)
end
ns.UpdateCooldowns = layout

local res
local ressers = {}
local function drawRes()
	if not res then return end
	local lines = {}
	for who, target in pairs(ressers) do
		if ns.roster[who] then lines[#lines + 1] = who .. " > " .. target else ressers[who] = nil end
	end
	table.sort(lines)
	res.text:SetText(table.concat(lines, "\n"))
	res:SetShown(not ns.db.res.hidden and (IsInRaid() or ns.preview) and true or false)
	res.title:SetShown(not ns.db.res.locked)
	res:EnableMouse(not ns.db.res.locked)
end
function ns.UpdateMonitors() if monitor then monitor:SetScale(ns.db.cooldown.scale) end; layout(); drawRes() end

local function movable(name, title, db, y)
	local f = CreateFrame("Frame", name, UIParent)
	f:SetSize(175, 20)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); ns.SavePosition(self, db) end)
	f.title = ns.Text(f, title, "GameFontNormalSmall")
	f.title:SetPoint("TOP", 0, -4)
	ns.RestorePosition(f, db, 0, y)
	return f
end

ns.Listen("Ready", function()
	monitor = movable("oRA2CooldownFrame", "Cooldown monitor", ns.db.cooldown, 100)
	bars = {}
	for i = 1, 12 do
		local bar = CreateFrame("StatusBar", nil, monitor)
		bar:SetSize(170, 14)
		bar:SetPoint("TOP", 0, -20 - (i - 1) * 15)
		bar.name = ns.Text(bar, ""); bar.name:SetPoint("LEFT", 3, 0)
		bar.time = ns.Text(bar, ""); bar.time:SetPoint("RIGHT", -3, 0)
		bars[i] = bar
	end
	res = movable("oRA2ResurrectionFrame", "Resurrections", ns.db.res, 0)
	res.text = ns.Text(res, ""); res.text:SetPoint("TOP", 0, -20)
	ns.UpdateMonitors()
	C_Timer.NewTicker(1, function() if monitor:IsShown() then layout() end end)
end)
ns.Listen("Roster", ns.UpdateMonitors)
ns.Listen("Left", function() wipe(ressers); ns.UpdateMonitors() end)

local function startCooldown(name, kind, seconds)
	ns.db.cooldown.running[name .. kind] = { name = name, kind = kind, length = seconds, ends = time() + math.floor(seconds + .5) }
	layout()
end
ns.Check("CD", function(msg, author)
	local kind, length = msg:match("^CD (%d+) ([%d%.]+)")
	kind, length = tonumber(kind), tonumber(length)
	if not kind or not length or not KIND[kind] then return end
	startCooldown(author.name, kind, SECONDS[kind] and length or length * 60)
end)
ns.Check("RES", function(msg, author)
	ressers[author.name] = msg:match("^RES (.+)$")
	drawRes()
end)
ns.Check("RESNO", function(_, author) ressers[author.name] = nil; drawRes() end)

-- our own cooldowns -------------------------------------------------------------------------------
local OWN = { -- spell id (any rank, compared by name) -> kind, seconds
	[20484] = { 1, 1800 }, [20608] = { 2, 3600 }, [20707] = { 3, 1800 }, [19752] = { 4, 3600 }, [29166] = { 5, 360 },
	[871] = { 6, 1800 }, [1161] = { 7, 600 }, [5209] = { 7, 600 },
}
local RES = { 20484, 2006, 7328, 2008 }
local own, resNames, unsent = {}, {}, {}
ns.Listen("Ready", function()
	for id, data in pairs(OWN) do
		local name = C_Spell.GetSpellName(id)
		if name then own[name] = data end
	end
	for _, id in ipairs(RES) do
		local name = C_Spell.GetSpellName(id)
		if name then resNames[name] = true end
	end
end)

-- During a boss fight nothing can be sent; the rest of the cooldown is sent afterwards
local function sendCooldowns()
	for kind, ends in pairs(unsent) do
		local rest = ends - time()
		if rest <= 0 or not IsInRaid() then unsent[kind] = nil
		elseif ns.Send(("CD %d %d"):format(kind, SECONDS[kind] and rest or math.ceil(rest / 60)), kind == 4) then unsent[kind] = nil end
	end
end
ns.Event("ENCOUNTER_END", function() C_Timer.After(3, sendCooldowns) end)
ns.Event("PLAYER_REGEN_ENABLED", function() C_Timer.After(3, sendCooldowns) end)

local function spellName(id)
	if ns.secret(id) or not id then return nil end
	return C_Spell.GetSpellName(id)
end

local target, casting
ns.Event("UNIT_SPELLCAST_SENT", function(unit, name)
	if unit ~= "player" then return end
	target = not ns.secret(name) and name ~= "" and ns.Short(name) or nil
end)
ns.Event("UNIT_SPELLCAST_START", function(unit, _, id)
	if unit ~= "player" or not resNames[spellName(id) or ""] or not target then return end
	casting = true
	ns.Send("RES " .. target)
end)
local function stopped(unit)
	if unit == "player" and casting then casting = nil; ns.Send("RESNO") end
end
ns.Event("UNIT_SPELLCAST_STOP", stopped)
ns.Event("UNIT_SPELLCAST_FAILED", stopped)
ns.Event("UNIT_SPELLCAST_INTERRUPTED", stopped)
ns.Event("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id)
	if unit ~= "player" or not IsInRaid() then return end
	local data = own[spellName(id) or ""]
	if not data then return end
	unsent[data[1]] = time() + data[2]
	startCooldown(ns.Me(), data[1], data[2])
	sendCooldowns()
end)

-- The messages about our own death: a soulstone is ready, a resurrection is offered, alive again
local offered
ns.Event("PLAYER_DEAD", function()
	local options = C_DeathInfo.GetSelfResurrectOptions()
	if options and #options > 0 then ns.Send("CANRES") end
end)
ns.Event("RESURRECT_REQUEST", function() offered = true; ns.Send("RESSED") end)
local function alive() if offered then offered = nil; ns.Send("NORESSED") end end
ns.Event("PLAYER_ALIVE", alive)
ns.Event("PLAYER_UNGHOST", alive)
