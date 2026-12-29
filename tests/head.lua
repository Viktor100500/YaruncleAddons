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
local function head(id, front, open)
    return { id = id, front = front, back = 0, open = open or false, filter = -1, shape = 0, strap = "", cloth = 0 }
end
local function suit(model, more)
    local s = { model = model, core = 1, up = 0, down = 0, hood = false, neck = { 0, 0, 0, 0 }, own = { 1, 0, 0, 0 },
                bare = true, full = true, worn = "", native = false, hoses = 0, parts = 8,
                cloth = 0, sewn = { 0, 0 }, plain = "" }
    for k, v in pairs(more or {}) do s[k] = v end
    return s
end
trio_head_data = {
    heads = { head("f07", 1), head("mono2", 1), head("sphere", 2), head("steel", 1, true) },
    helmets = { helm_battle = "sphere", helm_hardhat = "steel" },
    masks = {}, inlets = {}, shapes = 0, cloths = 0, straps = {},
    suits = { ["actors\\a\\suit"] = suit("trio_head\\a__suit"), ["actors\\a\\sealed"] = suit("trio_head\\a__sealed", { own = { 0, 0, 0, 0 }, parts = 7 }) },
}
local ltx = {
    novice_outfit = { actor_visual = "actors\\a\\suit" },
    sealed_outfit = { actor_visual = "actors\\a\\sealed" },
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

-- A character whose model has 8 parts, numbered from 1 like the engine.
local function character(outfit, helmet)
    local o = { parts = 8, visual = "actors\\a\\suit", slots = { [7] = item(outfit), [12] = item(helmet) }, hidden = {}, swaps = 0 }
    function o:item_in_slot(n) return self.slots[n] end
    function o:alive() return true end
    function o:id() return self.object_id end
    function o:clsid() return self.kind or 101 end
    function o:section() return "actor" end
    function o:get_visual_name() return self.visual end
    function o:set_visual_name(v) self.visual, self.hidden, self.swaps = v, {}, self.swaps + 1 end
    function o:get_shaders()
        local t = {}
        for id = 1, self.parts do t[id] = { texture = self.hidden[id] and HIDDEN or ("t" .. id) } end
        return t
    end
    function o:set_shader(id) self.hidden[id] = true end
    function o:reset_shader(id) self.hidden[id] = nil end
    function o:shown()
        local out = {}
        for id = 1, self.parts do if not self.hidden[id] then out[#out + 1] = id - 1 end end
        return table.concat(out, ",")
    end
    return o
end

local M = setmetatable({}, { __index = _G })
local chunk = assert(loadfile("gamedata/scripts/trio_head.script"))
setfenv(chunk, M)
chunk()

-- Local player: file order is clothes 0, own head 1, f07 2, mono2 3, sphere 4-5, steel 6,
-- cloth of the scientists' helmet 7.
db = {}
local actor = character("novice_outfit")
db.actor = actor
local generated = trio_head_data
trio_head_data = {}
setfenv(assert(loadfile("gamedata/scripts/trio_head_data.script")), trio_head_data)()
check(M.available() and M.faces_available() and #M.get_option().content==22, "release catalog with auto and 21 faces")
trio_head_data = {}
check(not M.available(), "empty catalog")
M.update()
check(actor.swaps == 0, "empty catalog leaves the actor intact")
trio_head_data = generated
check(M.available(), "generated mesh catalog detected")
M.update()
check(actor.visual == "trio_head\\a__suit", "suit model is put on")
check(actor:shown() == "0,1", "without a choice the outfit keeps its own head")
check(M.key(actor) == "own", "own head on the wire")
M.update()
check(actor.swaps == 1, "model is not reloaded on the next poll")

ui_mcm = { get = function() return "f07" end }
M.update()
check(actor:shown() == "0,2", "face picked in the menu")
ui_mcm = { get = function() return "sphere" end }
M.update()
check(actor:shown() == "0,1", "a helmet id is not accepted as a face")
ui_mcm = { get = function() return "f07" end }

actor.slots[12] = item("helm_battle")
M.update()
check(actor:shown() == "0,4,5", "closed helmet, no face")
actor.slots[12] = item("helm_hardhat")
M.update()
check(actor:shown() == "0,2,6", "open helmet over the chosen face")
ui_mcm = nil
M.update()
check(actor:shown() == "0,1,6" and M.key(actor) == "steel:own", "open helmet over the outfit's own head")
actor.slots[7], actor.visual, actor.parts = item("sealed_outfit"), "actors\\a\\sealed", 7
M.update()
check(M.key(actor) == "steel:mono2" and actor:shown() == "0,2,5", "an outfit without a head gets the faction's face")
M.apply(actor, "sealed_outfit", "own")
check(actor:shown() == "0,1", "own head asked for where there is none")
actor.slots[7], actor.visual, actor.parts = item("novice_outfit"), "actors\\a\\suit", 8
ui_mcm = { get = function() return "f07" end }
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

-- Clothes 0, hood 1, cut hood 2, neck 3-6, own head 7-10, f07 11-12, mono2 13, sphere 14-15,
-- steel 16-17, straps: shape 18-19, own head 20-21, cloth 22, hoses: loose 23, sphere 24.
local catalog=trio_head_data
local suits,heads=catalog.suits,catalog.heads
local plain=suits["actors\\a\\suit"]
suits["actors\\a\\suit"]=suit("trio_head\\a__suit",{up=1,down=1,hood=true,neck={1,1,1,1},own={1,1,1,1},parts=23})
catalog.masks,catalog.shapes,catalog.straps={steel=true},1,{"full"}
heads[1].back,heads[1].shape,heads[2].shape,heads[4].back,heads[4].strap=1,1,1,1,"full"
actor.parts=23;actor:set_visual_name("actors\\a\\suit")
local hooded=suits["actors\\a\\suit"]
local function shows(value,parts,label) M.apply(actor,"novice_outfit",value);check(actor:shown()==parts,label..": "..actor:shown()) end
shows("own","0,1,7,8","own head under its hood, the back hidden")
shows("f07","0,1,3,11","another face under the hood, with lining")
shows("steel:own","0,1,7,8,16,20","mask on the own head, its strap around that head")
shows("steel:f07","0,1,3,11,16,18","mask on another face, strap for its shape")
shows("sphere","0,2,5,6,14,15","hard helmet: hood down, knitted neck")
hooded.full=false;catalog.masks={}
shows("steel:own","0,2,5,6,7,9,16,17,20,21","helmet on a head without a neck behind")
hooded.full=true
shows("steel:own","0,2,7,8,9,10,16,17,20,21","helmet on a whole head")
catalog.masks={sphere=true}
shows("sphere","0,1,8,14,15","closed mask over the own neck")
hooded.bare=false
shows("sphere","0,1,5,14,15","closed mask over a balaclava gets the knitted neck")
hooded.bare=true
hooded.worn="sphere"
M.apply(actor,"novice_outfit","sphere")
check(actor.visual=="actors\\a\\suit","the original model already wears this mask")
hooded.worn="steel"
M.apply(actor,"novice_outfit","steel:own")
check(actor.visual=="actors\\a\\suit","the original model already wears this open mask")
M.apply(actor,"novice_outfit","steel:f07")
check(actor.visual=="actors\\a\\suit","matching equipment retains original face")
hooded.worn=""
-- An air hose goes into the raised hood, to the mask in place of its filter, or without
-- a hood to the collar.
hooded.hoses,hooded.parts,catalog.inlets,heads[3].filter=1,26,{sphere=1},1
actor.parts=26;actor:set_visual_name("actors\\a\\suit")
shows("sphere","0,1,8,14,24","hose joins the mask, filter hidden")
shows("own","0,1,7,8,23","hose goes into the hood without a mask")
shows("steel:f07","0,2,3,4,11,12,16,17,18,19,25","hose goes to the collar without a hood")
actor.parts=24

actor:set_visual_name("actors\\a\\suit");M.apply(actor,"novice_outfit","f07")
check(actor.visual=="actors\\a\\suit","a model with other parts is not used")
-- The cloth mask has no parts of its own: every mesh of a face has one, 23-24 for that of
-- f07 and 25-26 for that of mono2, then 27-28 for the outfit's own head, cowl 29. Under a
-- hood that stays up there are only the front halves.
hooded.hoses,catalog.inlets,heads[3].filter=0,{},-1
heads[5]=head("clothmask",0,true);catalog.helmets.helm_cloth_mask="clothmask"
heads[1].cloth,heads[2].cloth,catalog.cloths,catalog.masks=1,2,2,{clothmask=true}
hooded.cloth,hooded.sewn,hooded.parts=3,{1,0},26
actor.parts=26;actor:set_visual_name("actors\\a\\suit")
shows("clothmask:own","0,1,7,8,24","cloth mask for the own head")
shows("clothmask:f07","0,1,3,11,22","cloth mask for the picked face")
shows("clothmask:mono2","0,1,3,13,23","cloth mask for a face on another mesh")
shows("f07","0,1,3,11","no cloth mask without the item")
hooded.cloth,hooded.sewn,hooded.plain,hooded.parts=0,{0,0},"mono2",25
actor.parts=25;actor:set_visual_name("actors\\a\\suit")
shows("clothmask:own","0,1,3,13,23","no cloth mask over a balaclava, a bare face instead")
shows("own","0,1,7,8","the balaclava stays without the mask")
hooded.hood,hooded.cloth,hooded.sewn,hooded.plain,hooded.parts=false,3,{1,1},"",29
actor.parts=29;actor:set_visual_name("actors\\a\\suit")
shows("clothmask:own","0,1,7,8,9,10,26,27","without a hood its straps are seen behind")
shows("clothmask:mono2","0,1,3,4,13,24,25","the same on a picked face")
hooded.worn="clothmask"
M.apply(actor,"novice_outfit","clothmask:own")
check(actor.visual=="actors\\a\\suit","the novice's own mask stays the original")
heads[5],catalog.helmets.helm_cloth_mask,catalog.cloths,heads[1].cloth,heads[2].cloth=nil,nil,0,0,0

suits["actors\\a\\suit"],catalog.masks,catalog.shapes,catalog.straps,catalog.inlets=plain,{},0,{},{}
heads[1].back,heads[4].back,heads[3].filter=0,0,-1
actor.parts=8;actor:set_visual_name("actors\\a\\suit")

-- Native soft heads keep the complete original donor, including hood and mask.
ltx.actor={visual="actors\\default"}
ltx.cloak={actor_visual="actors\\cloak"}
trio_head_data.suits["actors\\cloak"]=suit("trio_head\\cloak",{native=true})
ui_mcm=nil
local cloak=character("cloak")
cloak.visual="actors\\default"
M.apply(cloak,nil,"-")
cloak.visual="actors\\cloak"
db.actor=cloak
M.update()
check(cloak.visual=="actors\\cloak" and cloak.swaps==0,"native hood stays intact at login")
check(M.key(cloak)=="own","native outfit keeps its own head")
cloak.slots[12]=item("helm_battle");M.update()
check(cloak.visual=="trio_head\\cloak","native outfit accepts helmet")
cloak.slots[12]=nil;M.update()
check(cloak.visual=="actors\\cloak","removing helmet restores full native hood")
M.update();check(cloak.swaps==2,"native polling avoids reload")
cloak.slots[7]=nil;M.update()
check(cloak.visual=="actors\\default","native binding restores actor on outfit removal")
cloak.visual="actors\\cloak";cloak.slots[7]=item("cloak");M.update()
cloak.slots[7]=item("novice_outfit");M.update()
check(cloak.visual=="trio_head\\a__suit" and cloak:shown()=="0,1","native to integrated outfit")
cloak.slots[7]=item("cloak");M.update()
check(cloak.visual=="actors\\cloak","integrated to native restores donor")
ui_mcm={get=function() return "f07" end};M.update()
check(cloak.visual=="trio_head\\gaze\\cloak" and cloak:shown()=="0,2","a picked face is shown on a native outfit")
cloak.visual="actors\\foreign";M.update()
check(cloak.visual=="actors\\foreign","native does not overwrite external model")
-- Visible part transitions reset hidden shaders in actor and first-person legs.
local legs={};function actor:get_legs_shaders() local t={} for i=1,8 do t[i]={texture=legs[i] and HIDDEN or "leg"} end return t end
function actor:set_legs_shader(i) legs[i]=true end
function actor:reset_legs_shader(i) legs[i]=nil end
db.actor=actor;actor.visual="actors\\a\\suit"
M.apply(actor,"novice_outfit","f07")
check(legs[2] and not legs[3],"face hides the own head in legs")
M.apply(actor,"novice_outfit","sphere")
check(legs[2] and legs[3] and not legs[5],"helmet resets visible leg shaders")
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
        GetPeerLocalIdAt = function(_,i) return peers[i].local_id end,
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
check(avatar_c:shown() == "0,4,5", "host shows the other friend's helmet")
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
for _,bad in ipairs({"sphere:f07","f07:mono2","steel:sphere","steel","steel:bogus","sphere:mono2:foo","sphere:own","own:f07","mono2:own"}) do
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
    check(avatar_b.visual=="trio_head\\gaze\\a__suit","valid binding before "..failure)
    if failure=="reverse" then owners[2]="99"
    elseif failure=="npc" then avatar_b.kind=42
    elseif failure=="duplicate" then forward["3"]=2
    else missing=true end
    M.update()
    check(avatar_b.visual=="actors\\a\\suit","reject and restore "..failure)
end
peers[1].local_id=2
M.update()
check(avatar_b.visual=="trio_head\\gaze\\a__suit","roster works without dummy API")
peers[2].local_id=2;M.update()
check(avatar_b.visual=="actors\\a\\suit","reject duplicate roster ID")
peers[1].local_id=nil;peers[2].local_id=nil
missing=false;owners[2]="2";forward={};avatar_b.kind=101
M.update()
local old=avatar_b
avatar_b=character("novice_outfit");avatar_b.object_id=2;avatar_b.kind=42
M.update()
check(avatar_b.swaps==0,"reused ID pointing at NPC remains untouched")
check(old.visual=="trio_head\\gaze\\a__suit","despawned reference not mutated")

-- Matching zero/nil/numeric IDs cannot establish ownership, even if the forward API accepts them.
avatar_b=character("novice_outfit");avatar_b.object_id=2;owners[2]="0";forward["0"]=2
peers={{nick="host",netid="0",host=true,outfit="novice_outfit"}}
M.update();check(avatar_b.swaps==0,"matching zero netids rejected")
peers[1].netid=nil;owners[2]=nil
M.update();check(avatar_b.swaps==0,"matching nil netids rejected")
peers[1].netid=2;owners[2]=2
M.update();check(avatar_b.swaps==0,"numeric netid rejected without lossy conversion")

print("PASS head " .. count)
