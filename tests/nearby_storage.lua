-- Read-only storage preflight tests; native transfers and host arbitration need game acceptance.
-- luajit tests/nearby_storage.lua [path/to/trio_nearby_storage.script] [native scripts directory]
local path=arg[1] or "gamedata/scripts/trio_nearby_storage.script"
local world,state,settings={},{workshop_stashes={}},{}
local range=10
local candidates={}
local pending={}
clsid={inventory_box_s=1}
db={}
local function object(id,sec,x,kind)
    settings[sec]=settings[sec] or {}
    local o={key=id,sec=sec,x=x or 0,kind=kind or 1,content={},mass=0}
    function o:id() return self.key end
    function o:section() return self.sec end
    function o:clsid() return self.kind end
    function o:parent() return world[self.owner] end
    function o:weight() return self.mass end
    function o:inv_box_closed_status() return self.closed or false end
    function o:inv_box_can_take_status() return not self.no_take end
    function o:iterate_inventory_box(f) for _,item in ipairs(self.content) do f(self,item) end end
    world[id]=o; return o
end
local actor=object(0,"actor",0,9); db.actor=actor
local function item(id,owner,mass)
    local o=object(id,"medkit",0,8); o.owner=owner; o.mass=mass
    world[owner].content[#world[owner].content+1]=o
    return o
end
level={object_by_id=function(id) assert(id~=nil); return world[id] end}
alife_storage_manager={get_state=function() return state end}
ui_mcm={get=function(key) assert(key=="craft_from_stashes/range"); return range end}
function distance_between_safe(a,b) return math.abs(a.x-b.x) end
function GetStashesInRange(r) assert(r==range); return candidates end
ini_sys={section_exist=function(_,s) return settings[s]~=nil end,
    r_string_ex=function(_,s,k) assert(settings[s],"unknown section read: "..tostring(s)); return settings[s][k] end,
    r_float_ex=function(_,s,k) return settings[s] and settings[s][k] end}
game={translate_string=function(s) return ({stash_name="Crate",trio_nearby_source="Storage"})[s] or s end}
ui_item={get_obj_name=function(o) return o:section() end}
utils_catspaw_common={get_stash_hint=function(id) return world[id] and world[id].hint end}
XrrSessionActive=true
function XrrWorld() return {IsItemIntentPending=function(_,id) return pending[id] end} end
local storage={}; setmetatable(storage,{__index=_G})
local chunk=assert(loadfile(path)); setfenv(chunk,storage); chunk()
local count=0
local function check(name,ok) assert(ok,name); count=count+1; print("PASS "..name) end
local a=object(10,"inventory_box",2)
local b=object(11,"small",3); settings.small={placeable_type="stash",capacity=5,inv_name="stash_name"}
local empty=object(12,"other",10)
local outside=object(13,"inventory_box",10.01)
local closed=object(14,"inventory_box",1); closed.closed=true
local denied=object(15,"inventory_box",1); denied.no_take=true
local corpse=object(16,"corpse",1,4)
local held=object(17,"inventory_box",1); held.owner=0
local i=item(100,10,4)
local j=item(101,11,3)
local k=item(102,0,2)
a.content[#a.content+1]=i -- duplicate callback must not duplicate ID or weight
a.content[#a.content+1]=j -- stale iterator entry belongs to another box
a.hint="Same"; b.hint="Same"
candidates={10,11,12,13,14,15,16,17,10}
local snap=storage.scan(10)
check("three sources including empty boundary",#snap.sources==3 and snap.by_id[12]~=nil)
check("outside, closed, denied, corpses and actor-owned excluded",not snap.by_id[13] and not snap.by_id[14] and not snap.by_id[15] and not snap.by_id[16] and not snap.by_id[17])
check("deduplicated real IDs and verified parent",#snap.items==2 and snap.owner_by_id[100]==10 and snap.owner_by_id[101]==11 and not snap.owner_by_id[102])
check("full weights and native capacity",snap.by_id[10].weight==4 and snap.by_id[10].limit==60 and snap.by_id[11].limit==5 and snap.by_id[12].limit==nil)
check("same labels distinct by stable ID",snap.by_id[10].label~=snap.by_id[11].label and snap.by_id[10].label:find("#10",1,true))
local ok,reason,total=storage.can_fit(snap.by_id[11],{k,k})
check("stack IDs count once and exact capacity accepted",ok and total==5)
ok,reason,total=storage.can_fit(snap.by_id[11],{k},.01)
check("pending put weight rejects overflow",not ok and reason=="full" and total>5)
check("unlimited remains no invented cap",storage.can_fit(snap.by_id[12],100000))
check("single item accepted",storage.can_fit(snap.by_id[11],k))
check("fresh actor ownership resolves",storage.check_item(10,11,102,true)==k)
local obj,s=storage.check_item(10,10,100,false)
check("source item resolves",obj==i and s.id==10)
i.owner=11
obj,reason=storage.check_item(10,10,100,false)
check("changed parent rejects stale ID",not obj and reason=="stale")
i.owner=10; pending[100]=true
obj,reason=storage.check_item(10,10,100,false)
check("inflight request blocked",not obj and reason=="pending")
pending[100]=nil
world[10]=nil
obj,reason=storage.check_source(10,10)
check("disappeared source unavailable",not obj and reason=="unavailable")
world[10]=a; a.closed=true
obj,reason=storage.check_source(10,10)
check("newly closed source denied",not obj and reason=="denied")
a.closed=false; a.x=12
check("direct stash does not bypass range",not storage.scan(10).by_id[10])
range=15
check("MCM range read on each scan",storage.scan(10).by_id[10]~=nil)
range=10; a.x=2
local bench=object(20,"workbench",5,7)
settings.workbench.item_section="workshop_item"
settings.workshop_item={placeable_type="workshop",placeable_section="workbench"}
local underground=object(21,"workshop_stash",55)
state.workshop_stashes[20]=21
check("underground workshop uses real furniture anchor",storage.scan(21).by_id[21].access_id==20)
check("other underground workbenches are not direct sources",not storage.scan(10).by_id[21])
bench.x=11
check("workshop anchor outside range excluded",not storage.scan(21).by_id[21])
bench.x=5; bench.sec="actor"; underground.x=1; candidates[#candidates+1]=21
check("recycled workshop anchor never grants box access",not storage.scan(21).by_id[21])
bench.sec="workbench"; bench.owner=0
check("actor-held workshop anchor denied",not storage.scan(21).by_id[21])
bench.owner=nil
local m1=object(30,"anom_inv_stash",4)
local m2=object(31,"anom_inv_stash",6)
local hidden=object(32,"hidden_anom_stash",60)
anomalous_stash={hidden_stash=32,anom_stashes={[30]=true,[31]=true}}
candidates[#candidates+1]=30; candidates[#candidates+1]=31
local h=item(103,32,1)
snap=storage.scan(10)
check("shared hidden stash single source and item",snap.by_id[32].access_id==30 and #snap.by_id[32].items==1 and snap.owner_by_id[103]==32)
check("anomalous physical markers never become sources",not snap.by_id[30] and not snap.by_id[31])
m1.closed=true; m2.no_take=true
check("locked markers do not grant hidden access",not storage.scan(32).by_id[32])
m1.closed=false; m2.no_take=false
world[30]=nil; world[31]=nil; hidden.x=1
check("hidden box itself never grants access",not storage.scan(32).by_id[32])
local recycled=object(30,"corpse",3,4)
check("recycled anomalous marker denied",not storage.scan(32).by_id[32])
b.hint=nil; state.player_created_stashes={[11]="small"}
check("HF localized fallback name",storage.scan(10).by_id[11].label=="Crate")
local ordinary=object(40,"inventory_box",2); candidates[#candidates+1]=40
check("plain box uses localized generic name",storage.scan(10).by_id[40].label:find("Storage",1,true)~=nil)
ordinary.sec="unregistered_section"
check("unknown section not read via ini",storage.scan(10).by_id[40]~=nil)
treasure_manager={caches={[40]="medkit,bandage"}}
check("unspawned treasure excluded",not storage.scan(10).by_id[40])
treasure_manager.caches[40]=true
check("opened treasure still accessible",storage.scan(10).by_id[40]~=nil)
treasure_manager.caches[40]=false
check("emptied treasure available for putting",storage.scan(10).by_id[40]~=nil)
local missing=item(104,10,1); table.remove(a.content)
obj,reason=storage.check_item(10,10,104,false)
check("parent without actual inventory membership rejected",not obj and reason=="stale")
check("read-only scan has no transfer API",a.use==nil and a.transfer_item==nil)
-- Deferred UI scan has exactly the same sources/owners/mass as transaction scan.
local job=storage.begin_scan(10)
local deferred,steps=nil,0
repeat deferred=storage.step_scan(job,1);steps=steps+1;assert(steps<200) until deferred
local direct=storage.scan(10)
check("incremental scan needs multiple bounded steps",steps>1 and deferred.id_only)
check("incremental source count and weights match",#deferred.sources==#direct.sources and deferred.by_id[10].weight==direct.by_id[10].weight)
local match=true
for id,owner in pairs(direct.owner_by_id) do if deferred.owner_by_id[id]~=owner then match=false end end
check("incremental IDs match synchronous authoritative scan",match and #deferred.items==#direct.items)
local userdata=false
for _,source in ipairs(deferred.sources) do
    if source.box then userdata=true end
    for _,entry in ipairs(source.items) do if type(entry)~="number" then userdata=true end end
end
check("deferred scan retains only IDs for engine objects",not userdata)
-- Change an ID's owner after the native enumeration but before metadata is read.
job=storage.begin_scan(10)
assert(not storage.step_scan(job,1))
i.owner=11
repeat deferred=storage.step_scan(job,1) until deferred
check("deferred item owner revalidated after frame boundary",deferred.owner_by_id[100]~=10)
i.owner=10
function i:condition() return self.cond or .5 end
local before=storage.scan(10).item_state_by_id[100]
i.cond=.7
check("same ID and weight carries condition change",storage.scan(10).item_state_by_id[100]~=before)
function IsWeapon(o) return o==i end
function i:get_ammo_in_magazine() return self.rounds or 3 end
before=storage.scan(10).item_state_by_id[100]
i.rounds=2
check("real weapon API fingerprint tracks magazine rounds",storage.scan(10).item_state_by_id[100]~=before)
local ammo=item(105,10,1)
function IsAmmo(o) return o==ammo end
function ammo:ammo_get_count() return self.rounds or 20 end
local mixed=storage.scan(10)
check("mixed weapon ammo and ordinary IDs scanned",mixed.owner_by_id[100]==10 and mixed.owner_by_id[105]==10 and mixed.owner_by_id[101]~=nil)
before=mixed.item_state_by_id[105]
ammo.rounds=19
check("same ammo pack ID tracks rounds",storage.scan(10).item_state_by_id[105]~=before)
i.get_ammo_in_magazine=nil;ammo.ammo_get_count=nil
check("incompatible object without ammo methods remains scannable",storage.scan(10).owner_by_id[105]==10)
-- Exercise the real Lua request dispatcher and SE dirty hook when present.
-- The two stores and their replication are stand-ins, not a live pair.
if arg[2] then
    local function script(file)
        local m=setmetatable({},{__index=_G})
        local f=assert(loadfile(file)); setfenv(f,m);f()
        return m
    end
    local names=script((path:gsub("trio_nearby_storage.script$","trio_nearby_names.script")))
    trio_nearby_storage=storage
    trio_nearby_rename={install=function()end}
    local server,client,wire,dirty={},{},nil,{}
    local peer=object(90,"avatar",1,9)
    function level.name() return "lab" end
    function actor:alive() return true end
    function peer:alive() return not self.dead end
    db.storage={}
    local function role(host)
        XrrHosting=host
        db.actor=host and actor or peer
        state.se_object=host and server or client
    end
    function XrrIsHosted() return XrrHosting end
    function XrrIsConnected() return XrrSessionActive and not XrrHosting end
    function XrrIsClient() return not XrrHosting end
    function XrrPlayers() return {PeerAvatarId=function(_,sender) return sender=="42" and 90 or -1 end} end
    function XrrWorld() return {
        MarkSeObjectDirty=function(_,id) dirty[id]=(dirty[id] or 0)+1 end,
        SendUseIntent=function(_,...) wire={...} end
    } end
    function se_load_var(id,_,key)
        local row=state.se_object[id]
        return row and row[key]
    end
    function se_save_var(id,_,key,value)
        assert(XrrHosting and state.se_object==server,"peer wrote a local alias")
        server[id]=server[id] or {}
        server[id][key]=value
    end
    local function copy(store)
        local result={}
        for id,row in pairs(store) do
            result[id]={}
            for k,v in pairs(row) do result[id][k]=v end
        end
        return result
    end
    xrr_use_intent=script(arg[2].."/xrr_use_intent.script")
    script(arg[2].."/xrr_patch_se_store.script").on_game_start()
    names.on_game_start()
    role(true)
    local med=string.char(204,229,228,232,246,232,237,224)
    local ammo_name=string.char(207,224,242,240,238,237,251)
    candidates={}
    settings.placeable_storage06={capacity=170,placeable_type="stash",item_section="decor_storage06"}
    settings.decor_storage06={inv_name="stash_name"}
    for id=41,46 do
        object(id,"placeable_storage06",2)
        state.player_created_stashes[id]="decor_storage06"
        item(id+1000,id,id==42 and 169.8 or 1)
        candidates[#candidates+1]=id
    end
    local t=names.capture(42)
    check("host rename marks only the real box",names.submit(t,"  "..med.." ")=="done" and dirty[42]==1)
    check("stale dialog cannot overwrite an edit",names.submit(t,"old")=="conflict")
    role(false)
    check("client sends a request, no local alias",names.submit(names.capture(46),ammo_name)=="pending"
        and wire[2]==46 and not storage.shared_name(46))
    XrrSessionActive=false
    check("disconnected peer cannot write to the orphaned world",names.submit(names.capture(46),"Offline")=="unavailable")
    XrrSessionActive=true
    role(true)
    local function deliver(sender) OnWorldUseIntent(wire[1],wire[2],wire[3],wire[4],sender) end
    deliver("unknown")
    peer.x=20;deliver("42");peer.x=1
    world[46].closed=true;deliver("42");world[46].closed=false
    peer.dead=true;deliver("42");peer.dead=nil
    OnWorldUseIntent(wire[1],41,wire[3],wire[4],"42")
    OnWorldUseIntent(wire[1],46,1,"46|placeable_storage06|0|%c[red]","42")
    check("sender, proximity, access, box and markup are checked",not server[46] and not server[41])
    actor.x=60;deliver("42");deliver("42");actor.x=0
    check("host location is irrelevant, duplicate delivery inert",storage.shared_name(46)==ammo_name and dirty[46]==1)
    server=copy(server);client=copy(server)
    for _,host in ipairs({true,false}) do
        role(host)
        local scan=storage.begin_scan()
        local snapshot
        repeat snapshot=storage.step_scan(scan,2) until snapshot
        assert(#snapshot.sources==6)
        for id=41,46 do
            local src=snapshot.by_id[id]
            local name=id==42 and med or id==46 and ammo_name or nil
            assert(snapshot.owner_by_id[1000+id]==id and src.limit==170)
            if name then assert(src.label==name and src.named)
            else assert(not src.named and src.label:find("Crate",1,true) and src.qualifier) end
        end
        check("two shared CP1251 names, four defaults, six distinct owners",snapshot.by_id[42].weight==169.8)
    end
    world[42].hint="PDA note"
    check("empty save is not reset",names.submit(names.capture(42),"  ")=="invalid")
    check("client reset awaits host",names.submit(names.capture(42),nil,true)=="pending" and storage.shared_name(42)==med)
    role(true);deliver("42");client=copy(server);role(false)
    check("reset restores PDA fallback",storage.scan().by_id[42].label=="PDA note" and not storage.shared_name(42))
    role(true)
    local stale=names.capture(44);db.storage[44]={}
    check("changed binding and map treasure rejected",not names.current(stale) and not names.capture(40))
    check("no controls, markup or oversized names",not names.clean("a\nb") and not names.clean("a\\nb")
        and not names.clean("%c[red]") and not names.clean(string.rep("W",65)))
    check("linked workshop writes underground box",names.submit(names.capture(20),"Tools")=="done"
        and dirty[21]==1 and not dirty[20] and storage.scan(21).by_id[21].label=="Tools")
    world[30]=m1;world[31]=m2;m2.x=2
    check("shared markers address one inventory",names.submit(names.capture(30),"Shared")=="done"
        and names.capture(31).label=="Shared" and dirty[32]==1)
    check("direct hidden access rejected",not names.capture(21) and not names.capture(32))
end
print(string.format("%d storage checks passed",count))
