-- Runs the untouched 1.12 oRA2 Core and modules on stub Ace2 libraries
out, chat112, roster112, ME = {}, {}, {}, "Tankold"
local handlers = {}
local lib = setmetatable({}, { __index = function(_, k) return function() return nil end end })
local function locale()
  local t = {}
  return setmetatable({ RegisterTranslations = function(_, l, f) if l == "enUS" then t = f() end end, HasReverseTranslation = function() return false end },
    { __index = function(_, k) local v = t[k]; if v == true or v == nil then return k end return v end })
end
local addon = { new = function() local a = { modulePrototype = {}, consoleOptions = { args = {} } }
  a.RegisterEvent = function(self, e, f) handlers[e] = handlers[e] or {}; table.insert(handlers[e], { self, f or e }) end
  a.TriggerEvent = function(_, e, ...) for _, h in ipairs(handlers[e] or {}) do local f = type(h[2]) == "function" and h[2] or h[1][h[2]]; if f then f(h[1], ...) end end end
  a.NewModule = function(self, n) local m = setmetatable({ db = { profile = { sound = false } } }, { __index = function(_, k) return a.modulePrototype[k] or a[k] end }); return m end
  a.modulePrototype.RegisterEvent, a.modulePrototype.TriggerEvent = a.RegisterEvent, a.TriggerEvent
  return setmetatable(a, { __index = function(_, k) if k == "maintanktable" or k == "checks" then return nil end return function() end end }) end }
function AceLibrary(n)
  if n == "AceLocale-2.2" then return { new = function() return locale() end } end
  if n == "AceAddon-2.0" then return addon end
  if n == "Gratuity-2.0" then return setmetatable({ FindDeformat = function() return "80", "100" end }, { __index = function() return function() end end }) end
  if n == "Compost-2.0" then return { Acquire = function() return {} end, Reclaim = function() end } end
  return lib
end
setmetatable(rawget(_G, "AceLibrary") and {} or {}, {})
AceLib = AceLibrary
AceLibrary = setmetatable({ HasInstance = function() return false end }, { __call = function(_, n) return AceLib(n) end })
function setglobal(k, v) _G[k] = v end
function getglobal(k) return _G[k] end
strupper, strlower, strsub, strlen, ceil, floor, time = string.upper, string.lower, string.sub, string.len, math.ceil, math.floor, os.time
SlashCmdList, StaticPopupDialogs, UIERRORS_HOLD_TIME = {}, {}, 5
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
DURABILITY_TEMPLATE = ""
function GetLocale() return "enUS" end
function GetNumRaidMembers() return #roster112 end
function GetRaidRosterInfo(i) local m = roster112[i]; return m[1], m[2], 1, 60, m[3], m[3], "", 1 end
function IsRaidLeader() for _, m in ipairs(roster112) do if m[1] == ME then return m[2] == 2 end end end
function IsRaidOfficer() return false end
function UnitName(u) if u == "player" then return ME end local i = tonumber(u:match("raid(%d+)")); return i and roster112[i] and roster112[i][1] or nil end
function UnitExists(u) return UnitName(u) ~= nil end
function UnitClass(u) return "Warrior", "PALADIN" end
function UnitResistance(_, i) return 0, i end
function GetNetStats() return 0, 0, 77 end
function GetContainerNumSlots(b) return b == 0 and 1 or 0 end
function GetContainerItemLink() return "|cffffffff|Hitem:17033:0:0:0|h[Symbol of Divinity]|h|r" end
function GetContainerItemInfo() return "", 3 end
function PlaySoundFile() end
function PlaySound() end
RaidWarningFrame = { AddMessage = function(_, m) warned = m end }
ChatTypeInfo = { RAID_WARNING = {} }
function SendChatMessage(m, c) table.insert(chat112, m) end
function SendAddonMessage(p, m, c) table.insert(out, { p, m }) end
