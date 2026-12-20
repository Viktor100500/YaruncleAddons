-- Short checks against the delivered module + actual MO2 winner methods.
-- From installation root: luajit <mod>/tests/search_lists.lua <mod>
local base=arg[1] or "YaruncleAddons"
local function read(p)
    local f=assert(io.open(p)); local s=f:read('*a'); f:close(); return s
end
local function noop() end
local function cp(s)
    return (s:gsub('[\208\209][\128-\191]',function(pair)
        local a,b=pair:byte(1,2)
        if a==208 and b==129 then return string.char(168) end
        if a==209 and b==145 then return string.char(184) end
        return string.char(a==208 and b+48 or b+112)
    end))
end
function empty_table(t) for k in pairs(t) do t[k]=nil end end
local dimensions={}
function SYS_GetParam(_,sec,key,default)
    if key=='inv_grid_width' then return dimensions[sec] and dimensions[sec][1] or 1 end
    if key=='inv_grid_height' then return dimensions[sec] and dimensions[sec][2] or 1 end
    return default or false
end
function IsAmmo() return false end
function IsItem() return false end
function IsWeapon() return false end
function IsOutfit() return false end
function IsHeadgear() return false end
function IsInvbox(o) return o.box end
function spairs(t, cmp)
    local keys={}; for k in pairs(t) do keys[#keys+1]=k end
    table.sort(keys,function(a,b) return cmp(t,a,b) end)
    local n=0; return function() n=n+1; local k=keys[n]; if k then return k,t[k] end end
end
local objects={}
level={object_by_id=function(id) return objects[id] end}
local name_calls=0
ui_item={get_obj_name=function(o) name_calls=name_calls+1; return o.label end}
local cc_methods={Print=noop,On_Select=noop,Scroll_Reinit=noop,Callback=function(self,k,...)
    if not self.disable_callback[k] then self.owner.update_info=true end
end}
local ci_methods={Highlight=noop,Show=noop,Update=noop,UseMeatSortingLogic=function()return false end}
function ci_methods:Set(o,area)
    self.ID,self.section=o:id(),o:section(); self.area=area or self.area; return true
end
UICellContainer=cc_methods
UICellItem=function(cc,_,idx)
    return setmetatable({container=cc,indx=idx,flags={},showcase=0}, {__index=ci_methods})
end
local ui_src=read("GAMMA/mods/G.A.M.M.A. Accurate Defense Values/gamedata/scripts/ui_inventory.script"):gsub('\r','')
local util_src=read("GAMMA/mods/G.A.M.M.A. Guns Have No Condition/gamedata/scripts/utils_ui.script"):gsub('\r','')
local function methods(src,class,target,names)
    for name in names:gmatch('%S+') do
        local s=assert(src:match('function '..class..':'..name..'%b().-\nend%f[%W]'),name)
        -- UICellItem is a constructor stub while its methods are real functions.
        if class=='UICellItem' then s=s:gsub('function UICellItem:', 'function ci_methods:') end
        -- Recent GAMMA builds close over a file-local grid helper.
        if name=='FreeRoom' and s:find('is_row_used',1,true) then
            s=assert(src:match('local function is_row_used%b().-\nend%f[%W]'))..'\n'..s
        end
        local env=setmetatable({ci_methods=ci_methods},{__index=_G})
        setfenv(assert(loadstring(s,'@MO2/'..name)),env)()
    end
end
methods(util_src,'UICellContainer',cc_methods,'Reset Reinit AddItem AddItemInCell AddIndex GetID GetCell_SEC GetCell_ID GetObj FindSimilar IsFreeRoom TakeRoom FreeRoom FindFreeCell')
methods(util_src,'UICellItem',ci_methods,'AddChild Reset')
local real_reset=cc_methods.Reset
local resets={}
function cc_methods:Reset() resets[self.ID]=(resets[self.ID] or 0)+1; return real_reset(self) end
function cc_methods:GetSortMethod() return function(t,a,b)return t[a]:id()<t[b]:id() end end

local function cc(inv,bag)
    local grid={}; for r=1,12 do grid[r]={};for c=1,4 do grid[r][c]=true end end
    return setmetatable({owner=inv,ID=bag,cell={},indx_id={},indx_sec={},disable_callback={},line={},
        hover={},hold={ico={Show=noop}},db={},grid=grid,cols=4,rKind={},pad={Show=noop},sort_method='sizekind'}, {__index=cc_methods})
end
local function make(id,sec,label,weight,owner,cond)
    local o={label=cp(label),mass=weight,owner=owner,health=cond or 1}
    function o:name()return self.label end
    function o:id()return id end
    function o:section()return sec end
    function o:weight()return self.mass end
    function o:condition()return self.health end
    function o:parent()return self.owner end
    function o:clsid()return 0 end
    objects[id]=o; return o
end
local actor={id=function()return 0 end}
local box={box=true,id=function()return 1 end,alive=function()return false end}
db={actor=actor}
local inv={mode='loot',npc_id=1,npc_is_box=true,IsShown=function()return true end,possible_kind={s_all=true},GetPartner=function()return box end}
inv.CC={actor_bag=cc(inv,'actor_bag'),npc_bag=cc(inv,'npc_bag')}
function inv:ParseInventory(owner,all,id_list)
    local t={}
    for _,o in pairs(objects)do
        if o.owner==owner and (self.possible_kind.s_all or self.possible_kind[o:section()]) then t[id_list and o:id() or #t+1]=o end
    end
    return t
end
local search=setmetatable({}, {__index=_G})
setfenv(assert(loadfile(base..'/gamedata/scripts/trio_search_lists.script')),search)()
print('module='..base..'/gamedata/scripts/trio_search_lists.script')
local function ids(bag)
    local t={}; for id in pairs(bag.indx_id) do t[#t+1]=id end
    table.sort(t); return table.concat(t,',')
end
local function order(bag)
    local t={}; for i=1,bag.idxer do t[#t+1]=bag.cell[i].ID end; return table.concat(t,',')
end
local function native()
    inv.CC.actor_bag:Reinit(inv:ParseInventory(actor))
    inv.CC.npc_bag:Reinit(inv:ParseInventory(box))
end
-- Literal, rendered CP1251 names; no legacy weight-range or mode API.
assert(search.predicate(cp('ЛЁЖ ЁЖ [%].+ AB'),search.fold(cp('Ёж [%].+'))))
assert(not search.predicate(cp('Ёж OTHER'),search.fold(cp('Ёж [%].+'))))
assert(search.predicate(cp('Бо%c[255,0,0,0]лт'),search.fold(cp('болт'))))
assert(search.fold(cp('ЯБЛОКО ЁЖ AbC'))==cp('яблоко ёж abc'))
assert(search.fold(string.char(208,184))==search.fold(cp('Рё')))
local light1=make(1,'light','Болт ЁЖ',.31,box)
local light2=make(2,'light','Болт ЁЖ',.31,box)
local heavy=make(3,'heavy','Bandage [%]',.5,box)
make(4,'heavy','Bandage [%]',.5,actor)
make(5,'actor_light','Болт ЁЖ',.1,actor)
native()
local function untouched(bag,fn)
    local container=inv.CC[bag]
    container.scroll_pos=7
    local old_cell,old_grid=container.cell[1],container.grid
    local old_count=resets[bag] or 0
    local old_ids=ids(container)
    fn()
    assert(resets[bag]==old_count and container.scroll_pos==7 and container.cell[1]==old_cell
        and container.grid==old_grid and ids(container)==old_ids,'other bag changed: '..bag)
end
inv.update_info=false; name_calls=0
untouched('actor_bag',function() assert(search.change(inv,'npc_bag','',true)) end)
assert(name_calls==0 and not inv.update_info)
assert(order(inv.CC.npc_bag)=='1,3','sum .62 must precede singleton .5')
assert(inv.CC.npc_bag.cell[1].ID==1 and inv.CC.npc_bag.cell[1].childs[2]==1)
untouched('npc_bag',function() assert(search.change(inv,'actor_bag','bandAGE [%]',false)) end)
assert(ids(inv.CC.actor_bag)=='4')
local ac,nc,aa,na=search.counts(inv)
assert(ac==1 and nc==2 and aa and na)
untouched('actor_bag',function() assert(search.change(inv,'npc_bag',cp('ёж'),true)) end)
assert(ids(inv.CC.npc_bag)=='1,2')
-- Clearing one query keeps that side's weight switch and the other side intact.
untouched('actor_bag',function() assert(search.change(inv,'npc_bag','',true)) end)
assert(order(inv.CC.npc_bag)=='1,3')
untouched('npc_bag',function() assert(search.change(inv,'actor_bag','',false)) end)
assert(ids(inv.CC.actor_bag)=='4,5')
local _,_,actor_active,npc_active=search.counts(inv)
assert(not actor_active and npc_active)
-- Disabling weight returns native category order; searches remain independent.
assert(search.change(inv,'npc_bag','Bandage',true) and ids(inv.CC.npc_bag)=='3')
assert(search.change(inv,'npc_bag','Bandage',false) and ids(inv.CC.npc_bag)=='3')
assert(search.change(inv,'npc_bag','',false) and order(inv.CC.npc_bag)=='1,3')
assert(search.change(inv,'npc_bag','missing',false))
assert(search.counts(inv)==2 and ids(inv.CC.npc_bag)=='')
assert(search.change(inv,'npc_bag','',true))
-- Category updates keep both queries/switches; NPC-only reset touches no actor grid.
assert(search.change(inv,'actor_bag','Bandage',false))
inv.possible_kind={heavy=true}
search.before_native(inv); native(); search.after_native(inv)
assert(ids(inv.CC.actor_bag)=='4' and ids(inv.CC.npc_bag)=='3')
inv.possible_kind={s_all=true}
search.before_native(inv); native(); search.after_native(inv)
assert(ids(inv.CC.actor_bag)=='4' and order(inv.CC.npc_bag)=='1,3')
untouched('actor_bag',function()
    search.before_native(inv,'npc_bag')
    inv.CC.npc_bag:Reinit(inv:ParseInventory(box))
    search.after_native(inv,'npc_bag')
end)
-- Native refresh still sees OLD full source IDs and emits its box delta callback.
UIInventory={}
methods(ui_src,'UIInventory',UIInventory,'LMode_RefreshInventories')
local exchanges={}
function SendScriptCallback(name,npc,obj) exchanges[#exchanges+1]=name..':'..obj:id() end
function cc_methods:RemoveItem_byID(id)
    local t={}
    for k in pairs(self.indx_id)do if k~=id and objects[k] then t[#t+1]=objects[k] end end
    self:Reinit(t)
end
-- A stack shrinks below a singleton after transfer; independent actor query stays.
light1.owner=actor
assert(search.before_native(inv))
UIInventory.LMode_RefreshInventories(inv)
search.after_native(inv)
assert(order(inv.CC.npc_bag)=='3,2' and ids(inv.CC.actor_bag)=='4')
light1.owner=box
assert(search.before_native(inv))
UIInventory.LMode_RefreshInventories(inv)
search.after_native(inv)
assert(order(inv.CC.npc_bag)=='2,3' and ids(inv.CC.actor_bag)=='4')
exchanges={}
heavy.owner=actor
assert(search.before_native(inv))
UIInventory.LMode_RefreshInventories(inv)
assert(#exchanges==1 and exchanges[1]=='actor_on_item_take_from_box:3')
search.after_native(inv)
assert(ids(inv.CC.actor_bag)=='3,4' and ids(inv.CC.npc_bag)=='1,2')
-- TakeAll sees query-hidden items in the selected category, preserving native scope.
assert(search.change(inv,'npc_bag','Bandage',true))
search.before_native(inv,'npc_bag')
local take_src=read('GAMMA/mods/245- Hideout Furniture - Aoldri/gamedata/scripts/hf_monkeypatches.script')
take_src=take_src:gsub('ui_inventory.UIInventory:', 'UIInventory:')
methods(take_src,'UIInventory',UIInventory,'LMode_TakeAll')
local taken={}
inv.Print=noop
function inv:Cond_Move(o) return o~=nil end
function inv:Action_Move(o) taken[#taken+1]=o:id() end
UIInventory.LMode_TakeAll(inv); table.sort(taken)
assert(table.concat(taken,',')=='1,2')
search.after_native(inv,'npc_bag')
assert(ids(inv.CC.npc_bag)=='' and ids(inv.CC.actor_bag)=='3,4')
-- Actual stack mass is compared without rounding to tooltip hundredths.
search.reset(inv); objects={}
make(10,'lower','A',.1003,box); make(11,'higher','B',.1004,box)
make(12,'equal','C',.1004,box)
native(); assert(search.change(inv,'npc_bag','',true))
assert(order(inv.CC.npc_bag)=='11,12,10','raw mass / stable ties lost')
-- Filtering children changes VISIBLE stack mass and preserves native parent choice.
search.reset(inv); objects={}
make(20,'variable','keep',.2,box,.99); make(21,'variable','hide',.8,box,1)
make(22,'other','keep',.5,box); native()
assert(search.change(inv,'npc_bag','',true) and order(inv.CC.npc_bag)=='21,22')
assert(search.change(inv,'npc_bag','keep',true) and order(inv.CC.npc_bag)=='22,20')
assert(ids(inv.CC.npc_bag)=='20,22')
-- Native order when disabled, row-major visual order when enabled, mixed sizes.
search.reset(inv); objects={}
dimensions={wide={3,1},large={2,2},tiny={1,1}}
make(30,'wide','A',.3,box); make(31,'large','B',.2,box); make(32,'tiny','C',.1,box)
native(); assert(inv.CC.npc_bag.cell[3].area.y==1)
assert(search.change(inv,'npc_bag','',true))
local last_r,last_c=0,0
for i=1,inv.CC.npc_bag.idxer do
    local area=inv.CC.npc_bag.cell[i].area
    assert(area.y>last_r or (area.y==last_r and area.x>last_c))
    last_r,last_c=area.y,area.x
end
assert(inv.CC.npc_bag.IsFreeRoom==cc_methods.IsFreeRoom)
assert(search.change(inv,'npc_bag','',false))
assert(inv.CC.npc_bag.cell[3].area.y==1,'native backfill not restored')
-- One side may settle while the other remains deferred; no cross-bag rebuilding.
search.reset(inv)
inv.CC.npc_bag.deferred=true; inv.CC.npc_bag.sorter=function()end
assert(search.change(inv,'npc_bag','missing',true) and search.pending(inv,'npc_bag'))
untouched('npc_bag',function() assert(search.change(inv,'actor_bag','missing actor',false)) end)
assert(not search.pending(inv,'actor_bag') and not search.settle(inv,'npc_bag'))
search.reset(inv,'npc_bag')
assert(search.pending(inv,'npc_bag'))
assert(search.change(inv,'npc_bag','missing',true))
inv.CC.npc_bag.deferred=false; inv.CC.npc_bag.sorter=false
untouched('actor_bag',function() assert(search.settle(inv,'npc_bag')) end)
assert(ids(inv.CC.npc_bag)=='' and not search.settle(inv))
inv.CC.npc_bag.cell[1].ID=false
assert(not search.pending(inv))
search.reset(inv)
assert(ids(inv.CC.npc_bag)=='30,31,32')
-- Real stage 01 Shift handler moves a filtered/resorted last bolt once.
objects={}; dimensions={}; native()
local bolt=make(40,'bolt','БОЛТ',.01,box)
make(41,'bandage','Bandage',.1,box)
native()
assert(search.change(inv,'actor_bag',cp('болт'),false))
assert(search.change(inv,'npc_bag',cp('болт'),true))
assert(ids(inv.CC.npc_bag)=='40')
local callbacks={}
local shift=true
function key_state(k) return shift and k==1 and 1 or 0 end
DIK_keys={DIK_LSHIFT=1,DIK_RSHIFT=2}; EDDListType={iDeadBodyBag=4}
function RegisterScriptCallback(name,fn) callbacks[name]=fn end
function CreateTimeEvent(_,_,_,fn) assert(fn()) end
function IsStalker() return false end
ui_inventory={GUI=inv}
ish_fast_transfer={Ishy_On_Hover=noop}
utils_ui={UICellContainer={On_Hover=noop}}
local fix=setmetatable({}, {__index=_G})
setfenv(assert(loadfile(base..'/gamedata/scripts/trio_bolt_loot.script')),fix)()
fix.on_game_start()
local requests={}
function inv:Cond_Move(o,bag)
    local flags={ret_value=true}
    callbacks.ActorMenu_on_item_before_move(flags,self.npc_id,o,'loot',EDDListType.iDeadBodyBag)
    return flags.ret_value
end
function inv:Action_Move(o,bag)
    assert(bag=='npc_bag' and o.owner==box)
    requests[o:id()]=(requests[o:id()] or 0)+1
    o.owner=actor
end
ish_fast_transfer.Ishy_On_Hover(inv.CC.npc_bag,1)
assert(bolt.owner==actor and requests[40]==1)
search.before_native(inv)
UIInventory.LMode_RefreshInventories(inv)
search.after_native(inv)
assert(ids(inv.CC.npc_bag)=='' and ids(inv.CC.actor_bag)=='40')
ish_fast_transfer.Ishy_On_Hover(inv.CC.npc_bag,1)
assert(requests[40]==1,'last bolt duplicated through stale cell')
search.reset(inv)
assert(ids(inv.CC.npc_bag)=='41' and ids(inv.CC.actor_bag)=='40')
-- Inventory and unsupported modes never target the NPC bag.
inv.mode='inventory'
local old_npc=ids(inv.CC.npc_bag)
assert(not search.change(inv,'npc_bag','x',true))
assert(search.change(inv,'actor_bag','missing',true))
assert(ids(inv.CC.npc_bag)==old_npc)
local ca,cn,fa,fn=search.counts(inv); assert(ca==0 and cn==0 and fa and not fn)
inv.mode='trade'; local prior=ids(inv.CC.actor_bag)
assert(not search.change(inv,'actor_bag','other',true))
assert(ids(inv.CC.actor_bag)==prior)
-- Trade source projections preserve the native category and never rebuild baskets.
search.reset(inv);objects={};dimensions={};inv.mode='trade';inv.possible_kind={s_all=true}
for _,name in ipairs({'actor_trade_bag','npc_trade_bag','actor_trade','npc_trade'}) do inv.CC[name]=cc(inv,name) end
function in_actor_inv(o) return o.owner==actor end
function in_npc_inv(npc,o) return o.owner==npc end
function dup_table(src) local out={};for k,v in pairs(src)do out[k]=v end;return out end
methods(util_src,'UICellContainer',cc_methods,'TransferItem')
function cc_methods:RemoveItem(o) self:RemoveItem_byID(o:id()) end
local old_callback=cc_methods.Callback
function cc_methods:Callback(name,...)
    old_callback(self,name,...)
    if name=='On_CC_Trasfer' then search.transferred(self.owner,...) end
end
methods(ui_src,'UIInventory',UIInventory,'TMode_ResetInventories TMode_RefreshInventories On_Sort')
inv.TMode_ResetInventories=UIInventory.TMode_ResetInventories
inv.Picker_Toggle=noop
local selected=1
inv.sort_btn={}
for i=1,2 do
    local b={checked=i==1}
    function b:GetCheck()return self.checked end
    function b:SetCheck(v)self.checked=v end
    inv.sort_btn[i]=b
end
function parse_list(_,section)
    selected=tonumber(section:match('(%d+)$'))
    return selected==1 and {s_all=true} or {heavy=true}
end
local function category(i)
    inv.sort_btn[i]:SetCheck(true)
    search.before_native(inv)
    UIInventory.On_Sort(inv,i) -- ResetInventories(true), then remove both basket ID sets
    search.after_native(inv)
end
local ab,nb,at,nt=inv.CC.actor_trade_bag,inv.CC.npc_trade_bag,inv.CC.actor_trade,inv.CC.npc_trade
local a_bolt=make(50,'light','Bolt',.01,actor)
make(51,'heavy','Bandage',.1,actor);make(52,'food','Bread',.3,actor)
make(60,'light','Bolt',.01,box)
local n_band=make(61,'heavy','Bandage',.1,box)
make(62,'food','Bread',.3,box)
UIInventory.TMode_ResetInventories(inv)
assert(search.change(inv,'actor_trade_bag','Bolt',true))
assert(search.change(inv,'npc_trade_bag','Bandage',false))
assert(ids(ab)=='50' and ids(nb)=='61')
ab.cell[1].flags={cost=123,tradable=true};nb.cell[1].flags={cost=456,tradable=true}
ab:TransferItem(at,a_bolt);nb:TransferItem(nt,n_band)
assert(ids(at)=='50' and ids(nt)=='61')
assert(search.change(inv,'actor_trade_bag','',true)) -- before UpdateInfo/native refresh
assert(ids(ab)=='51,52' and ids(nb)=='' and ids(at)=='50' and ids(nt)=='61')
local at_cells,nt_cells=at.cell,nt.cell
local at_flag,nt_flag=at.cell[1].flags,nt.cell[1].flags
category(2)
assert(selected==2 and inv.possible_kind.heavy and ids(ab)=='51' and ids(nb)=='')
assert(search.change(inv,'npc_trade_bag','',false))
assert(ids(nb)=='' and ids(nt)=='61','clearing query resurrected item from basket')
assert(ids(at)=='50' and at.cell==at_cells and nt.cell==nt_cells)
assert(at.cell[1].flags==at_flag and nt.cell[1].flags==nt_flag and nt_flag.cost==456)
-- A return outside the selected category stays hidden even when its query is empty.
at:TransferItem(ab,a_bolt)
assert(search.settle(inv,'actor_trade_bag'))
assert(ids(ab)=='51' and ids(at)=='' and inv.possible_kind.heavy)
nt:TransferItem(nb,n_band)
assert(search.change(inv,'npc_trade_bag','Bandage',false))
assert(ids(nb)=='61' and ids(nt)=='' and inv.possible_kind.heavy)
-- Native refresh after an actual ownership exchange retains independent queries.
assert(search.change(inv,'actor_trade_bag','Bolt',true))
n_band.owner=actor
search.before_native(inv);UIInventory.TMode_RefreshInventories(inv);search.after_native(inv)
assert(ids(ab)=='' and ids(nb)=='' and ids(at)=='' and ids(nt)=='')
category(1)
assert(selected==1 and ids(ab)=='50' and ids(nb)=='')
assert(search.change(inv,'actor_trade_bag','',false))
assert(ids(ab)=='50,51,52,61' and ids(nb)=='' and inv.possible_kind.s_all)
assert(not search.change(inv,'actor_trade','x',true) and not search.change(inv,'actor_bag','x',true))
print('PASS trade lists: real On_Sort/Reset/Refresh/TransferItem, independent queries, baskets/flags/prices, category return, ownership exchange')
print('PASS search_lists: independent query/stack-weight switches, raw mass, native order, CP1251, row-major, categories, transfer/01 IDs, deferred, scope')

-- The active GAMMA optimizer prepares a placement closure in Reinit. The old
-- ID-only replay bypassed it; the simpler container checks above cannot see it.
objects={};dimensions={};search.reset(inv);inv.possible_kind={s_all=true}
local kinds={tool='tools',medkit='medical',food='food'}
local rax={SORTFAVS=false,SORTJUNK=false,favorite_itms={},junk_itms={},
    item_order={tools=1,medical=2,food=3,na=4},get_sort_kind=function(sec)return kinds[sec]end}
local seax=setmetatable({zzz_rax_sortingplus_mcm=rax},{__index=_G})
setfenv(assert(loadfile('GAMMA/mods/464- Inventory Open Lag Reducer - sea-ex/gamedata/scripts/seax_sortingplus_opt_sort_by_kind.script')),seax)()
-- Native fallback has a separate, initially cold kind cache.
ab_k={};item_order=rax.item_order
local clock=100
function time_continual()clock=clock+100;return clock end
function size_table(t)local n=0;for _ in pairs(t)do n=n+1 end;return n end
function RemoveTimeEvent()end
local settings={enabled=true,deferredLimit=1,sort_step2=120,icon_step=30}
function is_empty(t)return next(t)==nil end
function is_not_empty(t)return next(t)~=nil end
methods(util_src,'UICellContainer',cc_methods,'RemoveIndex RemoveItem RemoveItem_byID')
methods(util_src,'UICellItem',ci_methods,'PopChild HasChild ResetToChild FindChildIdByBestCondition')
cc_methods.Update=noop
local optimizer=setmetatable({utils_ui={UICellContainer=cc_methods},
    seax_sortingplus_opt_sort_by_kind=seax,
    ui_mcm={get=function(key)return settings[key:match('/([^/]+)$')]end},
    device=function()return {time_delta=16}end},{__index=_G})
setfenv(assert(loadfile('GAMMA/mods/468- Inventory Antifreeze - Demonized/gamedata/scripts/demonized_utils_ui_uicellcontainer_optimize_mcm.script')),optimizer)()
optimizer.patch()
local function optimized(bag)
    local c=cc(inv,bag)
    c.sort_method='kind';c.deferredInitialized=true;c.original_FindFreeCell=c.FindFreeCell
    c.itemsData={};c.itemsMap={};c.t={};c.sorterUpdateTime=0;c.deferredIcon={Show=noop}
    c.deferredLimit=1;c.addItemKey=65537
    return c
end
for _,bag in ipairs({'actor_trade_bag','npc_trade_bag','actor_trade','npc_trade'})do inv.CC[bag]=optimized(bag)end
ab,nb,at,nt=inv.CC.actor_trade_bag,inv.CC.npc_trade_bag,inv.CC.actor_trade,inv.CC.npc_trade
local a_tool=make(100,'tool','Radio',.1,actor)
local a_food=make(101,'food','Bread',.2,actor)
local n_med1=make(110,'medkit','Medkit',.3,box)
local n_med2=make(111,'medkit','Medkit',.3,box)
local n_tool=make(112,'tool','Radio',.1,box)
for _,o in pairs(objects)do function o:get_remaining_uses()return self:section()=='medkit' and 2 or 1 end end
local function ready(c)
    for _=1,20 do if not(c.sorter or c.deferred)then return end;c:Update()end
    error('native deferred sorter did not settle')
end
local function signature(c)
    local rows={}
    for i=1,c.idxer do
        local ci=c.cell[i]
        if ci.ID then rows[#rows+1]=ci.section..':'..ci.area.x..','..ci.area.y end
    end
    return table.concat(rows,';')
end
UIInventory.TMode_ResetInventories(inv)
assert(ab.deferred and nb.deferred,'native category must retain deferred sorting')
ready(ab);ready(nb)
nb.cell[nb.indx_id[110]].flags.info='custom row info'
local expected=signature(ab)
assert(ab.cell[1].section=='tool' and ab.cell[2].area.y>ab.cell[1].area.y,'native kind groups need separate rows')
local deferred_method=ab.GetDeferredEnabled
local updates=resets.actor_trade_bag
assert(search.change(inv,'actor_trade_bag','Bread',false) and ids(ab)=='101')
assert(ab.GetDeferredEnabled==deferred_method and not ab.deferred,'one source rebuild must finish synchronously')
assert(search.change(inv,'actor_trade_bag','',false) and signature(ab)==expected,'clear must restore native kind placement')
assert(not search.settle(inv) and resets.actor_trade_bag==updates+2,'idle frames must not rebuild')
assert(search.change(inv,'npc_trade_bag','Medkit',false) and ids(nb)=='110,111')
-- Preserve custom per-row info through native Reinit as well as computed flags.
assert(search.change(inv,'npc_trade_bag','',false))
assert(nb.cell[nb.indx_id[110]].flags.info=='custom row info')
assert(search.change(inv,'actor_trade_bag','Radio',false))
assert(search.change(inv,'npc_trade_bag','Medkit',false))
local all_med=ids(nb)
nb.cell[nb.indx_id[110]].flags={cost=456,tradable=true}
nb:TransferItem(nt,n_med1)
assert(search.settle(inv,'npc_trade_bag') and ids(nb)=='111' and ids(nt)=='110')
assert(nt.cell[nt.indx_id[110]].flags.cost==456 and nt.cell[1].flags.tradable)
assert(search.change(inv,'npc_trade_bag','',false) and ids(nb)=='111,112')
assert(ids(ab)=='100' and ids(nt)=='110','opposite query and basket must survive clear')
nt:TransferItem(nb,n_med1)
assert(search.settle(inv,'npc_trade_bag') and ids(nb)=='110,111,112' and ids(nt)=='')
assert(search.change(inv,'npc_trade_bag','Medkit',false) and ids(nb)==all_med,'returned stack must retain both original IDs')
-- Weighted projections keep their explicit order, then disable back to kind.
assert(search.change(inv,'npc_trade_bag','',true) and nb.cell[1].section=='medkit')
assert(search.change(inv,'npc_trade_bag','',false) and nb.cell[1].section=='tool')
-- A category Reset may still be deferred while search waits for its real IDs.
function parse_list(_,section)
    selected=tonumber(section:match('(%d+)$'))
    return selected==1 and {s_all=true} or {food=true}
end
assert(search.change(inv,'actor_trade_bag','Radio',false))
category(2);assert(search.pending(inv));ready(ab);ready(nb);search.settle(inv)
category(1);assert(search.pending(inv));ready(ab);ready(nb);search.settle(inv)
assert(ids(ab)=='100' and ids(nb)=='110,111,112')
-- The temporary per-container override must be restored on native error too.
local native_reinit=ab.Reinit
ab.Reinit=function()error('intentional native failure')end
local ok=pcall(search.change,inv,'actor_trade_bag','Bread',false)
assert(not ok and ab.GetDeferredEnabled==deferred_method and ab.disable_callback.On_CC_Add==nil)
ab.Reinit=native_reinit
print('PASS active GAMMA optimizer + seax: native kind placement/clear, deferred categories, synchronous scoped restore, opposite queries, stack return, basket flags, weight and error cleanup')

-- GAMMA labels multiuse stacks by total uses, not number of object IDs.
methods(util_src,'UICellItem',ci_methods,'Add_Counter')
local counter_class={Add_Counter=ci_methods.Add_Counter}
local counter_patch=setmetatable({utils_ui={UICellItem=counter_class},get_object_by_id=function(id)return objects[id]end},{__index=_G})
setfenv(assert(loadfile('GAMMA/mods/337- QoL Bundle - Utjan/gamedata/scripts/stacks_to_uses.script')),counter_patch)()
counter_patch.on_game_start()
local function counter(children)
    local text={Show=function(self,v)self.shown=v end,TextControl=function(self)return self end,SetText=function(self,v)self.text=v end}
    local cell={cnt=text,childs=children,showcase=0,Print=noop,HasChild=function(self)return next(self.childs)~=nil end}
    counter_class.Add_Counter(cell,{},n_med1,'medkit')
    return text
end
local combined=counter({[111]=1})
assert(combined.shown and combined.text=='x4' and size_table({[110]=true,[111]=true})==2)
assert(not counter({}).shown,'singleton must have no stack label even with two uses')
assert(n_med1:get_remaining_uses()+n_med2:get_remaining_uses()==4)
print('PASS actual stacks_to_uses: two medkit IDs with two uses each display x4; split singleton labels hide without losing IDs/uses')
