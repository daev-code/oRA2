-- What a raid leader or assistant does: checks, votes, tanks, invites, groups
local _, ns = ...

-- result window: one sortable table for every check ------------------------------------------
local win, rows = nil, {}
local ROWS = 20
local report -- { title, columns = { {name, width}, ... }, data = { {..}, ... }, refresh, sort, up, offset }

local function draw()
	if not win or not report then return end
	win.title:SetText(report.title)
	local sort, up = report.sort, report.up
	table.sort(report.data, function(a, b)
		local x, y = a[sort], b[sort]
		if x == y then return a[1] < b[1] end
		if type(x) ~= type(y) then return type(x) == "number" end
		if up then return x < y end
		return x > y
	end)
	report.offset = math.max(0, math.min(report.offset, #report.data - ROWS))
	local x = 12
	for c = 1, 7 do
		local col, head = report.columns[c], win.heads[c]
		head:SetShown(col ~= nil)
		if col then
			head:ClearAllPoints()
			head:SetPoint("TOPLEFT", x, -30)
			head:SetWidth(col[2] - 4)
			head.label:SetText(col[1])
		end
		for r = 1, ROWS do
			local cell, line = rows[r][c], report.data[r + report.offset]
			cell:SetShown(col ~= nil and line ~= nil)
			if col and line then
				cell:ClearAllPoints()
				cell:SetPoint("TOPLEFT", x, -52 - (r - 1) * 15)
				cell:SetWidth(col[2] - 4)
				cell:SetText(line[c] == -1 and "off" or line[c] or "-")
			end
		end
		if col then x = x + col[2] end
	end
	win:SetWidth(math.max(x + 8, 260))
end

local function build()
	win = ns.Panel("oRA2ResultFrame", 360, 400, "")
	win.heads = {}
	for c = 1, 7 do
		win.heads[c] = ns.Button(win, "", 60, function()
			if report.sort == c then report.up = not report.up else report.sort, report.up = c, c == 1 end
			draw()
		end)
	end
	for r = 1, ROWS do
		rows[r] = {}
		for c = 1, 7 do rows[r][c] = ns.Text(win, ""); rows[r][c]:SetWordWrap(false) end
	end
	win:EnableMouseWheel(true)
	win:SetScript("OnMouseWheel", function(_, delta) report.offset = report.offset - delta * 3; draw() end)
	ns.Button(win, "Refresh", 100, function() report.refresh() end):SetPoint("BOTTOMLEFT", 12, 10)
end

local function show(new)
	if not win then build() end
	new.sort, new.up, new.offset = new.sort or 1, new.up ~= false, 0
	report = new
	draw()
	win:Show()
	return new
end
function ns.Report() return report end

local function row(r, name)
	for _, line in ipairs(r.data) do if line[1] == name then return line end end
	local line = { name }
	table.insert(r.data, line)
	return line
end

-- Starts a check: everyone in the raid is listed, answers fill the line in
local current = {}
local function start(kind, title, columns, request, refresh, own)
	if not ns.IsPromoted() then return end
	ns.UpdateRoster()
	if not ns.Send(request) then ns.Print("The check could not be sent: the client blocks addon messages right now."); return end
	local r = { title = title, columns = columns, data = {}, refresh = refresh }
	for name in pairs(ns.roster) do row(r, name) end
	current[kind] = r
	if own then own(row(r, ns.Me())) end
	return show(r)
end
local function result(kind, author, ...)
	local r = current[kind]
	if not r then return end
	local line = row(r, author.name)
	for i = 1, select("#", ...) do line[i + 1] = (select(i, ...)) end
	if r == report then draw() end
end
local function mine(target) return ns.Short(target) == ns.Me() end

local function percent(cur, max) return max > 0 and math.floor(cur / max * 100 + .5) or 100 end
function ns.CheckDurability()
	start("DUR", "Durability", { { "Name", 120 }, { "%", 50 }, { "Broken", 60 } }, "DURC", ns.CheckDurability, function(line)
		local cur, max, broken = ns.Durability()
		line[2], line[3] = percent(cur, max), broken
	end)
end
ns.Check("DUR", function(msg, author)
	local cur, max, broken, to = msg:match("^DUR (%d+) (%d+) (%d+) (%S+)$")
	if to and mine(to) then result("DUR", author, percent(tonumber(cur), tonumber(max)), tonumber(broken)) end
end)

function ns.CheckResists()
	start("RST", "Resistances", { { "Name", 120 }, { "Fire", 55 }, { "Nature", 55 }, { "Frost", 55 }, { "Shadow", 60 }, { "Arcane", 60 } },
		"RSTC", ns.CheckResists, function(line)
			for i, value in ipairs(ns.Resists() or {}) do line[i + 1] = value end
		end)
end
ns.Check("RST", function(msg, author)
	local off = msg:match("^RST %-1 (%S+)$")
	if off then
		if mine(off) then result("RST", author, -1, -1, -1, -1, -1) end
		return
	end
	local a, b, c, d, e, to = msg:match("^RST (%d+) (%d+) (%d+) (%d+) (%d+) (%S+)$")
	if to and mine(to) then result("RST", author, tonumber(a), tonumber(b), tonumber(c), tonumber(d), tonumber(e)) end
end)

function ns.CheckLatency()
	start("LAT", "Latency", { { "Name", 120 }, { "ms", 70 } }, "LATC", ns.CheckLatency, function(line) line[2] = ns.Latency() end)
end
ns.Check("LAT", function(msg, author)
	local value, to = msg:match("^LAT (%-?%d+) (%S+)$")
	if to and mine(to) then result("LAT", author, tonumber(value)) end
end)

function ns.CheckItem(item)
	item = item and (item:match("%[(.+)%]") or item) or ""
	if item == "" then ns.Print("Type the name of an item first."); return end
	local r = start("ITM", "Item: " .. item, { { "Name", 120 }, { "Item", 170 }, { "Count", 50 } }, "ITMC " .. item,
		function() ns.CheckItem(item) end, function(line) line[3] = ns.CountItem(item) end)
	if not r then return end
	-- Players without the item do not answer, so everyone starts at 0
	for _, line in ipairs(r.data) do line[2], line[3] = item, line[3] or 0 end
	draw()
end
ns.Check("ITM", function(msg, author)
	local count, item, to = msg:match("^ITM (%-?%d+) (.+) (%S+)$")
	if to and mine(to) then result("ITM", author, item, tonumber(count)) end
end)

function ns.CheckReagents()
	local r = start("REA", "Reagents", { { "Name", 120 }, { "Reagent", 150 }, { "Count", 50 } }, "REAC", ns.CheckReagents)
	if not r then return end
	for _, line in ipairs(r.data) do
		local class = ns.roster[line[1]] and ns.roster[line[1]].class
		local item = not ns.secret(class) and ns.reagents[class or ""]
		line[2], line[3] = item or "-", 0
		if item and line[1] == ns.Me() then line[3] = ns.CountItem(item) end
	end
	draw()
end
ns.Check("REA", function(msg, author)
	local count, to = msg:match("^REA (%-?%d+) (%S+)$")
	if to and mine(to) then result("REA", author, ns.reagents[author.class or ""] or "-", tonumber(count)) end
end)

-- zone and version need no request to be answered
function ns.CheckZone()
	ns.UpdateRoster()
	local here = GetRealZoneText()
	local r = { title = "Not in " .. here, columns = { { "Name", 120 }, { "Zone", 170 } }, data = {}, refresh = ns.CheckZone }
	for name, m in pairs(ns.roster) do
		if name ~= ns.Me() and m.zone ~= here then table.insert(r.data, { name, m.online and m.zone or "Offline" }) end
	end
	show(r)
end
function ns.CheckVersion()
	ns.UpdateRoster()
	local r = { title = "Versions", columns = { { "Name", 120 }, { "CTRA", 80 }, { "oRA2", 80 } }, data = {}, refresh = ns.CheckVersion }
	for name in pairs(ns.roster) do
		local v = ns.versions[name] or {}
		table.insert(r.data, { name, v.ctra or "n/a", v.ora or "n/a" })
	end
	show(r)
end

-- ready check and vote -------------------------------------------------------------------------
local ready -- { kind, replies = { name = true/false/"none" }, question }
local readyWin
local function drawReady()
	if not readyWin then
		readyWin = ns.Panel("oRA2ReadyFrame", 330, 350, "")
		readyWin.cells = {}
		for i = 1, 40 do
			local t = ns.Text(readyWin, "")
			t:SetPoint("TOPLEFT", i > 20 and 175 or 15, -30 - ((i - 1) % 20) * 15)
			readyWin.cells[i] = t
		end
	end
	readyWin.title:SetText(ready.kind == "ready" and "Ready check" or "Vote: " .. ready.question)
	local names = {}
	for name in pairs(ready.replies) do names[#names + 1] = name end
	table.sort(names)
	for i, cell in ipairs(readyWin.cells) do
		local state = names[i] and ready.replies[names[i]]
		cell:SetText(names[i] and (state == true and ns.OK or state == false and ns.BAD or ns.IDLE) .. names[i] .. "|r" or "")
	end
end

local function finish(check)
	if check.done then return end
	check.done = true
	local yes, no, none, noNames, noneNames = 0, 0, 0, {}, {}
	for name, state in pairs(check.replies) do
		if state == true then yes = yes + 1
		elseif state == false then no = no + 1; noNames[#noNames + 1] = name
		else none = none + 1; noneNames[#noneNames + 1] = name end
	end
	if check.kind == "ready" then
		if none > 0 then ns.Print("AFK: " .. table.concat(noneNames, " ")) end
		if no > 0 then ns.Print("Not ready: " .. table.concat(noNames, " ")) end
		ns.Chat(("Ready: %d, Not Ready: %d, AFK: %d"):format(yes, no, none), "RAID")
	else
		ns.Chat("Vote Results for: " .. check.question, "RAID")
		ns.Chat(("Yes: %d No: %d AFK: %d"):format(yes, no, none), "RAID")
	end
end

local function reply(kind, name, state)
	if not ready or ready.done or ready.kind ~= kind or ready.replies[name] == nil then return end
	ready.replies[name] = state
	drawReady()
	for _, s in pairs(ready.replies) do if s == "none" then return end end
	finish(ready)
end
ns.Check("READY", function(_, author) reply("ready", author.name, true) end)
ns.Check("NOTREADY", function(_, author) reply("ready", author.name, false) end)
ns.Check("VOTEYES", function(_, author) reply("vote", author.name, true) end)
ns.Check("VOTENO", function(_, author) reply("vote", author.name, false) end)
ns.Event("CHAT_MSG_WHISPER", function(text, sender)
	if not ready or ready.done or ns.secret(text) or ns.secret(sender) then return end
	if text == "+" or text == "-" then reply(ready.kind, ns.Short(sender), text == "+") end
end)

local function begin(kind, message, question)
	if not ns.IsPromoted() then return end
	ns.UpdateRoster()
	if not ns.Send(message) then ns.Print("The client blocks addon messages right now."); return end
	local check = { kind = kind, question = question, replies = {} }
	for name, m in pairs(ns.roster) do
		if m.online and (kind == "ready" or name ~= ns.Me()) then check.replies[name] = "none" end
	end
	if kind == "ready" then check.replies[ns.Me()] = true end
	ready = check
	drawReady()
	readyWin:Show()
	C_Timer.After(30, function() finish(check) end)
	return true
end
function ns.ReadyCheck()
	if begin("ready", "CHECKREADY") then
		ns.Chat(("<oRA> %s has performed a ready check."):format(ns.Me()), "RAID")
		ns.Chat("<oRA> Whisper me + or - (ready/not ready) if you did not receive a ready check.", "RAID")
	end
end
function ns.Vote(question)
	if not question or question == "" then ns.Print("Type a question first."); return end
	if begin("vote", "VOTE " .. question, question) then
		ns.Chat(("<oRA> %s has performed a vote: %s"):format(ns.Me(), question), "RAID")
		ns.Chat("<oRA> Whisper me + or - (yes/no) if you did not receive a vote.", "RAID")
	end
end

-- raid warning -----------------------------------------------------------------------------------
function ns.RaidWarning(text)
	if not text or text == "" or not ns.IsPromoted() then return end
	local target = UnitName("target")
	if not ns.secret(target) then text = text:gsub("%%t", function() return target or "<no target>" end) end
	if ns.db.oldstyle then ns.Send("MS " .. text) else ns.Chat(text, "RAID_WARNING") end
	if ns.db.toraid then ns.Chat(text, "RAID") end
end

-- main tanks -------------------------------------------------------------------------------------
local function remove(name)
	for i, tank in pairs(ns.db.tanks) do if tank == name then ns.db.tanks[i] = nil end end
end
local function setTank(num, name)
	remove(name)
	ns.db.tanks[num] = name
	ns.Fire("Tanks")
end
ns.Check("SET", function(msg)
	local num, name = msg:match("^SET (%d+) (.+)$")
	num = tonumber(num)
	if num and num >= 1 and num <= 10 then setTank(num, ns.Short(name)) end
end)
ns.Check("R", function(msg)
	local name = ns.Short(msg:match("^R (.+)$"))
	if name then remove(name); ns.Fire("Tanks") end
end)
function ns.BroadcastTanks()
	for i, name in pairs(ns.db.tanks) do if ns.roster[name] then ns.Send("SET " .. i .. " " .. name) end end
end
function ns.SetTank(num, name)
	if not ns.IsPromoted() then return end
	name = name or ns.Short((UnitName("target")))
	if not name or not ns.roster[name] then ns.Print("Target a raid member first."); return end
	if ns.Send("SET " .. num .. " " .. name) then
		setTank(num, name)
		ns.Print("Set main tank %d: %s", num, name)
	end
end
function ns.RemoveTank(num)
	local name = ns.db.tanks[num]
	if not name or not ns.IsPromoted() then return end
	if ns.Send("R " .. name) then remove(name); ns.Fire("Tanks"); ns.Print("Removed main tank %d: %s", num, name) end
end
-- One click like in oRA2: target selected = set, no target = remove
function ns.ClickTank(num)
	if UnitExists("target") then ns.SetTank(num) else ns.RemoveTank(num) end
end
function ns.AssignTarget(num)
	if not ns.IsPromoted() then return end
	if not UnitExists("target") then ns.Print("You need a target to assign it to a tank."); return end
	if not num then
		for i = 1, 10 do
			local m = ns.roster[ns.db.tanks[i] or ""]
			if m and not UnitExists(m.unit .. "target") then num = i; break end
		end
		if not num then ns.Print("No free tank found."); return end
	end
	local tank = ns.db.tanks[num]
	if not tank or not ns.roster[tank] then ns.Print("Tank %d is not available.", num); return end
	if ns.Send("ASSISTME " .. tank) then ns.Print("Asked %s to assist you.", tank) end
end

-- invites ----------------------------------------------------------------------------------------
local function matches(text)
	local wanted = ns.db.keyword
	if not wanted then return false end
	text = " " .. text:lower():gsub("[%p%c]", " ") .. " "
	for word in wanted:lower():gmatch("%S+") do if text:find(" " .. word .. " ", 1, true) then return true end end
	return false
end
ns.Event("CHAT_MSG_WHISPER", function(text, sender)
	if not ns.db or not ns.db.keyword or ns.secret(text) or ns.secret(sender) or not matches(text) then return end
	if IsInRaid() and GetNumGroupMembers() >= 40 then
		ns.Chat("<oRA> Sorry, the group is full.", "WHISPER", sender)
		return
	end
	if not IsInRaid() and GetNumGroupMembers() == 5 then C_PartyInfo.ConvertToRaid() end
	ns.Print("Inviting: " .. sender)
	C_PartyInfo.InviteUnit(sender)
end)
function ns.SetKeyword(word)
	word = word and word:match("^%s*(.-)%s*$") or ""
	ns.db.keyword = word ~= "" and word:lower() ~= "off" and word or nil
	ns.Print(ns.db.keyword and "Invite keyword: " .. ns.db.keyword or "Keyword invites are off.")
end
function ns.InviteGuild(level)
	if not IsInGuild() then ns.Print("You are not in a guild."); return end
	if not IsInRaid() then ns.Print("You are not in a raid group."); return end
	level = tonumber(level) or 60
	C_GuildInfo.GuildRoster()
	ns.Chat(("All level %d or higher characters will be invited to raid in 10 seconds. Please leave your groups."):format(level), "GUILD")
	C_Timer.After(10, function()
		for i = 1, GetNumGuildMembers() do
			local name, _, _, theirs, _, _, _, _, online = GetGuildRosterInfo(i)
			if name and online and theirs >= level and not ns.roster[ns.Short(name)] and ns.Short(name) ~= ns.Me() then
				C_PartyInfo.InviteUnit(name)
			end
		end
	end)
end
StaticPopupDialogs.ORA2_DISBAND = {
	text = "Disband the raid? Everyone is removed.", button1 = YES, button2 = NO, timeout = 30, whileDead = true, hideOnEscape = true,
	OnAccept = function()
		if not ns.IsPromoted() then return end
		ns.UpdateRoster()
		ns.Chat("<oRA> Raid disbanding on request by: " .. ns.Me(), "RAID")
		ns.Send("DB")
		for name, m in pairs(ns.roster) do
			if m.online and name ~= ns.Me() then C_PartyInfo.UninviteUnit(m.fullName) end
		end
		C_PartyInfo.LeaveParty()
	end,
}
function ns.Disband() if ns.IsPromoted() then StaticPopup_Show("ORA2_DISBAND") end end

function ns.Promote()
	if not ns.IsLeader() or ns.Locked() then return end
	for name, m in pairs(ns.roster) do
		if m.rank == 0 and ns.db.promotes[name:lower()] and not m.asked then
			m.asked = true
			ns.Print("Autopromoting: " .. name)
			C_PartyInfo.PromoteToAssistant(m.fullName)
		end
	end
end
local promoting
ns.Listen("Roster", function()
	if promoting or not next(ns.db.promotes) then return end
	promoting = true
	C_Timer.After(2, function() promoting = nil; ns.Promote() end)
end)
function ns.TogglePromote(name)
	name = name and name:match("%S+")
	if not name then return end
	name = name:lower()
	ns.db.promotes[name] = not ns.db.promotes[name] or nil
	ns.Print((ns.db.promotes[name] and "Autopromote on for: " or "Autopromote off for: ") .. name)
	ns.Promote()
end

-- saved group setups -----------------------------------------------------------------------------
function ns.SaveSetup(id)
	id = id and id:match("^%s*(.-)%s*$") or ""
	if id == "" then ns.Print("Type a name for the setup first."); return end
	if not IsInRaid() then ns.Print("You are not in a raid group."); return end
	local setup = {}
	for name, m in pairs(ns.UpdateRoster()) do setup[name] = m.group end
	ns.db.setups[id] = setup
	ns.Print("Group setup saved: " .. id)
	ns.Fire("Setups")
end
function ns.DeleteSetup(id) ns.db.setups[id] = nil; ns.Fire("Setups") end

-- Moves up to 14 players, then looks again after a second, as the server needs time
local restoring = 0
local function step(id, try, run)
	if run ~= restoring then return end
	local setup = ns.db.setups[id]
	if not setup or not IsInRaid() then return end
	if InCombatLockdown() or try > 10 then ns.Print("Could not restore setup " .. id .. (InCombatLockdown() and " in combat." or ".")); return end
	local list, size, moves = {}, { 0, 0, 0, 0, 0, 0, 0, 0 }, 0
	for name, m in pairs(ns.UpdateRoster()) do
		list[#list + 1] = { name = name, index = m.index, group = m.group, want = setup[name] }
		size[m.group] = size[m.group] + 1
	end
	table.sort(list, function(a, b) return a.index < b.index end)
	for _, p in ipairs(list) do
		if p.want and p.want ~= p.group and moves < 14 then
			if size[p.want] < 5 then
				SetRaidSubgroup(p.index, p.want)
				size[p.group], size[p.want] = size[p.group] - 1, size[p.want] + 1
				p.group = p.want
				moves = moves + 1
			else
				-- swap with someone who does not belong there, best with one who wants our group
				local other
				for _, q in ipairs(list) do
					if q.group == p.want and q.want ~= q.group and (not other or q.want == p.group) then other = q end
				end
				if other then
					SwapRaidSubgroup(p.index, other.index)
					p.group, other.group = other.group, p.group
					moves = moves + 1
				end
			end
		end
	end
	if moves == 0 then ns.Print("Group setup restored: " .. id); return end
	C_Timer.After(1, function() step(id, try + 1, run) end)
end
function ns.RestoreSetup(id)
	if not ns.IsPromoted() then return end
	if InCombatLockdown() then ns.Print("Groups cannot be changed in combat."); return end
	restoring = restoring + 1
	ns.Print("Restoring setup " .. id)
	step(id, 1, restoring)
end

for command, func in pairs({ raready = "ReadyCheck", rar = "ReadyCheck", ready = "ReadyCheck", ravote = "Vote", rs = "RaidWarning", radur = "CheckDurability",
	raresist = "CheckResists", raitem = "CheckItem", rareg = "CheckReagents", ralatency = "CheckLatency", razone = "CheckZone",
	raver = "CheckVersion", raversion = "CheckVersion", rakw = "SetKeyword", rakeyword = "SetKeyword", rainvite = "InviteGuild", radisband = "Disband" }) do
	ns.Shorthand(command, function(text) ns[func](text) end)
end
