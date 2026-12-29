-- GAMMA_MODS points to the read-only MO2 mods directory. LAM2, backpack,
-- input, GAMMA 382 and xrRazom wrappers are the installed scripts, not copies.
local root=assert(os.getenv("GAMMA_MODS"),"set GAMMA_MODS")
local fdda="447- FDDA Redone - lizzardman"
local mod382="382- Guitar Animation - Daiviey"
local function load_module(name,mod)
    local env=setmetatable({},{__index=_G})
    _G[name]=env
    local path=(mod and root.."/"..mod.."/" or "").."gamedata/scripts/"..name..".script"
    setfenv(assert(loadfile(path)),env)()
    return env
end
local checks=0
local function check(ok,msg) assert(ok,msg);checks=checks+1 end
local now,slot,det,fov,ladder,hud=100,3,true,.71,true,nil
local calls,events,packets,sounds,callbacks,queued={}, {}, {}, {}, {}, {}
local mounted,sprint,wounded,fail=false,false,false,nil
local live,posed=true,false
local draws,hides,received,track_length=0,0,nil,39787
local actor={id=function() return 1 end,alive=function()return live end,
    get_attached_vehicle=function()return mounted end,is_talking=function()return false end,
    active_slot=function()return slot end,activate_slot=function(_,s)slot=s end,
    active_detector=function()if det then return {} end end,
    hide_detector=function()det=false end,show_detector=function()det=true end}
local peer={id=function()return 2 end,alive=function()return true end,position=function()return {} end}
db={actor=actor};ui_pda_npc_tab={}; ui_inventory={}; level={
    object_by_id=function(i) if i==2 then return peer end end,
    remove_cam_effector=function()end}
local function nope() error("unexpected direct timer, engine input lock or inventory audio path") end
level.disable_input=nope;level.enable_input=nope;CreateTimeEvent=nope
function IsMoveState(s) return sprint and s=="mcSprint" end
function printf(fmt,...) calls[#calls+1]=string.format(fmt,...) end
function time_global()return now end
function get_console_cmd(_,k) assert(k=="hud_fov");return fov end
function exec_console_cmd(s)fov=assert(tonumber(s:match("^hud_fov (.+)"))) end
function hide_hud_inventory()
    if fail=="close" then error("injected UI failure") end
    hides=hides+1
    liz_fdda_redone_backpack.GUI_on_hide("UIInventory")
end
function RegisterScriptCallback(k,f) callbacks[k]=callbacks[k] or {};callbacks[k][f]=true end
function UnregisterScriptCallback(k,f)callbacks[k][f]=nil end
function xrr_register_cleanup(f)queued[#queued+1]=f end
local function tick(ms)
    now=now+ms
    for f in pairs(callbacks.actor_on_update or {}) do f(nil,ms) end
end
local peers={IsLocalWounded=function()return wounded end,GetPeerCount=function()return 1 end,
    IsPeerHostAt=function()return true end,GetPeerNetidAt=function()return "8" end,
    PeerAvatarId=function(_,id)if id=="8" then return 2 end end}
local function send(_,clip,duration,sound,item)
    check(sound=="" and item=="harmonica_a","only one silent avatar prop")
    packets[#packets+1]={clip=clip,ms=duration*1000,item=item}
end
peers.SendPeerAnimItem=send;peers.SendPeerAnimLoopItem=send
function XrrPlayers() return peers end
XrrSessionActive=true
xrr_script_event={
    register=function(event,fn) assert(event=="trio:sit_audio");received=fn end,
    send=function(event,_,payload)
        events[#events+1]=payload
        received(payload,"host")
        received(payload,"host")
        return true
    end}
axr_main={callback_add=function() end}
function SendScriptCallback() error("inventory harmonica sent a guitar callback") end
ini_sys={r_string_ex=function()end,r_float_ex=function()end}
game={only_allow_movekeys=nope,set_actor_allow_ladder=function(v)ladder=v end,
    stop_hud_motion=function()hud=nil end,get_motion_length=function()return 1700 end,
    play_hud_motion=function(hand,sec,anm,_,speed)
        assert(hand==2 and sec=="trio_inventory_harmonica_hud" and slot==0 and not det)
        if fail==anm then error("injected motion failure") end
        if anm=="anm_harmonica_draw" then draws=draws+1;assert(speed==1)
        elseif anm=="anm_harmonica_show" then assert(speed==.45)
        else assert(anm=="anm_harmonica_holster" and speed==-1) end
        hud=anm
    end}
local function play(self,who)
    if fail=="play" then error("injected sound failure") end
    self.played=true;self.who=who;sounds[#sounds+1]=self
end
sound_object=setmetatable({s2d=2,s3d=0},{__call=function(_,k)
    assert(k:match("^music\\harmonica_[1-5]$"))
    return {key=k,play=play,play_no_feedback=nope,play_at_pos=play,length=function()return track_length end,
      stop=function(self)self.played=false end,playing=function(self)return self.played end,set_position=function()end}
end})
trio_pose={is_posed=function()return posed end}
load_module("lam2",fdda).on_game_start()
load_module("liz_fdda_input_manager",fdda).on_game_start()
load_module("liz_fdda_redone_backpack",fdda)
load_module("guitar_anim",mod382)
load_module("harmonica_anim",mod382)
load_module("xrr_patch_guitar_anim","xrRazom Co-op")
local guitar,startGuitar,playHarmonica=guitar_anim.play_guitar,guitar_anim.play_guitar_anim,harmonica_anim.play_harmonica
load_module("trio_actions_motion")
load_module("trio_actions_sync").on_game_start()
local controller=load_module("trio_inventory_harmonica")
controller.on_game_start()
local use=harmonica_anim.play_harmonica_anim
local item={section=function()return "harmonica_a" end}
check(guitar==guitar_anim.play_guitar and startGuitar==guitar_anim.play_guitar_anim and playHarmonica==harmonica_anim.play_harmonica,"existing item wrappers left intact")
local function open()
    liz_fdda_redone_backpack.is_ui_inventory_open=true
    lam2.add_action(liz_fdda_redone_backpack.get_template_action_backpack_empty())
    tick(1)
    check(lam2.is_running(),"backpack queue running")
    local h,d=hides,draws
    check(use(item) and not use(item) and controller.busy(),"one action per use")
    check(hides==h+1 and not hud,"close inventory before hands")
    tick(10);tick(80)
    if fail=="anm_harmonica_draw" then return end
    check(draws==d+1 and hud=="anm_harmonica_draw" and not ladder and fov==.55 and liz_fdda_input_manager.is_input_disabled,"native draw")
end
local function skip()
    liz_fdda_input_manager.on_before_key_press(68,34,false,{ret_value=true})
end
local function restored()
    tick(30);tick(115);tick(5);tick(175)
    check(not controller.busy() and not lam2.is_running() and not hud,"no residual motion")
    check(not liz_fdda_input_manager.is_input_disabled and fov==.71 and ladder,"input and FOV restored")
    check(slot==3 and det,"weapon and detector restored by LAM2")
    for _,s in ipairs(sounds) do check(not s.played,"orphan sound") end
end
local function run(how)
    local n,e,p=#sounds,#events,#packets
    open()
    if how=="draw" then skip()
    else
        tick(1698);check(#sounds==n,"no early sound");tick(2)
        check(hud=="anm_harmonica_show" and sounds[n+1].who==actor,"one local start")
        if XrrSessionActive then
            check(#events==e+1 and #sounds==n+2 and sounds[n+2].who==peer and sounds[n+1].key==sounds[n+2].key,"one peer sound for duplicate delivery")
            check(packets[p+2].ms==track_length and packets[p+2].clip=="harmonica_0","peer loops for song duration")
        else check(#sounds==n+1 and #packets==p and #events==e,"offline stays local") end
        if how=="play" then tick(7000);skip()
        elseif how=="sprint" then sprint=true;tick(1);sprint=false
        elseif how=="wounded" then wounded=true;tick(1);wounded=false
        elseif how=="level" then for f in pairs(callbacks.on_before_level_changing) do f() end
        else
            tick(track_length-1);check(hud=="anm_harmonica_show" and sounds[n+1].played,"long song still playing")
            tick(1);check(hud=="anm_harmonica_holster" and not sounds[n+1].played,"one reverse holster after track")
            if how=="holster" then skip() else tick(1700) end
        end
        if XrrSessionActive then
            check(#events==e+2 and events[e+2]:find("|stop|",1,true),"one stoppable event pair")
            -- Both peers tear down on a level change. The old avatar is
            -- gone and the packet history is deliberately cleared.
            local lookup=level.object_by_id
            if how=="level" then level.object_by_id=function()end end
            received(events[e+1],"host")
            level.object_by_id=lookup
            check(#sounds==n+2,"late start ignored after "..how)
        end
    end
    if XrrSessionActive then check(packets[#packets].ms==0,"peer motion cancelled") end
    restored()
end
for _,where in ipairs({"draw","play","holster","normal","wounded","level","sprint","normal"}) do run(where) end
XrrSessionActive=false;run("play");run("normal")
for _,bad in ipairs({"play","anm_harmonica_draw","anm_harmonica_show","anm_harmonica_holster"}) do
    fail=bad;open()
    tick(1700);tick(track_length);fail=nil;restored()
end
fail="close";check(not use(item) and not controller.busy(),"UI failure releases pending action")
fail=nil
local activate=actor.activate_slot
actor.activate_slot=function()end
local last_draw=draws
check(use(item),"busy hands test")
tick(10);tick(10001)
check(draws==last_draw,"busy hands timed out without drawing")
restored()
actor.activate_slot=activate
check(use(item),"skip while hands are clearing")
tick(10);skip();restored()
check(#calls==5,"only injected failures logged")
track_length=0;check(not use(item) and not controller.busy(),"missing track does not capture input")
track_length=34424;posed=true;check(not use(item),"do not interrupt a pose")
posed=false;check(not use({section=function()return "guitar_a" end}),"wrong section rejected")
run("normal")
print("PASS "..checks.." inventory harmonica checks with installed LAM2, FDDA input and xrRazom wrappers")
