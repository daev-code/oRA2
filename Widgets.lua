local _, ns = ...
local FLAT = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

ns.OK, ns.BAD, ns.IDLE = "|cff7fb37f", "|cffb35a50", "|cff999999"

function ns.Skin(f, r, g, b, a)
	f:SetBackdrop(FLAT)
	f:SetBackdropColor(r or .05, g or .05, b or .05, a or .92)
	f:SetBackdropBorderColor(.25, .25, .25, 1)
end

function ns.Text(parent, text, font)
	local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	t:SetText(text or "")
	t:SetJustifyH("LEFT")
	return t
end

function ns.Tip(f, title, text, instant) -- instant: without the wait, for the minimap button
	f:HookScript("OnEnter", function(self)
		self.tipWanted = true
		local function show()
			if not self.tipWanted or not self:IsVisible() or not ns.db.tooltips then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(title, 1, 1, 1)
			if text then GameTooltip:AddLine(text, .8, .8, .8, true) end
			GameTooltip:Show()
		end
		if instant then show() else C_Timer.After(.5, show) end
	end)
	f:HookScript("OnLeave", function(self)
		self.tipWanted = false
		if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
	end)
end

function ns.Button(parent, text, width, func, tip)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(width, 20)
	ns.Skin(b, .13, .13, .13, 1)
	b.label = ns.Text(b, text)
	b.label:SetPoint("CENTER")
	b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(.5, .6, .5, 1) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(.25, .25, .25, 1) end)
	if func then b:SetScript("OnClick", func) end
	if tip then ns.Tip(b, text, tip) end
	return b
end

function ns.Toggle(parent, text, tbl, key, changed, tip)
	local b = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
	b:SetSize(13, 13)
	ns.Skin(b, .1, .1, .1, 1)
	local mark = b:CreateTexture(nil, "OVERLAY")
	mark:SetColorTexture(.45, .65, .45, 1)
	mark:SetPoint("TOPLEFT", 3, -3); mark:SetPoint("BOTTOMRIGHT", -3, 3)
	b:SetCheckedTexture(mark)
	b.label = ns.Text(b, text)
	b.label:SetPoint("LEFT", b, "RIGHT", 5, 0)
	b:SetHitRectInsets(0, -130, 0, 0)
	b:SetScript("OnShow", function(self) self:SetChecked(tbl()[key] and true or false) end)
	b:SetScript("OnClick", function(self)
		tbl()[key] = self:GetChecked() and true or false
		if changed then changed() end
	end)
	if tip then ns.Tip(b, text, tip) end
	return b
end

function ns.Edit(parent, width, func)
	local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	e:SetSize(width, 20)
	ns.Skin(e, .1, .1, .1, 1)
	e:SetFontObject("GameFontHighlightSmall")
	e:SetTextInsets(5, 5, 0, 0)
	e:SetAutoFocus(false)
	e:SetMaxLetters(200)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if func then func(self:GetText()) end end)
	return e
end

function ns.Panel(name, width, height, title)
	local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
	f:Hide()
	f:SetSize(width, height)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	ns.Skin(f)
	f.title = ns.Text(f, title, "GameFontNormal")
	f.title:SetPoint("TOP", 0, -8)
	f.close = ns.Button(f, "x", 18, function() f:Hide() end)
	f.close:SetHeight(18)
	f.close:SetPoint("TOPRIGHT", -4, -4)
	return f
end

-- Positions are stored in screen pixels like oRA2 did, so old ones fit
function ns.SavePosition(f, db)
	local s = f:GetEffectiveScale()
	db.posx, db.posy = f:GetLeft() * s, f:GetTop() * s
end
function ns.RestorePosition(f, db, x, y)
	f:ClearAllPoints()
	if db.posx and db.posy then
		local s = f:GetEffectiveScale()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.posx / s, db.posy / s)
	else
		f:SetPoint("CENTER", UIParent, "CENTER", x, y)
	end
end

function ns.Warn(text)
	local c = ChatTypeInfo["RAID_WARNING"]
	RaidWarningUtil.AddMessage(text, CreateColor(c.r or 1, c.g or .3, c.b or 0), 6)
end
