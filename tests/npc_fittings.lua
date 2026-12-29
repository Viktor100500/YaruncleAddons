-- lua 5.1 / LuaJIT, no game process. Replay native clip sequences and item lifetime events.
local files = "gamedata/scripts/"
local checks = 0
local function check(ok, why) assert(ok, why); checks=checks+1 end
local function close(a,b) return math.abs(a-b)<1e-6 end
local rifle="wpn_remington700"
local torch="device_torch"
local head="actors/stalker_nebo/stalker_nebo_dynamic_rookie_2"
local config={
    [rifle]={animation_slot="3",position="-0.013898,0.02815,-0.008315",orientation="1.888384,-3.969282,9.402644"},
    [torch]={attach_bone_name="bip01_head",attach_position_offset="0.134,-0.007,0.09",attach_angle_offset="3.062,0.008,-1.532"},
    trio_nebo_rookie_torch={}
}
local ini={}
function ini:section_exist(s) return config[s]~=nil end
function ini:line_exist(s,k) return config[s][k]~=nil end
function ini:r_string(s,k) return config[s][k] end
function system_ini() return ini end
function vector()
    return {set=function(self,x,y,z)self.x,self.y,self.z=x,y,z;return self end}
end
clsid={stalker=1,script_stalker=2,xrr_avatar=3}
AC_ID=0
local cb,objects,serial={},{},0
level={object_by_id=function(id)return objects[id]end}
function RegisterScriptCallback(k,f) cb[k]=f end
XrrSessionActive=true
function XrrPlayers()return {IsPlayerDummy=function(_,id)return id==999 end}end
local function load()
    cb={}
    state_mgr_animation={animation={add_anim=function(self,key,flag)
        checks=checks+1
        assert(self.npc and type(key)=="string" and flag==47)
        return key,flag
    end}}
    local env=setmetatable({},{__index=_G})
    setfenv(assert(loadfile(files.."trio_npc_fittings.script")),env)()
    env.on_game_start()
end
local function object(id,sec,model)
    serial=serial+1
    local o={sec=sec,model=model,serial=serial}
    function o:name()return self.sec.."_"..self.serial end
    objects[id]=o
    function o:id()return id end
    function o:section()return self.sec end
    function o:get_visual_name()return self.model end
    function o:parent()return self.owner end
    function o:cast_Weapon()return self end
    function o:Set_mOffset(p,r) self.p,self.r=p,r; self.changes=(self.changes or 0)+1 end
    function o:attachable_item_enabled()return self.on end
    function o:enable_attachable_item(b)assert(self.on~=b);self.on=b end
    function o:attachable_item_load_attach(k)assert(not self.on);self.attach=k;self.loads=(self.loads or 0)+1 end
    return o
end
local function setup(id)
    local n=object(id or 31,"sim_default_csky_0",head)
    n.class=clsid.script_stalker
    function n:animation_count()return self.count or 1 end
    function n:clsid()return self.class end
    function n:alive()return not self.dead end
    function n:object(sec)assert(sec==torch);return self.light end
    function n:active_item()return self.gun end
    function n:best_enemy()return self.enemy end
    function n:bone_position()error("unexpected per-frame bone read")end
    n.gun=object(37,rifle,"Dynamics\\weapons\\wpn_remington700\\wpn_remington700_world.ogf")
    n.light=object(44,torch,"dynamics/devices/dev_torch_light/dev_torch_light")
    n.gun.owner,n.light.owner,n.light.on=n,n,true
    return n,n.gun,n.light
end
local function tick(n,clip)
    if clip then
        local played,flag=state_mgr_animation.animation.add_anim({npc=n},clip,47)
        check(played==clip and flag==47,"original motion and return values")
    end
    cb.npc_on_update(n)
end
local function original(g)
    return close(g.p.x,-.013898) and close(g.p.y,.02815) and close(g.p.z,-.008315)
        and close(g.r.x,1.888384) and close(g.r.y,-3.969282) and close(g.r.z,9.402644)
end
load()
local n,g,h=setup()
tick(n,"idle_3_idle_0")
check(not g.p and h.attach=="trio_nebo_rookie_torch" and h.on,"standing head only")
for _,clip in ipairs({"cr_idle_3_in","cr_idle_3_0","cr_idle_3_1","cr_idle_3_2","cr_idle_3_out"}) do
    tick(n,clip)
    check(close(g.r.y,27.5) and close(g.p.x,-.020),"both hands during "..clip)
end
for i=1,20 do tick(n) end
check(g.changes==5 and h.loads==1,"no chatter while aiming or turning")
tick(n,"idle_3_idle_1");check(original(g),"standing up")
tick(n,"prisluh_3_idle_1");check(g.changes==6,"different low idle")
tick(n,"cr_idle_3_1");n.count=0;tick(n);check(original(g),"unannounced animation reset")
n.count=nil
tick(n,"cr_idle_3_1");n.enemy=true;tick(n);check(original(g),"combat")
n.enemy=nil;tick(n,"cr_idle_3_1")
n.gun=nil;tick(n);check(original(g),"holster")
n.gun=g;tick(n,"cr_idle_3_1");g.owner=nil;cb.npc_on_item_drop(n,g)
check(original(g),"give to actor")
n.model="helmet";tick(n);check(h.attach==torch and h.on,"change head")
n.model=head;h.on=false;tick(n);check(h.loads==2 and not h.on,"never enable flashlight")
h.on=true;g.owner=n;tick(n,"cr_idle_3_in");cb.npc_on_death_callback(n)
check(original(g) and h.attach==torch and h.on,"death")
for _,id in ipairs({AC_ID,999,55}) do
    n,g,h=setup(id)
    if id==55 then n.class=clsid.xrr_avatar end
    tick(n,"cr_idle_3_in")
    check(not h.loads and not g.p,"actor, dummy and peer excluded")
end
n,g,h=setup()
n.model="actors/stalker_ecologist/stalker_ecolog_vested_crbn_2";tick(n,"cr_idle_3_in")
check(g.p and not h.loads,"same rifle grip, no other head altered")
local replacement=object(g:id(),rifle,g.model)
cb.npc_on_net_destroy(n)
check(not replacement.p and g.changes==1,"do not touch reused ID or stale item")
n,g,h=setup()
g.sec="wpn_val";tick(n,"cr_idle_3_in");check(not g.p,"VAL untouched")
g.sec=rifle;g.model="new_world";tick(n,"cr_idle_3_in");check(not g.p,"different Remington model")
cb.actor_on_net_destroy()
config[rifle].orientation="1,2,3"
config[torch].attach_position_offset="1,2,3"
load()
check(not cb.npc_on_update and not cb.actor_on_update,"respect mod overrides")
print("PASS "..checks.." NPC weapon and torch checks")
