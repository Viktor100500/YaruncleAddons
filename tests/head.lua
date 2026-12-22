-- Run from the copy root: luajit tests/head.lua. Engine stubs only; no game, no network.
local count = 0
local function check(condition, label)
    count = count + 1
    assert(condition, label)
end

local clock = 1000
function time_global() return clock end
function RegisterScriptCallback() end
function printf() end

local HIDDEN = "trio\\invisible"
trio_head_data = {
    heads = { { id = "f07", parts = 1, face = false }, { id = "mono2", parts = 1, face = false },
              { id = "sphere", parts = 2, face = false }, { id = "steel", parts = 1, face = true } },
    helmets = { helm_battle = "sphere", helm_hardhat = "steel" },
    suits = { ["actors\\a\\suit"] = { model = "trio_head\\a__suit", body = 2, neck = { 1 } } },
}
local ltx = {
    novice_outfit = { actor_visual = "actors\\a\\suit" },
    exo_outfit = { actor_visual = "actors\\a\\suit", helmet_avaliable = false },
}
function system_ini()
    return {
        section_exist = function(_, s) return ltx[s] ~= nil end,
        line_exist = function(_, s, k) return ltx[s] ~= nil and ltx[s][k] ~= nil end,
        r_bool = function(_, s, k) return ltx[s][k] end,
        r_string = function(_, s, k) return ltx[s][k] end,
    }
end
function get_actor_true_community() return "actor_monolith" end

local function item(section) return section and { section = function() return section end } or nil end

-- A character whose model has `body` + 5 head parts, numbered from 1 like the engine.
local function character(outfit, helmet)
    local o = { visual = "actors\\a\\suit", slots = { [7] = item(outfit), [12] = item(helmet) }, hidden = {}, swaps = 0 }
    function o:item_in_slot(n) return self.slots[n] end
    function o:alive() return true end
    function o:id() return self.object_id end
    function o:clsid() return self.kind or 101 end
    function o:section() return "actor" end
    function o:get_visual_name() return self.visual end
    function o:set_visual_name(v) self.visual, self.hidden, self.swaps = v, {}, self.swaps + 1 end
    function o:get_shaders()
        local t = {}
        for id = 1, 7 do t[id] = { texture = self.hidden[id] and HIDDEN or ("t" .. id) } end
        return t
    end
    function o:set_shader(id) self.hidden[id] = true end
    function o:reset_shader(id) self.hidden[id] = nil end
    function o:shown()
        local out = {}
        for id = 1, 7 do if not self.hidden[id] then out[#out + 1] = id - 1 end end
        return table.concat(out, ",")
    end
    return o
end

local M = setmetatable({}, { __index = _G })
local chunk = assert(loadfile("gamedata/scripts/trio_head.script"))
setfenv(chunk, M)
chunk()

-- Local player: file order is body 0-1, f07 2, mono2 3, sphere 4-5, steel 6.
db = {}
local actor = character("novice_outfit")
db.actor = actor
local generated = trio_head_data
trio_head_data = {}
setfenv(assert(loadfile("gamedata/scripts/trio_head_data.script")), trio_head_data)()
check(not M.available(), "source package has no generated meshes")
M.update()
check(actor.swaps == 0, "source package leaves the actor intact")
trio_head_data = generated
check(M.available(), "generated mesh catalog detected")
M.update()
check(actor.visual == "trio_head\\a__suit", "suit model is put on")
check(actor:shown() == "0,3", "monolith face by default, body neck skin hidden")
M.update()
check(actor.swaps == 1, "model is not reloaded on the next poll")

ui_mcm = { get = function() return "f07" end }
M.update()
check(actor:shown() == "0,2", "face picked in the menu")
ui_mcm = { get = function() return "sphere" end }
M.update()
check(actor:shown() == "0,3", "a helmet id is not accepted as a face")
ui_mcm = { get = function() return "f07" end }

actor.slots[12] = item("helm_battle")
M.update()
check(actor:shown() == "0,1,4,5", "closed helmet with the neck skin, no face")
trio_head_data.suits["actors\\a\\suit"].collar=true
M.update()
check(actor:shown() == "0,4,5", "generated collar hides old neck for closed helmet")
trio_head_data.suits["actors\\a\\suit"].collar=nil
M.update()
check(actor:shown() == "0,1,4,5", "RC6 catalog without collar retains closed-helmet neck")
actor.slots[12] = item("helm_hardhat")
M.update()
check(actor:shown() == "0,2,6", "open helmet over the chosen face")
actor.slots[12] = item("helm_unknown")
M.update()
check(actor.visual == "actors\\a\\suit", "unknown helmet keeps the outfit model")
actor.slots[12] = nil
M.update()
check(actor:shown() == "0,2", "bare head again")

actor.visual = "actors\\other\\mask"
actor.swaps = 0
M.update()
check(actor.visual == "actors\\other\\mask" and actor.swaps == 0, "a model set by another mod is left alone")

local exo = character("exo_outfit")
M.apply(exo, "exo_outfit", "f07")
check(exo.visual == "actors\\a\\suit", "built-in helmet suits are not touched")

-- Native soft heads keep the complete original donor, including hood and mask.
ltx.actor={visual="actors\\default"}
ltx.cloak={actor_visual="actors\\cloak"}
trio_head_data.suits["actors\\cloak"]={model="trio_head\\cloak",body=2,neck={1},native=true}
local cloak=character("cloak")
cloak.visual="actors\\cloak"
db.actor=cloak
M.update()
check(cloak.visual=="actors\\cloak" and cloak.swaps==0,"native hood stays intact at login")
check(M.key(cloak)=="f07","native face wire protocol unchanged")
cloak.slots[12]=item("helm_battle");M.update()
check(cloak.visual=="trio_head\\cloak","native outfit accepts helmet")
cloak.slots[12]=nil;M.update()
check(cloak.visual=="actors\\cloak","removing helmet restores full native hood")
M.update();check(cloak.swaps==2,"native polling avoids reload")
cloak.slots[7]=nil;M.update()
check(cloak.visual=="actors\\default","native binding restores actor on outfit removal")
cloak.visual="actors\\cloak";cloak.slots[7]=item("cloak");M.update()
cloak.slots[7]=item("novice_outfit");M.update()
check(cloak.visual=="trio_head\\a__suit" and cloak:shown()=="0,2","native to integrated outfit keeps selected face")
cloak.slots[7]=item("cloak");M.update()
check(cloak.visual=="actors\\cloak","integrated to native restores donor")
cloak.visual="actors\\foreign";M.update()
check(cloak.visual=="actors\\foreign","native does not overwrite external model")
-- Visible part transitions reset hidden shaders in actor and first-person legs.
local legs={};function actor:get_legs_shaders() local t={} for i=1,7 do t[i]={texture=legs[i] and HIDDEN or "leg"} end return t end
function actor:set_legs_shader(i) legs[i]=true end
function actor:reset_legs_shader(i) legs[i]=nil end
db.actor=actor;actor.visual="actors\\a\\suit"
M.apply(actor,"novice_outfit","f07")
check(legs[2] and not legs[3],"face hides body neck in legs")
M.apply(actor,"novice_outfit","sphere")
check(not legs[2] and legs[3] and not legs[5],"helmet resets visible leg shaders")
M.apply(actor,"novice_outfit","steel:f07")
check(legs[2] and not legs[3] and not legs[7],"open helmet resets face and legs")

-- Co-op: variables are shared through a fake xrRazom with a host, "me" and two friends.
clsid={xrr_avatar=101}
local vars = {}
local owners={[2]="2",[3]="3"}
local dummy=true
local forward={}
local missing=false
local avatar_b, avatar_c = character("novice_outfit"), character("novice_outfit")
avatar_b.object_id,avatar_c.object_id=2,3
avatar_b.object_id,avatar_c.object_id=2,3
level = { object_by_id = function(id) return id == 2 and avatar_b or id == 3 and avatar_c or nil end }
local peers = { { nick = "bob", netid = "2", outfit = "novice_outfit" }, { nick = "cat", netid = "3", outfit = "novice_outfit" } }
XrrIsHosted = function() return true end
XrrIsHost = function() return true end
XrrPlayers = function()
    return {
        GetPeerCount = function() return #peers end,
        GetPeerNicknameAt = function(_, i) return peers[i].nick end,
        GetPeerNetidAt = function(_, i) return peers[i].netid end,
        IsPeerHostAt = function(_, i) return peers[i].host or false end,
        GetPeerOutfitAt = function(_, i) return peers[i].outfit end,
        SetPeerVar = function(_, k, v) vars["self:" .. k] = v end,
        GetPeerVar = function(_, k) return vars["self:" .. k] end,
        SetPeerVarOf = function(_, nick, k, v) vars[nick .. ":" .. k] = v end,
        GetPeerVarOf = function(_, nick, k) return vars[nick .. ":" .. k] end,
        PeerAvatarId = function(_, netid) return forward[netid] or tonumber(netid) end,
        PlayerDummyPeerNetid = function(_, id) if missing then error("not exposed") end return owners[id] end,
        IsPlayerDummy = function() return dummy end,
    }
end
actor.visual = "actors\\a\\suit"
vars["bob:trio_head"] = "steel:f07"
vars["cat:trio_head"] = "sphere"
clock = clock + 10000
M.update()
check(avatar_b:shown() == "0,2,6", "host shows a friend's open helmet and face")
check(avatar_c:shown() == "0,1,4,5", "host shows the other friend's helmet")
check(vars["bob:trio_head_host"] == "f07", "host publishes its own head")
check(vars["bob:trio_head_cat"] == "sphere" and vars["cat:trio_head_bob"] == "steel:f07", "host relays between friends")

-- The same from a friend's side: it sees only variables set on itself.
peers = { { nick = "host", netid = "2", host = true, outfit = "novice_outfit" }, { nick = "cat", netid = "3", outfit = "novice_outfit" } }
XrrIsHost = function() return false end
vars = { ["self:trio_head_host"] = "mono2", ["self:trio_head_cat"] = "-" }
avatar_b, avatar_c = character("novice_outfit"), character("novice_outfit")
avatar_b.object_id,avatar_c.object_id=2,3
avatar_c.visual = "trio_head\\a__suit"
clock = clock + 10000
M.update()
check(vars["self:trio_head"] == "f07", "friend publishes its head")
check(avatar_b:shown() == "0,3", "friend shows the host's face")
check(avatar_c.visual == "actors\\a\\suit", "'-' gives the avatar its own model back")

-- Reject invalid combinations instead of displaying two heads or an empty helmet.
for _,bad in ipairs({"sphere:f07","f07:mono2","steel:sphere","steel","steel:bogus","sphere:mono2:foo"}) do
    M.apply(actor,"novice_outfit","steel:f07")
    M.apply(actor,"novice_outfit",bad)
    check(actor.visual=="actors\\a\\suit","invalid key restores original: "..bad)
end
M.apply(actor,"novice_outfit","steel:f07")
M.apply(actor,"exo_outfit","sphere")
check(actor.visual=="actors\\a\\suit","unsupported built-in helmet restores body")

-- Identity failures must release only our previous model, including missing APIs.
vars["self:trio_head_host"]="steel:f07"
for _,failure in ipairs({"reverse","npc","duplicate","api"}) do
    owners[2]="2"; dummy=true; missing=false; forward={}; avatar_b.kind=101
    M.update()
    check(avatar_b.visual=="trio_head\\a__suit","valid binding before "..failure)
    if failure=="reverse" then owners[2]="99"
    elseif failure=="npc" then avatar_b.kind=42
    elseif failure=="duplicate" then forward["3"]=2
    else missing=true end
    M.update()
    check(avatar_b.visual=="actors\\a\\suit","reject and restore "..failure)
end
missing=false;owners[2]="2";forward={};avatar_b.kind=101
M.update()
local old=avatar_b
avatar_b=character("novice_outfit");avatar_b.object_id=2;avatar_b.kind=42
M.update()
check(avatar_b.swaps==0,"reused ID pointing at NPC remains untouched")
check(old.visual=="trio_head\\a__suit","despawned reference not mutated")

-- Matching zero/nil/numeric IDs cannot establish ownership, even if the forward API accepts them.
avatar_b=character("novice_outfit");avatar_b.object_id=2;owners[2]="0";forward["0"]=2
peers={{nick="host",netid="0",host=true,outfit="novice_outfit"}}
M.update();check(avatar_b.swaps==0,"matching zero netids rejected")
peers[1].netid=nil;owners[2]=nil
M.update();check(avatar_b.swaps==0,"matching nil netids rejected")
peers[1].netid=2;owners[2]=2
M.update();check(avatar_b.swaps==0,"numeric netid rejected without lossy conversion")

print("PASS head " .. count)
