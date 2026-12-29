-- strict mock of the Forever client. VALID (globals), METHODS (documented widget methods) come from Python
now, clock, combat, locked, raid, sent, chat, printed, timers, forbidden = 1000, 100, false, false, true, {}, {}, {}, {}, {}
Mine = {}
local SECRET = {}
local bad = function() error("operation on a secret value", 2) end
for _, k in ipairs{ "__add","__sub","__mul","__div","__lt","__le","__unm","__call","__index","__newindex","__len" } do SECRET[k] = bad end
SECRET.__concat = function() return S() end
function S() return setmetatable({}, SECRET) end
local rawtype = type
function issecretvalue(v) return rawtype(v) == "table" and getmetatable(v) == SECRET end
function type(v) if issecretvalue(v) then return "number" end return rawtype(v) end

local F = {}
frames, unitwatch = {}, {}
local function prot(f) if f.protected then return true end for _, c in ipairs(f.kids) do if prot(c) then return true end end return false end
local function guard(f, what) if combat and prot(f) then error("blocked in combat: " .. what .. " on " .. tostring(f.name), 3) end end
for _, m in ipairs{ "SetSize","SetWidth","SetHeight","SetScale","SetPoint","ClearAllPoints","SetAttribute","SetParent","EnableMouse","StartMoving","StopMovingOrSizing","SetFrameStrata","SetFrameLevel" } do
  F[m] = function(self, a, b, ...) guard(self, m); if m == "SetAttribute" then self.attr[a] = b elseif m == "SetScale" then self.scale = a elseif m == "SetPoint" then self.pointed = { a, b, ... } end end
end
function F:Show() guard(self, "Show"); if not self.shown then self.shown = true; fireShow(self) end end
function F:Hide() guard(self, "Hide"); local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function fireShow(f) if not f:IsVisible() then return end if f.scripts.OnShow then f.scripts.OnShow(f) end for _, c in ipairs(f.kids) do if c.shown then fireShow(c) end end end
function F:SetShown(v) assert(rawtype(v) == "boolean", "SetShown wants a boolean, got " .. tostring(v)); if v then self:Show() else self:Hide() end end
function F:IsShown() return self.shown end
function F:IsVisible() local f = self; while f do if not f.shown then return false end f = f.parent end return true end
function F:SetScript(k, f) assert(VALIDSCRIPT[k], "script " .. k); self.scripts[k] = f end
function F:HookScript(k, f) local o = self.scripts[k]; self.scripts[k] = o and function(...) o(...); f(...) end or f end
function F:RegisterEvent(e) assert(VALIDEVENT[e], "unknown event " .. e); eventframes[e] = eventframes[e] or {}; table.insert(eventframes[e], self) end
eventframes = {}
function F:SetText(t) assert(t ~= nil or self.kind == "FontString", "SetText nil"); self.text = t end
function F:GetText() return self.text or "" end
function F:SetFormattedText(f, v) self.text = issecretvalue(v) and v or f:format(v) end
function F:SetChecked(v) self.checked = v end
function F:GetChecked() return self.checked end
function F:GetEffectiveScale() return .75 * (self.scale or 1) end
function F:GetLeft() return 100 end
function F:GetTop() return 200 end
function F:GetCenter() return 50, 50 end
function F:SetAlphaFromBoolean(v, a, b) self.glowing = v end
function F:SetStatusBarColor(r, g, b) assert(r ~= nil and g ~= nil and b ~= nil); self.color = { r, g, b } end
function F:SetValue(v) assert(v ~= nil); self.value = v end
function F:SetMinMaxValues(a, b) assert(a ~= nil and b ~= nil) end
function F:IsOwned() return false end
local function sub(kind) return function(self) return new(kind, nil, self) end end
F.CreateTexture, F.CreateFontString = sub("Texture"), sub("FontString")
local META = { __index = function(t, k)
  if F[k] then return F[k] end
  if METHODS[k] or (rawget(t, "backdrop") and ({ SetBackdrop = 1, SetBackdropColor = 1, SetBackdropBorderColor = 1 })[k]) then return function() end end
  if rawtype(k) == "string" and k:match("^[A-Z]") then error("no widget method " .. k .. " on " .. rawget(t, "kind"), 2) end
end }
function new(kind, name, parent, template)
  local f = setmetatable({ kind = kind, name = name, parent = parent, kids = {}, scripts = {}, attr = {}, shown = true }, META)
  if parent then table.insert(parent.kids, f) end
  if template then
    for t in template:gmatch("[^,]+") do
      assert(({ BackdropTemplate = 1, SecureUnitButtonTemplate = 1, SecureActionButtonTemplate = 1 })[t], "template " .. t)
      if t:match("^Secure") then f.protected = true; if combat then error("secure frame made in combat") end else f.backdrop = true end
    end
  end
  frames[#frames + 1] = f
  return f
end
UIParent, Minimap, GameTooltip = new("Frame", "UIParent"), new("Frame", "Minimap"), new("GameTooltip", "GameTooltip")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed + 1] = m end }
function CreateFrame(kind, name, parent, template) local f = new(kind, name, parent, template); if name then _G[name] = f; Mine[name] = true end return f end
function RegisterUnitWatch(f) guard(f, "watch"); unitwatch[f] = true; f.shown = UnitExists(f.attr.unit) end
function UnregisterUnitWatch(f) guard(f, "unwatch"); unitwatch[f] = nil end

SlashCmdList, StaticPopupDialogs, UISpecialFrames = {}, {}, {}
YES, NO = "Yes", "No"
ChatTypeInfo = { RAID_WARNING = {} }
SOUNDKIT = { READY_CHECK = 8960, RAID_WARNING = 8959, TELL_MESSAGE = 3081 }
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CreateColor(r, g, b) return { r = r, g = g, b = b, GetRGB = function(s) return s.r, s.g, s.b end } end
Enum = { SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3, ChannelThrottle = 8, AddOnMessageLockdown = 11 } }
CurveConstants = { ScaleTo100 = {} }
C_CurveUtil = { CreateColorCurve = function() return { AddPoint = function() end } end }
C_ClassColor = { GetClassColor = function(c) assert(rawtype(c) == "string"); return CreateColor(1, .5, .7) end }
budget = 10
registered = {}
C_ChatInfo = {
  RegisterAddonMessagePrefix = function(p) registered[p] = true end,
  InChatMessagingLockdown = function() return locked end,
  SendAddonMessage = function(p, m, c)
    assert(registered[p] and c == "RAID" and #m <= 255 and not m:find("[|\n]"))
    if locked then return 11 end
    if budget <= 0 then return 3 end
    budget = budget - 1; sent[#sent + 1] = { p, m }; return 0 end,
  SendChatMessage = function(m, c, _, t) assert(not locked); chat[#chat + 1] = c .. ":" .. m end }
C_Timer = { After = function(s, f) timers[#timers + 1] = { clock + s, f } end, NewTicker = function(s, f) return {} end }
function advance(s) clock = clock + s; now = now + s; budget = math.min(10, budget + s)
  for _ = 1, 60 do local due; for i, t in ipairs(timers) do if t[1] <= clock then due = table.remove(timers, i); break end end; if not due then break end; due[2]() end end
function GetTime() return clock end
function time() return now end
function InCombatLockdown() return combat end
members = {}
function IsInRaid() return raid end
function GetNumGroupMembers() return raid and #members or 0 end
function GetRaidRosterInfo(i) local m = members[i]; if m then return m[1], m[2], m[3], 60, m[4], m[4], m[5] or "Molten Core", true, false end end
function me() for i, m in ipairs(members) do if m[1] == "Dorn" then return m end end end
targets, enemy, secretnames, deadunits = {}, {}, false, {}
local function who(u) if not u then return nil end
  local base, rest = u:match("^(raid%d+)(.*)$"); if not base then base, rest = u:match("^(player)(.*)$") end
  if not base and u == "target" then return targets.Dorn end
  local n = base == "player" and "Dorn" or (base and members[tonumber(base:match("%d+"))] or {})[1]
  while rest and rest ~= "" do n = targets[n or ""]; rest = rest:gsub("^target", "", 1) end
  return n end
function UnitExists(u) return who(u) ~= nil end
function UnitName(u) local n = who(u); if n and secretnames and u ~= "player" then return S() end return n end
function UnitClass(u) return "Paladin", secretnames and u ~= "player" and S() or "PALADIN" end
function UnitIsEnemy(u) return enemy[who(u) or ""] or false end
function UnitIsUnit(a, b) if b ~= "target" then return nil end if secretnames then return S() end return who(a) == who(b) end
function UnitIsDeadOrGhost(u) return deadunits[who(u) or ""] or false end
function UnitHealth(u) assert(u); return S() end
UnitHealthMissing = UnitHealth
function UnitHealthMax() return combat and S() or 5000 end
function UnitHealthPercent(u, p, c) if c == CurveConstants.ScaleTo100 then return S() end return CreateColor(S(), S(), S()) end
function GetRaidTargetIndex(u) if who(u) == "Boss" then return S() end end
function SetRaidTargetIconTexture(t, i) assert(issecretvalue(i)) end
function UnitIsAFK() return afk or false end
function UnitIsDND() return false end
resistsecret = false
function UnitResistance(_, i) if resistsecret then return S(), S() end return 0, i * 10 end
function GetInventoryItemDurability(s) if s == 5 then return 0, 100 elseif s == 1 then return 50, 100 end end
function GetNetStats() return 0, 0, 42, 43 end
function GetRealZoneText() return "Molten Core" end
C_Container = { GetContainerNumSlots = function(b) return b == 0 and 2 or 0 end,
  GetContainerItemInfo = function(b, s) if s == 1 then return { itemName = "Symbol of Divinity", stackCount = 7 } end end }
names = { [20484] = "Rebirth", [20608] = "Reincarnation", [20707] = "Soulstone Resurrection", [19752] = "Divine Intervention", [29166] = "Innervate", [871] = "Shield Wall",
  [1161] = "Challenging Shout", [5209] = "Challenging Roar", [2006] = "Resurrection", [7328] = "Redemption", [2008] = "Ancestral Spirit", [20773] = "Redemption" }
C_Spell = { GetSpellName = function(i) return names[i] end }
C_DeathInfo = { GetSelfResurrectOptions = function() return { {} } end }
invited, promoted, moves = {}, {}, 0
C_PartyInfo = { InviteUnit = function(n) invited[#invited + 1] = n end, PromoteToAssistant = function(n) promoted[#promoted + 1] = n end,
  UninviteUnit = function() end, LeaveParty = function() end, ConvertToRaid = function() end }
C_GuildInfo = { GuildRoster = function() end }
function IsInGuild() return true end
function GetNumGuildMembers() return 1 end
function GetGuildRosterInfo() return "Guildie", "", 1, 60, "", "", "", "", true end
function SetRaidSubgroup(i, g) assert(not combat); local n = 0; for _, m in ipairs(members) do if m[3] == g then n = n + 1 end end; assert(n < 5, "group full"); members[i][3] = g; moves = moves + 1 end
function SwapRaidSubgroup(a, b) assert(not combat); members[a][3], members[b][3] = members[b][3], members[a][3]; moves = moves + 1 end
function StaticPopup_Show(n) StaticPopupDialogs[n].OnAccept() end
function PlaySound(k) assert(rawtype(k) == "number", "PlaySound nil") end
function IsAltKeyDown() return true end
function GetCursorPosition() return 10, 10 end
function GameTooltip_SetDefaultAnchor() end
warnings = {}
RaidWarningUtil = { AddMessage = function(t, c) assert(c.r); warnings[#warnings + 1] = t end }
function event(e, ...) for _, f in ipairs(eventframes[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
function tick() for _, f in ipairs(frames) do if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f, .3) end end end
function watch() for f in pairs(unitwatch) do f.shown = UnitExists(f.attr.unit) end end

for k in pairs(_G) do Mine[k] = Mine[k] or false end
setmetatable(_G, { __index = function(_, k)
    if ALLOWNIL[k] then return nil end
    error((VALID[k] and "not mocked: " or "NOT ON FOREVER: ") .. tostring(k), 2) end,
  __newindex = function(t, k, v)
    if not (tostring(k):match("^oRA2") or tostring(k):match("^BINDING_NAME_") or tostring(k):match("ORA2") or k == "ClickCastFrames") then error("leaked global " .. tostring(k), 2) end
    rawset(t, k, v) end })
