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
function device() return {cam_dir={getH=function() return 0 end,getP=function() return 0 end}} end
function RegisterScriptCallback(name,fn)
    callbacks[name] = callbacks[name] or {}
    table.insert(callbacks[name],fn)
end
local function fire(name,...)
    for _,fn in ipairs(callbacks[name]) do fn(...) end
end
local function advance(ms) t=t+ms; fire("actor_on_update") end
local callback_events = {}
axr_main = {callback_add=function(name) assert(name=="trio_guitar_start") end}
function SendScriptCallback(name, id, sender, stamp, track)
    assert(name=="trio_guitar_start" and (id==1 or id==2 or id==3 or id==4))
    assert(type(stamp)=="string" and trio_actions_motion.choose("guitar", track))
    callback_events[#callback_events+1] = {id=id,sender=sender,stamp=stamp,track=track}
end
local function position(x)
    return {x=x or 0, distance_to_sqr=function(a,b) return (a.x-b.x)^2 end}
end
local actor_x, peer_x = 0, 2
local actor = {id=function() return 1 end, position=function() return position(actor_x) end}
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
local peer_id = 2
local peer = {id=function() return 2 end, alive=function() return live end, position=function() return position(peer_x) end}
local third = {id=function() return 3 end, alive=peer.alive, position=peer.position}
local fourth = {id=function() return 4 end, alive=peer.alive, position=peer.position}
local objects = {[1]=actor, [2]=peer, [3]=third, [4]=fourth}
level = {
    is_input_captured=function() return false end, actor_moving_state=function() return moving end,
    object_by_id=function(id) return objects[id] end,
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
    PeerAvatarId=function(_,id) return ({["7"]=peer_id,["8"]=3})[id] or -1 end,
    GetPeerCount=function() return peer_id and 1 or 0 end, IsPeerHostAt=function() return true end, GetPeerNetidAt=function() return "7" end}
function XrrPlayers() return peers end
local receive
xrr_script_event = {
    register=function(name,fn) assert(name=="trio:sit_audio"); receive=fn end,
    send=function(name,target,payload) assert(not target); events[#events+1]=payload; return true end
}
sound_object = setmetatable({s3d=0,s2d=2}, {__call=function(_,key)
    local function play(s,who,delay,mode)
        if who then assert(who==actor and delay==0 and mode==sound_object.s2d); s.source=who; s.mode=mode end
        s.played=true; audio[#audio+1]=s
    end
    local function positional(s,who,pos,delay,mode)
        assert(pos and delay==0 and mode==sound_object.s3d)
        s.source=who; s.mode=mode; play(s)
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
local function legacy_checks()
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
        receive("800000|guitar|../bad","host")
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
local guitar="900001|guitar|music\\guitar_4"
receive(guitar,"9")
check(#audio==heard_before,"no avatar, no 3D sound")
receive(guitar,"host")
receive(guitar,"8")
local host,client=audio[#audio-1],audio[#audio]
check(host.source==peer and client.source==third and host.played and client.played,"two distinct speakers")
receive("900001|stop|","host")
check(not host.played and client.played,"one sender cannot stop the other")
receive("900002|guitar|music\\guitar_5","8")
local latest=audio[#audio]
receive("900001|stop|","8")
check(not client.played and latest.played and #audio==heard_before+3,"late stop does not cut a new track")
advance(12001)
check(not latest.played and #packets==sent_before,"bounded sound lifetime, no observer echo")
receive("900003|guitar|music\\guitar_4","host"); receive("900003|guitar|music\\guitar_4","8"); fire("actor_on_net_destroy")
check(not audio[#audio-1].played and not audio[#audio].played,"level exit releases both sounds")
-- Exercise positional food and the actual shared callback without a second
-- handler for the wire event. Mocked API checks flags; this is not an audio/LAN test.
local food="910000|sausage|interface\\item_usage\\mfs_use_kolbasa"
local heard=#audio
peer_x=2; actor_x=0
receive(food,"host")
local bite=audio[#audio]
check(#audio==heard+1 and bite.source==peer and bite.mode==sound_object.s3d
    and bite.min_distance==1 and bite.max_distance==6,"mono bite has private 3D range")
actor_x=9; advance(1)
check(not bite.played,"moving listener out of range stops bite")
receive("910001|sausage|interface\\item_usage\\mfs_use_kolbasa","host")
check(#audio==heard+1,"distant bite never starts")
actor_x=0
receive("910002|sausage|interface\\inv_food","host")
check(#audio==heard+1,"old stereo UI key rejected")
receive("920000|guitar|music\\guitar_4","host")
local starts=#callback_events
local playing=audio[#audio]
receive("920000|guitar|music\\guitar_4","host")
receive("920000|stop|","host")
receive("920000|guitar|music\\guitar_4","host")
check(#callback_events==starts and not playing.played,"duplicate and delayed start after stop stay silent")
receive("930000|stop|","host")
receive("930000|guitar|music\\guitar_4","host")
check(#callback_events==starts,"stop before delayed start is final")
local spec=motion.choose("guitar","music\\guitar_4")
check(motion.start(actor,spec),"local callback setup")
local local_track=audio[#audio]
trio_actions_sync.begin(spec)
check(local_track.mode==sound_object.s2d and callback_events[#callback_events].id==1
    and callback_events[#callback_events].sender=="local" and #callback_events==starts+1,"performer has one local 2D track and callback")
motion.stop(actor)
check(not local_track.played,"local stop works without network finish")
local remote=callback_events[starts]
check(remote.id==2 and remote.sender=="host" and remote.stamp=="920000"
    and remote.track=="music\\guitar_4","remote callback has resolved performer and selected track")
local heard, announced=#audio,#callback_events
peer_id=1
receive("940000|guitar|music\\guitar_4","host")
check(#audio==heard and #callback_events==announced,"self ID reflection has no audio or callback")
peer_id=4
receive("10|guitar|music\\guitar_4","host")
check(#audio==heard+1 and callback_events[#callback_events].id==4,"reconnected avatar accepts reset sender clock")
receive("10|stop|","host")
advance(42001)
receive("1|guitar|music\\guitar_4","host")
check(#audio==heard+2,"sender stamp memory expires")
local before=#events
trio_actions_sync.finish(motion.choose("smoke"),false)
check(#events==before,"silent action has no audio stop packet")
local standing = motion.choose("smoke", nil, "standing")
check(standing and standing.clip=="stoya_kurit_2" and standing.duration==1261/30*1000
    and standing.item=="sigaret_for_nps" and standing.sound=="", "standing smoke keeps matching prop and silent NPC sound")
check(motion.choose("smoke").clip=="item_3_attack_0", "legacy seated smoke preserved")
for _,id in ipairs(motion.list()) do
    if id~="smoke" then check(not motion.choose(id,nil,"standing"), "standing rejects seated "..id) end
end
check(not motion.choose("smoke",nil,"arbitrary_clip"), "variant whitelist rejects arbitrary clip")
end

local function avatar_regression()
    -- Registry remove/add changes the sender mapping independently of object lifetime.
    live=true; wounded=false; peer_x=2; actor_x=0
    for _,sender in ipairs({"host", "7"}) do
        for _,change in ipairs({"disappear", "replace"}) do
            for _,action in ipairs({"guitar", "sausage"}) do
                fire("actor_on_net_destroy")
                peer_id=2
                local key=action=="guitar" and "music\\guitar_4" or "interface\\item_usage\\mfs_use_kolbasa"
                local label=sender.." "..change.." "..action
                local heard, announced=#audio, #callback_events
                receive("90|"..action.."|"..key,sender)
                local old=audio[#audio]
                check(#audio==heard+1 and old.source==peer and old.played, label.." starts on original avatar")
                receive("90|"..action.."|"..key,sender)
                check(#audio==heard+1, label.." duplicate original suppressed")
                peer_id=change=="replace" and 4 or nil
                check(level.object_by_id(2)==peer and peer:alive(), label.." old object is still live")
                advance(1)
                check(not old.played, label.." mapping change silences old object")
                if change=="disappear" then
                    receive("91|"..action.."|"..key,sender)
                    check(#audio==heard+1, label.." missing sender stays silent")
                    peer_id=4
                end
                receive("1|"..action.."|"..key,sender)
                local new=audio[#audio]
                check(#audio==heard+2 and new.source==fourth and new.played, label.." reset clock starts new avatar")
                receive("1|"..action.."|"..key,sender)
                receive("90|stop|",sender)
                check(#audio==heard+2 and new.played and not old.played, label.." no overlap or duplicate and stale stop ignored")
                receive("1|stop|",sender)
                receive("1|"..action.."|"..key,sender)
                check(not new.played and #audio==heard+2, label.." new stop final and delayed start suppressed")
                receive("2|"..action.."|"..key,sender)
                local following=audio[#audio]
                check(#audio==heard+3 and following.source==fourth and following.played, label.." stale stop does not poison next start")
                receive("90|"..action.."|"..key,sender)
                check(#audio==heard+3 and following.played, label.." known retired start cannot replace new avatar sound")
                receive("3|stop|",sender)
                receive("3|"..action.."|"..key,sender)
                check(#audio==heard+3, label.." stop before new start remains final")
                local expected=action=="guitar" and 3 or 0
                check(#callback_events==announced+expected, label.." callback emitted exactly once per guitar start")
                if action=="guitar" then
                    local previous, current=callback_events[announced+1],callback_events[announced+2]
                    check(previous.id==2 and previous.stamp=="90" and previous.sender==sender
                        and current.id==4 and current.stamp=="1" and current.sender==sender
                        and previous.track==key and current.track==key, label.." previous callback API preserved")
                end
            end
        end
    end
    local heard=#audio
    advance(42001)
    receive("90|guitar|music\\guitar_4", "7")
    check(#audio==heard+1 and audio[#audio].source==fourth, "retired exact stamp expires with bounded delay window")
    fire("actor_on_net_destroy"); peer_id=2
    receive("90|guitar|music\\guitar_4", "7")
    local previous=audio[#audio]
    peer_id=4
    receive("90|guitar|music\\guitar_4", "7")
    check(not previous.played and #audio==heard+2, "receive before update silences old avatar and rejects its known stamp")
    receive("1|guitar|music\\guitar_4", "7")
    check(#audio==heard+3 and audio[#audio].source==fourth, "receive before update permits new avatar reset clock")
    fire("actor_on_net_destroy"); peer_id=2
end

if not arg or arg[1]~="--avatar-regression" then legacy_checks() end
avatar_regression()
print("PASS "..checks.." action, cancellation, spatial and callback checks")
