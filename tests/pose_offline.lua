-- R28-03. Lua 5.1. The engine, input and xrRazom boundary are doubles.
-- The pose, catalogue, playback, HUD fire callbacks and furniture scripts are real.
bit = require("bit")
local function load_module(name)
    local env=setmetatable({}, {__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),env)()
    _G[name]=env
    return env
end
local events,now={},0
function RegisterScriptCallback(key,cb)
    events[key]=events[key] or {}
    table.insert(events[key],cb)
end
function time_global() return now end
local function tick(ms)
    now=now+ms
    for _,cb in ipairs(events.actor_on_update) do cb() end
end

local role,peer_reads,outgoing,leases="offline",0,0,0
function XrrIsHosted() return role=="host" end
function XrrIsHost() return role=="host" end
function XrrIsConnected() return role=="client" end
function XrrIsClient() return role=="client" end
XrrSessionActive=true -- a stale flag must not enable network access
local function forbidden()
    leases=leases+1
    error("unexpected transport call")
end
xrr_use_intent={register=function() end, request=forbidden,host_bridge=forbidden}
local peers={GetPeerCount=function() return 0 end,IsLocalWounded=function() return false end,
    SendPeerAnim=function(_,name) assert(name); outgoing=outgoing+1 end,SendPeerGesture=forbidden}
function XrrPlayers()
    if role=="offline" then peer_reads=peer_reads+1; error("offline peer access") end
    return peers
end
local V={}
V.__index=V
function vector() return setmetatable({},V) end
function V:set(x,y,z)
    if type(x)=="table" then return self:set(x.x,x.y,x.z) end
    self.x,self.y,self.z=x,y,z
    return self
end
function V:distance_to(o)
    return math.sqrt((self.x-o.x)^2+(self.y-o.y)^2+(self.z-o.z)^2)
end
local function point(x,y,z) return vector():set(x,y,z) end
local function noop() end
function ray_pick()
    return {set_flags=noop,set_ignore_object=noop,set_position=noop,set_range=noop,
        set_direction=function(self,d) self.floor=d.y==-1 end,
        query=function(self) return self.floor end}
end
local pos=point(.9,0,.71)
local origin=vector():set(pos)
local cam,move,section=0,0,"placeable_chair"
local clips={}
local weapon={state=0,get_state=function(self) return self.state end}
weapon_state={fire=5,fire2=6}
function IsWeapon(item) return item==weapon end
local actor={id=function() return 1 end,alive=function() return true end,
    active_item=function() return weapon end, is_talking=function() return false end,
    get_attached_vehicle=noop, get_visual_name=function() return "actor" end,
    position=function() return vector():set(pos) end,
    set_actor_direction=noop, set_actor_position=function(_,p) pos=vector():set(p) end,
    play_cycle=function(_,name) clips[#clips+1]=name end}
local prop={id=function() return 42 end, section=function() return section end,
    name=function() return "seat" end, position=function() return point(0,0,0) end,
    angle=function() return point(0,0,0) end}
level={actor_moving_state=function() return move end, get_active_cam=function() return cam end,
    set_active_cam=function(c) cam=c end,object_by_id=function(id) if id==42 then return prop end end}
db={actor=actor}
function device() return {cam_dir={getH=function() return .1 end,getP=function() return 0 end}} end
DIK_keys={MOUSE_1=100,DIK_END=207}
key_bindings={kWPN_FIRE=9}
local motion=load_module("trio_pose_motion")
local cat=load_module("trio_pose_catalog")
local hud=load_module("trio_actions_hud")
local furniture=load_module("trio_furniture")
local fm=load_module("trio_furniture_motion")
local fp=load_module("trio_furniture_pose")
local pose=load_module("trio_pose")
fm.on_game_start()
fp.on_game_start()
pose.on_game_start()
local acquisitions=0
local reserve=fm.acquire
fm.acquire=function(...)
    acquisitions=acquisitions+1
    return reserve(...)
end
local function no_fire()
    local flags={ret_value=true}
    hud.on_before_fire(flags)
    return not flags.ret_value
end
local function restored()
    assert(not pose.is_posed() and not motion.is_playing_local() and cam==0,"controller still active")
    assert(actor:active_item()==weapon and weapon.state==0 and not no_fire(),"weapon input not restored")
end
local function hold()
    assert(pose.phase()=="idle" and cam==2 and no_fire(),"not in idle")
    local before=#clips
    tick(18000)
    assert(pose.phase()=="idle" and #clips>before and clips[#clips]==clips[before],"idle did not repeat")
    assert(#pose.action_ids(true)==0 and not pose.play_action("bread"),"peer action leaked")
    assert(not fp.action_available() and not fp.begin_action(),"seat action leaked")
end
weapon.state=weapon_state.fire
assert(not pose.start(),"entered during a burst")
weapon.state=0
assert(not pose.select_mode("stand") and not pose.select_pose("prisyad"))
assert(pose.select_mode("sit") and pose.phase()=="enter" and no_fire())
tick(3200)
hold()
local id=pose.current_pose_id()
local target=cat.get(id).seat==0 and "sit_2_idle_1" or "sit_0_idle_1"
assert(pose.select_pose(target) and pose.phase()=="change")
tick(6000)
assert(pose.current_pose_id()==target and clips[#clips]==target)
hold()
-- An input owned by the HUD stays blocked past the last stand-up frame.
hud.claim_pose_click()
assert(pose.stop("command") and pose.phase()=="exit" and no_fire())
tick(4000)
assert(not pose.is_posed() and no_fire())
local release={ret_value=true}
hud.on_before_key_release(DIK_keys.MOUSE_1,key_bindings.kWPN_FIRE,false,release)
assert(not release.ret_value)
restored()
assert(pose.start())
tick(3000)
move=1
tick(10)
move=0
restored()
local n=0
for key,m in pairs(furniture.models) do
    if m.kind=="chair" or (m.kind=="bed" and not m.native) then
        section=key
        assert(furniture.request(prop),key)
        tick(1)
        assert(pose.phase()=="enter" and no_fire(),key)
        tick(3000)
        if m.kind=="bed" then
            assert(clips[#clips]=="sit_to_sleep_0")
            tick(4000)
            assert(clips[#clips]=="sleep_idle_0")
            pos=point(3,0,2)
            tick(1)
        elseif key=="placeable_couch1" then assert(clips[#clips]=="ya_sofa_idle_rnd_1") end
        hold()
        assert(pose.stop("command") and no_fire())
        tick(5000)
        if m.kind=="bed" then
            assert(clips[#clips]=="sit_0_to_idle_0")
            tick(1000)
        end
        restored()
        assert(pos:distance_to(origin)<.00001,"origin lost: "..key)
        n=n+1
    end
end
assert(n==9 and acquisitions==0 and outgoing==0 and peer_reads==0 and leases==0)
-- A queued request cannot cross the offline/connected boundary.
section="placeable_bed_2"
assert(furniture.request(prop))
role="client"
tick(10)
restored()
assert(pos:distance_to(origin)==0 and outgoing==0)
role="offline"
assert(pose.start())
role="client"
tick(10)
restored()
assert(outgoing==0)
-- Simulate session loss separately from a pose begun offline.
for _,side in ipairs({"host","client"}) do
    role=side
    local before=outgoing
    local reason
    assert(pose.start("ground",nil,function(r) reason=r end))
    tick(3000)
    tick(1500)
    assert(outgoing>=before+3 and #pose.action_ids()>0)
    before=outgoing
    role="offline"
    tick(10)
    assert(reason=="disconnect" and outgoing==before)
    restored()
    role=side
    assert(furniture.request(prop))
    tick(10)
    tick(2000)
    tick(4000)
    before=outgoing
    role="offline"
    tick(10)
    assert(pos:distance_to(origin)==0 and outgoing==before)
    restored()
end
assert(peer_reads==0 and leases==0)
print("PASS ground, switch, fire lock, "..n.." props, zero offline transport, simulated session boundaries")
