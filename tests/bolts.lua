-- Focused checks, real handlers from the MO2 winners, inventory is a deterministic stub.
-- Run from the installation root: luajit <mod>/tests/bolts.lua <mod>.
-- Pass --base to omit YaruncleAddons and expose the stale cell.
local base = arg[1] and arg[1] ~= "--base" and arg[1] or "YaruncleAddons"
local providers = {
    ui_inventory = "G.A.M.M.A. Accurate Defense Values",
    utils_ui = "G.A.M.M.A. Guns Have No Condition",
    grok_dnpcav_base_move_monkey_patch = "G.A.M.M.A. DNPCAV Crash Fix",
    stash_capacities = "245- Hideout Furniture - Aoldri",
    ish_fast_transfer = "G.A.M.M.A. Fast Transfer fix",
}
local function path(name)
    return "GAMMA/mods/"..assert(providers[name]).."/gamedata/scripts/"..name..".script"
end

local function module(name, custom)
    local m=setmetatable({}, {__index=_G})
    setfenv(assert(loadfile(custom or path(name))),m)()
    _G[name]=m
    return m
end
-- Only load the top-level methods under test. Creating an actual dialog needs the game.
local function methods(module, class, list)
    local f=assert(io.open(path(module)))
    local s=f:read("*a"):gsub("\r","")
    f:close()
    for name in list:gmatch("%w[%w_]*") do
        local fn=assert(s:match("function "..class..":"..name.."%b().-\nend%f[%W]"),name)
        assert(loadstring(fn, "@"..module..".script"))()
    end
end

local function noop() end
local objs, requests, pending, calls, callbacks = {}, {}, {}, {}, {}
local missing, shift, deferred, peer
local in_flight, moves = {}, {}
function XrrIsConnected() return peer end
function XrrWorld() return {IsItemIntentPending=function(_,id) return in_flight[id] end} end
function key_state(k) return k==shift and 1 or 0 end
DIK_keys={DIK_LSHIFT=1,DIK_RSHIFT=2}
EDDListType={iDeadBodyBag=4}
function RegisterScriptCallback(k,f)
    callbacks[k]=callbacks[k] or {}
    table.insert(callbacks[k],f)
end
function SendScriptCallback(k,flags,id,item,...)
    if k=="ActorMenu_on_item_before_move" and item then
        calls[item:id()]=(calls[item:id()] or 0)+1
    end
    for _,f in ipairs(callbacks[k] or {}) do f(flags,id,item,...) end
end
function CreateTimeEvent(group,id,dt,f) pending[group..id]=f end
local function tick()
    for id,f in pairs(pending) do if f() then pending[id]=nil end end
    assert(not next(pending),"unfinished transfer")
end
level={object_by_id=function(k) if k~=missing then return objs[k] end end}
get_object_by_id=level.object_by_id
function IsInvbox(o) return o.box end
function IsStalker(o) return not o.box end
function is_not_empty(t) return next(t)~=nil end
function SYS_GetParam() return "na" end
function callstack() error("stale item was passed to CheckItem") end

local function make(id,sec,parent)
    local o={owner=parent}
    function o:id() return id end
    function o:section() return sec end
    function o:name() return sec..id end
    function o:alive() return false end
    function o:weight() return .01 end
    function o:parent() return self.owner end
    objs[id]=o
    return o
end
local actor,box,corpse=make(0,"actor"),make(1,"inventory_box"),make(2,"npc")
actor.ruck={}
box.box=true
db={actor=actor,storage={}}
local function transfer(self,item,to)
    local k=item:id()
    requests[k]=(requests[k] or 0)+1
    assert(to==actor and item.owner==self and requests[k]==1,"duplicate or wrong owner #"..k)
    if deferred then
        moves[k]={item=item,to=to}
        if peer then in_flight[k]=true end
        return
    end
    item.owner=to
    if not to.slot and item:section()=="bolt" then to.slot=k else to.ruck[k]=true end
end
box.transfer_item,corpse.transfer_item=transfer,transfer

function actor:iterate_ruck(visit)
    for k in pairs(self.ruck) do visit(self,objs[k]) end
end
function corpse:iterate_inventory(visit)
    for _,o in pairs(objs) do if o.owner==self then visit(self,o) end end
end
box.iterate_inventory_box=corpse.iterate_inventory

UIInventory={Print=noop, On_Item_Update=noop, Picker_Toggle=noop, IsShown=function()return true end}
UICellItem={}
UICellContainer={ID="npc_bag",On_Hover=noop}
methods("ui_inventory","UIInventory","CheckItem GetPartner ValidOwner Item_On_Mode Picker_Ownership Cond_Move Cond_Childs Action_Move On_Item_Exchange On_CC_Mouse1_DB")
methods("ui_inventory","UIInventory","IsInvOwner ParseInventory LMode_ResetInventories")
methods("utils_ui","UICellContainer","On_Mouse1_DB GetCell_ID GetObj")
methods("utils_ui","UICellItem","HasChild")
local cc=UICellContainer
local no={mode={},cont={}}
local function reinit(bag,items)
    local ids={}
    for i,item in ipairs(items) do ids[i]=item:id() end
    table.sort(ids)
    bag.ids=table.concat(ids,",")
end
cc.Reinit=reinit
local gui=setmetatable({
    CC={npc_bag=cc, actor_bag={Reinit=reinit}}, mode="loot", possible_kind={s_all=true},
    flags={}, bag_id={npc_bag=EDDListType.iDeadBodyBag},
    properties={use=no, to_slot=no, to_ruck=no, move={mode={loot=true},cont={npc_bag=true}}}
}, {__index=UIInventory})
function cc:Callback(name,...) return gui[name](gui,...) end
ui_inventory={UIInventory=UIInventory,GUI=gui}
utils_ui={UICellContainer=cc}
module("grok_dnpcav_base_move_monkey_patch")
ini_sys={section_for_each=noop}
module("stash_capacities")
local fast=module("ish_fast_transfer")
-- Use the actual xrRazom pending gate rather than a second implementation.
local f=assert(io.open("GAMMA/mods/xrRazom Co-op/gamedata/scripts/xrr_callbacks.script"))
local xrr=f:read("*a"):gsub("\r",""); f:close()
local gate=assert(xrr:match("local function on_item_before_move%b().-\nend%f[%W]"))
local env=setmetatable({}, {__index=_G})
setfenv(assert(loadstring(gate:gsub("local function", "function", 1))),env)()
RegisterScriptCallback("ActorMenu_on_item_before_move",env.on_item_before_move)
local fix=arg[1]~="--base" and module("trio_bolt_loot",base.."/gamedata/scripts/trio_bolt_loot.script")
print("addon="..(fix and base or "BASE"))
fast.on_game_start()
if fix then fix.on_game_start() end
SendScriptCallback("actor_on_first_update")

local function view(src,k,child)
    gui.npc_id,gui.npc_is_box=src:id(),src.box
    local ci=setmetatable({ID=k,section=objs[k]:section(),childs={}}, {__index=UICellItem})
    cc.cell,cc.indx_id={ci},{[k]=1}
    if child then ci.childs[child]=1; cc.indx_id[child]=1 end
end
local function hover()
    shift=1
    cc:On_Hover(1)
    tick()
    cc:On_Hover(false)
    shift=nil
end
local function snapshot(label,source,slot,ruck)
    gui:LMode_ResetInventories()
    local bag=gui.CC.actor_bag
    print(label.." source=["..cc.ids.."] slot6="..tostring(actor.slot).." ruck=["..bag.ids.."]")
    assert(cc.ids==source and actor.slot==slot and bag.ids==ruck,label)
end
local function reopen(label,ruck)
    SendScriptCallback("GUI_on_hide","UIInventory")
    cc.cell,cc.indx_id={},{}
    snapshot(label,"",10,ruck)
end

make(10,"bolt",box)
make(11,"bolt",box)
make(12,"bolt",corpse)
make(13,"bandage",box)
view(box,10,11)
snapshot("before Shift","10,11,13",nil,"")
-- One child cannot be resolved at dispatch. The real fast handler skips it.
missing=11
hover()
missing=nil
snapshot("first Shift","11,13",10,"")
assert(actor.slot==10 and objs[11].owner==box)
view(box,11)
hover()
snapshot("remaining Shift","13",10,"11")
assert(requests[10]==1 and requests[11]==1)

view(box,13)
cc:On_Mouse1_DB(1)
assert(actor.ruck[13] and requests[13]==1)
reopen("reopen box after bandage","11,13")

view(corpse,12)
snapshot("before double click","12",10,"11,13")
cc:On_Mouse1_DB(1)
snapshot("corpse double click","",10,"11,12,13")
assert(actor.slot==10 and actor.ruck[12] and requests[12]==1)
if fix then
    cc:On_Mouse1_DB(1) -- stale cell from same click, already owned
    assert(requests[12]==1 and calls[11]==1)
end
reopen("reopen corpse","11,12,13")
for k=10,13 do assert(objs[k]:parent()==actor and requests[k]==1) end
-- Both the host's queued GE_TRADE events and a peer's host-authoritative
-- intent return before parent changes. Repeat stale dispatches while waiting,
-- including reopening the dialog; neither is a second transfer request.
local function settle(k,accept)
    local move=assert(moves[k]); moves[k]=nil; in_flight[k]=nil
    if accept then
        move.item.owner=move.to
        if not actor.slot and move.item:section()=="bolt" then actor.slot=k else actor.ruck[k]=true end
        SendScriptCallback("actor_on_item_take",move.item)
    end
    SendScriptCallback("actor_on_update")
end
local serial=20
for _,remote in ipairs({false,true}) do
    for _,src in ipairs({box,corpse}) do
        for _,gesture in ipairs({"double click","Shift"}) do
            peer,deferred=remote,true
            local k=serial; serial=serial+1
            -- Cover a free slot and an occupied slot in the deferred cases.
            if gesture=="double click" then actor.slot=nil else actor.slot=10 end
            local item=make(k,k%2==0 and "bolt" or "bolt_bullet",src)
            view(src,k)
            local function dispatch()
                if gesture=="Shift" then hover() else cc:On_Mouse1_DB(1) end
            end
            dispatch()
            assert(requests[k]==1 and item:parent()==src,"request is not ownership confirmation")
            dispatch()
            SendScriptCallback("GUI_on_hide","UIInventory")
            view(src,k)
            dispatch()
            assert(requests[k]==1 and item:parent()==src,"pending transfer must survive reopening")
            if remote then
                -- A refusal clears the native in-flight gate without moving.
                settle(k,false)
                requests[k]=nil
                dispatch()
                assert(requests[k]==1 and item:parent()==src,"refused intent can be retried by a new gesture")
            end
            settle(k,true)
            dispatch()
            assert(requests[k]==1 and item:parent()==actor,"confirmed stale cell must not transfer again")
            local in_slot=actor.slot==k and 1 or 0
            local in_ruck=actor.ruck[k] and 1 or 0
            assert(in_slot+in_ruck==1,"receiver must have exactly one copy across slot 6 and ruck")
            local remaining=0
            (src.box and src.iterate_inventory_box or src.iterate_inventory)(src,function(_,o) if o:id()==k then remaining=remaining+1 end end)
            assert(remaining==0,"source must have no copy after confirmation")
            print((remote and "peer" or "host").." "..(src.box and "box" or "corpse").." "..gesture.." owner="..item:parent():id().." source="..remaining.." slot6="..in_slot.." ruck="..in_ruck.." total="..(in_slot+in_ruck).." requests=1")
            -- A genuine later return of this ID must not retain a veto.
            item.owner=src; actor.ruck[k]=nil
            if actor.slot==k then actor.slot=nil end
            requests[k]=nil
            view(src,k); dispatch()
            assert(requests[k]==1,"same ID can be taken after a genuine return")
            settle(k,true)

        end
    end
end
print("PASS")
