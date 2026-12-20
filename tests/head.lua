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

-- Co-op: variables are shared through a fake xrRazom with a host, "me" and two friends.
local vars = {}
local avatar_b, avatar_c = character("novice_outfit"), character("novice_outfit")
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
        PeerAvatarId = function(_, netid) return tonumber(netid) end,
        IsPlayerDummy = function() return true end,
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
avatar_c.visual = "trio_head\\a__suit"
clock = clock + 10000
M.update()
check(vars["self:trio_head"] == "f07", "friend publishes its head")
check(avatar_b:shown() == "0,3", "friend shows the host's face")
check(avatar_c.visual == "actors\\a\\suit", "'-' gives the avatar its own model back")

print("PASS head " .. count)
