-- LuaJIT, from the checkout root. Real pose, motion and event handlers.
local t, moving, cam, wounded, live = 10000, 0, 0, false, true
local callbacks, packets, events, clips, audio, prop = {}, {}, {}, {}, {}
local function module(name)
    local env = setmetatable({}, {__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/"..name..".script")), env)()
    _G[name] = env
    return env
end
function time_global() return t end
function printf() end
function device() return {cam_dir={getH=function() return 0 end}} end
function RegisterScriptCallback(name,fn)
    callbacks[name] = callbacks[name] or {}
    table.insert(callbacks[name],fn)
end
local function fire(name,...)
    for _,fn in ipairs(callbacks[name]) do fn(...) end
end
local function advance(ms) t=t+ms; fire("actor_on_update") end
local actor = {}
db = {actor=actor}
function actor:alive() return true end
function actor:get_attached_vehicle() end
function actor:is_talking() return false end
function actor:get_visual_name() return "actor" end
function actor:play_cycle(clip) clips[#clips+1]=clip end
local function noop() end
actor.set_actor_direction=noop
function actor:add_attachment(name,model)
    assert(not prop and name=="trio_actions_prop")
    prop = model
    return {set_parent_bone=noop, set_position=noop, set_rotation=noop}
end
function actor:remove_attachment(name) assert(name=="trio_actions_prop"); prop=nil end
function system_ini()
    return {line_exist=function(_,s,k) return k=="visual" end, r_string=function(_,s) return s end}
end
local peer = {id=function() return 2 end, alive=function() return live end, position=function() return {} end}
local third = {id=function() return 3 end, alive=peer.alive, position=peer.position}
level = {
    is_input_captured=function() return false end, actor_moving_state=function() return moving end,
    object_by_id=function(id) if id==2 then return peer elseif id==3 then return third end end,
    get_active_cam=function() return cam end, set_active_cam=function(c) cam=c end,
}
function XrrIsHosted() return true end
local function sent(kind)
    return function(_,clip,d,sound,item)
        assert(sound=="") -- a fire-and-forget sound could outlive the action
        table.insert(packets,{kind=kind,clip=clip,d=d,item=item})
    end
end
local peers = {IsLocalWounded=function() return wounded end, SendPeerAnim=sent("pose"),
    SendPeerAnimItem=sent("item"), SendPeerAnimLoopItem=sent("loop"),
    PeerAvatarId=function(_,id) return ({["7"]=2,["8"]=3})[id] or -1 end,
    GetPeerCount=function() return 1 end, IsPeerHostAt=function() return true end, GetPeerNetidAt=function() return "7" end}
function XrrPlayers() return peers end
local receive
xrr_script_event = {
    register=function(name,fn) assert(name=="trio:sit_audio"); receive=fn end,
    send=function(name,target,payload) assert(not target); events[#events+1]=payload; return true end
}
sound_object = setmetatable({s3d=0}, {__call=function(_,key)
    local function play(s) s.played=true; audio[#audio+1]=s end
    local function positional(s,who,pos,delay,mode)
        assert(pos and delay==0 and mode==sound_object.s3d)
        s.source=who; play(s)
    end
    return {key=key, play=play, play_at_pos=positional, playing=function(s) return s.played end,
        length=function() return 12000 end, stop=function(s) s.played=false end, set_position=noop}
end})
module("trio_pose_motion")
local motion = module("trio_actions_motion")
module("trio_actions_sync").on_game_start()
local pose = module("trio_pose")
pose.on_game_start()
local checks=0
local function check(condition,name)
    assert(condition,name)
    checks=checks+1
end
local function sit()
    check(pose.start() and not pose.play_action("bread"), "no action during entry")
    advance(2400)
    check(pose.ground_idle() and cam==2,"seated")
end
check(not pose.play_action("guitar"), "standing")
check(pose.start("furniture",{idle="seat",idle_sec=4}) and not pose.play_action("bread"), "furniture")
pose.stop("cancel")
sit()
local ids=pose.action_ids()
check(#ids==7 and not pose.play_action("bad"), "catalogue")
for _,id in ipairs(ids) do
    local n, e, c = #packets, #events, #clips
    check(pose.play_action(id) and not pose.play_action(id), "single start "..id)
    local p=packets[#packets]
    check(pose.phase()=="action" and p.clip==clips[#clips] and p.item==prop and #packets==n+1, "prop/clip "..id)
    local duration=math.floor(p.d*1000+0.5)
    if #events>e then
        local local_sound=audio[#audio]
        receive(events[e+1],"host")
        local observed=audio[#audio]
        check(local_sound~=observed and observed.key==local_sound.key and observed.played, "same sound "..id)
        local n_audio=#audio
        receive(events[e+1],"host")
        receive("21|guitar|../bad","host")
        receive("9|stop|","host")
        check(#audio==n_audio and observed.played, "no repeat or arbitrary path or stale stop")
    end
    advance(duration-1)
    check(not pose.ground_idle() and #packets==n+1 and prop, "no idle refresh during "..id)
    if id=="guitar" then check(p.kind=="loop" and #clips==c+2 and #events==e+1, "replay skeleton only") end
    advance(1)
    check(pose.ground_idle() and cam==2 and not prop and clips[#clips]=="sit_2_idle_0", "back to seat "..id)
    if #events>e then
        receive(events[e+2],"host")
        check(not audio[#audio].played and not audio[#audio-1].played,"both sounds released")
    end
    check(motion.choose(id,"unexpected")==nil,"invalid key")
end
pose.play_action("guitar")
receive(events[#events],"8")
local n=#packets
moving=1; advance(200)
check(not pose.is_posed() and cam==0 and not prop and packets[n+1].d==0 and packets[n+1].item=="guitar_a" and #packets==n+1,"move cancels prop and clip once")
receive(events[#events],"8")
check(not audio[#audio].played and not audio[#audio-1].played,"cancel stops both sounds")
moving=0; sit(); pose.play_action("vodka")
pose.toggle(); pose.toggle()
check(pose.phase()=="exit" and not prop and cam==2 and not audio[#audio].played,"End during gesture")
advance(2500)
check(not pose.is_posed() and cam==0,"camera restored")
sit(); pose.play_action("guitar"); receive(events[#events],"host")
wounded=true; cam=1; live=false; advance(30)
check(not pose.is_posed() and cam==1 and not prop and not audio[#audio].played and not audio[#audio-1].played,"wound and lost avatar")

-- A listener can hear two different players. Even identical sender clocks
-- must not conflate their prop sounds or cut one another off.
live=true
local sent_before, heard_before=#packets,#audio
local guitar="91|guitar|music\\guitar_4"
receive(guitar,"9")
check(#audio==heard_before,"no avatar, no 3D sound")
receive(guitar,"host")
receive(guitar,"8")
local host,client=audio[#audio-1],audio[#audio]
check(host.source==peer and client.source==third and host.played and client.played,"two distinct speakers")
receive("91|stop|","host")
check(not host.played and client.played,"one sender cannot stop the other")
receive("92|guitar|music\\guitar_5","8")
local latest=audio[#audio]
receive("91|stop|","8")
check(not client.played and latest.played and #audio==heard_before+3,"late stop does not cut a new track")
advance(12001)
check(not latest.played and #packets==sent_before,"bounded sound lifetime, no observer echo")
receive(guitar,"host"); receive(guitar,"8"); fire("actor_on_net_destroy")
check(not audio[#audio-1].played and not audio[#audio].played,"level exit releases both sounds")
print("PASS "..checks.." action, cancellation and observer checks")
