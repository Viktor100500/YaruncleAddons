-- Short checks against the delivered module + actual MO2 winner methods.
-- From installation root: luajit <mod>/tests/search_lists.lua <mod>
local base=arg[1] or "GAMMA-Trio"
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
        local env=setmetatable({ci_methods=ci_methods},{__index=_G})
        setfenv(assert(loadstring(s,'@MO2/'..name)),env)()
    end
end
methods(util_src,'UICellContainer',cc_methods,'Reset Reinit AddItem AddItemInCell AddIndex GetID GetCell_SEC GetCell_ID GetObj FindSimilar IsFreeRoom TakeRoom FreeRoom FindFreeCell')
methods(util_src,'UICellItem',ci_methods,'AddChild Reset')
local real_reset=cc_methods.Reset
local resets=0
function cc_methods:Reset() resets=resets+1; return real_reset(self) end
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
    function o:clsid()return 0 end
    objects[id]=o; return o
end
local actor={}
local box={box=true,alive=function()return false end}
db={actor=actor}
local inv={mode='loot',possible_kind={s_all=true},Picker_Toggle=noop,GetPartner=function()return box end}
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
local f=search.make_filter(cp('Ёж [%].+'), '', '', 'native')
assert(search.predicate(cp('ЛЁЖ ЁЖ [%].+ AB'),1,f))
assert(not search.predicate(cp('Ёж OTHER'),1,f))
assert(search.predicate(cp('Бо%c[255,0,0,0]лт'),.1,search.make_filter(cp('болт'),'','','native')))
assert(search.fold(cp('ЯБЛОКО ЁЖ AbC'))==cp('яблоко ёж abc'))
local cp_name=string.char(223,193,203,206,202,206,32,168,198)..' AbC'
assert(search.fold(cp_name)==cp('яблоко ёж abc'))
assert(search.fold(string.char(184))==search.fold(cp('Ё')))
assert(search.fold(string.char(208,184))==search.fold(cp('Рё')) and search.fold(string.char(208,184))~=cp('и'))
assert(search.predicate(cp_name,.01,search.make_filter(cp('ёЖ'),'0,01','.01','native')))
assert(search.parse_bound(' 1,234 ')==123)
for _,s in ipairs({'-1','abc','1e2','1.2.3','nan','inf','+1','1,2,3'})do
    local _,bad=search.parse_bound(s); assert(bad,s)
end
local a=make(1,'light','Болт ЁЖ',.31,box)
local b=make(2,'light','Болт ЁЖ',.31,box)
local c=make(3,'heavy','Bandage [%]',.5,box)
make(4,'heavy','Bandage [%]',.5,actor)
native()
inv.update_info=false
assert(search.change(inv,'','','','unit_asc'))
assert(order(inv.CC.npc_bag)=='1,3')
local _,_,active_sort,narrow_sort=search.counts(inv); assert(active_sort and not narrow_sort)
assert(not inv.update_info,'projection must not schedule another UpdateInfo')
assert(search.change(inv,'','','','stack_asc'))
assert(order(inv.CC.npc_bag)=='3,1')
assert(search.change(inv,'','','','stack_desc'))
assert(order(inv.CC.npc_bag)=='1,3')
assert(search.change(inv,'','','','unit_desc'))
assert(order(inv.CC.npc_bag)=='3,1')
assert(ids(inv.CC.npc_bag)=='1,2,3')
assert(inv.CC.npc_bag.cell[2].ID==1 and inv.CC.npc_bag.cell[2].childs[2]==1)
assert(search.change(inv,'','0,31','.31','native'))
local point=ids(inv.CC.npc_bag)
-- Active filter edits must not draw the full category before the new result.
local old_resets=resets
name_calls=0
assert(search.change(inv,'','0.30','0.32','native'))
assert(resets-old_resets==2,'active-to-active edit rebuilt full bags unnecessarily')
assert(name_calls==0,'weight-only filtering must not compute displayed names')
assert(ids(inv.CC.npc_bag)==point)
for _,range in ipairs({{'0,005','0,004'},{'.0049','.0048'},{'1.003','1.002'}})do
    local ok,lo,hi=search.change(inv,'other',range[1],range[2],'unit_desc')
    assert(not ok and lo and hi and ids(inv.CC.npc_bag)==point,'raw minimum above maximum accepted')
end
assert(search.change(inv,'','.31','0.31','native') and ids(inv.CC.npc_bag)==point and point=='1,2')
local ok,badlo,badhi=search.change(inv,'Bandage','1','0','unit_asc')
assert(not ok and badlo and badhi and ids(inv.CC.npc_bag)==point)
assert(search.change(inv,'bandAGE [%]','','','native'))
assert(ids(inv.CC.npc_bag)=='3' and ids(inv.CC.actor_bag)=='4')
local ac,nc,active,narrow=search.counts(inv)
assert(ac==1 and nc==1 and active and narrow)
-- Restore the OLD full ID set before native Refresh sees an ownership change.
c.owner=actor
assert(search.before_native(inv) and ids(inv.CC.npc_bag)=='1,2,3')
local old=inv.CC.npc_bag.indx_id[3]
assert(old,'native delta would lose the take_from_box callback')
UIInventory={}
methods(ui_src,'UIInventory',UIInventory,'LMode_RefreshInventories')
local exchanges={}
function SendScriptCallback(name,npc,obj) exchanges[#exchanges+1]=name..':'..obj:id() end
function cc_methods:RemoveItem_byID(id)
    local t={}
    for k in pairs(self.indx_id)do if k~=id and objects[k] then t[#t+1]=objects[k] end end
    self:Reinit(t)
end
UIInventory.LMode_RefreshInventories(inv)
assert(#exchanges==1 and exchanges[1]=='actor_on_item_take_from_box:3')
search.after_native(inv)
assert(ids(inv.CC.npc_bag)=='' and ids(inv.CC.actor_bag)=='3,4')
-- Native TakeAll must also see hidden search results, but only this category.
search.before_native(inv)
assert(ids(inv.CC.npc_bag)=='1,2')
local take_src=read('GAMMA/mods/245- Hideout Furniture - Aoldri/gamedata/scripts/hf_monkeypatches.script')
take_src=take_src:gsub('ui_inventory.UIInventory:', 'UIInventory:')
methods(take_src,'UIInventory',UIInventory,'LMode_TakeAll')
local taken={}
inv.Print=noop
function inv:Cond_Move(o) return o~=nil end
function inv:Action_Move(o) taken[#taken+1]=o:id() end
UIInventory.LMode_TakeAll(inv)
table.sort(taken)
assert(table.concat(taken,',')=='1,2','late TakeAll must include search-hidden items')
search.after_native(inv)
assert(ids(inv.CC.npc_bag)=='')
inv.possible_kind={light=true}
search.before_native(inv); native(); search.after_native(inv)
assert(ids(inv.CC.actor_bag)=='' and ids(inv.CC.npc_bag)=='')
assert(search.change(inv,'','','','native'))
assert(ids(inv.CC.npc_bag)=='1,2' and not inv.possible_kind.s_all)
-- Missing live IDs cannot be reinserted or duplicated.
assert(search.change(inv,cp('болт'),'','','stack_asc'))
objects[2]=nil
search.before_native(inv); native(); search.after_native(inv)
assert(ids(inv.CC.npc_bag)=='1')
search.reset(inv)
assert(ids(inv.CC.npc_bag)=='1')
local _,_,isactive=search.counts(inv); assert(not isactive)
-- Equal rounded keys retain the original order; raw stack sum rounds once.
objects={}
make(10,'micro','A',.004,box); make(11,'micro','A',.004,box)
make(12,'micro','A',.004,box); make(13,'other','B',.01,box)
inv.possible_kind={s_all=true}; native()
assert(search.change(inv,'','','','stack_asc') and order(inv.CC.npc_bag)=='10,13')
-- Native AddChild promotes a better-condition child; unit key uses that parent.
search.reset(inv); objects={}
make(20,'variable','A',.2,box,.99); make(21,'variable','A',.8,box,1)
make(22,'other','B',.5,box); native()
assert(search.change(inv,'','','','unit_asc') and order(inv.CC.npc_bag)=='22,21')
assert(ids(inv.CC.npc_bag)=='20,21,22')
-- Large/tall icons must not let a later tiny item fill an earlier hole.
search.reset(inv); objects={}
dimensions={wide={3,1},large={2,2},tiny={1,1}}
make(30,'wide','A',.1,box); make(31,'large','B',.2,box); make(32,'tiny','C',.3,box)
native()
assert(inv.CC.npc_bag.cell[3].area.y==1,'fixture must expose native backfill')
assert(search.change(inv,'','','','unit_asc'))
local last_r,last_c=0,0
for i=1,inv.CC.npc_bag.idxer do
    local area=inv.CC.npc_bag.cell[i].area
    assert(area.y>last_r or (area.y==last_r and area.x>last_c),'weight order backfilled a hole')
    last_r,last_c=area.y,area.x
end
assert(inv.CC.npc_bag.IsFreeRoom==cc_methods.IsFreeRoom,'temporary placement guard leaked')
-- Antifreeze may expose only part of the native list while its sorter runs.
search.reset(inv)
inv.CC.npc_bag.deferred=true; inv.CC.npc_bag.sorter=function()end
local prior=ids(inv.CC.npc_bag)
assert(search.change(inv,'does not exist','','','stack_desc'))
assert(search.pending(inv) and not search.settle(inv) and ids(inv.CC.npc_bag)==prior)
search.after_native(inv)
assert(search.pending(inv) and ids(inv.CC.npc_bag)==prior)
search.reset(inv)
assert(search.pending(inv),'reset must keep native loading visible to TakeAll guard')
assert(search.change(inv,'does not exist','','','stack_desc'))
inv.CC.npc_bag.deferred=false; inv.CC.npc_bag.sorter=false
assert(search.settle(inv) and not search.pending(inv) and ids(inv.CC.npc_bag)=='')
assert(not search.settle(inv),'completed projection must not rebuild each frame')
-- False sentinels are empty cells / finished sorters, just like nil.
inv.CC.npc_bag.cell[1].ID=false
assert(not search.pending(inv))
search.reset(inv)
assert(ids(inv.CC.npc_bag)=='30,31,32')
search.after_native(inv)
assert(search.change(inv,'A','','','native') and ids(inv.CC.npc_bag)=='30')
search.reset(inv)
assert(ids(inv.CC.npc_bag)=='30,31,32')
-- Trade is wholly outside this module.
inv.mode='trade'; local prior=ids(inv.CC.npc_bag)
search.change(inv,'no match','','','stack_desc'); search.refresh(inv)
assert(ids(inv.CC.npc_bag)==prior)
print('PASS search_lists: names, CP1251, hundredths, stable stack/unit order, row-major placement, deferred completion, IDs, both bags, category, native scope, stale IDs, trade')
