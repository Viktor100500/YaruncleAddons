-- Run in repository root with Lua 5.1. No game or network. The calls below are stubs.
local name = "gamedata/scripts/trio_peer_val.script"
local path = "dynamics\\weapons\\wpn_val\\wpn_val"
local cfg = {visual=path..".ogf", position="-0.011503, 0.037111, 0.041798",
             orientation="2.647472, -3.952933, 9.266138"}
local ids, live, callbacks, clock = {3}, {}, {}, 0
clsid = {xrr_avatar=42}
level = {object_by_id=function(id) return live[id] end}
function time_global() return clock end
function vector() return {set=function(_,x,y,z) return {x,y,z} end} end
function system_ini()
    return {section_exist=function(_,s) return s=="wpn_val" end,
            line_exist=function(_,s,k) return s=="wpn_val" and cfg[k]~=nil end,
            r_string=function(_,s,k) assert(s=="wpn_val") return cfg[k] end}
end
function RegisterScriptCallback(k, f) assert(not callbacks[k]) callbacks[k]=f end
function XrrPlayers()
    return {GetPeerCount=function() return #ids end,
            GetPeerLocalIdAt=function(_,i) return ids[i] end}
end
local function boot()
    callbacks={}
    dofile(name)
    on_game_start()
    on_game_start()
end
local function tick()
    clock=clock+60
    callbacks.actor_on_update()
end
function printf(msg, ...)
    assert(not msg:find("] %%s$"), tostring((...)))
end
local function avatar(id, class)
    local a={id=function() return id end,clsid=function() return class end,
             alive=function(self) return not self.dead end,active_item=function(self) return self.active end}
    live[id]=a
    return a
end
local function gun(owner,id,section)
    local item={owner=owner, sec=section, model=path, calls={}}
    function item:id() return id end
    function item:section() return self.sec end
    function item:parent() return self.owner end
    function item:get_visual_name() return self.model end
    function item:cast_Weapon() if not self.unavailable then return self end end
    function item:Set_mOffset(p,r)
        assert(live[id]==self, "stale object")
        self.calls[#self.calls+1]={p[1],p[2],p[3],r[1],r[2],r[3]}
    end
    live[id],owner.active=item,item
    return item
end
local function verify(w,n,applied)
    assert(#w.calls==n,"unexpected writes to "..w.sec)
    local v=applied and {-0.043974,-0.130569,-0.000355,0.254722,-4.49195,7.706167}
                    or {-0.011503,0.037111,0.041798,2.647472,-3.952933,9.266138}
    for i=1,6 do assert(w.calls[n][i]==v[i]) end
end

for k,v in pairs({position="0,0,0",orientation="2.6,0,9",visual="other.ogf"}) do
    local original=cfg[k]
    cfg[k]=v
    boot()
    assert(not next(callbacks))
    cfg[k]=original
end
local roster=XrrPlayers
XrrPlayers=nil
boot()
assert(not next(callbacks))
XrrPlayers=roster
boot()
db={actor=avatar(1,42)}
local a,npc = avatar(3,42),avatar(4,99)
local own,other=gun(db.actor,10,"wpn_val"),gun(npc,11,"wpn_val")
ids={1,4,65535,0,3}
local w=gun(a,12,"wpn_val")
tick()
assert(#w.calls==0)
XrrSessionActive=true
for _,s in ipairs({"wpn_vintorez","wpn_vintorez_n1","wpn_vintorez_m1","wpn_vintorez_m2",
                   "wpn_vintorez_isg","wpn_val_modern","wpn_val_tac","wpn_val_1p29",
                   "wpn_val_kobra","wpn_val_pso1m21","wpn_ak74"}) do
    w.sec=s
    tick()
    assert(#w.calls==0)
end
w.sec="wpn_val"
w.owner=db.actor
tick()
w.owner=a
w.model="wrong.ogf"
tick()
w.model=path:upper():gsub("\\","/")..".OGF"
a.dead=true
tick()
a.dead=false
w.unavailable=true
tick()
assert(#w.calls==0 and #own.calls==0 and #other.calls==0)
w.unavailable=false
tick()
tick()
verify(w,1,true)
local ak=gun(a,13,"wpn_ak74")
tick()
verify(w,2,false)
a.active=w
tick()
verify(w,3,true)
local replacement=gun(a,12,"wpn_val")
tick()
verify(replacement,1,true)
verify(w,3,true)
local second=avatar(5,42)
local secondGun=gun(second,14,"wpn_val")
ids={3,5}
tick()
verify(secondGun,1,true)
ids={5}
tick()
verify(replacement,2,false)
XrrSessionActive=false
tick()
verify(secondGun,2,false)
XrrSessionActive=true
tick()
verify(secondGun,3,true)
second.active=nil
live[14]=nil
tick()
callbacks.actor_on_net_destroy()
assert(#own.calls+#other.calls+#ak.calls==0)
print("OK Lua stub: guards, actor/NPC, variants, swap, ID reuse, peers, disconnect, despawn")
