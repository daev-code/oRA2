-- Answers to what leaders on 1.12 (or here) ask
local _, ns = ...

local REAGENT = { PRIEST = "Sacred Candle", MAGE = "Arcane Powder", DRUID = "Wild Thornroot", WARLOCK = "Soul Shard",
	SHAMAN = "Ankh", PALADIN = "Symbol of Divinity", ROGUE = "Flash Powder" }
ns.reagents = REAGENT

function ns.Durability()
	local cur, max, broken = 0, 0, 0
	for slot = 1, 18 do
		local c, m = GetInventoryItemDurability(slot)
		if c and m then
			if c == 0 then broken = broken + 1 end
			cur, max = cur + c, max + m
		end
	end
	return cur, max, broken
end

function ns.CountItem(name)
	local total = 0
	name = name:lower()
	for bag = 0, 5 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemName and info.itemName:lower():find(name, 1, true) then
				total = total + (info.stackCount or 1)
			end
		end
	end
	return total
end

function ns.Resists()
	local list = {}
	for school = 2, 6 do -- fire, nature, frost, shadow, arcane
		local _, value = UnitResistance("player", school)
		if ns.secret(value) or not value then return nil end
		list[#list + 1] = value
	end
	return list
end

ns.Check("DURC", function(_, author)
	local cur, max, broken = ns.Durability()
	ns.Send(("DUR %d %d %d %s"):format(cur, max, broken, author.name))
end, true)

ns.Check("RSTC", function(_, author)
	local list = ns.Resists()
	ns.Send(list and ("RST %d %d %d %d %d %s"):format(list[1], list[2], list[3], list[4], list[5], author.name)
		or "RST -1 " .. author.name)
end, true)

function ns.Latency()
	local _, _, home = GetNetStats()
	return home
end
ns.Check("LATC", function(_, author) ns.Send(("LAT %d %s"):format(ns.Latency(), author.name)) end, true)

ns.Check("ITMC", function(msg, author)
	local item = msg:match("^ITMC (.+)$")
	if not item then return end
	local count = ns.db.itemDisable and -1 or ns.CountItem(item)
	if count ~= 0 then ns.Send(("ITM %d %s %s"):format(count, item, author.name)) end
end, true)

ns.Check("REAC", function(_, author)
	local _, class = UnitClass("player")
	local count = ns.db.itemDisable and -1 or (REAGENT[class] and ns.CountItem(REAGENT[class]) or 0)
	if count ~= 0 then ns.Send(("REA %d %s"):format(count, author.name)) end
end, true)

-- /rs of players who use the old CTRA style
ns.Check("MS", function(msg, author)
	local text = msg:match("^MS (.+)$")
	if not text or (ns.db.bossblock and text:find("%*+ .+ %*+$")) then return end
	ns.Warn(author.name .. ": " .. text)
	PlaySound(SOUNDKIT.RAID_WARNING)
end, true)

-- ready check, vote and assist popup --------------------------------------------------------
local popup, left, right, bar
local function build()
	popup = ns.Panel("oRA2Popup", 330, 112, "")
	popup:SetPoint("CENTER", 0, 120)
	popup.info = ns.Text(popup, "")
	popup.info:SetPoint("TOP", 0, -30)
	popup.info:SetWidth(300)
	popup.info:SetJustifyH("CENTER")
	left = ns.Button(popup, "", 120)
	left:SetPoint("BOTTOMRIGHT", popup, "BOTTOM", -8, 22)
	right = ns.Button(popup, "", 120)
	right:SetPoint("BOTTOMLEFT", popup, "BOTTOM", 8, 22)
	bar = CreateFrame("StatusBar", nil, popup)
	bar:SetPoint("BOTTOMLEFT", 8, 8); bar:SetPoint("BOTTOMRIGHT", -8, 8)
	bar:SetHeight(6)
	bar:SetMinMaxValues(0, 30)
	bar:SetStatusBarColor(.4, .6, .4)
	bar:SetScript("OnUpdate", function()
		local rest = popup.ends - GetTime()
		if rest <= 0 then popup:Hide() else bar:SetValue(rest) end
	end)
end

local function ask(title, info, yes, no, func)
	if not popup then build() end
	popup.title:SetText(title)
	popup.info:SetText(info)
	left.label:SetText(yes); right.label:SetText(no)
	left:SetScript("OnClick", function() popup:Hide(); func(true) end)
	right:SetScript("OnClick", function() popup:Hide(); func(false) end)
	bar:SetStatusBarTexture(ns.Texture())
	popup.ends = GetTime() + 30
	popup:Show()
	if ns.db.readySound then PlaySound(SOUNDKIT.READY_CHECK) end
end

local function answer(msg)
	if not ns.Send(msg) then ns.Print("The answer could not be sent: the client blocks addon messages right now.") end
end

ns.Check("CHECKREADY", function(_, author)
	if author.name == ns.Me() then return end
	ask("Ready check", "|cffffffff" .. author.name .. "|r: are you ready?", "Ready", "Not ready",
		function(yes) answer(yes and "READY" or "NOTREADY") end)
end, true)

ns.Check("VOTE", function(msg, author)
	local question = msg:match("^VOTE (.+)$")
	if not question or author.name == ns.Me() then return end
	ask("Vote", "|cffffffff" .. author.name .. "|r: " .. question, "Yes", "No",
		function(yes) answer(yes and "VOTEYES" or "VOTENO") end)
end, true)

-- "Assist me": targeting needs a secure button, which can only be set up outside combat
local assist
ns.Listen("Ready", function()
	ns.OutOfCombat("assist", function()
		assist = CreateFrame("Button", "oRA2AssistButton", UIParent, "SecureActionButtonTemplate,BackdropTemplate")
		assist:Hide()
		assist:SetSize(260, 34)
		assist:SetPoint("CENTER", 0, 60)
		assist:SetFrameStrata("DIALOG")
		assist:RegisterForClicks("AnyUp", "AnyDown")
		assist:SetAttribute("type", "assist")
		ns.Skin(assist, .1, .13, .1, .95)
		assist.label = ns.Text(assist, "")
		assist.label:SetPoint("CENTER")
		assist:SetScript("PostClick", function() ns.OutOfCombat("assisthide", function() assist:Hide() end) end)
	end)
end)

ns.Check("ASSISTME", function(msg, author)
	if msg:match("^ASSISTME (.+)$") ~= ns.Me() then return end
	if ns.db.assistSound then PlaySound(SOUNDKIT.TELL_MESSAGE) end
	ns.Warn(author.name .. " wants you to assist them")
	if assist and not InCombatLockdown() then
		assist:SetAttribute("unit", author.unit)
		assist.label:SetText("Click to assist |cffffffff" .. author.name .. "|r")
		assist:Show()
		C_Timer.After(20, function() ns.OutOfCombat("assisthide", function() assist:Hide() end) end)
	end
end, true)
ns.Check("STOPASSIST", function(msg)
	if msg:match("^STOPASSIST (.+)$") == ns.Me() and assist then
		ns.OutOfCombat("assisthide", function() assist:Hide() end)
	end
end, true)
