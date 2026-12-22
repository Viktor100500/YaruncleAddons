-- Local guard and deferred ownership checks. No connected client or transport.
-- luajit tests/nearby_actions.lua
local function module(name)
    local scope=setmetatable({},{__index=_G})
    local chunk=assert(loadfile("gamedata/scripts/"..name..".script"))
    setfenv(chunk,scope); chunk()
    _G[name]=scope
    return scope
end
local storage=module("trio_nearby_storage")
local transfer=module("trio_nearby_transfer")
local view=module("zzzzzzzzz_trio_nearby")
local n=0
local function check(test,name) assert(test,name); n=n+1; print("PASS "..name) end
local world,now,events={},0,{}
local function object(id,sec,owner)
    local o={owner=owner}
    function o:id() return id end
    function o:section() return sec end
    function o:parent() return world[self.owner] end
    function o:weight() return 2 end
    function o:clsid() return 1 end
    function o:inv_box_closed_status() return self.locked end
    function o:inv_box_can_take_status() return true end
    world[id]=o
    return o
end
clsid={inventory_box_s=1}
level={object_by_id=function(id) return world[id] end,name=function() return "test" end}
function alife_object(id) return {parent_id=world[id].owner} end
function XrrIsConnected() return false end
function XrrIsHosted() return false end
function time_continual() return now end
function SendScriptCallback(event,...) events[#events+1]={event,...} end
local actor=object(0,"actor")
db={actor=actor}
function actor:alive() return true end
function actor:iterate_ruck(fn)
    for _,o in pairs(world) do if o.owner==0 then fn(self,o) end end
end
local box=object(10,"stash")
local other=object(11,"stash")
local source={id=10,box=box,section="stash",access_id=10,weight=8,limit=10}
local snap={by_id={[10]=source},owner_by_id={}}
storage.scan=function() return snap end
local sent,reason,finished={},nil,0
local inv={_trio_nearby={selected=nil},bag_id={actor_bag=1,npc_bag=2}}
function inv:On_Item_Exchange(from,to,o) sent[#sent+1]={from:id(),to:id(),o:id()} end
local function finish(_,why) finished=finished+1; reason=why end
local function allow() return true end
local function begin(bag,ids,fn,bulk)
    local rows={}
    for _,id in ipairs(ids) do rows[#rows+1]={id=id,sec="bolt",box=10} end
    return transfer.start(inv,source,bag,rows,fn or allow,finish,nil,bulk)
end
local function tick() now=now+100; transfer.poll() end
local a,b=object(20,"bolt",0),object(21,"bolt",0)
check(begin("actor_bag",{20,21})=="choose" and #sent==0,"no aggregate PUT or dispatch")
inv._trio_nearby.selected=10
begin("actor_bag",{20,21})
check(#sent==1 and sent[1][2]==10 and sent[1][3]==20,"stack fills exactly; excess stays with actor")
check(begin("actor_bag",{20})=="pending" and #sent==1,"repeat rejected before confirmation")
tick()
check(#events==0 and finished==0,"no success before ownership")
inv._trio_nearby.selected=11
a.owner=10; snap.owner_by_id[20]=10
tick()
check(#events==2 and events[1][2]==10 and #sent==1 and reason=="full","confirmed original box after selection changes")
inv._trio_nearby.selected=nil
a.owner=11
begin("npc_bag",{20})
check(reason=="stale" and #sent==1,"late source owner change fails closed")
a.owner=10
box.locked=true
begin("npc_bag",{20})
check(reason=="denied" and #sent==1,"lost access before TAKE")
box.locked=nil; world[10]=nil
begin("npc_bag",{20})
check(reason=="unavailable" and #sent==1,"disappeared box before TAKE")
world[10]=box
begin("npc_bag",{20},function() return false end)
check(reason=="denied" and #sent==1,"native veto preserved")
begin("npc_bag",{20})
check(sent[2][1]==10 and sent[2][2]==0 and sent[2][3]==20,"aggregate TAKE resolves real source and ID")
a.owner=0; tick()
check(#events==4 and events[4][1]=="actor_on_item_take_from_box" and not transfer.busy(),"confirmed TAKE once")
function XrrIsHosted() return true end
inv._trio_nearby.selected=10
begin("actor_bag",{20},nil,true)
check(transfer.bulk_pending(inv) and not transfer.bulk_pending({}),"only originating inventory waits for host PUT")
check(begin("actor_bag",{20},nil,true)=="pending" and #sent==3,"no repeated bulk dispatch")
a.owner=10;tick()
check(not transfer.bulk_pending(inv),"host PUT unlocks on observed ownership")
begin("npc_bag",{20},function() return false end,true)
check(reason=="denied" and not transfer.bulk_pending(inv),"bulk veto leaves no lock")
begin("npc_bag",{20},nil,true)
check(transfer.bulk_pending(inv),"host TAKE waiting")
now=now+30000;tick()
check(not transfer.bulk_pending(inv) and reason=="stale","timeout releases lock")
local cc={cell={{ID=20},{ID=21}},indx_sec={bolt={[20]=1,[21]=2}}}
local owners={[20]=10,[21]=11,[22]=11}
local c=object(22,"bolt",11)
local cell=view.similar(cc,c,nil,owners,function(t,o,sec)
    assert(o==c and sec=="bolt" and t.indx_sec.bolt[20]==nil and not t.cell[1])
    return t.cell[t.indx_sec.bolt[21]]
end)
check(cell==cc.cell[2] and cc.cell[1] and cc.indx_sec.bolt[20]==1,"native stack lookup isolated by physical owner")
print(n.." action checks passed")
