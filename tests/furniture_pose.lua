-- Run with LuaJIT from the checkout. Test the boundary between HF, the host
-- answer and the shared pose. The real menu and animation are checked in game.
local handlers, now, pose, last_end, held, active = {}, 1000
local enters, exits, releases = 0, 0, 0
local valid, granted, route, accept, wounded, moving = true, true, true, true, false, 0
local displacement, stop_calls, deferred = 0, 0, false
local alive, vehicle, action_return = true, nil, true
local phase = "idle"
local function check(name, result)
    assert(result, name)
    print("PASS " .. name)
end
function printf() end
function time_global() return now end
function RegisterScriptCallback(event, handler) handlers[event] = handler end
function XrrIsHosted() return true end
function XrrPlayers() return { IsLocalWounded = function() return wounded end } end
db = { actor = {alive = function() return alive end, get_attached_vehicle = function() return vehicle end,
    position = function() return {distance_to = function(_, target) return math.abs(displacement - target.x) end} end,
    is_talking = function() return false end} }
level = { actor_moving_state = function() return moving end }
trio_pose = {
    is_posed = function() return pose ~= nil end,
    phase = function() return phase end,
    start = function(kind, clips, done)
        assert(kind == "furniture" and clips.idle == "npc")
        if not accept then return false end
        pose, last_end, phase = kind, done, "idle"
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
    action_yaw = function() return nil end,
    prepare = function() active = {target = {x=0}, actor=db.actor}; return active end,
    valid = function(p) assert(p == active); return valid end,
    place = function(p)
        assert(p == active)
        if not route then return false end
        enters = enters + 1
        return true
    end,
    leave = function(p)
        assert(p == active)
        if moving ~= 0 then return false end
        exits = exits + 1
        return true
    end,
    action_plan = function() return {target={x=1}} end,
    action_valid = function() return valid end,
    action_place = function(p, a) p.action_target=a.target; displacement=1; return true end,
    action_leave = function(p)
        if not action_return then return false end
        p.action_target=nil; displacement=0; return true
    end
}
dofile("gamedata/scripts/trio_furniture_pose.script")
on_game_start()
local update = handlers.actor_on_update
local function begin()
    assert(request({section=function() return "placeable_chair" end}, "chair"))
    update()
end
check("stage 07 alone cannot substitute a ground pose", not request({section=function() return "placeable_chair" end}, "chair") and not held)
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
check("wounded player is released without relocation", not held and exits == 3 and not request({section=function() return "placeable_chair" end}, "chair"))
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

db.actor = active.actor

-- A stop can remain in an action phase while the real controller turns back.
-- Losing the reservation during that lift must neither cancel the pending
-- command nor mistake our action root for an external relocation.
granted = true
begin()
check("action starts on the furniture root", begin_action())
phase, deferred, granted = "action", true, false
before_stop = stop_calls
update()
update()
check("loss during reverse turn preserves one command", held and stop_calls == before_stop+1)
deferred, pose = false, nil
last_end("command")
check("own action lift returns through the regular root", not held and exits == 5)
last_end("command")
check("duplicate action callback cannot release twice", not held and exits == 5)

granted = true
begin()
check("second action starts", begin_action())
action_return = false
trio_pose.stop("command")
check("refused action return never falls through to outer teleport", not held and exits == 5)
action_return, displacement = true, 0

-- Finish may run before another furniture update observes an interruption.
local function exit_without_return(name, change, restore)
    begin()
    local count = exits
    change()
    trio_pose.stop("command")
    check(name, not held and exits == count)
    restore()
end
exit_without_return("relocation immediately before callback stays external",
    function() displacement=.2 end, function() displacement=0 end)
exit_without_return("dead actor is never returned",
    function() alive=false end, function() alive=true end)
exit_without_return("passenger is never returned",
    function() vehicle={} end, function() vehicle=nil end)
exit_without_return("airborne actor return is refused by leave",
    function() moving=0x80 end, function() moving=0 end)
local original_actor = db.actor
exit_without_return("replacement actor never inherits old return point",
    function() local replacement={}; for k,v in pairs(original_actor) do replacement[k]=v end; db.actor=replacement end,
    function() db.actor=original_actor end)

-- Neither side of a lying pose uses the seat/packing reservation.
local initial_releases=releases
local old_exits=exits
trio_furniture.prepare=function(o,k)
    assert(k=='bed')
    active={bed=true, actor=db.actor, target={x=0}, yaw=.4}
    return active
end
trio_furniture_motion.acquire=function()error("bed acquired a lease")end
trio_furniture_motion.is_held=function()error("bed queried a lease")end
trio_furniture_motion.occupied=function()error("bed tested occupancy")end
trio_furniture.valid=function()error("bed rechecked its prop")end
route,accept,granted,valid=true,true,false,false
assert(request({},'bed'));update()
check('bed plays on the next frame without host or prop checks',pose=='furniture' and not held)
displacement=2
trio_pose.stop('command')
last_end('command')
check('bed returns once despite displacement, with no lease operations',exits==old_exits+1 and releases==initial_releases)
