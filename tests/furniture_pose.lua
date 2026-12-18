-- Run with LuaJIT from the checkout. Test the boundary between HF, the host
-- answer and the shared pose. The real menu and animation are checked in game.
local handlers, now, pose, last_end, held, active = {}, 1000
local enters, exits, releases = 0, 0, 0
local valid, granted, route, accept, wounded, moving = true, true, true, true, false, 0
local displacement, stop_calls, deferred = 0, 0, false
local function check(name, result)
    assert(result, name)
    print("PASS " .. name)
end
function printf() end
function time_global() return now end
function RegisterScriptCallback(event, handler) handlers[event] = handler end
function XrrIsHosted() return true end
function XrrPlayers() return { IsLocalWounded = function() return wounded end } end
db = { actor = {alive = function() return true end, get_attached_vehicle = function() end,
    position = function() return {distance_to = function() return displacement end} end,
    is_talking = function() return false end} }
level = { actor_moving_state = function() return moving end }
trio_pose = {
    is_posed = function() return pose ~= nil end,
    start = function(kind, clips, done)
        assert(kind == "furniture" and clips.idle == "npc")
        if not accept then return false end
        pose, last_end = kind, done
        return true
    end,
    stop = function(reason)
        stop_calls = stop_calls + 1
        if deferred then
            assert(reason == "command", "a stationary actor must stand before releasing")
            return true
        end
        pose = nil
        last_end(reason)
    end
}
trio_furniture_motion = {
    clips = function() return {idle="npc", idle_sec=2} end,
    acquire = function()
        assert(not held)
        held = {}
        return held
    end,
    is_held = function(t) assert(t == held); return granted end,
    release = function(t)
        assert(t == held)
        releases, held = releases + 1, nil
    end
}
trio_furniture = {
    prepare = function() active = {target = {}}; return active end,
    valid = function(p) assert(p == active); return valid end,
    place = function(p)
        assert(p == active)
        if not route then return false end
        enters = enters + 1
        return true
    end,
    leave = function(p) assert(p == active); exits = exits + 1 end
}
dofile("gamedata/scripts/trio_furniture_pose.script")
on_game_start()
local update = handlers.actor_on_update
local function begin()
    assert(request({}, "chair"))
    update()
end
check("stage 07 alone cannot substitute a ground pose", not request({}, "chair") and not held)
trio_pose.kind = function() return pose end
trio_pose.ground_idle = function() return pose == "ground" end
granted = nil
begin()
check("no movement or second request while waiting", held and not pose and enters == 0 and not request({}, "bed"))
moving = 1
update()
check("movement cancels a pending request", not held and releases == 1 and exits == 0)
moving = 0
begin()
now = now + 5001
update()
check("timeout releases without playback", not held and not pose and enters == 0)
granted = true
route = false
begin()
check("obstacle after grant prevents placement", not held and enters == 0)
route, accept = true, false
begin()
check("start refused after placement rolls back", not held and not pose and exits == 1)
accept = true
begin()
local stale = last_end
check("granted pose is furniture", held and pose == "furniture" and not trio_pose.ground_idle())
trio_pose.stop("command")
check("normal exit restored position", not held and exits == 2)
begin()
stale("command")
check("old callback cannot release new chair", held and exits == 2)
valid = false
deferred = true
local before_stop = stop_calls
update()
update()
check("lost furniture starts a single shared stand-up", held and pose and stop_calls == before_stop+1)
deferred, pose = false, nil
last_end("command")
check("missing or moved object cancels", not pose and not held and exits == 3)
valid = true
begin()
valid, displacement = false, 4
update()
check("external relocation is not undone", not pose and not held and exits == 3)
valid, displacement = true, 0
begin()
wounded = true
trio_pose.stop("wounded")
check("wounded player is released without relocation", not held and exits == 3 and not request({}, "bed"))
wounded = false
begin()
granted = false
update()
check("loss of ownership cancels the running pose", not held and not pose and exits == 4)
granted = nil
begin()
db.actor = nil
handlers.actor_on_net_destroy()
check("actor teardown releases an unconfirmed place", not held and exits == 4)
