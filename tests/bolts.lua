-- Focused checks, real handlers from the MO2 winners, inventory is a deterministic stub.
-- Run from the installation root. Pass --base to omit YaruncleAddons and expose the stale cell.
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
local missing, shift
function key_state(k) return k==shift and 1 or 0 end
DIK_keys={DIK_LSHIFT=1,DIK_RSHIFT=2}
EDDListType={iDeadBodyBag=4}
function RegisterScriptCallback(k,f) callbacks[k]=f end
function SendScriptCallback(k,flags,id,item,...)
    if k=="ActorMenu_on_item_before_move" and item then
        calls[item:id()]=(calls[item:id()] or 0)+1
    end
    if callbacks[k] then callbacks[k](flags,id,item,...) end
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
local fix=arg[1]~="--base" and module("trio_bolt_loot","YaruncleAddons/gamedata/scripts/trio_bolt_loot.script")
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
print("PASS")
