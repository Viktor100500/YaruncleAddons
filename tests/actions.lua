-- LuaJIT, from the checkout root. Real pose, motion and event handlers.
local t, moving, cam, wounded, live = 10000, 0, 0, false, true
local callbacks, packets, events, clips, audio, prop = {}, {}, {}, {}, {}
local song_ms, blends = 12000, {}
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
local function advance(ms) t=math.floor(t+ms+.5); fire("actor_on_update") end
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
local actor_live, session = true, true
local attachments, removals, fail_attach, fail_sound, fail_clip = 0, 0, false, false, false
local actor = {id=function() return 1 end, position=function() return position(actor_x) end}
db = {actor=actor}
function actor:alive() return actor_live end
function actor:get_attached_vehicle() end
function actor:is_talking() return false end
function actor:get_visual_name() return "actor" end
function actor:play_cycle(clip, mix)
    blends[#clips+1]=mix
    if fail_clip == clip then error("injected clip failure") end
    clips[#clips+1]=clip
end
local function noop() end
actor.set_actor_direction=noop
function actor:add_attachment(name,model)
    if fail_attach then error("injected attachment failure") end
    attachments=attachments+1
    assert(not prop and name=="trio_actions_prop")
    prop = model
    return {set_parent_bone=noop, set_position=noop, set_rotation=noop}
end
function actor:remove_attachment(name) assert(name=="trio_actions_prop"); if prop then removals=removals+1 end; prop=nil end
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
function XrrIsHosted() return session end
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
local expected_delay=0
sound_object = setmetatable({s3d=0,s2d=2}, {__call=function(_,key)
    local function play(s,who,delay,mode)
        if who then assert(who==actor and delay==expected_delay and mode==sound_object.s2d); s.source=who; s.mode=mode end
        if fail_sound then error("injected sound failure") end
        s.played=true; audio[#audio+1]=s
    end
    local function positional(s,who,pos,delay,mode)
        assert(pos and delay==expected_delay and mode==sound_object.s3d)
        s.source=who; s.mode=mode; play(s)
    end
    return {key=key, play=play, play_at_pos=positional, playing=function(s) return s.played end,
        length=function() return song_ms end, stop=function(s) s.played=false end, set_position=noop}
end})
module("trio_pose_motion")
local motion = module("trio_actions_motion")
module("trio_actions_sync").on_game_start()
local fire_lit, fire_calls, wet, strike_clip = false,0,false,nil
local fire_object={is_on=function()return fire_lit end,turn_on=function() fire_lit=true end}
bind_campfire={campfires_all={},get_nearby_campfire=function()return fire_object end,
    campfire_go_on=function(obj,cf)
        if cf and cf:is_on() then return end
        strike_clip=clips[#clips]
        fire_calls=fire_calls+1
        if not wet then (cf or fire_object):turn_on() end
        return "unchanged",nil,42
    end}
local pose = module("trio_pose")
pose.on_game_start()
-- Match production load order. The installed xrRazom relay wraps GAMMA
-- after trio_pose.on_game_start, before the actor's first update.
local xrr=os.getenv("XRR_SCRIPTS")
local relays,pass_through=0,false
if xrr and arg and arg[1]=="--ground" then
    local env=setmetatable({itms_manager={},ph_button={ph_button={}},ph_door={action_door={}}},{__index=_G})
    setfenv(assert(loadfile(xrr.."/xrr_patch_activatables.script")),env)()
    env.apply()
    function XrrIsConnected() return true end
    function XrrIsHosted() return false end
    function XrrWorld()
        return {SendInteract=function(_,id,kind,on)
            assert(id==2 and kind==0 and on and (pass_through or clips[#clips]=="uni_anim_b"))
            relays=relays+1
        end}
    end
else
    xrr=nil
end
fire("actor_on_first_update")
fire("actor_on_first_update")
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
-- Exercise the old single-clip audio path explicitly, without exposing it
-- as an unfiltered fallback when the production catalogue is unavailable.
check(pose.start(),"no catalogue pose")
advance(2400);check(#pose.action_ids()==0,"no implicit ground actions")
pose.stop("cancel")
trio_pose_catalog={get=function()local c=trio_pose_motion.clips();c.actions=motion.list();return c end}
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
check(standing and #standing.phases==5 and standing.clip=="stoya_kurit_in1"
    and standing.phases[3].clip=="stoya_kurit_2" and standing.phases[3].duration==1261/30*1000
    and standing.phases[3].item=="sigaret_for_nps" and standing.sound=="", "standing smoke uses its own native draw, hold, return")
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

local function knee_checks()
    module("trio_pose_catalog")
    local frames={31,71,360,61,31}
    local names={"sit_1_guitar_0_0","sit_1_guitar_0_1","guitar_0","guitar_0_sit_1_0","guitar_0_sit_1_1"}
    local function reset(id)
        fail_attach,fail_sound,fail_clip=false,false,false
        moving,wounded,actor_live,session,live=0,false,true,true,true
        pose.stop("cancel"); fire("actor_on_net_destroy"); peer_id=2
        check(pose.select_pose(id or "sit_1_idle_0"),"knee selection")
        advance(76/30*1000+1)
        check(pose.ground_idle(),"knee idle ready")
    end
    local function enter_phase(n)
        check(pose.play_action("guitar"),"knee guitar starts")
        for i=1,n-1 do advance(frames[i]/30*1000+1) end
        check(clips[#clips]==names[n],"reached knee phase "..n)
    end
    if arg and arg[1]=="--knee-loop" then
        reset(); enter_phase(3)
        local track=audio[#audio];local announced=#callback_events
        fail_clip="guitar_0";advance(5367)
        check(pose.ground_idle() and not prop and not track.played and #callback_events==announced,"loop clip refusal stops music and returns knee")
        fail_clip=false;advance(12000)
        check(pose.ground_idle(),"loop refusal cannot advance to a later phase")
        pose.stop("cancel");return
    end
    local native=motion.choose("guitar","music\\guitar_4","sit_knee")
    check(native and #native.phases==5 and native.phases[3].sound=="music\\guitar_4", "knee sequence keeps one chosen track")
    for i,p in ipairs(native.phases) do
        check(p.clip==names[i] and p.duration==frames[i]/30*1000
            and p.item==((i>=2 and i<=4) and "guitar_a" or "")
            and p.loop==(i==3) and (p.sound~="")== (i==3), "native phase contract "..i)
    end
    check(not motion.choose("sausage",nil,"sit_knee") and not motion.choose("guitar",nil,"standing"), "variant compatibility remains explicit")
    reset("sit_1_idle_3")
    local attached,removed=attachments,removals
    local heard,announced,net=#audio,#callback_events,#events
    enter_phase(1)
    check(not prop and packets[#packets].kind=="pose" and #audio==heard and #events==net and #callback_events==announced,"first draw is bare and silent")
    advance(9000)
    check(clips[#clips]==names[2] and prop=="guitar_a" and attachments==attached+1 and #audio==heard,"late update enters only second draw and attaches once")
    advance(71/30*1000-1)
    check(clips[#clips]==names[2] and #audio==heard,"second draw keeps full actual duration")
    advance(2)
    local local_track=audio[#audio]
    check(clips[#clips]==names[3] and local_track.source==actor and #audio==heard+1 and #callback_events==announced+1,"music and local callback start only at accepted guitar clip")
    receive(events[#events],"host")
    local remote=audio[#audio]
    check(remote.key==local_track.key and remote.source==peer and #callback_events==announced+2,"listener receives same selected track once")
    local callback=callback_events[#callback_events]
    receive(events[#events],"host")
    advance(5367)
    check(clips[#clips]=="guitar_0" and packets[#packets].clip=="guitar_0" and #audio==heard+2 and #callback_events==announced+2 and attachments==attached+1,"loop does not restart prop, track or callback")
    advance(12000-5367+1)
    receive(events[#events],"host")
    check(clips[#clips]==names[4] and prop=="guitar_a" and not local_track.played and not remote.played and attachments==attached+1,"first holster retains same prop and stops both sounds")
    advance(61/30*1000+1)
    check(clips[#clips]==names[5] and not prop and removals==removed+1 and packets[#packets].kind=="pose","last holster is bare after one detach")
    advance(31/30*1000+1)
    check(pose.ground_idle() and clips[#clips]=="sit_1_idle_3" and #callback_events==announced+2,"normal completion restores exact previous knee variant")
    check(callback.track==local_track.key,"callback keeps chosen track")
    -- Long track, ending partway through the 15th local picking motion.
    -- Time advances in uneven steps, including all three former rests.
    for _,cancel in ipairs({false,true}) do
        reset("sit_1_idle_2")
        song_ms=77706
        local e,h,c=#events,#audio,#callback_events
        enter_phase(3)
        local start,n,first=t,#packets,#clips
        local play=events[#events]
        receive(play,"host");receive(play,"host")
        check(packets[n].kind=="loop" and packets[n].d==song_ms/1000 and blends[first],
              "single full-length peer loop and blended draw")
        local until_ms=cancel and 21379 or song_ms-1
        while t-start<until_ms do
            advance(math.min(17+(t%41),until_ms-(t-start)))
            check(clips[#clips]=="guitar_0" and blends[#clips] and #packets==n
                and #events==e+1 and #audio==h+2 and #callback_events==c+2
                and audio[h+1].played and audio[h+2].played and prop=="guitar_a",
                "continuous picking without resending, redrawing or replaying sound")
        end
        if cancel then
            pose.toggle()
            check(packets[n+1].d==0 and not prop,"cancel shortens peer prop immediately")
        else
            check(#clips==first+14,"14 full cycles before the last partial one")
            advance(1)
            check(clips[#clips]==names[4] and blends[#clips] and packets[n+1].clip==names[4],
                  "both begin putting away at the audio deadline")
        end
        receive(events[#events],"host");receive(play,"host")
        check(#events==e+2 and not audio[h+1].played and not audio[h+2].played and #audio==h+2,
              "one stop, duplicate start stays silent")
        if not cancel then
            advance(2034);advance(1034)
            check(pose.ground_idle() and clips[#clips]=="sit_1_idle_2" and not prop,"long song returns to exact pose")
        end
        song_ms=12000
    end
    for n=1,5 do
        reset(); enter_phase(n)
        local track=n==3 and audio[#audio] or nil
        pose.toggle()
        check(pose.phase()=="exit" and not prop and (not track or not track.played),"End cancels phase "..n)
        advance(1201)
        check(not pose.is_posed(),"End completes stand after phase "..n)
    end
    for _,reason in ipairs({"move","wounded","death","disconnect","destroy"}) do
        reset(); enter_phase(3);local track=audio[#audio]
        if reason=="move" then moving=1 elseif reason=="wounded" then wounded=true
        elseif reason=="death" then actor_live=false elseif reason=="disconnect" then session=false end
        if reason=="destroy" then fire("actor_on_net_destroy") else advance(1) end
        check(not pose.is_posed() and not prop and not track.played,"forced cleanup "..reason)
    end
    reset(); enter_phase(1)
    check(not pose.select_pose("sleep_idle_0") and not pose.select_pose("sit_1_idle_2")
        and pose.phase()=="action","switch blocked until the action returns")
    pose.toggle();advance(1201)
    check(pose.select_pose("sit_1_idle_2"),"variant switch possible after cancellation")
    advance(76/30*1000+1)
    check(pose.ground_idle() and clips[#clips]=="sit_1_idle_2","selected variant restored after cancelled draw")
    reset(); fail_clip=names[1]
    check(not pose.play_action("guitar") and pose.ground_idle() and not prop,"initial local failure stays idle with no resources")
    fail_clip=false;advance(5000)
    check(pose.ground_idle(),"initial failure cannot advance later")
    for _,failure in ipairs({"attach","sound","clip","main_clip","out_clip"}) do
        reset(); local stage=(failure=="sound" or failure=="main_clip") and 2 or failure=="out_clip" and 3 or 1; enter_phase(stage)
        local heard,announced=#audio,#callback_events
        if failure=="attach" then fail_attach=true elseif failure=="sound" then fail_sound=true else fail_clip=names[stage+1] end
        advance(frames[stage]/30*1000+1)
        check(pose.ground_idle() and not prop and #callback_events==announced,"phase failure cleans and restores knee "..failure)
        if failure=="sound" then check(#audio==heard,"failed main sound never starts") end
        if failure=="main_clip" or failure=="out_clip" then
            check(not audio[#audio].played,"local clip failure leaves no playing sound "..failure)
        end
        fail_attach,fail_sound,fail_clip=false,false,false
        advance(15000)
        check(pose.ground_idle() and not prop and #callback_events==announced,"failed phase never retries "..failure)
    end
    reset(); enter_phase(3)
    local looping_track=audio[#audio];local announced=#callback_events
    fail_clip="guitar_0";advance(5367)
    check(pose.ground_idle() and not prop and not looping_track.played and #callback_events==announced,"loop clip refusal stops music and returns knee")
    fail_clip=false;advance(12000)
    check(pose.ground_idle(),"loop refusal cannot advance to a later phase")
    reset(); enter_phase(4)
    check(not pose.select_pose("sleep_idle_0"),"rest blocked during holster")
    check(not pose.select_pose("sit_1_idle_1") and prop=="guitar_a","no direct switch during holster")
    pose.stop("cancel")
end

local function chair_checks()
    fire("actor_on_net_destroy")
    live,actor_live,session,peer_id,actor_x,peer_x=true,true,true,2,0,2
    local props={vodka="vodka",beer="beer",mineral="mineral_water",energy="energy_drink",
        bread="bread",sausage="kolbasa",guitar="guitar_b"}
    for _,id in ipairs(motion.list("chair")) do
        local spec=assert(motion.choose(id,nil,"chair"))
        local heard,sent,attached,removed=#audio,#events,attachments,removals
        check(motion.start(actor,spec) and not prop,"bare hands at chair entry "..id)
        for stage=1,5 do
            expected_delay=id=="guitar" and 0 or (id=="bread" or id=="sausage") and .45 or 4.3
            if stage>1 then check(motion.next_phase(actor,spec),"chair phase "..stage) end
            trio_actions_sync.begin(spec)
            local p=packets[#packets]
            local item=(stage>=2 and stage<=4) and props[id] or nil
            check(prop==item and p.item==item and p.clip==spec.clip and p.d==spec.duration/1000,
                "same chair item and clip locally and remotely "..id)
            if stage==3 then
                check(#events==sent+1 and #audio==heard+1,"chair sound once "..id)
                receive(events[#events],"7")
                check(#audio==heard+2 and audio[#audio].source==peer and audio[#audio].key==spec.sound,
                    "chair observer sound "..id)
                check(not motion.audio_spec("chair"..id,"invalid"),"reject arbitrary chair sound")
            end
            trio_actions_sync.finish(spec,false)
            if stage==3 then receive(events[#events],"7") end
        end
        motion.stop(actor)
        check(not prop and attachments==attached+1 and removals==removed+1,"one chair prop "..id)
        check(#audio==heard+2 and #events==sent+2 and not audio[#audio].played and not audio[#audio-1].played,
            "both chair sounds stopped "..id)
    end
    expected_delay=0
end

local function ground_checks()
    module("trio_pose_catalog")
    expected_delay=0;session,actor_live,live,wounded,moving,peer_id=true,true,true,false,0,2
    local function enter(id)
        pose.stop("cancel");fire("actor_on_net_destroy")
        check(pose.select_pose(id),"enter "..id)
        if pose.phase()=="enter" then advance(3300) end
        check(pose.ground_idle(),"idle "..id)
    end
    local function perform(id)
        local source=pose.current_pose_id()
        local before=#events
        check(pose.play_action(id),"allowed "..id.." from "..source)
        local seq={}
        for i=1,12 do
            if pose.phase()~="action" then break end
            local packet=packets[#packets]
            check(packet.clip==clips[#clips] and packet.item==prop,"local and peer agree on "..id)
            check(not pose.play_action(id) and not pose.select_pose("sit_0_idle_0"),"no stacking "..id)
            seq[#seq+1]=packet.clip
            if #events>before then receive(events[#events],"7"); before=#events end
            advance(math.ceil(packet.d*1000)+1)
        end
        check(not prop and pose.ground_idle() and pose.current_pose_id()==source,"returns to exact source "..id)
        check(clips[#clips]==source and packets[#packets].clip==source,"restores both idles "..id)
        return table.concat(seq,",")
    end
    for _,source in ipairs({"sit_0_idle_1","sit_1_idle_2","sit_2_idle_3","idle_0_idle_2","idle_0_idle_4"}) do
        enter(source)
        local ids=pose.action_ids()
        for _,id in ipairs(ids) do
            local seq=perform(id)
            check(not seq:find("sit_idle_%d_to_sit_idle") and not seq:find("to_idle_0"),"no intermediate pose "..id)
            if id=="radio" then check(seq:find("raciya_0_talk_0"),"radio talk") end
            if id=="harmonica" then check(seq:find("sit_2_harmonica_1_0") and seq:find("harmonica_1_sit_2_1"),"harmonica draw and remove") end
        end
        for _,id in ipairs({"guitar","harmonica","smoke","pda","sausage","radio","roast_both","light_campfire"}) do
            local allowed=false
            for _,a in ipairs(ids) do if a==id then allowed=true end end
            if not allowed then check(not pose.play_action(id),"forbid "..id.." from "..source) end
        end
    end
    enter("idle_0_idle_2")
    local one,two=perform("smoke"),perform("smoke")
    check(one~=two and (one..two):find("stoya_kurit_1") and (one..two):find("stoya_kurit_2"),"alternate smoke")
    check(not pose.play_action("flask"),"empty-handed drink is absent")
    enter("sit_2_idle_0")
    check(not motion.choose("harmonica","music\\harmonica_6","sit_ass"),"invalid harmonica sound rejected")
    local a,b=perform("harmonica"),perform("harmonica")
    check(a~=b,"alternate harmonica rests")
    pose.stop("cancel")
    local matches={section=function()return "matches" end,id=function()return 21 end,
        name=function()return "matches21" end,parent=function()return actor end}
    objects[21]=matches
    moving=1
    bind_campfire.campfires_all={{object={position=function()return position(0) end},campfire=fire_object}}
    local before=fire_calls
    bind_campfire.campfire_go_on(matches,fire_object)
    check(not fire_lit and not pose.is_posed() and fire_calls==before,"refused motion cannot skip to flame")
    moving=0
    local engine={__eq=function()error("campfire equality not bound")end}
    setmetatable(fire_object,engine)
    bind_campfire.campfires_all={
        {object={},campfire=setmetatable({is_on=function()return false end},engine)},
        {object={position=function()return position(0) end},campfire=fire_object},
    }
    -- Same counter as GAMMA's actor_effects.use_weapon; the match fx holds it for ~2 s.
    local hidden=0
    actor_effects={use_weapon=function(f) hidden=hidden+f*2-1 end}
    for _,rain in ipairs({true,false}) do
        wet,fire_lit=not rain,false
        local before=fire_calls
        bind_campfire.campfire_go_on(matches,rain and fire_object or nil)
        check(fire_calls==before,"no weather roll or discharge on entry")
        check(not fire_lit and clips[#clips]=="uni_anim_in","match attempt even in rain")
        advance(2450);check(clips[#clips]=="uni_anim_b" and not pose.ground_idle() and #pose.action_ids()==0,"one-shot with no menu")
        advance(5366)
        check(fire_calls==before and not fire_lit,"no result before strike finishes")
        wet=rain
        advance(1)
        check(strike_clip=="uni_anim_b" and clips[#clips]=="uni_anim_out","roll before stand-up")
        check(hidden==-1 and fire_lit~=rain and fire_calls==before+1,"current weather at end of strike")
        if xrr then check(relays==(rain and 0 or 1),"one client relay only on success") end
        actor_effects.use_weapon(0);actor_effects.use_weapon(1)
        check(hidden==-1,"weapon stays hidden after the match fx ends")
        bind_campfire.campfire_go_on(matches,fire_object)
        check(fire_calls==before+1,"repeat use spends no second charge")
        advance(2701);check(not pose.is_posed(),"return to prior mode")
        check(hidden==0 and fire_lit~=rain,"restore weapon and ignite only on dry success")
    end
    fire_lit=false
    bind_campfire.campfire_go_on(matches,fire_object)
    check(hidden==-1,"weapon hidden on ignition")
    pose.stop("move")
    check(hidden==0 and not fire_lit,"interrupted ignition restores the weapon once")
    local count=fire_calls
    bind_campfire.campfire_go_on(matches,fire_object)
    advance(2450);advance(5300);pose.stop("move");advance(3000)
    check(not fire_lit and fire_calls==count and hidden==0,"cancelled just before the strike")
    bind_campfire.campfire_go_on(matches,fire_object)
    advance(2450);actor_x=10;advance(5400);advance(2750);actor_x=0
    check(not fire_lit and fire_calls==count and hidden==0,"out of range at strike")
    bind_campfire.campfire_go_on(matches,fire_object)
    advance(2450);objects[21]=nil;advance(5400);advance(2750);objects[21]=matches
    check(not fire_lit and fire_calls==count and hidden==0,"missing match does not ignite")
    for _,rain in ipairs({true,false}) do
        enter("idle_0_idle_2")
        fire_lit,wet,strike_clip=false,not rain,nil
        bind_campfire.campfire_go_on(matches,fire_object)
        check(hidden==-1,"weapon hidden when lighting from an upright pose")
        advance(2450);advance(5366)
        check(fire_calls==count and not fire_lit,"upright still striking")
        wet=rain
        advance(1);count=count+1
        check(strike_clip=="uni_anim_b" and clips[#clips]=="uni_anim_out","upright resolves before stand-up")
        check(fire_lit~=rain and hidden==-1 and fire_calls==count,"upright weather and charge")
        advance(2750)
        check(fire_lit~=rain and pose.is_posed() and hidden==0 and fire_calls==count,"upright resumes without reroll")
        pose.stop("cancel")
    end
    if xrr then check(relays==2,"relay both successes and no failed attempts") end
    check(hidden==0,"no double restore")
    actor_effects=nil
    bind_campfire.campfire_go_on(matches,fire_object)
    check(not pose.is_posed(),"already lit does not replay")
    fire_lit=false
    pass_through=true
    bind_campfire.campfire_go_on({section=function()return "other" end},fire_object)
    if xrr then check(relays==3,"unrelated direct call still uses the original relay") end
    check(not pose.is_posed(),"unrelated item cannot start motion")
end

local mode=arg and arg[1]
if mode=="--ground" then ground_checks();print("PASS "..checks.." direct ground and match checks");return end
if mode=="--chair" then chair_checks();print("PASS "..checks.." chair checks");return end
if mode~="--avatar-regression" and mode~="--knee" and mode~="--knee-loop" then legacy_checks() end
if mode~="--knee" and mode~="--knee-loop" then avatar_regression() end
if mode~="--avatar-regression" then knee_checks() end
if not mode then chair_checks();ground_checks() end
print("PASS "..checks.." action, cancellation, spatial and callback checks")
