-- PT3-05. Real chair menu adapter, reservations and pose lifecycle, stubbed xrRazom API.
-- Run from checkout: luajit tests/furniture_pt3.lua
local function load_script(name)
    local m=setmetatable({}, {__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),m)()
    return m
end

local now, client, motion, busy = 1, false, 0, 0
local listeners, verbs, bridge = {}, {}, ""
local function update(dt)
    now=now+dt
    for _,f in ipairs(listeners) do f() end
end
function time_global() return now end
function RegisterScriptCallback(event,fn)
    if event=="actor_on_update" then listeners[#listeners+1]=fn end
end
function vector()
    return {
        set=function(s,x,y,z) s.x,s.y,s.z=x,y,z; return s end,
        distance_to=function(s,p) return math.sqrt((s.x-p.x)^2+(s.y-p.y)^2+(s.z-p.z)^2) end
    }
end
local function v(x,y,z) return vector():set(x,y,z) end
local origin,angle=v(4,2,5),.57
local seat={id=function()return 42 end,section=function()return "placeable_chair" end,
    position=function()return origin end,angle=function()return v(angle,0,0) end}
trio_furniture=load_script("trio_furniture")
axr_main={callback_add=function()end}
trio_actions_motion=load_script("trio_actions_motion")
local function at(x,y,z)
    local p=trio_furniture.transform(origin,angle,v(x,y,z))
    return v(p.x,p.y,p.z)
end
local location=at(1,0,0)
db={actor={id=function()return 1 end,alive=function()return true end,
    is_talking=function()return false end,get_attached_vehicle=function()end,
    position=function()return location end,set_actor_position=function(_,p)location=p end,
    set_actor_direction=function()end}}
local root,hips,alive=at(.39,.01,0),at(.39,.97,0),true
local peer={id=function()return 5 end,alive=function()return alive end,
    position=function()return root end,bone_position=function(_,bone)
        assert(bone=="bip01_pelvis"); return hips
    end}
level={actor_moving_state=function()return motion end,
    object_by_id=function(id) if id==42 then return seat elseif id==5 then return peer end end}
function device() return {cam_dir={getH=function()return 0 end,getP=function()return 0 end}} end
function XrrIsClient()return client end
function XrrIsConnected()return client end
function XrrIsHosted()return not client end
function XrrIsHost()return not client end
function XrrNet()return {GetMySNETID=function()return "mine" end} end
local roster={GetPeerCount=function()return 1 end,GetPeerNetidAt=function()return "peer" end,
    GetPeerLocalIdAt=function()return 5 end,GetPeerHealthAt=function()return alive and 1 or 0 end,
    IsLocalWounded=function()return false end, IsPeerWoundedAt=function()return false end}
function XrrPlayers() return roster end
function se_load_var()return bridge end
xrr_use_intent={request=function()end,register=function(verb,fn)verbs[verb]=fn end,
    requester_avatar=function()return peer end,host_bridge=function(_,_,value)bridge=value end}
game={translate_string=function(id)return id end}
news_manager={send_tip=function(_,key) if key=="st_trio_furniture_busy" then busy=busy+1 end end}
local active,finish,starts=false,nil,0
trio_pose={is_posed=function()return active end,ground_idle=function()return false end,
    kind=function()return active and "furniture" end,phase=function()return active and "idle" end,
    start=function(kind,clips,callback)
        assert(kind=="furniture" and not active)
        assert(table.concat(clips.actions,",")=="vodka,sausage,bread,energy,guitar,beer,mineral")
        for _,id in ipairs(clips.actions) do assert(clips.action_variants[id]=="chair") end
        active,finish,starts=true,callback,starts+1
        return true
    end,
    stop=function(reason)active=false;finish(reason) end}
trio_furniture.supported=function()return true end
trio_furniture.clear=function()return true end
trio_furniture_motion=load_script("trio_furniture_motion")
trio_furniture_pose=load_script("trio_furniture_pose")
local fm=trio_furniture_motion
fm.on_game_start()
trio_furniture_pose.on_game_start()
local function sit()return trio_furniture.request(seat) end

-- A client had reserved this exact chair but remains standing in front of it.
verbs["trio:furniture"](42,1,"old","peer")
assert(not fm.occupied(seat),"standing peer plus an unused lease is not a sitter")
for _,as_client in ipairs({false,true}) do
    client=as_client
    bridge="peer:old|7"; fm.occupied(seat); bridge="peer:old|8"
    assert(not fm.occupied(seat),"replicated revisions do not prove seating")
    local before=starts
    local stale=assert(fm.acquire(seat))
    assert(sit(),"a leftover local token cannot block a fresh request")
    sit()
    update(30)
    assert(active and starts==before+1 and busy==0 and fm.occupied(seat),"one click, one pose, no wait for a grant")
    assert(not fm.release(stale),"the superseded token cannot release the new pose")
    update(5500)
    assert(active and busy==0,"a missing reply must not eject the seated actor")
    trio_pose.stop("command")
    assert(not fm.occupied(seat) and sit(),"same seat immediately reusable")
    update(20)
    assert(active and starts==before+2)
    trio_pose.stop("command")
    hips=at(-.18,.64,0)
    assert(fm.occupied(seat) and not fm.acquire(seat) and not sit() and busy==1,"a seated peer really occupies the chair")
    root,hips=at(-.11,.01,-.016),at(-.179,.63,0)
    assert(fm.occupied(seat),"the other player's action must not free their seat")
    alive=false
    assert(not fm.occupied(seat),"dead peer does not occupy the seat")
    alive=true
    root,hips=at(.39,.01,0),at(.39,.97,0)
    assert(not fm.occupied(seat) and sit())
    hips=at(-.18,.64,0)
    update(10)
    assert(not active and busy==2,"recheck real occupancy just before placement")
    hips=at(.39,.97,0)
    busy=0
    print("PASS PT3-05: empty, repeat, stale, occupied, action, late arrival",client and "client" or "host")
end
