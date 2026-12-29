"""Simulated tests, not in game."""
import re, subprocess, pathlib
import lupa.lua51 as lupa
ROOT = pathlib.Path(__file__).resolve().parents[1]
A = ROOT / "oRA2"
def old_file(path):
    """A file of the untouched 1.12 addon, from the commit this version started from."""
    r = subprocess.run(["git", "-C", str(ROOT), "show", "28a373a7cdf2efb7d48229623b732bf27ddfe518:" + path], capture_output=True)
    if r.returncode: raise SystemExit("This test needs the full history: git fetch --unshallow")
    return r.stdout
read = lambda p: (p if isinstance(p, bytes) else p.read_bytes()).removeprefix(b"\xef\xbb\xbf").decode("latin-1").replace("\r\n", "\n")
LOAD = "function(s, n, ...) local f, e = loadstring(s, n); if not f then error(e, 0) end; return f(...) end"
NAMES={k:set(v.split()) for k,v in re.findall(r"^\[(\w+)\]\n(.*?)(?=^\[|\Z)",((ROOT / "tests")/"client_names.txt").read_text(encoding="utf-8"),re.M|re.S)}
methods, events, functions = NAMES["methods"], NAMES["events"], NAMES["functions"]
valid = NAMES["globals"] | functions | {f.split(".")[0] for f in functions if "." in f}

def client(sv=True):
    L = lupa.LuaRuntime(unpack_returned_tuples=True, encoding="latin-1")
    load = L.eval(LOAD)
    g = L.globals()
    mk = lambda s: L.table_from({k: True for k in s})
    g.METHODS, g.VALIDEVENT, g.VALID = mk(methods), mk(events), mk(valid)
    g.VALIDSCRIPT = mk("OnEvent OnUpdate OnClick PostClick OnEnter OnLeave OnShow OnHide OnDragStart OnDragStop OnEscapePressed OnEnterPressed OnMouseWheel".split())
    g.ALLOWNIL = mk(["oRA2DB", "ClickCastFrames", "SLASH_ORA2TOGGLE1"])
    if sv: load(read(ROOT / "tests/saved/oRA2.lua"), "@sv")
    load(read(ROOT / "tests/mock.lua"), "@mock")
    ns = L.table()
    for f in re.findall(r"^(\w+\.lua)$", read(A / "oRA2.toc"), re.M): load(read(A / f), "@" + f, "oRA2", ns)
    return L, ns
def python_calls(L):
    return lambda code: L.execute(code)

n = 0
def ok(c, text):
    global n
    n += 1
    if not c: raise SystemExit("FAIL " + text)

# globals the addon names in code really exist on Forever (static, all branches)
bodies = "\n".join(read(f) for f in A.glob("*.lua"))
for ns_, fn in set(re.findall(r"\b(C_\w+)\.(\w+)", bodies)):
    ok(f"{ns_}.{fn}" in functions, f"{ns_}.{fn} exists")
for fn in set(re.findall(r"(?<![\w.:\"])((?:Unit|Get|Is|Set|Register|Unregister|Play|Swap|Create|Static)[A-Z]\w+)\(", bodies)):
    ok(fn in valid, fn + " exists")

L, ns = client()
x = L.execute
x("""members = { {"Dorn", 1, 1, "PALADIN"}, {"Tankold", 2, 1, "WARRIOR"}, {"Magey", 0, 2, "MAGE", "Orgrimmar"} }
targets = { Dorn = "Tankold" }
event("PLAYER_LOGIN")""")
ev = L.eval
sent = lambda: [(m[1], m[2]) for m in ev("sent").values()]
def clear(): x("wipe(sent); wipe(chat); wipe(printed); budget = 10")
ok(sent() == [("CTRA", "V 1.541"), ("oRA", "oRAV 20002")], "version sent on joining")
ok(abs(ns.db.cooldown.posx - 1000) < .01 and ns.db.cooldown.hidden is False, "converted settings adopted")

# ---- the real 1.12 modules as the other raider ----
O = lupa.LuaRuntime(unpack_returned_tuples=True, encoding="latin-1")
oload = O.eval(LOAD)
oload(read(ROOT / "tests/old112.lua"), "@old112")
O.execute('roster112 = { {"Dorn", 1, "PALADIN"}, {"Tankold", 2, "WARRIOR"}, {"Magey", 0, "MAGE"} }')
oload(read(old_file("Core.lua")), "@Core")
O.execute("""oRA.checks, oRA.shorthands, oRA.maintanktable, oRA.db = {}, {}, {}, { profile = {} }
oRA.roster = { GetUnitObjectFromName = function(_, n) for i, m in ipairs(roster112) do if m[1] == n then m.rank = m[2]; m.name = n; return m end end end,
  GetUnitIDFromName = function(_, n) for i, m in ipairs(roster112) do if m[1] == n then return "raid" .. i end end end }
for _, c in ipairs{ {"SR","oRA_SendVersion"}, {"V","oRA_UpdateCTRAVersion"}, {"oRAV","oRA_UpdateVersion"} } do oRA:RegisterCheck(c[1], c[2]) end
oRA:RegisterEvent("oRA_SendVersion", "DistributeVersion"); oRA:RegisterEvent("oRA_UpdateCTRAVersion"); oRA:RegisterEvent("oRA_UpdateVersion")""")
used = {}
for f, var in [("Participant/Durability", "oRAPDurability"), ("Participant/Resist", "oRAPResist"), ("Participant/Latency", "oRAPLatency"), ("Participant/Item", "oRAPItem"),
               ("Participant/MainTank", "oRAPMainTank"), ("Participant/Ready", "oRAPReady"), ("Participant/RaidWarn", "oRAPRaidWarn"), ("Leader/Durability", "oRALDurability"),
               ("Leader/Resist", "oRALResist"), ("Leader/Latency", "oRALLatency"), ("Leader/Item", "oRALItem"), ("Leader/Ready", "oRALReady"), ("Optional/CoolDown", "oRAOCoolDown"),
               ("Optional/Resurrection", "oRAOResurrection"), ("Participant/Assist", "oRAPAssist")]:
    oload(read(old_file(f + ".lua")), "@" + f)
    used[f] = O.globals()[var]
    ok(used[f] is not None, "1.12 module " + f)
O.execute("""
log = {}
local function spy(m, name) m[name] = function(self, ...) table.insert(log, { name, ... }) end end
for _, m in ipairs{ oRALDurability, oRALResist, oRALLatency, oRALItem } do spy(m, "AddPlayer"); m.UpdateScrollBar = function() end; m.SetupFrames = function() end end
oRAPReady.SetupFrames = function() end; oRAPAssist.SetupFrames = function() end; oRALReady.SetupFrames = function() end
spy(oRALResist, "Print"); spy(oRAPReady, "ShowReady"); spy(oRAPReady, "ShowVote"); spy(oRALReady, "UpdateReport"); spy(oRAOCoolDown, "StartCoolDown"); spy(oRAOResurrection, "UpdateFrame")
for _, m in ipairs{ oRAPDurability, oRAPResist, oRAPLatency, oRAPItem, oRAPMainTank, oRAPReady, oRAPRaidWarn, oRALDurability, oRALResist, oRALLatency, oRALItem, oRALReady, oRAPAssist } do
  m.core = oRA; m.db = { profile = setmetatable({}, { __index = m.defaults }) }; if m.OnEnable then m:OnEnable() end end
oRAPAssist.frames = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return function() end end }) end })
oRAOCoolDown.core, oRAOCoolDown.db = oRA, { profile = setmetatable({ hidden = true, cooldowns = {} }, { __index = oRAOCoolDown.defaults }) }
oRAOResurrection.core, oRAOResurrection.db = oRA, { profile = { hidden = true } }
oRAOCoolDown.enabled, oRAOResurrection.enabled = false, false; oRAOCoolDown:oRA_JoinedRaid(); oRAOResurrection:oRA_JoinedRaid()
oRALReady.ready, oRALReady.votes = {}, {}
""")
def old_recv(who="Dorn"):
    for p, m in sent(): O.globals().oRA.CHAT_MSG_ADDON(O.globals().oRA, p, m, "RAID", who)
def old_out():
    r = [(m[1], m[2]) for m in O.eval("out").values()]; O.execute("out = {}"); return r
def new_recv(msgs, who="Tankold"):
    clear()
    for p, m in msgs: ev("event")("CHAT_MSG_ADDON", p, m, "RAID", who, "", 0, 0, "", 0)
def oldlog():
    r = [tuple(v[i] for i in range(1, len(v) + 1)) for v in O.eval("log").values()]; O.execute("log = {}"); return r

old_recv()
ok(O.eval('oRA.roster:GetUnitObjectFromName("Dorn").ora_version') == "20002", "1.12 stores our version")
# 1.12 leader asks, we answer, 1.12 parses the answer
new_recv([("CTRA", "DURC")]); ok(sent() == [("CTRA", "DUR 50 200 1 Tankold")], "durability answer"); old_recv(); r = oldlog(); ok(r and r[0][:2] == ("AddPlayer", "Dorn"), "1.12 reads durability %s" % r)
new_recv([("CTRA", "RSTC")]); ok(sent() == [("CTRA", "RST 20 30 40 50 60 Tankold")], "resist answer"); old_recv(); ok(oldlog(), "1.12 reads resists")
x("resistsecret = true"); new_recv([("CTRA", "RSTC")]); ok(sent() == [("CTRA", "RST -1 Tankold")], "secret resist answered as off"); old_recv(); ok(oldlog(), "1.12 reads -1"); x("resistsecret = false")
new_recv([("CTRA", "LATC")]); old_recv(); ok(O.eval("oRALLatency.latency[1][2]") == "42 ms", "1.12 reads latency"); oldlog()
new_recv([("CTRA", "ITMC Symbol of Divinity")]); old_recv(); ok(oldlog() == [("AddPlayer", "Dorn", "Symbol of Divinity", 7)], "1.12 reads items")
new_recv([("CTRA", "REAC")]); old_recv(); ok(oldlog() == [("AddPlayer", "Dorn", "Symbol of Divinity", 7)], "1.12 reads reagents")
new_recv([("CTRA", "ITMC Nothing")]); ok(sent() == [], "no answer without the item")
new_recv([("CTRA", "DURC")], "Magey"); ok(sent() == [], "plain members cannot ask")
new_recv([("CTRA", "DURC")], "Stranger"); ok(sent() == [], "outsiders ignored")
new_recv([("CTRA", "DURC")], "Tankold-Test'Realm"); ok(sent()[0][1].endswith(" Tankold"), "realm suffix stripped")
# ready and vote popups
def popup_click(i):
    ev('function(i) local n = 0; for _, k in ipairs(oRA2Popup.kids) do if k.kind == "Button" and k ~= oRA2Popup.close then n = n + 1; if n == i then k.scripts.OnClick(k) return end end end end')(i)
new_recv([("CTRA", "CHECKREADY")]); ok(ev("oRA2Popup:IsShown()"), "ready popup"); popup_click(1); ok(sent() == [("CTRA", "READY")], "ready"); old_recv(); ok(ev and O.eval("oRALReady.ready.Dorn") == "ready", "1.12 counts us ready")
new_recv([("CTRA", "CHECKREADY")]); popup_click(2); old_recv(); ok(O.eval("oRALReady.ready.Dorn") == "not ready", "not ready")
new_recv([("CTRA", "VOTE Onyxia next?")]); popup_click(1); old_recv(); ok(O.eval("oRALReady.votes.Dorn") == "yes", "vote")
new_recv([("CTRA", "MS pull now")]); ok("Tankold: pull now" in list(ev("warnings").values()), "CTRA raid warning")
# we ask, the 1.12 participants answer
oldlog()
for fn, col, want in [("CheckDurability", 2, 80), ("CheckResists", 2, 2), ("CheckLatency", 2, 77), ("CheckReagents", 3, None)]:
    clear(); ns[fn](); ok(sent(), fn); old_recv(); msgs = old_out(); ok(msgs, "1.12 answers " + fn)
    new_recv(msgs)
    line = [l for l in ns.Report().data.values() if l[1] == "Tankold"][0]
    ok(want is None or line[col] == want, f"{fn}: {line[col]}")
clear(); ns.CheckItem("Symbol of Divinity"); old_recv(); new_recv(old_out())
ok([l[3] for l in ns.Report().data.values() if l[1] == "Tankold"] == [3], "item answer")
clear(); ns.ReadyCheck(); old_recv(); ok(("ShowReady", "Dorn") in oldlog(), "1.12 shows our ready check")
O.execute('oRAPReady:Ready("ready")'); new_recv(old_out()); x('event("CHAT_MSG_WHISPER", "+", "Magey")')
ok("RAID:Ready: 3, Not Ready: 0, AFK: 0" in list(ev("chat").values()), "summary")
x("advance(31)")
clear(); ns.Vote("Go on?"); old_recv(); ok(("ShowVote", "Dorn", "Go on?") in oldlog(), "1.12 shows our vote"); x("advance(31)")
clear(); ns.CheckZone(); ok([tuple(l.values()) for l in ns.Report().data.values()] == [("Magey", "Orgrimmar")], "zones"); ns.CheckVersion()
# main tanks, both ways
clear(); ns.SetTank(1, "Tankold"); old_recv(); ok(O.eval("oRA.maintanktable[1]") == "Tankold" and ns.db.tanks[1] == "Tankold", "SET understood")
new_recv([("CTRA", "SET 2 Dorn")]); ok(ns.db.tanks[2] == "Dorn", "SET received")
b = ev("oRA2MTFrame1_2"); ok(b.attr["unit"] == "raid2target" and b.attr["type"] == "target", "secure target of tank 1")
ok(ev("oRA2AssistMT1").attr["unit"] == "raid2" and ev("oRA2AssistMT1").attr["type"] == "assist", "assist key")
x('targets = { Dorn = "Boss", Tankold = "Boss", Boss = "Tankold" }; enemy.Boss = true; watch(); tick()')
ok(ev("oRA2MTFrame1_2.shown and oRA2MTFrame1_3.shown"), "target columns visible")
ok(ev("oRA2MTFrame1_1.name.text") == "Tankold", "tank name shown")
# combat: nothing protected may be touched, everything may be secret
x("combat = true; secretnames = true; tick()")
new_recv([("CTRA", "SET 1 Magey")]); ok(b.attr["unit"] == "raid2target", "frames unchanged in combat")
new_recv([("CTRA", "ASSISTME Dorn")]); ok(not ev("oRA2AssistButton:IsShown()"), "assist button waits in combat")
ns.ToggleWindow(); ns.ToggleWindow(); x("tick()")
x("combat = false; secretnames = false; event('PLAYER_REGEN_ENABLED')"); ok(b.attr["unit"] == "raid3target", "applied after combat")
new_recv([("CTRA", "ASSISTME Dorn")]); ok(ev("oRA2AssistButton:IsShown()") and ev("oRA2AssistButton").attr["unit"] == "raid2", "assist button")
clear(); ns.AssignTarget(1); ok(sent() == [("CTRA", "ASSISTME Magey")], "assign"); 
clear(); ns.RemoveTank(2); old_recv(); ok(sent() == [("CTRA", "R Dorn")] and ns.db.tanks[2] is None, "R sent")
ns.db.notifydeath = True; x("tick(); deadunits.Magey = true; tick()"); ok("Tank Magey has died!" in list(ev("warnings").values()), "death notice")
# cooldowns
x('event("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 19752)'); clear()
x('event("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 19752)'); ok(sent() == [("oRA", "CD 4 60")], "Divine Intervention"); old_recv(); ok(("StartCoolDown", "Dorn", 3600) in oldlog(), "1.12 starts our cooldown")
new_recv([("CTRA", "CD 5 359.6"), ("CTRA", "CD 6 30")]); ok(len(list(ns.db.cooldown.running.keys())) == 3, "bars")
x('locked = true'); clear(); x('event("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 19752)'); ok(sent() == [], "nothing sent during a boss fight")
x('locked = false; event("ENCOUNTER_END", 1, "x", 9, 40, 1); advance(300)'); ok(("oRA", "CD 4 55") in sent(), "cooldown sent afterwards %s" % sent())
clear(); x('event("UNIT_SPELLCAST_SENT", "player", "Magey", "g", 20773); event("UNIT_SPELLCAST_START", "player", "g", 20773)'); old_recv()
ok(O.eval("oRAOResurrection.ressers.Dorn") == "Magey", "1.12 sees our resurrection"); clear(); x('event("UNIT_SPELLCAST_STOP", "player", "g", 20773)'); old_recv(); ok(O.eval("oRAOResurrection.ressers.Dorn") is None, "and its end")
# throttle: nothing is lost
clear(); x("budget = 3")
for i in range(8): ns.Send("SR")
ok(len(sent()) == 3, "throttled"); x("for i = 1, 12 do advance(1.2) end"); ok(len(sent()) == 8, "queue drained")
# a secret payload is ignored
x('event("CHAT_MSG_ADDON", S(), S(), "RAID", S(), "", 0, 0, "", 0); event("CHAT_MSG_WHISPER", S(), S())')
# invites, promotion, groups
ns.SetKeyword("inv raid"); x('event("CHAT_MSG_WHISPER", "INV please", "Newbie"); event("CHAT_MSG_WHISPER", "invisible", "Other")'); ok(list(ev("invited").values()) == ["Newbie"], "keyword invite")
x("members[1][2], members[2][2] = 2, 0; event('GROUP_ROSTER_UPDATE')"); ns.TogglePromote("magey"); ok(list(ev("promoted").values()) == ["Magey"], "autopromote")
x("members = { {'Dorn', 2, 1, 'PALADIN'} }; for i = 1, 39 do members[#members + 1] = { 'P' .. string.char(97 + i % 26) .. string.rep('x', math.floor(i / 26)), 0, math.floor(i / 5) + 1, 'MAGE' } end")
x("event('GROUP_ROSTER_UPDATE')"); ns.SaveSetup("A"); before = {m[1]: m[3] for m in ev("members").values()}
x("math.randomseed(4); for i = 40, 2, -1 do local j = math.random(i); members[i][3], members[j][3] = members[j][3], members[i][3] end")
ns.RestoreSetup("A"); x("for i = 1, 12 do advance(1.1) end")
ok({m[1]: m[3] for m in ev("members").values()} == before, "group setup restored"); ok(ev("moves") > 0, "moved")
# every page, option and button once
ns.ToggleWindow() if not ev("oRA2Window:IsShown()") else None
x("""for round = 1, 2 do for _, f in ipairs(frames) do
  if (f.kind == "Button" or f.kind == "CheckButton") and not f.protected and f.scripts.OnClick and f:IsVisible() and f.label and f.label.text ~= "x" then local clicked = (rawget(_G, "oRA2clicked") or 0) + 1; oRA2clicked = clicked
    if f.scripts.OnShow then f.scripts.OnShow(f) end
    if f.kind == "CheckButton" then f.checked = not f.checked end
    f.scripts.OnClick(f, "LeftButton"); if f.scripts.OnEnter then f.scripts.OnEnter(f); f.scripts.OnLeave(f) end
  end end advance(2); budget = 10; watch(); tick() end""")
print("buttons clicked:", ev("oRA2clicked"))
# leaving wipes the tank list; a saved file loads again; empty start works
x("raid = false; event('GROUP_ROSTER_UPDATE')"); ok(len(list(ns.db.tanks.keys())) == 0, "tank list cleared on leaving")
L2, ns2 = client(sv=False); L2.execute('raid = false; members = {}; event("PLAYER_LOGIN"); advance(9); tick()'); ns2.Preview(True); L2.execute("watch(); tick()"); ok(L2.eval("oRA2MTFrame1_1.shown"), "preview outside a raid")
print("all", n, "checks passed")
