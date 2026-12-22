-- Offline external-refresh path; native cell logic, drawing backend substituted.
-- luajit tests/nearby_delta.lua <isolated game gamedata/scripts>
local native_path=assert(arg[1],"pass isolated game's script directory")
local function module(name)
    local env=setmetatable({},{__index=_G})
    local f=assert(loadfile("gamedata/scripts/"..name..".script"));setfenv(f,env);f();_G[name]=env;return env
end
local function native_methods(class,names)
    local f=assert(io.open(native_path.."/utils_ui.script","rb"));local src=f:read("*a");f:close()
    for _,name in ipairs(names) do
        local start=assert(src:find("function "..class..":"..name.."(",1,true))
        local stop=src:find("\nfunction ",start+1,true) or #src+1
        -- AO 1.0.1 places a local helper immediately before FreeRoom.
        if name=="FreeRoom" then start=src:find("local function is_row_used(",1,true) or start end
        assert(loadstring(src:sub(start,stop-1)))()
    end
end
UICellContainer={};UICellItem={}
native_methods("UICellContainer",{"GetCell_ID","RemoveItem_byID","RemoveIndex","On_Select","FreeRoom","Callback"})
native_methods("UICellItem",{"HasChild","PopChild","ResetToChild","Reset","FindChildIdByBestCondition","UseMeatSortingLogic","Update"})
function empty_table(t) for k in pairs(t) do t[k]=nil end end
function is_empty(t) return next(t)==nil end
function is_not_empty(t) return next(t)~=nil end
local checks=0
local function check(ok,text) assert(ok,text);checks=checks+1;print("PASS "..text) end
local world,clock={},0
local function item(id,sec,owner,mass)
    local obj={owner=owner,mass=mass or 1}
    function obj:id() return id end
    function obj:parent() return world[self.owner] end
    function obj:section() return sec end
    function obj:weight() return self.mass end
    function obj:condition() return .8 end
    function obj:clsid() return 1 end
    world[id]=obj;return obj
end
db={actor=item(0,"actor")};local box=item(10,"box")
level={object_by_id=function(id) return world[id] end}
AC_ID=0;DIK_keys={DIK_LSHIFT=1,DIK_RSHIFT=2}
function key_state() return 0 end
function time_continual() return clock end
function SYS_GetParam(_,sec) return sec=="rifle" and "w_rifle" or "i_medical" end
ui_item={get_obj_name=function(obj) return (obj:id()==108 and "spare " or "wanted ")..obj:section() end}
trio_search_lists=module("trio_search_lists")
local view=module("trio_nearby_view")
trio_nearby_reply=module("trio_nearby_reply")
trio_nearby_transfer={bulk_pending=function(i) return i.bulk_active end,busy=function() return false end,poll=function() end}
trio_nearby_equipped={install=function() end}
local ordinary_refreshes=0
local global_refresh=function() end
on_container_ui_refresh=global_refresh
trio_search_ui={block_key=function() end};ish_fast_transfer={}
xrr_net_client={on_container_ui_refresh=function() ordinary_refreshes=ordinary_refreshes+1 end}
utils_ui={UICellContainer=UICellContainer}
ui_furniture_workshop={UIFurnitureWorkshop={InitControls=function() end}}
function RegisterScriptCallback() end
function xrr_register_cleanup() end
local inv,probe,snapshot,scan_stage
trio_nearby_storage={begin_scan=function() scan_stage=0;return {} end,
    step_scan=function() scan_stage=scan_stage+1;if scan_stage==2 then return snapshot end end}
trio_nearby_ui={refresh=function(_,snap,selected,pending,reason)
    probe.source_weight=snap.by_id[10].weight
    if reason=="loading" then probe.loading=probe.loading+1 end
end,pending=function(_,pending,loading) if loading then probe.loading=probe.loading+1 end end,
    update=function() end}
ui_inventory={UIInventory={On_Sort=function() end,ParseInventory=function() return {} end,
    Update=function(self)
        if probe.observe then
            probe.observe()
            local s=self._trio_nearby
            print("FRAME scan="..tostring(s.scan_job~=nil).." dirty="..tostring(s.dirty==true).." cells="..#self.CC.npc_bag.cell.." scroll="..self.CC.npc_bag.scroll_pos)
        end
    end}}
local nearby=module("zzzzzzzzz_trio_nearby");nearby.on_game_start()
local function source_snapshot(ids)
    local src={id=10,section="box",access_id=10,item_ids={},weight=0}
    local snap={by_id={[10]=src},sources={src},owner_by_id={},item_state_by_id={}}
    for _,id in ipairs(ids) do
        local obj=world[id];src.item_ids[#src.item_ids+1]=id;src.weight=src.weight+obj:weight()
        snap.owner_by_id[id]=10;snap.item_state_by_id[id]="same"
    end
    return snap
end
local function run_case(which,selected,focus)
    probe={loading=0,resets=0,reinit=0,draws=0,hidden=0,callbacks=0};clock=100
    local ids={}
    for id=100,139 do item(id,id==105 and "medkit" or "rifle",10,id%3+1);ids[#ids+1]=id end
    if which~="single" then world[121].mass=1.25;world[122].mass=1.25 end
    local before=source_snapshot(ids)
    local cc=setmetatable({ID="npc_bag",cell={},indx_id={},indx_sec={},grid={},cols=1,rKind={row=1},row_end=0,grid_size=10,grid_line=0,
        idxer=0,sort_method="kind",scroll_pos=120,can_select=true,disable_callback={},hover={}}, {__index=UICellContainer})
    cc.scroll={GetCurrentScrollPos=function() return cc.scroll_pos end}
    function cc:Scroll_SetPos(p) self.scroll_pos=p end
    function cc:Scroll_Reinit() assert(not probe.observe,"delta must not clear the native scroll window") end
    function cc:Print() end
    function cc:Reset() probe.resets=probe.resets+1;self.cell={};self.indx_id={};self.indx_sec={};self.grid={};self.row_end=0;self.idxer=0;self.scroll_pos=0 end
    function cc:Reinit() probe.reinit=probe.reinit+1;self:Reset() end
    function cc:GetSortMethod() return function(_,a,b) return a<b end end
    function cc:IsFreeRoom() return true end
    function cc:On_Hover(idx) self.hover.idx=idx end
    local no_op=function() end
    local function add(id,child)
        local idx=child and cc.indx_id[child] or cc.idxer+1
        if child then cc.cell[idx].childs[id]=1 else
            cc.idxer=idx
            cc.cell[idx]=setmetatable({ID=id,section="rifle",indx=idx,container=cc,showcase=0,
                area={x=1,y=idx,w=1,h=1},childs={},flags={},shown=true}, {__index=UICellItem})
            local cell=cc.cell[idx];cc.grid[idx]={[1]=false};cc.row_end=math.max(idx,cc.row_end)
            function cell:Show(value) self.shown=value;if not value then probe.hidden=probe.hidden+1 end end
            function cell:Highlight() end
            function cell:Print() end
            function cell:GetXML() return {} end
            for _,name in ipairs({"Add_ProgressBar","Add_Attachements","Add_Counter","Add_Upgrade","Colorize"}) do cell[name]=no_op end
            function cell:Check_TradeMode() return false end
        end
        cc.indx_id[id]=idx;cc.indx_sec.rifle=cc.indx_sec.rifle or {};cc.indx_sec.rifle[id]=idx
        return idx
    end
    function cc:AddItem(obj)
        probe.draws=probe.draws+1
        return add(obj:id(),which~="single" and obj:id()==122 and cc.indx_id[121] and 121 or nil)
    end
    inv=setmetatable({mode="loot",CC={npc_bag=cc,actor_bag={cell={sentinel=true}}},hover={},
        item_props={IsShown=function() return false end},item_info={Update=no_op}}, {__index=ui_inventory.UIInventory})
    cc.owner=inv
    function inv:On_CC_Remove() probe.callbacks=probe.callbacks+1;self.update_info=true end
    function inv:UnHighlight_All() end
    function inv:Picker_Toggle() end
    function inv:LMode_ResetNPCInventory() cc:Reinit(self:ParseInventory(nil)) end
    local s={snap=before,selected=selected,generation=1,kind={w_rifle=true},next_scan=9999}
    inv._trio_nearby=s;ui_inventory.GUI=inv;view.install(inv)
    inv.bulk_active=true
    assert(trio_search_lists.pending(inv) and trio_search_lists.pending(inv,"actor_bag") and trio_search_lists.pending(inv,"npc_bag"))
    inv.bulk_active=nil
    cc:Reinit(inv:ParseInventory(nil))
    while s.build do view.step(inv) end
    trio_search_lists.change(inv,"npc_bag","wanted",true)
    while s.build do view.step(inv) end
    trio_search_lists.settle(inv,"npc_bag")
    check(not cc.indx_id[105] and not cc.indx_id[108] and s.query=="wanted" and s.weighted,
        "real nearby category, name predicate and weight projection active")
    local mass=math.huge
    for _,cell in ipairs(cc.cell) do
        local total=world[cell.ID]:weight();for id in pairs(cell.childs) do total=total+world[id]:weight() end
        assert(total<=mass,"weight projection order");mass=total
    end
    cc.scroll_pos=120;probe.resets=0;probe.reinit=0;probe.draws=0
    local removed=which=="child" and 122 or 121
    local target_idx=cc.indx_id[removed];local target_cell=cc.cell[target_idx]
    check(target_cell.area.y*10>=120 and target_cell.area.y*10<300,"removed item is visible in middle viewport")
    local neighbour=cc.cell[cc.indx_id[123]];cc.selected=cc.indx_id[123]
    local props_hidden,info_cleared,picker_hidden=0,0,0
    if focus then
        cc.selected=target_idx;cc.hover.idx=target_idx;inv.hover={bag="npc_bag",idx=target_idx}
        inv.item_props={IsShown=function() return true end,OnHide=function() props_hidden=props_hidden+1 end}
        inv.item_info.Update=function() info_cleared=info_cleared+1 end
        inv.CC.picker={parent={bag="npc_bag",idx=target_idx}}
        function inv:Picker_Toggle(_,_,_,force) if force then picker_hidden=picker_hidden+1 end end
    end
    local right=inv.CC.actor_bag.cell
    local references={}
    for idx,cell in pairs(cc.cell) do references[idx]={cell=cell,area=cell.area,id=cell.ID,x=cell.area.x,y=cell.area.y} end
    local function stable()
        assert(cc.scroll_pos==120,"mid-list scroll changed")
        assert(probe.resets==0 and probe.reinit==0 and probe.draws==0,"external removal reset/reinitialized the whole list")
        for idx,old in pairs(references) do
            assert(cc.cell[idx]==old.cell and cc.cell[idx].area==old.area,"cell/coordinates replaced")
            assert(old.cell.area.x==old.x and old.cell.area.y==old.y,"cell coordinates moved")
            if idx~=target_idx then assert(old.cell.shown and old.cell.ID==old.id,"neighbour hidden or replaced") end
        end
        if not focus then assert(cc.cell[cc.selected]==neighbour,"unrelated selection lost") end
        assert(inv.CC.actor_bag.cell==right,"right bag changed")
        assert(s.query=="wanted" and s.weighted and s.kind.w_rifle and s.selected==selected,"filters changed")
        assert(not s.build and not cc.deferred and not s.anchor,"deferred rebuild/anchor queued")
    end
    probe.observe=stable
    local remaining={};for _,id in ipairs(ids) do if id~=removed then remaining[#remaining+1]=id end end
    world[removed].owner=0;snapshot=source_snapshot(remaining)
    stable();xrr_net_client.on_container_ui_refresh(10)
    inv:Update();check(s.scan_job~=nil,"external callback starts a bounded scan: "..which)
    check(not inv:Cond_Move(world[123],"npc_bag"),"unsafe move blocked during background scan")
    -- A user action can intentionally show pending; clear that unrelated reason.
    s.reason=nil
    inv:Update();stable()
    if focus then
        check(not cc.selected and not inv.hover.bag and not cc.hover.idx and props_hidden==1 and info_cleared==1 and picker_hidden==1,
            "removed focused ID clears only its selection, hover, properties and picker")
    end
    check(not cc.indx_id[removed] and not cc.indx_sec.rifle[removed],"native ID and section indices cleaned")
    check(not inv:ValidOwner(world[removed],false) and inv:ValidOwner(world[123],false),"transfer ownership resolves new snapshot")
    check(s.snap==snapshot and probe.source_weight==snapshot.by_id[10].weight and inv.update_info,"fresh source weight and item-info invalidation")
    check(probe.hidden==(which=="single" and 1 or 0) and probe.callbacks==1,"only removed cell hides, stack remains live")
    if which~="single" then check(target_cell.shown and target_cell.ID~=(removed) and not target_cell.childs[removed],"native stack promotion/pop keeps live cell") end
    for _,row in ipairs(s.search_full) do for _,id in ipairs(row.ids) do assert(id~=removed,"stale search row") end end
    check(probe.loading==0,"background refresh has no loading flash")
    xrr_net_client.on_container_ui_refresh(10);inv:Update();inv:Update();stable()
    check(not s.dirty and not s.scan_job and probe.callbacks==1,"repeated unchanged snapshot does not rebuild/remove twice")
    clock=s.next_scan;inv:Update();inv:Update();stable()
    check(probe.callbacks==1,"periodic scan also retains cells and scroll")
    check(#s.search_full==(which=="single" and 38 or 38),"search rows pruned without stale IDs")
    print("STATE "..which.." selected="..tostring(selected).." scroll=120 resets=0 neighbour="..neighbour.ID.." weight="..probe.source_weight)
    probe.observe=nil
    trio_search_lists.change(inv,"npc_bag","rifle",true)
    while s.build do view.step(inv) end
    check(cc.indx_id[108] and not cc.indx_id[removed],"later real search edit restores hidden neighbour, never deleted ID")
    inv._trio_nearby=nil;xrr_net_client.on_container_ui_refresh(10)
    check(on_container_ui_refresh==global_refresh,"unused global alias unchanged")
end
for _,selected in ipairs({false,10}) do for _,which in ipairs({"single","base","child"}) do run_case(which,selected or nil) end end
run_case("single",nil,true)
check(ordinary_refreshes==7,"ordinary loot/trade callback chain preserved")
print(checks.." nearby external delta checks passed; offline only, no visual/network claim")
