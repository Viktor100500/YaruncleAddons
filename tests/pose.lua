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
function device() return { cam_dir = { getH = function() return 0.73 end } } end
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
motion.api = nil

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
