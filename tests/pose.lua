-- Run from the copy root: luajit tests/pose.lua. Engine stubs only; no game, no network.
local calls, tips, cb = {}, {}, {}
local S = {}  -- world state the stubs read

local clock = 10000
local function reset(w)
    S = { alive = true, wounded = false, session = true, vehicle = false, talking = false,
          mstate = 0, cam = 0, now = clock + 10000 }
    clock = S.now
    for k, v in pairs(w or {}) do S[k] = v end
    for i = #calls, 1, -1 do calls[i] = nil end
    for i = #tips, 1, -1 do tips[i] = nil end
end

local actor = {
    alive = function() return S.alive end,
    set_actor_direction = function(_, yaw, pitch)
        S.direction_calls = (S.direction_calls or 0) + 1
        S.direction_yaw, S.direction_pitch, S.direction_cam = yaw, pitch, S.cam
    end,
    get_attached_vehicle = function() return S.vehicle and {} or nil end,
    is_talking = function() return S.talking end,
}
db = { actor = actor }
bit = require("bit")
DIK_keys = { DIK_END = 207 }
function printf() end
function time_global() return S.now end
function device() return { cam_dir = { getH = function() return 0.73 end, getP = function() return 0.10 end } } end
function RegisterScriptCallback(name, f) cb[name] = f end
function XrrIsHosted() return S.session end
function XrrIsConnected() return false end
local facade = {
    IsLocalWounded = function() return S.wounded end,
    SendPeerGesture = function(_, base, edge) calls[#calls + 1] = "gesture:" .. base .. ":" .. edge end,
    SendPeerAnim = function(_, m, d) calls[#calls + 1] = "anim:" .. m .. ":" .. d end,
}
function XrrPlayers() return facade end
level = {
    actor_moving_state = function() return S.mstate end,
    get_active_cam = function() return S.cam end,
    set_active_cam = function(c) calls[#calls + 1] = "cam:" .. c; S.cam = c end,
}
game = { translate_string = function(id) return id end }
news_manager = { send_tip = function(_, text) tips[#tips + 1] = text end }
local motion = { BASE = "test_sit", avail = true }
function motion.available() return motion.avail, "off" end
function motion.clips()
    if motion.api == "anim" then
        return { enter = "in", idle = "idle", exit = "out", enter_sec = 2.37, exit_sec = 2.37, api = "anim" }
    end
    return { base = "test_sit", enter = "test_sit_in", idle = "test_sit_idle", exit = "test_sit_out", api = "gesture" }
end
for _, n in ipairs({ "play_local", "tick_local", "stop_local", "reset_local" }) do
    motion[n] = function() if n ~= "tick_local" then calls[#calls + 1] = "local:" .. n end end
end
trio_pose_motion = motion

local mcm_values = {}
ui_mcm = { get = function(path)
    assert(path == "trio_pose/keybind", "pose must keep its original MCM path")
    return mcm_values[path]
end }
dofile("gamedata/scripts/trio_pose.script")
on_game_start()

local fails = 0
local function check(name, cond, extra)
    if not cond then fails = fails + 1 end
    print(("%s %s%s"):format(cond and "PASS" or "FAIL", name, cond and "" or (" | " .. tostring(extra))))
end
local function joined() return table.concat(calls, ",") end
local function press() S.now = S.now + 1000; cb.on_key_press(207) end

-- 1. sit, stand: one network call per transition, camera there and back
reset()
press()
check("sit: one ENTER then camera", joined() == "gesture:test_sit:0,cam:2", joined())
check("sit: posed", is_posed())
check("free camera initial tilt preserves yaw", S.direction_calls == 1 and S.direction_cam == 2
    and S.direction_yaw == -0.73 and S.direction_pitch == 0.48)
press()
check("stand: one EXIT then camera back", joined() == "gesture:test_sit:0,cam:2,gesture:test_sit:2,cam:0", joined())
check("stand: not posed", not is_posed())

-- 2. repeated cancel is safe
reset()
press()
stop("move"); stop("move"); stop("command")
local exits = 0
for _, c in ipairs(calls) do if c == "gesture:test_sit:2" then exits = exits + 1 end end
check("double cancel: one EXIT", exits == 1, joined())

-- 3. wounded: the wounded camera is not touched, state dropped
reset()
press()
S.wounded = true; S.cam = 1          -- xrRazom sets look-at on going down
local n = #calls
cb.actor_on_update()
local touched = false
for i = n + 1, #calls do if calls[i]:sub(1, 4) == "cam:" then touched = true end end
check("wounded: posed dropped", not is_posed())
check("wounded: camera untouched", not touched and S.cam == 1, joined())
check("wounded: sit refused", (function() press(); return not is_posed() and tips[#tips] == "st_trio_pose_wounded" end)())

-- 4. movement lifts the pose and the camera
reset()
press()
S.mstate = 1                         -- mcFwd
cb.actor_on_update()
check("move: cancelled", not is_posed() and joined() == "gesture:test_sit:0,cam:2,gesture:test_sit:2,cam:0", joined())

-- 5. refusals send nothing
local cases = {
    { "no session", { session = false }, "st_trio_pose_no_session" },
    { "dead", { alive = false }, "st_trio_pose_dead" },
    { "vehicle", { vehicle = true }, "st_trio_pose_vehicle" },
    { "talking", { talking = true }, "st_trio_pose_busy" },
    { "moving", { mstate = 2 }, "st_trio_pose_moving" },
}
for _, c in ipairs(cases) do
    reset(c[2]); press()
    check("refuse " .. c[1], #calls == 0 and not is_posed() and tips[#tips] == c[3], joined() .. " " .. tostring(tips[#tips]))
end
reset(); motion.avail = false; press(); motion.avail = true
check("refuse unavailable motion", #calls == 0 and tips[#tips] == "st_trio_pose_no_motion")

-- 6. hit stands up; death and level change drop quietly / cleanly
reset(); press(); cb.actor_on_hit_callback(nil, 0.1)
check("hit: EXIT + camera back", not is_posed() and joined():find("gesture:test_sit:2,cam:0", 1, true) ~= nil, joined())
reset(); press(); S.alive = false; cb.actor_on_before_death()
check("death: no EXIT, no camera", not is_posed() and joined() == "gesture:test_sit:0,cam:2", joined())
reset(); press(); cb.on_before_level_changing()
check("level change: EXIT + camera back", not is_posed() and joined():find("gesture:test_sit:2,cam:0", 1, true) ~= nil, joined())
reset(); press(); S.session = false; cb.actor_on_update()
check("session lost: dropped, no EXIT, camera back", not is_posed() and joined() == "gesture:test_sit:0,cam:2,cam:0", joined())
reset(); press(); cb.actor_on_net_destroy()
check("net destroy: state cleared", not is_posed())

-- 7. camera the player changed meanwhile is kept; third person already is left alone
reset(); press(); S.cam = 1; press()
check("camera changed by player is kept", S.cam == 1 and joined() == "gesture:test_sit:0,cam:2,gesture:test_sit:2", joined())
reset({ cam = 2 }); press(); press()
check("existing free camera direction untouched", S.direction_calls == nil)
check("already third person: untouched", joined() == "gesture:test_sit:0,gesture:test_sit:2" and S.cam == 2, joined())
reset({ cam = 1 }); press(); press()
check("look-at: free-look then restore", S.cam == 1 and joined() == "gesture:test_sit:0,cam:2,gesture:test_sit:2,cam:1", joined())

-- 8. anim api (the chosen NPC clip set): one peer set + one local play per transition,
-- timers do in -> idle, the idle is refreshed, a forced end shortens the avatar's override
motion.api = "anim"
reset(); press()
check("anim enter: peer in + local play + camera", joined() == "anim:in:2.37,local:play_local,cam:2", joined())
S.now = S.now + 1000; cb.actor_on_update()
check("anim: nothing before the in clip ends", #calls == 3, joined())
S.now = S.now + 1300; cb.actor_on_update()
check("anim: idle after the in clip", calls[4] == "anim:idle:1.6" and #calls == 4, joined())
S.now = S.now + 1000; cb.actor_on_update()
check("anim: idle refreshed", calls[5] == "anim:idle:1.6" and #calls == 5, joined())
press()
check("anim stand: camera held for visible out", S.cam == 2 and is_posed(), joined())
S.now = S.now + 2370; cb.actor_on_update()
check("anim stand: out clip + local stop + camera", joined():sub(-47) == "anim:out:2.37,local:stop_local,cam:0" or
    (calls[6] == "anim:out:2.37" and calls[7] == "local:stop_local" and calls[8] == "cam:0"), joined())
check("anim stand: not posed", not is_posed())
reset(); press(); S.mstate = 1; cb.actor_on_update()
check("anim move: avatar override shortened, local reset",
    calls[4] == "anim:in:0" and calls[5] == "local:reset_local" and calls[6] == "cam:0", joined())
reset(); press(); S.wounded = true; S.cam = 1; cb.actor_on_update()
check("anim wounded: shortened, wounded camera untouched", calls[4] == "anim:in:0" and S.cam == 1 and not is_posed(), joined())
reset(); press(); S.alive = false; cb.actor_on_before_death()
check("anim death: nothing sent, local reset", not is_posed() and joined() == "anim:in:2.37,local:play_local,cam:2,local:reset_local", joined())
reset(); press(); stop("command"); stop("command"); stop("move")
local outs = 0
for _, c in ipairs(calls) do if c == "anim:out:2.37" then outs = outs + 1 end end
check("anim double cancel: one out", outs == 1, joined())
S.now = S.now + 2370; cb.actor_on_update()
reset(); press(); stop("command"); S.wounded = true; S.cam = 1; cb.actor_on_update()
check("wounded during out: cancel out and preserve camera",
    not is_posed() and S.cam == 1 and calls[#calls - 1] == "anim:out:0", joined())
-- Both kinds share the same lifecycle. The caller owns a rejected reservation.
local ended = {}
local function release(reason)
    ended[#ended + 1] = reason
    check("state cleared before release", not is_posed() and kind() == nil and phase() == nil)
end
local furniture = {enter="lower", enter_sec=1, idle="rest", idle_sec=6, exit="rise", exit_sec=1.5}
reset()
check("invalid clips refused", not start("furniture", {idle="rest"}, release) and #ended == 0 and #calls == 0)
check("begin furniture", start("furniture", furniture, release) and kind() == "furniture" and phase() == "enter")
check("busy refuses a second pose", not start() and #ended == 0)
furniture.idle = "other"
S.now = S.now + 1050; cb.actor_on_update()
check("independent furniture idle", not ground_idle() and phase() == "idle" and calls[4] == "anim:rest:1.6", joined())
press()
check("End keeps reservation through exit", phase() == "exit" and #ended == 0 and S.cam == 2)
S.now = S.now + 1500; cb.actor_on_update()
check("one release at exit", ended[1] == "command" and not stop("cancel") and #ended == 1 and S.cam == 0)
reset()
check("optional transitions", start("furniture", {idle="rest",idle_sec=6}, release) and phase() == "idle")
cb.actor_on_net_destroy(); cb.actor_on_first_update()
check("destroy followed by load releases once", #ended == 2 and ended[2] == "destroy")
reset(); start("furniture", furniture, release); stop("command")
S.wounded = true; S.cam = 1; cb.actor_on_update()
check("wound overrides exit", #ended == 3 and ended[3] == "wounded" and S.cam == 1)

-- Only the three vector operations used for the camera, with a controllable wall.
local V = {}
function vector() return setmetatable({}, {__index=V}) end
function V:set(x,y,z) self.x,self.y,self.z=x,y,z; return self end
function V:setHP(h,p) return self:set(-math.sin(h)*math.cos(p),math.sin(p),math.cos(h)*math.cos(p)) end
function V:mul(d) return self:set(self.x*d,self.y*d,self.z*d) end
function V:add(b) return self:set(self.x+b.x,self.y+b.y,self.z+b.z) end
actor.position = function() return vector():set(0,0,0) end
function get_console()
    return {get_float=function(_,k) return k=="mouse_sens" and 0.1 or 1 end, get_bool=function() return false end,
        get_integer=function(_,k) assert(k=="show_actor_body"); return S.body or 0 end,
        execute=function(_,cmd) S.body=assert(tonumber(cmd:match("^show_actor_body (%d)$"))) end}
end
local function noop() end
function ray_pick()
    return {set_flags=noop, set_ignore_object=noop, set_range=noop, set_position=noop, set_direction=noop,
            query=function() return S.wall ~= nil end, get_distance=function() return S.wall end}
end
level.set_cam_custom_position_direction = function(eye, rot, smoothing, hands)
    -- Camera 2 ignores actor effectors in ActorCameras.cpp. Catch it here too.
    if S.cam==0 then S.eye, S.rot, S.hands = eye, rot, hands end
end
level.remove_cam_custom_position_direction = function() S.removed = (S.removed or 0) + 1 end
level.is_input_captured = function() return S.ui end
local function radius()
    return math.sqrt(S.eye.x^2 + (S.eye.y - 0.50)^2 + S.eye.z^2)
end
reset(); press()
check("world body without first-person hands", S.cam==0 and S.body==1 and S.hands==false)
check("ground entering, hidden", kind()=="ground" and phase()=="enter" and not ground_idle())
S.now = S.now + 2500; cb.actor_on_update(); cb.actor_on_update()
check("ground camera radius in metres", ground_idle() and math.abs(radius()-1.85)<0.001, radius())
local h = S.rot.x
S.ui = true; cb.on_before_mouse_move(300, 0, false, {}); cb.actor_on_update()
check("UI cannot orbit", S.rot.x == h)
S.ui = false; local flags = {}; cb.on_before_mouse_move(300, 0, false, flags); cb.actor_on_update()
check("orbit does not turn actor", flags.ret_value==true)
check("mouse orbits without changing radius", S.rot.x ~= h and math.abs(radius()-1.85)<0.001)
S.wall = 1.15; cb.actor_on_update()
check("collision limits radius", math.abs(radius()-0.99)<0.001)
S.wounded = true; S.cam = 1; cb.actor_on_update(); cb.actor_on_update()
check("wound restores body, removes only our effector once", S.body == 0 and S.removed == 1 and S.cam == 1 and not ground_idle())
reset({cam=2, body=2}); press()
check("existing orbit direction kept in world space", S.cam==0 and S.body==1 and S.rot.x==0.73 and S.rot.y==0.10)
stop("move")
check("restore original body and camera after movement", S.cam==2 and S.body==2 and S.removed==1)
reset({cam=1, body=1}); press(); press(); S.now=S.now+2500; cb.actor_on_update()
check("End restores original look-at", S.cam==1 and S.body==1 and S.removed==1)
reset(); press(); S.cam=2; S.body=2; cb.actor_on_update(); stop("cancel")
check("preserve an external camera and body change", S.cam==2 and S.body==2 and S.removed==1)
reset(); press(); S.alive=false; cb.actor_on_before_death()
check("leave the death camera, restore body draw mode", S.body==0 and not S.removed and not is_posed())
reset(); press(); cb.actor_on_net_destroy()
check("no body override left after destroy", S.body==0 and not is_posed())
motion.api = nil

-- The shared page keeps the native key path; the consumer reads changes immediately.
reset()
mcm_values["trio_pose/keybind"] = 23
press()
check("saved custom key: End ignored", not is_posed() and #calls == 0)
S.now = S.now + 1000; cb.on_key_press(23)
check("saved custom key: pose consumer uses I", is_posed())
stop("cancel")
mcm_values["trio_pose/keybind"] = 207
press()
check("reset key: pose consumer uses End immediately", is_posed())
stop("cancel")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
