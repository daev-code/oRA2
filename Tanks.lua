-- Main tank and player target frames. Clicks work in combat through secure unit buttons; what
-- needs a change of those buttons (other tanks, layout, moving) waits until combat ends.
local _, ns = ...

local SUFFIX = { "", "target", "targettarget" }
local KINDS = { "mt", "pt" }
local W, H = 120, 21
local sets = {}
local secret = ns.secret
local curve

-- MT binding names
for _, kind in ipairs({ "MT", "PT" }) do
	for i = 1, 10 do
		_G["BINDING_NAME_CLICK oRA2Assist" .. kind .. i .. ":LeftButton"] = "Assist " .. kind .. i
		_G["BINDING_NAME_CLICK oRA2Target" .. kind .. i .. ":LeftButton"] = "Target " .. kind .. i
		_G["BINDING_NAME_ORA2_SET" .. kind .. i] = "Set " .. kind .. i
		_G["BINDING_NAME_ORA2_ASSIGN" .. i] = "Assign target to MT" .. i
	end
end
BINDING_NAME_ORA2_ASSIGNFREE = "Assign target to free MT"
BINDING_NAME_ORA2_TOGGLE = "Open or close oRA2"

local function people(kind) return kind == "mt" and ns.db.tanks or ns.db.players end

local function unitOf(kind, i)
	if ns.preview then return i <= 3 and "player" or nil end
	local member = ns.roster[people(kind)[i] or ""]
	return member and member.unit
end

local function savePosition(set)
	set.frame:StopMovingOrSizing()
	ns.SavePosition(set.frame, ns.db[set.kind])
end

local function makeButton(set, i, column)
	local b = CreateFrame("Button", "oRA2" .. set.kind:upper() .. "Frame" .. i .. "_" .. column, set.frame, "SecureUnitButtonTemplate,BackdropTemplate")
	b:Hide()
	b:SetSize(W, H)
	b:RegisterForClicks("AnyUp")
	b:SetAttribute("type", "target") -- every mouse button targets, as in oRA2
	b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
	ClickCastFrames = ClickCastFrames or {}
	ClickCastFrames[b] = true
	b.glow = b:CreateTexture(nil, "BACKGROUND", nil, 1)
	b.glow:SetAllPoints()
	b.glow:SetColorTexture(.7, .58, .1, 1)
	b.glow:SetAlpha(0)
	b.bar = CreateFrame("StatusBar", nil, b)
	b.bar:SetPoint("LEFT", 4, 0)
	b.bar:SetSize(W - 8, 16)
	b.back = b.bar:CreateTexture(nil, "BACKGROUND")
	b.back:SetAllPoints()
	b.back:SetVertexColor(.3, .3, .3, .6)
	b.icon = b.bar:CreateTexture(nil, "OVERLAY")
	b.icon:SetSize(14, 14)
	b.icon:SetPoint("LEFT", 1, 0)
	b.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	b.name = ns.Text(b.bar, "")
	b.name:SetPoint("LEFT", 18, 0)
	b.name:SetSize(62, 14)
	b.name:SetWordWrap(false)
	b.health = ns.Text(b.bar, "")
	b.health:SetPoint("RIGHT", -1, 0)
	b.number = ns.Text(b.bar, i .. ".")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function() if IsAltKeyDown() and not InCombatLockdown() then set.frame:StartMoving() end end)
	b:SetScript("OnDragStop", function() if not InCombatLockdown() then savePosition(set) end end)
	b:SetScript("OnEnter", function(self)
		if not ns.db[set.kind].tooltips or not self.unit then return end
		GameTooltip_SetDefaultAnchor(GameTooltip, self)
		GameTooltip:SetUnit(self.unit)
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function color(unit, db)
	if db.classcolor then
		if UnitIsEnemy(unit, "player") then return .6, .16, .1 end
		local _, class = UnitClass(unit)
		local c = not secret(class) and class and C_ClassColor.GetClassColor(class)
		if c then return c.r, c.g, c.b end
		return .4, .6, .4
	end
	-- The colour may be a secret value: it may only be handed on
	local c = UnitHealthPercent(unit, true, curve)
	if c then return c:GetRGB() end
	return .4, .6, .4
end

local function sameName(a, b)
	local x, y = UnitName(a), UnitName(b)
	if secret(x) or secret(y) then return nil end
	return x == y
end

local function update(b, db, column)
	local unit = b.unit
	if not unit or not b:IsShown() then return end
	b.name:SetText((UnitName(unit)))
	b.bar:SetMinMaxValues(0, UnitHealthMax(unit) or 1)
	b.bar:SetValue((db.inverse and UnitHealthMissing(unit) or UnitHealth(unit)) or 0)
	b.bar:SetStatusBarColor(color(unit, db))
	if db.deficit then
		b.health:SetText(UnitHealthMissing(unit))
	else
		b.health:SetFormattedText("%.0f%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100) or 0)
	end
	local index = db.raidicon and GetRaidTargetIndex(unit) or nil
	if type(index) == "nil" then b.icon:Hide() else SetRaidTargetIconTexture(b.icon, index); b.icon:Show() end
	-- white: no target; orange: has one; green: that one attacks the tank; red: it attacks someone else
	local r, g, bl = 1, 1, 1
	if column == 1 and db.coloraggro then
		if UnitExists(unit .. "target") then
			r, g, bl = .95, .6, .3
			if UnitExists(unit .. "targettarget") then
				local same = sameName(unit, unit .. "targettarget")
				if same then r, g, bl = .5, .9, .5 elseif same == false then r, g, bl = .9, .3, .25 end
			end
		end
	elseif UnitIsEnemy(unit, "player") then r, g, bl = .95, .5, .4 end
	b.name:SetTextColor(r, g, bl)
	local mine = UnitIsUnit(unit, "target")
	if db.highlight and type(mine) ~= "nil" then b.glow:SetAlphaFromBoolean(mine, 1, 0) else b.glow:SetAlpha(0) end
end

local dead = {}
local function deaths()
	for _, name in pairs(ns.db.tanks) do
		local m = ns.roster[name]
		local now = m and UnitIsDeadOrGhost(m.unit) or false
		if now and dead[name] == false and ns.db.notifydeath then ns.Warn("Tank " .. name .. " has died!") end
		dead[name] = now
	end
end

-- Runs outside combat only
local function apply(set)
	local db, kind = ns.db[set.kind], set.kind
	set.frame:SetScale(db.scale)
	set.frame:SetAlpha(db.alpha)
	ns.RestorePosition(set.frame, db, -180, kind == "mt" and 120 or -120)
	set.handle:SetShown(ns.preview and true or false)
	local texture = ns.Texture()
	for i = 1, 10 do
		local unit = i <= db.count and unitOf(kind, i) or nil
		local place = 0
		set.assist[i]:SetAttribute("unit", unit)
		set.target[i]:SetAttribute("unit", unit)
		for column = 1, 3 do
			local b = set.rows[i][column]
			local on = unit and db["show" .. column]
			if on then
				local side, up = db.reverse and -1 or 1, db.growup and 1 or -1
				b:ClearAllPoints()
				if db.horizontal then
					b:SetPoint("TOPLEFT", set.frame, "TOPLEFT", 136 * (i - 1) * side, H * place * up)
				else
					b:SetPoint("TOPLEFT", set.frame, "TOPLEFT", W * place * side, H * (i - 1) * up)
				end
				b:SetBackdropColor(0, 0, 0, db.backdrop and .5 or 0)
				b.bar:SetStatusBarTexture(texture)
				b.back:SetTexture(texture)
				b.number:ClearAllPoints()
				if db.reverse then b.number:SetPoint("LEFT", b, "RIGHT", 2, 0) else b.number:SetPoint("RIGHT", b, "LEFT", -2, 0) end
				b.number:SetShown(db.numbers and place == 0)
				b.unit = unit .. SUFFIX[column]
				b:SetAttribute("unit", b.unit)
				RegisterUnitWatch(b)
				place = place + 1
			else
				UnregisterUnitWatch(b)
				b.unit = nil
				b:SetAttribute("unit", nil)
				b:Hide()
			end
		end
	end
end

function ns.ApplyTanks()
	for _, kind in ipairs(KINDS) do
		local set = sets[kind]
		if set then ns.OutOfCombat("tanks" .. kind, function() apply(set) end) end
	end
end

local function secureKey(name, action)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", action)
	return b
end

local function build(kind)
	local set = { kind = kind, rows = {}, assist = {}, target = {} }
	local f = CreateFrame("Frame", "oRA2" .. kind:upper() .. "Frames", UIParent)
	set.frame = f
	f:SetSize(W, H)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	for i = 1, 10 do
		set.rows[i] = {}
		for column = 1, 3 do set.rows[i][column] = makeButton(set, i, column) end
		set.assist[i] = secureKey("oRA2Assist" .. kind:upper() .. i, "assist")
		set.target[i] = secureKey("oRA2Target" .. kind:upper() .. i, "target")
	end
	local h = CreateFrame("Frame", nil, f, "BackdropTemplate")
	set.handle = h
	h:Hide()
	h:SetSize(W, 16)
	h:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 2)
	ns.Skin(h, .15, .2, .15, .9)
	ns.Text(h, kind == "mt" and "Main tanks: drag" or "Player targets: drag"):SetPoint("CENTER")
	h:EnableMouse(true)
	h:RegisterForDrag("LeftButton")
	h:SetScript("OnDragStart", function() if not InCombatLockdown() then f:StartMoving() end end)
	h:SetScript("OnDragStop", function() if not InCombatLockdown() then savePosition(set) end end)
	local wait = 0
	f:SetScript("OnUpdate", function(_, elapsed)
		wait = wait + elapsed
		if wait < .2 then return end
		wait = 0
		if not IsInRaid() and not ns.preview then return end
		for i = 1, 10 do for column = 1, 3 do update(set.rows[i][column], ns.db[kind], column) end end
		if kind == "mt" then deaths() end
	end)
	sets[kind] = set
end

ns.Listen("Ready", function()
	curve = C_CurveUtil.CreateColorCurve()
	curve:AddPoint(0, CreateColor(.65, .2, .15))
	curve:AddPoint(.5, CreateColor(.7, .6, .2))
	curve:AddPoint(1, CreateColor(.3, .6, .3))
	ns.OutOfCombat("buildtanks", function()
		for _, kind in ipairs(KINDS) do build(kind) end
		ns.ApplyTanks()
	end)
end)
ns.Listen("Tanks", ns.ApplyTanks)

-- Only a change of someone's raid number matters
local last
ns.Listen("Roster", function()
	local parts = {}
	for _, kind in ipairs(KINDS) do for i = 1, 10 do parts[#parts + 1] = unitOf(kind, i) or "-" end end
	local now = table.concat(parts, " ")
	if now ~= last then last = now; ns.ApplyTanks() end
end)

function ns.Preview(on)
	ns.preview = on
	ns.ApplyTanks()
end

-- Your own list of players to watch; nothing is sent
function ns.ClickPlayer(i)
	local name = ns.Short((UnitName("target")))
	if UnitExists("target") and not ns.roster[name or ""] then ns.Print("Target a raid member first."); return end
	ns.db.players[i] = UnitExists("target") and name or nil
	ns.Fire("Tanks")
end
