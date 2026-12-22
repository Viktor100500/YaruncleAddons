-- Target-only equipment choice, deferred rendering, category+search projection.
-- luajit tests/nearby_v02.lua
local function module(name)
    local env=setmetatable({},{__index=_G})
    local f=assert(loadfile("gamedata/scripts/"..name..".script"));setfenv(f,env);f();_G[name]=env;return env
end
trio_nearby_transfer=module("trio_nearby_transfer")
local checks=0
local function check(ok,text) assert(ok,text);checks=checks+1;print("PASS "..text) end
local world,clock={},0
local function item(id,sec,owner,mass,condition)
    local o={owner=owner,mass=mass or 1,cond=condition or .5}
    function o:id() return id end
    function o:section() return sec end
    function o:parent() return world[self.owner] end
    function o:weight() return self.mass end
    function o:condition() return self.cond end
    world[id]=o;return o
end
local actor=item(0,"actor")
local box=item(10,"box")
local a=item(101,"rifle",0,3)
local b=item(102,"rifle",0,5)
local c=item(103,"medkit",10,2)
local arty=item(104,"artifact",0)
local slots,belt={[2]=a},{arty}
function actor:item_in_slot(i) return slots[i] end
function actor:iterate_belt(fn) for _,obj in ipairs(belt) do fn(self,obj) end end
db={actor=actor}
level={object_by_id=function(id) return world[id] end}
function time_continual() return math.floor(os.clock()*1000) end
function SYS_GetParam(_,sec,key) return ({rifle="w_rifle",medkit="i_medical",artifact="i_arty"})[sec] end
ui_item={get_obj_name=function(obj) return obj:section() end}
local view=module("trio_nearby_view")
trio_search_lists=module("trio_search_lists")
local eq=module("trio_nearby_equipped")
local w={}
check(not eq.only(w) and eq.filter(w,c),"new target choice is off, stash targets allowed")
eq.set(w,true)
check(eq.filter(w,a) and eq.filter(w,arty) and not eq.filter(w,b) and not eq.filter(w,c),"only actual slots and belt count as equipped")
w.trio_tx={};eq.set(w,false)
check(eq.only(w),"pending service refuses toggle")
w.trio_tx=nil
local resets=0
w.dlg_repair={IsShown=function() return true end,Reset=function() resets=resets+1 end}
eq.set(w,false)
check(resets==1 and not eq.only(w),"toggle resets stock target page and stale action state")
local source={id=10,section="box",access_id=10}
local before={by_id={[10]=source},owner_by_id={[103]=10},item_state_by_id={[103]="same"}}
local after={by_id=before.by_id,owner_by_id={[103]=10},item_state_by_id={[103]="same"}}
check(not view.changed(before,after,10),"unchanged remote dirty event requires no rebuild")
after.item_state_by_id[103]="new condition"
check(view.changed(before,after,10),"same IDs and weight still detect changed item state")
after.owner_by_id[999]=11
check(not view.changed(before,{by_id=before.by_id,owner_by_id={[103]=10,[999]=11},item_state_by_id={[103]="same"}},10),"other box contents do not rebuild selected box")
local cc={cell={},indx_id={},indx_sec={},disable_callback={},grid_size=10,grid_line=0,idxer=0,sort_method="kind",scroll_pos=0}
cc.scroll={GetCurrentScrollPos=function() return cc.scroll_pos end}
function cc:Reset() self.cell={};self.indx_id={};self.indx_sec={};self.idxer=0;self.deferred=false;self.sorter=nil;self.scroll_pos=0 end
function cc:Scroll_Reinit() end
function cc:Scroll_SetPos(pos) self.scroll_pos=pos end
function cc:IsFreeRoom() return true end
function cc:GetSortMethod() return function(t,x,y) return t[x]:id()<t[y]:id() end end
function cc:AddItem(obj)
    local index=#self.cell+1
    self.cell[index]={ID=obj:id(),indx=index,section=obj:section(),area={x=0,y=index-1}}
    self.indx_id[obj:id()]=index;self.idxer=index
    self.indx_sec[obj:section()]=self.indx_sec[obj:section()] or {}
    self.indx_sec[obj:section()][obj:id()]=index
    return index
end
function cc:Reinit(rows) self:Reset();for _,obj in pairs(rows) do self:AddItem(obj) end end
local inv={mode="loot",CC={npc_bag=cc,actor_bag={cell={},indx_id={},idxer=0}},_trio_nearby={snap={owner_by_id={}},generation=1}}
view.install(inv)
local items={}
for id=200,519 do local obj=item(id,id%2==0 and "rifle" or "medkit",10,id%9+1);items[#items+1]=obj;inv._trio_nearby.snap.owner_by_id[id]=10 end
cc:Reinit(items)
check(cc.deferred and #cc.cell==0,"native Reinit queues without synchronous icon construction")
local frames,peak=0,0
while inv._trio_nearby.build do
    local count=#cc.cell;view.step(inv);peak=math.max(peak,#cc.cell-count);frames=frames+1;assert(frames<200)
end
check(#cc.cell==320 and peak<=24 and frames>1,"bounded renderer builds at most 24 icons per frame")
check(cc.cell[1].ID==200 and cc.cell[320].ID==519,"bounded renderer retains stock comparison order")
cc.scroll_pos=800
view.remember(inv)
local remaining={}
for _,obj in ipairs(items) do if obj:id()~=280 then remaining[#remaining+1]=obj end end
cc:Reinit(remaining)
while inv._trio_nearby.build do view.step(inv) end
view.restore(inv)
check(cc.scroll_pos==790,"removed visible anchor restores next neighbour with its offset")
cc:Reinit(items)
inv._trio_nearby.generation=2;view.step(inv)
check(not inv._trio_nearby.build and #cc.cell==0,"old-generation deferred result discarded after source switch")
-- Real category predicate together with existing name and descending weight projection.
local category={}
for _,obj in ipairs(items) do if view.category(obj,{w_rifle=true},false) then category[#category+1]=obj end end
cc:Reinit(category)
while inv._trio_nearby.build do view.step(inv) end
trio_search_lists.after_native(inv,"npc_bag")
trio_search_lists.change(inv,"npc_bag","RIFLE",true)
check(inv._trio_nearby.build~=nil and #cc.cell==0,"search projection queues instead of synchronous icon rebuild")
frames,peak=0,0
while inv._trio_nearby.build do
    local count=#cc.cell;view.step(inv);peak=math.max(peak,#cc.cell-count);frames=frames+1;assert(frames<200)
end
check(peak<=24 and frames>1,"search and weight projection respect icon frame budget")
local mass=math.huge
local valid=true
for _,cell in ipairs(cc.cell) do
    local obj=world[cell.ID]
    if obj:section()~="rifle" or obj:weight()>mass then valid=false end
    mass=obj:weight()
end
check(valid and #cc.cell==160,"left category intersects name search and descending weight")
check(view.category(c,{w_rifle=true},true) and not view.category(c,{w_rifle=true}),"ignore_kind explicit, ordinary category stays strict")
-- A refresh with an active projection must restore the same visible neighbour
-- only after both native-order and projected-order queues have settled.
cc.scroll_pos=300
local anchored=cc.cell[31].ID
view.remember(inv)
cc:Reinit(category)
trio_search_lists.after_native(inv,"npc_bag")
while inv._trio_nearby.build do view.step(inv) end
trio_search_lists.settle(inv,"npc_bag")
view.restore(inv)
check(cc.cell[cc.indx_id[anchored]].area.y*10==cc.scroll_pos,"weighted searched anchor survives deferred refresh")
check(inv._trio_nearby.query=="rifle" and inv._trio_nearby.weighted,"query and weight choice survive refresh")
cc:Reinit(category)
view.cancel(inv)
check(not inv._trio_nearby.build and not cc.deferred,"closing cancels active deferred build")
inv._trio_nearby=nil
cc:Reinit({c})
check(#cc.cell==1 and cc.cell[1].ID==103 and not cc.deferred,"ordinary loot uses original synchronous container after detach")
trio_search_lists.change(inv,"npc_bag","missing",false)
check(#cc.cell==0,"ordinary loot search delegates back to shared implementation")
-- The stock scrollbar accepts less than GetMaxScrollPos near its page end.
-- Nearby's Playtest 1 fallback must cache that accepted value after every call.
inv._trio_nearby={snap={owner_by_id={}},generation=3}
local scroll_cc={Reinit=function() end,scroll_pos=0}
local accepted=0
scroll_cc.scroll={GetCurrentScrollPos=function() return accepted end}
function scroll_cc:Scroll_SetPos(requested)
    accepted=math.min(requested or self.scroll_pos,90)
    self.scroll_pos=requested or self.scroll_pos -- stock caches the unclamped request
end
local scroll_inv={CC={npc_bag=scroll_cc},_trio_nearby={}}
view.install(scroll_inv)
scroll_cc:Scroll_SetPos(100)
check(scroll_cc.scroll_pos==90,"Playtest 1 bottom clamp caches the accepted scrollbar offset")
for i=1,20 do scroll_cc:Scroll_SetPos(scroll_cc.scroll_pos+10) end
check(accepted==90 and scroll_cc.scroll_pos==90,"continued downward input stays at the bottom without cached offset oscillation")
scroll_inv._trio_nearby=nil;scroll_cc:Scroll_SetPos(100)
check(scroll_cc.scroll_pos==100,"Playtest 1 fallback delegates ordinary loot unchanged")
local shared_calls=0
trio_search_lists.install_scroll=function(container) shared_calls=shared_calls+1;container.shared=true end
local shared_cc={Reinit=function() end}
view.install({CC={npc_bag=shared_cc}})
check(shared_calls==1 and shared_cc.shared,"newer 02 shared scroll API takes precedence over Playtest fallback")
trio_search_lists.install_scroll=nil

-- Exercise the actual UIInventory On_Sort hook and ParseInventory together.
local ordinary_sorts,actor_parses=0,0
ui_inventory={UIInventory={On_Sort=function() ordinary_sorts=ordinary_sorts+1 end,
    ParseInventory=function() actor_parses=actor_parses+1;return {} end}}
ui_furniture_workshop={UIFurnitureWorkshop={InitControls=function() end}}
trio_search_ui={block_key=function() end}
xrr_net_client={};ish_fast_transfer={};utils_ui={UICellContainer={}}
function RegisterScriptCallback() end
function xrr_register_cleanup() end
function key_state() return 0 end
DIK_keys={DIK_LSHIFT=1,DIK_RSHIFT=2};AC_ID=0
function parse_list(_,section)
    return section=="button_sort_tab_2" and {w_rifle=true} or {s_all=true}
end
local old_install=eq.install;eq.install=function() end
local nearby=module("zzzzzzzzz_trio_nearby");nearby.on_game_start();eq.install=old_install
setmetatable(inv,{__index=ui_inventory.UIInventory})
inv.sort_btn={}
for i=1,2 do
    inv.sort_btn[i]={checked=i==1,GetCheck=function(self) return self.checked end,
        SetCheck=function(self,value) self.checked=value end}
end
inv.possible_kind={i_medical=true};local actor_kind=inv.possible_kind
inv.hover={};inv.item_props={IsShown=function() return false end};inv.item_info={Update=function() end}
function inv:UnHighlight_All() end
function inv:Picker_Toggle() end
local stock_resets=0
function inv:LMode_ResetNPCInventory()
    stock_resets=stock_resets+1
    cc:Reinit(self:ParseInventory(nil))
end
inv._trio_nearby={snap={sources={{id=10,section="box",item_ids={}}},
    by_id={[10]=source},owner_by_id={}},generation=4,kind={s_all=true},query="rifle",weighted=true}
for _,obj in ipairs(items) do
    table.insert(inv._trio_nearby.snap.sources[1].item_ids,obj:id())
    inv._trio_nearby.snap.owner_by_id[obj:id()]=10
end
local actor_cells=inv.CC.actor_bag.cell
for _,selected in ipairs({false,10}) do
    inv._trio_nearby.selected=selected or nil
    inv.sort_btn[2]:SetCheck(true);inv:On_Sort(2)
    while inv._trio_nearby.build do view.step(inv) end
    check(#cc.cell==160 and cc.cell[1].ID%2==0,"stock category button filters "..(selected and "one box" or "All").." with active search and weight")
    check(inv.possible_kind==actor_kind and inv.CC.actor_bag.cell==actor_cells and actor_parses==0,
        "stock nearby category preserves actor category and cells")
end
local resets_before=stock_resets
inv.sort_btn[2]:SetCheck(false);inv:On_Sort(2)
check(inv.sort_btn[2]:GetCheck() and stock_resets==resets_before,"clicking selected stock button retains native checked-state contract")
inv.sort_btn[1]:SetCheck(true);inv:On_Sort(1,true)
check(inv._trio_nearby.kind.s_all and stock_resets==resets_before,"ignore flag updates nearby category without rebuilding either side")
inv._trio_nearby=nil;inv:On_Sort(1)
check(ordinary_sorts==1,"ordinary inventory delegates original On_Sort")
print(checks.." nearby v02 checks passed")
