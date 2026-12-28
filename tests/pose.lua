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
    direction = function() return {getH=function() return -(S.direction_yaw or 0) end} end,
    position = function() return {x=0,y=0,z=0} end,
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
function device() return { cam_dir = { getH = function() return S.input_h or 0.73 end, getP = function() return S.input_p or 0.10 end } } end
function RegisterScriptCallback(name, f) cb[name] = f end
function XrrIsHosted() return S.session end
function XrrIsConnected() return false end
local facade = {
    IsLocalWounded = function() return S.wounded end,
    SendPeerGesture = function(_, base, edge) calls[#calls + 1] = "gesture:" .. base .. ":" .. edge end,
    SendPeerAnim = function(_, m, d) S.pitch_at_send = S.direction_pitch; calls[#calls + 1] = "anim:" .. m .. ":" .. d end,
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
-- Mode selection, directed transitions and cancellations: luajit tests/pose.lua mode.
if arg and arg[1] == "mode" then
    local cat = setmetatable({}, {__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/trio_pose_catalog.script")), cat)()
    trio_pose_catalog = cat
    motion.api = "anim"
    motion.play_local = function(c, stage)
        local clip = c[stage or (c.enter_before and "enter_before" or c.enter and "enter" or "idle")]
        if clip == S.reject_clip then return false end
        S.local_clip = clip
        calls[#calls+1] = "local:"..clip
        return true
    end
    trio_actions_motion = {list=function() return {"bread","guitar","smoke","vodka"} end,
        choose=function(id,_,variant) S.variant=variant; return {id=id,clip="action",duration=1000,clip_ms=1000,sound=""} end,
        start=function() return true end,stop=function() S.action_stops=(S.action_stops or 0)+1 end}
    trio_actions_sync = {begin=function() end,finish=function(_,interrupted) S.interrupted=interrupted end}
    local function advance(ms) S.now=S.now+ms; cb.actor_on_update() end
    local function settle()
        for i=1,4 do if phase()=="enter" or phase()=="change" then advance(20000) end end
    end
    local random, draws = math.random, 0
    local chosen, expected_pool = 1, 12
    math.random=function(n) draws=draws+1; assert(n==expected_pool,"exact uniform pool"); return chosen end
    local seen={}
    for _,mode in ipairs({"sit","stand"}) do
        expected_pool=mode=="sit" and 12 or 4
        for index=1,expected_pool do
            reset(); chosen=index
            local before=draws
            check(mode.." single random draw "..index, select_mode(mode) and draws==before+1)
            local id=current_pose_id(); seen[id]=true; local spec=cat.get(id)
            check(mode.." excludes rest "..index, spec.category~="rest")
            settle()
            check(mode.." exact sender and peer idle "..index, S.local_clip==id and joined():find("anim:"..id..":1.6",1,true))
            stop("cancel")
            check("id cleared "..id,current_pose_id()==nil)
        end
    end
    local total=0;for _ in pairs(seen) do total=total+1 end
    check("all twelve seated and four standing reachable",total==16)
    reset(); select_pose("sit_2_idle_0"); settle()
    local before=#calls
    check("direct change follows NPC bridge",select_pose("sit_1_idle_3") and phase()=="change"
        and S.local_clip=="sit_idle_2_to_sit_idle_1" and #calls==before+2)
    check("no action or parallel change mid-bridge",not actions_ready() and not play_action("guitar") and not select_pose("sit_0_idle_0"))
    advance(1033)
    check("entire bridge accepted before idle",phase()=="change")
    advance(1)
    check("exact destination sent after bridge",ground_idle() and current_pose_id()=="sit_1_idle_3"
        and #calls==before+4 and calls[before+3]=="local:sit_1_idle_3" and calls[before+4]=="anim:sit_1_idle_3:1.6")
    check("action starts before pose change",play_action("guitar") and phase()=="action")
    check("standing switch blocked until guitar returned",not select_pose("idle_0_idle_2") and phase()=="action")
    advance(1001)
    check("standing uses the direct rise after action",select_pose("idle_0_idle_2") and phase()=="change"
        and S.action_stops==1 and S.local_clip=="sit_1_to_idle_0")
    settle()
    check("standing switch complete",ground_idle() and S.local_clip=="idle_0_idle_2")
    check("standing compatible variant",play_action("smoke") and S.variant=="standing")
    check("standing smoke remains visible without stacking",current_action_id()=="smoke"
        and table.concat(action_ids(true),",")=="smoke,radio,laugh,wave,refuse,face" and not play_action("smoke"))
    check("no mid-action pose replacement",not select_pose("drunk_idle_0") and phase()=="action")
    advance(1001)
    check("standing change after action",select_pose("drunk_idle_0") and ground_idle() and #action_ids()==0 and S.action_stops==2)
    check("no automatic path through another stance",not select_pose("sit_0_idle_0") and select_pose("idle_0_idle_2"))
    S.reject_clip="idle_0_to_sit_0"
    check("failed local switch keeps old pose",not select_pose("sit_0_idle_0") and current_pose_id()=="idle_0_idle_2" and ground_idle() and S.local_clip=="idle_0_idle_2")
    S.reject_clip=nil
    local send=facade.SendPeerAnim
    facade.SendPeerAnim=function(self,clip,d) if clip=="idle_0_to_sit_0" then error("peer refusal") end;return send(self,clip,d) end
    check("failed peer switch restores old exact idle",not select_pose("sit_0_idle_0") and current_pose_id()=="idle_0_idle_2" and S.local_clip=="idle_0_idle_2")
    facade.SendPeerAnim=send
    for _,block in ipairs({"ui","moving","wounded","offline"}) do
        if block=="ui" then _GUIs={foreign=true} elseif block=="moving" then S.mstate=1 elseif block=="wounded" then S.wounded=true else S.session=false end
        local old=current_pose_id();local count=#calls
        check("refuse switch "..block,not select_pose("sit_0_idle_0") and current_pose_id()==old and #calls==count)
        _GUIs=nil;S.mstate=0;S.wounded=false;S.session=true
    end
    check("cross mode switch seated",select_pose("sit_0_idle_0") and phase()=="change");settle()
    stop("command");advance(1000)
    check("exit uses new family's rise and restores view",not is_posed() and S.cam==0 and joined():find("anim:sit_0_to_idle_0:0.7",1,true))
    for i=0,2 do
        local from="sit_"..i.."_idle_1"
        for j=0,2 do
            reset();select_pose(from);settle()
            local dest="sit_"..j.."_idle_2"
            local name="sit_idle_"..i.."_to_sit_idle_"..j
            check("select transition "..name,select_pose(dest))
            if i~=j then
                check("native direction "..name,phase()=="change" and S.local_clip==name
                    and calls[#calls]:find("anim:"..name..":",1,true))
            end
            settle()
            check("arrive "..dest,ground_idle() and S.local_clip==dest)
            stop("cancel")
        end
        reset();select_pose(from);settle()
        local down=i==1 and "sit_idle_1_to_sleep_0" or "sit_"..i.."_to_sleep_0"
        local up=i==1 and "sleep_0_to_sit_idle_1" or "sleep_0_to_sit_"..i
        check("lie down from "..from,select_pose("sleep_idle_0") and S.local_clip==down)
        settle()
        check("return to "..from,select_pose(from) and S.local_clip==up)
        settle(); check("back in original idle",ground_idle() and current_pose_id()==from); stop("cancel")
    end
    for _,spec in ipairs(cat.list("rest")) do
        reset();select_pose("sit_2_idle_0");settle()
        check("rest selected manually "..spec.id,select_pose(spec.id) and phase()==(spec.lounge and "idle" or "change"))
        settle()
        check("rest entry retained "..spec.id,current_pose_id()==spec.id and ground_idle() and S.local_clip==spec.id)
        if spec.doze then
            check("dozing can only return to raised knees",not select_pose("sit_1_idle_0") and not select_pose("sleep_idle_0"))
            check("leave doze",select_pose("sit_2_idle_0"));settle()
        end
        check("rest back to seated "..spec.id,select_pose("sit_1_idle_0"))
        settle()
        check("rest returns seated "..spec.id,current_pose_id()=="sit_1_idle_0" and ground_idle())
        check("rest return can stand "..spec.id,select_pose("idle_0_idle_4") and phase()=="change")
        settle(); stop("cancel")
    end
    reset();select_pose("sit_1_idle_0");settle();select_pose("sit_0_idle_0")
    check("command during motion waits for arrival",stop("command") and phase()=="change")
    advance(2000);check("stand from correct seat",phase()=="exit" and joined():find("anim:sit_0_to_idle_0:0.7",1,true))
    advance(750);check("no stale pose after exit",not is_posed())
    reset();select_pose("sit_0_idle_0");settle();select_pose("sit_1_idle_3")
    S.mstate=1;advance(10)
    check("movement releases changing clip",not is_posed() and joined():find("anim:sit_idle_0_to_sit_idle_1:0",1,true))
    reset();select_pose("sit_2_idle_0");settle();select_pose("sit_1_idle_3")
    S.reject_clip="sit_1_idle_3";advance(1100)
    check("unavailable landing returns to source",current_pose_id()=="sit_2_idle_0" and S.local_clip=="sit_2_idle_0" and ground_idle())
    stop("cancel")
    reset();select_pose("sit_0_idle_0");settle()
    check("no automatic reseating for doze, guitar or exercises",not select_pose("sleep_idle_2")
        and not play_action("guitar") and not select_pose("prisyad"))
    stop("cancel")
    for _,p in ipairs(cat.list("exercise")) do
        reset();check("start "..p.id,select_pose(p.id));settle()
        local loops=#calls
        advance(1900);advance(1900)
        check("exercise repeats in place "..p.id,S.local_clip==p.id and #calls>=loops+2 and #action_ids()==0)
        check("leave waits for current repetition",stop("command") and is_posed());advance(1900)
        if p.exit then check("native recovery "..p.exit,phase()=="exit");advance(3000) end
        check("exercise stopped "..p.id,not is_posed())
    end
    reset();local released=0;start("furniture",{idle="chair",idle_sec=2},function() released=released+1 end)
    local n=draws
    check("furniture id hidden and free mode refused",current_pose_id()==nil and not select_mode("sit") and not select_pose("sit_0_idle_0") and draws==n and released==0)
    stop("cancel");check("furniture reservation released once",released==1)
    check("unknown mode refused",not select_mode("rest") and not select_mode("bad") and draws==n)
    math.random=random
    print(fails==0 and "MODE ALL PASS" or (fails.." MODE FAILED"));os.exit(fails==0 and 0 or 1)
end
-- Lifecycle tests invoke the public command directly; physical input is tested below.
local function command() S.now = S.now + 1000; toggle() end

-- 1. sit, stand: one network call per transition, camera there and back
reset()
command()
check("sit: one ENTER then camera", joined() == "gesture:test_sit:0,cam:2", joined())
check("sit: posed", is_posed())
check("free camera initial tilt preserves yaw", S.direction_calls == 1 and S.direction_cam == 2
    and S.direction_yaw == -0.73 and S.direction_pitch == 0.48)
command()
check("stand: one EXIT then camera back", joined() == "gesture:test_sit:0,cam:2,gesture:test_sit:2,cam:0", joined())
check("stand: not posed", not is_posed())

-- 2. repeated cancel is safe
reset()
command()
stop("move"); stop("move"); stop("command")
local exits = 0
for _, c in ipairs(calls) do if c == "gesture:test_sit:2" then exits = exits + 1 end end
check("double cancel: one EXIT", exits == 1, joined())

-- 3. wounded: the wounded camera is not touched, state dropped
reset()
command()
S.wounded = true; S.cam = 1          -- xrRazom sets look-at on going down
local n = #calls
cb.actor_on_update()
local touched = false
for i = n + 1, #calls do if calls[i]:sub(1, 4) == "cam:" then touched = true end end
check("wounded: posed dropped", not is_posed())
check("wounded: camera untouched", not touched and S.cam == 1, joined())
check("wounded: sit refused", (function() command(); return not is_posed() and tips[#tips] == "st_trio_pose_wounded" end)())

-- 4. movement lifts the pose and the camera
reset()
command()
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
    reset(c[2]); command()
    check("refuse " .. c[1], #calls == 0 and not is_posed() and tips[#tips] == c[3], joined() .. " " .. tostring(tips[#tips]))
end
reset(); motion.avail = false; command(); motion.avail = true
check("refuse unavailable motion", #calls == 0 and tips[#tips] == "st_trio_pose_no_motion")

-- 6. outside events keep the pose, manual input ends it; death and level change drop quietly / cleanly
check("damage is not watched", cb.actor_on_hit_callback == nil)
for _, m in ipairs({ 0x100, 0x200, 0x400, 0x800, 0x40 }) do
    reset(); command(); S.mstate = m; S.now = S.now + 600; cb.actor_on_update()
    check("outside motion keeps the pose " .. m, is_posed())
    S.mstate = 0; command()
end
for _, m in ipairs({ 1, 2, 4, 8, 0x80, 0x1000, 0x101 }) do
    reset(); command(); S.mstate = m; cb.actor_on_update()
    check("manual input ends the pose " .. m, not is_posed())
end
reset(); command(); S.alive = false; cb.actor_on_before_death()
check("death: no EXIT, no camera", not is_posed() and joined() == "gesture:test_sit:0,cam:2", joined())
reset(); command(); cb.on_before_level_changing()
check("level change: EXIT + camera back", not is_posed() and joined():find("gesture:test_sit:2,cam:0", 1, true) ~= nil, joined())
reset(); command(); S.session = false; cb.actor_on_update()
check("session lost: dropped, no EXIT, camera back", not is_posed() and joined() == "gesture:test_sit:0,cam:2,cam:0", joined())
reset(); command(); cb.actor_on_net_destroy()
check("net destroy: state cleared", not is_posed())

-- 7. camera the player changed meanwhile is kept; third person already is left alone
reset(); command(); S.cam = 1; command()
check("camera changed by player is kept", S.cam == 1 and joined() == "gesture:test_sit:0,cam:2,gesture:test_sit:2", joined())
reset({ cam = 2 }); command(); command()
check("existing free camera direction untouched", S.direction_calls == nil)
check("already third person: untouched", joined() == "gesture:test_sit:0,gesture:test_sit:2" and S.cam == 2, joined())
reset({ cam = 1 }); command(); command()
check("look-at: free-look then restore", S.cam == 1 and joined() == "gesture:test_sit:0,cam:2,gesture:test_sit:2,cam:1", joined())

-- 8. anim api (the chosen NPC clip set): one peer set + one local play per transition,
-- timers do in -> idle, the idle is refreshed, a forced end shortens the avatar's override
motion.api = "anim"
reset(); command()
check("anim enter: peer in + local play + camera", joined() == "anim:in:2.37,local:play_local,cam:2", joined())
S.now = S.now + 1000; cb.actor_on_update()
check("anim: nothing before the in clip ends", #calls == 3, joined())
S.now = S.now + 1300; cb.actor_on_update()
check("anim: idle after the in clip", calls[5] == "anim:idle:1.6" and #calls == 5, joined())
S.now = S.now + 1000; cb.actor_on_update()
check("anim: idle refreshed", calls[6] == "anim:idle:1.6" and #calls == 6, joined())
command()
check("anim stand: camera held for visible out", S.cam == 2 and is_posed(), joined())
S.now = S.now + 2370; cb.actor_on_update()
check("anim stand: out clip + local stop + camera", joined():find("anim:out:2.37,local:stop_local,local:reset_local,cam:0", 1, true) ~= nil, joined())
check("anim stand: not posed", not is_posed())
reset(); command(); S.mstate = 1; cb.actor_on_update()
check("anim move: avatar override shortened, local reset",
    calls[4] == "anim:in:0" and calls[5] == "local:reset_local" and calls[6] == "cam:0", joined())
reset(); command(); S.wounded = true; S.cam = 1; cb.actor_on_update()
check("anim wounded: shortened, wounded camera untouched", calls[4] == "anim:in:0" and S.cam == 1 and not is_posed(), joined())
reset(); command(); S.alive = false; cb.actor_on_before_death()
check("anim death: nothing sent, local reset", not is_posed() and joined() == "anim:in:2.37,local:play_local,cam:2,local:reset_local", joined())
reset(); command(); stop("command"); stop("command"); stop("move")
local outs = 0
for _, c in ipairs(calls) do if c == "anim:out:2.37" then outs = outs + 1 end end
check("anim double cancel: one out", outs == 1, joined())
S.now = S.now + 2370; cb.actor_on_update()
reset(); command(); stop("command"); S.wounded = true; S.cam = 1; cb.actor_on_update()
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
check("independent furniture idle", not ground_idle() and phase() == "idle" and calls[5] == "anim:rest:1.6", joined())
command()
check("command keeps reservation through exit", phase() == "exit" and #ended == 0 and S.cam == 2)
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
            query=function() if S.ray_fail then error("ray failure") end; return S.wall ~= nil end, get_distance=function() return S.wall end}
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
reset(); command()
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
reset({cam=2, body=2}); command()
check("existing orbit starts with same level framing", S.cam==0 and S.body==1 and S.rot.x==0.73 and S.rot.y==-0.30)
stop("move")
check("restore original body and camera after movement", S.cam==2 and S.body==2 and S.removed==1)
reset({cam=1, body=1}); command(); command(); S.now=S.now+2500; cb.actor_on_update()
check("command restores original look-at", S.cam==1 and S.body==1 and S.removed==1)
reset(); command(); S.cam=2; S.body=2; cb.actor_on_update(); stop("cancel")
check("preserve an external camera and body change", S.cam==2 and S.body==2 and S.removed==1)
reset(); command(); S.alive=false; cb.actor_on_before_death()
check("leave the death camera, restore body draw mode", S.body==0 and not S.removed and not is_posed())
reset(); command(); cb.actor_on_net_destroy()
check("no body override left after destroy", S.body==0 and not is_posed())
-- Initial vertical input must not bend the actor through the NPC clip.
for _, input_pitch in ipairs({-1.1, 0, 1.1}) do
    reset({input_p=input_pitch}); command()
    check("neutral actor before clip " .. input_pitch, S.pitch_at_send == 0, S.pitch_at_send)
    check("same horizontal orbit " .. input_pitch, S.rot.x == 0.73 and S.rot.y == -0.30)
    stop("cancel")
    check("previous first-person view restored " .. input_pitch,
        S.cam == 0 and S.direction_yaw == -0.73 and S.direction_pitch == -input_pitch)
end
local play_local_ok = motion.play_local
motion.play_local = function() return false end
reset({cam=2, input_p=-0.8}); command()
check("failed local start restores camera and direction",
    not is_posed() and S.cam == 2 and S.direction_yaw == -0.73 and S.direction_pitch == 0.8 and not S.eye)
motion.play_local = play_local_ok
reset({input_h=1.7});
check("furniture uses prepared heading", start("furniture", {idle="rest", idle_sec=6, heading=0.4})
    and S.direction_yaw==0.4 and S.direction_pitch==0)
stop("cancel")
reset(); command(); S.cam=2; cb.actor_on_update(); S.cam=0
local direction_calls = S.direction_calls
stop("cancel")
check("lost camera ownership cannot restore view on later mode zero", S.direction_calls == direction_calls)
local on_end_calls=0
reset({ray_fail=true, input_p=-0.9})
check("failed orbit refuses without leaving camera or callback", not start("furniture", {idle="rest",idle_sec=6}, function() on_end_calls=on_end_calls+1 end)
    and not is_posed() and S.body==0 and S.removed==1 and S.direction_pitch==0.9 and on_end_calls==0)
motion.api = nil

-- Immediate key handling: saved MCM binding, repeat suppression, release and
-- cancellation must never start/stop a pose or issue a delayed second command.
local wheels=0
trio_pose_wheel={open_wheel=function() wheels=wheels+1; return true end}
local function tap(key) cb.on_key_press(key); cb.on_key_release(key) end
reset()
mcm_values["trio_pose/keybind"]=23
tap(207)
check("saved custom key: End ignored",wheels==0 and not is_posed())
cb.on_key_press(23)
check("saved custom key opens immediately",wheels==1 and not is_posed())
cb.on_key_release(23)
check("custom release has no action",wheels==1 and not is_posed())
mcm_values["trio_pose/keybind"]=207
tap(207)
check("MCM reset uses End immediately",wheels==2 and not is_posed())
-- A fresh press needs no debounce interval.
cb.on_key_press(207)
check("short press opens without update or release",wheels==3 and not is_posed())
for i=1,4 do S.now=S.now+1000; cb.on_key_press(207); cb.actor_on_update() end
check("long hold and repeat open only once",wheels==3 and not is_posed())
cb.on_key_release(207)
check("long release never toggles",wheels==3 and not is_posed())
S.ui=true;tap(207);S.ui=false
check("foreign GUI blocks press and release",wheels==3 and not is_posed())
cb.on_key_press(207);S.ui=true;cb.actor_on_update();S.ui=false
cb.on_key_press(207)
check("cancelled modal while held cannot reopen",wheels==4 and not is_posed())
cb.on_key_release(207);tap(207)
check("next physical press opens after cancellation",wheels==5 and not is_posed())
trio_pose_wheel.open_wheel=function() wheels=wheels+1;return false end
tap(207)
check("unavailable picker never falls back to sitting",wheels==6 and not is_posed())
reset({session=false});tap(207)
check("offline input opens picker without fallback",wheels==7 and not is_posed())
reset();start("furniture",{idle="rest",idle_sec=6});tap(207)
check("End on furniture opens picker and preserves reservation",wheels==8 and kind()=="furniture" and phase()=="idle")
stop("cancel")
motion.api="anim"
reset();start();tap(207)
check("End during entry preserves pose",wheels==9 and phase()=="enter")
stop("cancel")

local catalogue = {
    first={enter="in",enter_sec=.5,idle="rest1",idle_sec=4,exit="out",exit_sec=.5,actions={"smoke"}},
    second={idle="rest2",idle_sec=4,exit="out",exit_sec=.5,actions={"vodka"},action_variants={vodka="stand"},focus_height=1.35},
}
catalogue.sit_2_idle_0 = catalogue.first
trio_pose_catalog={get=function(id) return catalogue[id] end,
    transition=function(source,dest)
        if source=="first" and dest=="second" then return {{clip="out",seconds=.5}} end
        if source=="noexit" and dest=="second" then return {} end
    end}
trio_actions_motion={list=function(variant)
    if variant=="chair" then return {"bread","vodka","guitar"} end
    return {"smoke","vodka","guitar"}
    end,
    choose=function(id,_,variant) S.chosen=id; S.variant=variant; return {id=id,clip="action",duration=100,clip_ms=100,sound=""} end,
    start=function() return true end, stop=function() end}
trio_actions_sync={begin=function() end, finish=function() end}
-- Furniture actions require an explicit action and compatible variant. The
-- furniture kind remains ineligible for free-pose switching throughout.
for _,clips in ipairs({{idle="rest",idle_sec=6},
    {idle="rest",idle_sec=6,actions={}},
    {idle="rest",idle_sec=6,actions={"smoke"}}}) do
    reset();start("furniture",clips)
    check("furniture default denies actions",#action_ids()==0 and not play_action("smoke"))
    stop("cancel")
end
local seated={idle="chair",idle_sec=6,exit="rise",exit_sec=.5,
    actions={"bread","vodka","guitar"},action_variants={bread="chair",vodka="chair",guitar="seat_top"}}
trio_furniture_pose={action_available=function()return true end,action_yaw=function()return 0 end,
 begin_action=function()return true end,end_action=function()return true end}
reset();local furniture_ends=0
start("furniture",seated,function() furniture_ends=furniture_ends+1 end)
seated.actions[1]="guitar";seated.action_variants.bread="wrong"
check("furniture whitelist snapshotted",table.concat(action_ids(),",")=="bread,vodka" and not ground_idle())
check("furniture rejects direct incompatible action",not play_action("guitar"))
check("furniture starts matching variant",play_action("bread") and S.variant=="chair" and phase()=="action_prepare")
check("chair HUD survives the turn without starting another action", current_action_id()=="bread"
    and table.concat(action_ids(true),",")=="bread,vodka" and not actions_ready() and not play_action("vodka"))
tap(207)
S.now=S.now+1;cb.actor_on_update()
check("End during action preserves controller",kind()=="furniture" and phase()=="action" and furniture_ends==0)
check("active action keeps the panel but rejects further commands",#action_ids()==0
    and table.concat(action_ids(true),",")=="bread,vodka" and current_action_id()=="bread"
    and not play_action("vodka") and not select_pose("first"))
S.now=S.now+101;cb.actor_on_update();S.now=S.now+1;cb.actor_on_update()
check("action returns to furniture idle without release",kind()=="furniture" and phase()=="idle" and not ground_idle() and furniture_ends==0)
check("chair panel ready again on return",current_action_id()==nil and actions_ready() and #action_ids(true)==2)
check("idle furniture still rejects free pose switching",not select_pose("first"))
play_action("vodka");stop("command")
S.now=S.now+1;cb.actor_on_update() -- reverse preparation is confirmed on a later update
check("exit action retains furniture reservation",phase()=="exit" and furniture_ends==0)
S.now=S.now+501;cb.actor_on_update()
check("exit releases furniture once",not is_posed() and furniture_ends==1)
reset()
check("catalogue selection rejects unknown id", not select_pose("unknown") and not is_posed())
check("selected pose enters shared controller", select_pose("first") and phase()=="enter")
check("actions hidden until accepted idle", #action_ids()==0 and not actions_ready() and not play_action("smoke"))
S.now=S.now+600; cb.actor_on_update()
check("selected action whitelist", ground_idle() and table.concat(action_ids(),",")=="smoke" and actions_ready())
check("direct action cannot bypass whitelist", not play_action("guitar") and not S.chosen)
cb.on_before_mouse_move(300,0,false,{}); cb.actor_on_update()
S.input_h,S.input_p=S.rot.x,S.rot.y -- device still reports the rendered orbit this frame
check("direct change never queues a second pose", select_pose("second") and phase()=="change")
S.now=S.now+501; cb.actor_on_update()
check("second pose enters after real exit", ground_idle() and table.concat(action_ids(),",")=="vodka")
check("pose change preserves adjusted orbit and original body heading", S.rot.x==S.input_h and S.direction_yaw==-0.73)
check("standing focus height applied", S.eye and S.eye.y > 1.35)
check("allowed action carries variant", play_action("vodka") and S.chosen=="vodka" and S.variant=="stand")
check("busy action cannot be replaced by picker", not select_pose("first") and phase()=="action")
stop("cancel")
reset(); check("quick start uses catalogue whitelist", start())
S.now=S.now+600; cb.actor_on_update()
check("quick start actions match selected main pose", table.concat(action_ids(),",")=="smoke")
stop("cancel")
for _, cancel in ipairs({"move","wounded","gui","destroy"}) do
    reset(); select_pose("first"); S.now=S.now+600; cb.actor_on_update(); select_pose("second")
    if cancel=="move" then S.mstate=1 elseif cancel=="wounded" then S.wounded=true elseif cancel=="gui" then S.ui=true end
    if cancel=="destroy" then cb.actor_on_net_destroy() else cb.actor_on_update() end
    S.mstate,S.wounded,S.ui=0,false,false; S.now=S.now+600; cb.actor_on_update()
    if cancel=="gui" then
        check("a modal GUI cannot substitute another target",current_pose_id()=="second")
        stop("cancel")
    else check("direct change interrupted by "..cancel, not is_posed()) end
end

-- Switching a pose with no exit still keeps the first view, not device's orbit.
catalogue.noexit={idle="still",idle_sec=4,actions={}}
reset({cam=2,input_h=1.2,input_p=.6}); select_pose("noexit")
S.input_h,S.input_p=2.4,-.3
check("no-exit pose switches", select_pose("second") and ground_idle())
stop("cancel")
check("no-exit change restores first view", S.cam==2 and S.direction_yaw==-1.2 and S.direction_pitch==-.6)
-- Haru may consume release after closing before our next update.
reset();cb.on_key_press(207)
local before_wheels=wheels
key_state=function() return 0 end
cb.actor_on_update()
key_state=nil
tap(207)
check("consumed modal release cannot latch next key",wheels==before_wheels+1 and not is_posed())

-- Real local player and controller together: skipped updates must not consume a
-- newly started sleep stage or release a furniture reservation before standing.
local E = setmetatable({}, {__index=_G})
local load_motion = assert(loadfile("gamedata/scripts/trio_pose_motion.script"))
setfenv(load_motion,E); load_motion()
trio_pose_motion = E
actor.get_visual_name = function() return "actor" end
actor.play_cycle = function(_,name) S.local_clip=name; S.local_started=S.now end
local bed = {enter_before="sit",enter_before_sec=1.7,enter="lie",enter_sec=3.7,
    idle="sleep",idle_sec=2,exit="situp",exit_sec=4.03,exit_after="stand",exit_after_sec=.7}
local releases = 0
local function bed_end() releases=releases+1 end
local function advance(ms) S.now=S.now+ms; cb.actor_on_update() end
reset(); start("furniture",bed,bed_end)
check("bed first stage shared", S.local_clip=="sit" and joined():find("anim:sit:1.7",1,true))
advance(9000)
check("delayed entry starts second stage, not idle", phase()=="enter" and S.local_clip=="lie" and S.local_started==S.now
    and joined():find("anim:lie:3.7",1,true) and not joined():find("anim:sleep",1,true))
advance(100)
check("new second stage receives its own full lifetime", phase()=="enter" and S.local_clip=="lie")
advance(3500)
check("bed idle after actual second stage", phase()=="idle" and S.local_clip=="sleep")
stop("command"); advance(9000)
check("delayed exit starts stand and retains reservation", phase()=="exit" and S.local_clip=="stand" and releases==0 and E.is_playing_local())
advance(699)
check("reservation remains until actual stand ends", is_posed() and releases==0)
advance(1)
check("one release and local cleanup after actual stand", not is_posed() and releases==1 and not E.is_playing_local())
advance(9000); stop("command")
check("no duplicate on_end after completed stages", releases==1)
for _, stage in ipairs({"first","second"}) do
    reset(); start("furniture",bed,bed_end)
    if stage=="second" then advance(1700); advance(3000) else advance(500) end
    local before=releases
    stop("command")
    check("command during "..stage.." uses correct reverse", S.local_clip==(stage=="first" and "stand" or "situp"))
    if stage=="second" then advance(4030); check("late command keeps final stand", is_posed() and S.local_clip=="stand" and releases==before) end
    advance(700)
    check("command during "..stage.." releases once", not is_posed() and releases==before+1 and not E.is_playing_local())
end
reset(); start("furniture",bed,bed_end); advance(1700); advance(3000)
local before=releases; S.mstate=1; cb.actor_on_update(); advance(9000)
check("movement mid sleep entry releases once and clears local", not is_posed() and releases==before+1 and not E.is_playing_local())

-- A late tick starts only one native action stage and gives it its full time.
stop("cancel")
local sequence_next,sequence_stops,sequence_begins=0,0,0
local sequence_finishes={}
trio_actions_motion={list=function() return {"guitar"} end,
 choose=function() return {id="guitar",clip="p1",item="item1",duration=100,clip_ms=100,sound="",phases={},phase_index=1} end,
 start=function()return true end,stop=function()sequence_stops=sequence_stops+1 end,
 next_phase=function(_,a)
  sequence_next=sequence_next+1
  if S.action_fail then a.clip="unsent";a.item="unsent_item";return false,"test refusal" end
  if a.phase_index==3 then return nil end
  a.phase_index=a.phase_index+1;a.clip="p"..a.phase_index;a.item="item"..a.phase_index
  return true
 end}
trio_actions_sync={begin=function() sequence_begins=sequence_begins+1 end,
 finish=function(a,interrupted)
  S.action_interrupted=interrupted
  sequence_finishes[#sequence_finishes+1]={clip=a.clip,item=a.item,interrupted=interrupted}
 end}
catalogue.sequence={idle="rest",idle_sec=4,api="anim",actions={"guitar"}}
reset();select_pose("sequence");check("sequence initial action",play_action("guitar") and phase()=="action")
advance(9000)
check("late action tick starts only stage2",phase()=="action" and sequence_next==1 and S.local_clip=="p2")
advance(99)
check("new action stage has full duration",sequence_next==1 and phase()=="action")
advance(1)
check("stage3 follows actual stage2 deadline",sequence_next==2 and S.local_clip=="p3")
advance(100)
check("sequence end returns original idle and clears resources",ground_idle() and S.local_clip=="rest" and sequence_stops==1 and sequence_begins==3 and #sequence_finishes==3)
local before_finishes,before_begins=#sequence_finishes,sequence_begins
play_action("guitar");S.action_fail=true;advance(100)
local finished=sequence_finishes[#sequence_finishes]
check("failed next phase cannot hang and clears action",ground_idle() and sequence_stops==2 and S.action_interrupted
 and #sequence_finishes==before_finishes+1 and sequence_begins==before_begins+1
 and finished.clip=="p1" and finished.item=="item1" and finished.interrupted)
S.action_fail=false
local sequence_play=E.play_local
E.play_local=function(c,stage) if c.action=="p2" then return false end;return sequence_play(c,stage) end
before_finishes,before_begins=#sequence_finishes,sequence_begins
play_action("guitar");advance(100)
finished=sequence_finishes[#sequence_finishes]
check("refused local stage releases new resources and returns idle",ground_idle() and sequence_stops==3 and S.action_interrupted
 and #sequence_finishes==before_finishes+1 and sequence_begins==before_begins+1
 and finished.clip=="p1" and finished.item=="item1" and finished.interrupted)
E.play_local=sequence_play
local sequence_send=trio_actions_sync.begin
trio_actions_sync.begin=function(a) if a.phase_index==2 then error("peer refusal") end;sequence_send(a) end
play_action("guitar");advance(100)
check("refused peer stage clears resources and current phase",ground_idle() and sequence_stops==4 and S.action_interrupted)
trio_actions_sync.begin=sequence_send
play_action("guitar");stop("move")
check("sequence movement cancellation clears camera and resources",not is_posed() and sequence_stops==5 and S.action_interrupted)

-- Do not take ownership of a burst begun in the world before the pose.
reset()
weapon_state={fire=5,fire2=6}
IsWeapon=function()return true end
actor.active_item=function()return {get_state=function()return S.weapon_state end} end
for _,state in ipairs({5,6,0}) do
    S.weapon_state=state
    check("existing trigger state "..state,select_pose("sequence")==(state==0))
end
stop("cancel")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
