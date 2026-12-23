-- Focused capture/removal regression; native cell/drag methods, drawing stubbed.
-- Run from repository root: luajit tests/nearby_drag.lua <scripts-dir>
local scripts=assert(arg[1],"pass the game script directory")
local function native(file,class,names)
    local f=assert(io.open(scripts.."/"..file..".script","rb"))
    local src=f:read("*a");f:close()
    for _,name in ipairs(names) do
        local first=assert(src:find("function "..class..":"..name.."(",1,true))
        local last=src:find("\nfunction ",first+1,true) or #src+1
        -- AO 1.0.1 places a local helper immediately before FreeRoom.
        if name=="FreeRoom" then first=src:find("local function is_row_used(",1,true) or first end
        assert(loadstring(src:sub(first,last-1)))()
    end
end
UICellContainer={};UICellItem={};UIInventory={}
native("utils_ui","UICellContainer",{"On_Drag","Callback","GetCell_ID","RemoveItem_byID","RemoveIndex","On_Select","FreeRoom"})
native("utils_ui","UICellItem",{"HasChild","PopChild","ResetToChild","Reset","FindChildIdByBestCondition","UseMeatSortingLogic","Update"})
native("ui_inventory","UIInventory",{"Picker_Toggle","Picker_Update","Picker_OwnerCell"})
enable_item_picker=true
function empty_table(t) for k in pairs(t) do t[k]=nil end end
function is_empty(t) return next(t)==nil end
function is_not_empty(t) return next(t)~=nil end
function size_table(t) local n=0;for _ in pairs(t) do n=n+1 end;return n end
function time_continual() return 700 end
local world={}
level={object_by_id=function(id) return world[id] end}
local env=setmetatable({},{__index=_G})
local f=assert(loadfile("gamedata/scripts/trio_nearby_view.script"));setfenv(f,env);f()
local checks=0
local function check(value,label) assert(value,label);checks=checks+1;print("PASS "..label) end
local function noop() end
local function icon()
    return {shown=false,Show=function(self,v) self.shown=v end,IsShown=function(self) return self.shown end}
end
local function fixture(stack)
    world={}
    for _,id in ipairs({101,102,103,104}) do
        local obj={owner=10}
        function obj:id() return id end
        function obj:section() return "medkit" end
        function obj:condition() return .8 end
        function obj:clsid() return 1 end
        world[id]=obj
    end
    local inv=setmetatable({CC={},hover={},drops={},item_props={IsShown=function() return false end},
        item_info={Update=noop}}, {__index=UIInventory})
    local function container(name)
        local cc=setmetatable({ID=name,owner=inv,cell={},indx_id={},indx_sec={medkit={}},
            hold={idx=false,tg=0,ico=icon()},hover={idx=false},disable_callback={},
            can_select=true,grid={},cols=1,rKind={row=1},row_end=0,scroll={GetCurrentScrollPos=function() return 120 end},
            shown=true,Print=noop}, {__index=UICellContainer})
        cc.Show=function(self,v) self.shown=v end
        cc.IsShown=function(self) return self.shown end
        inv.CC[name]=cc;return cc
    end
    local cc=container("npc_bag")
    local function cell(cont,idx,id,children)
        local ci=setmetatable({ID=id,section="medkit",indx=idx,container=cont,showcase=0,
            area={x=1,y=idx,w=1,h=1},childs=children or {},flags={},shown=true}, {__index=UICellItem})
        ci.Show=function(self,v) self.shown=v end
        ci.IsShown=function(self) return self.shown end
        ci.GetXML=function() return {} end
        ci.Check_TradeMode=function() return false end
        for _,name in ipairs({"Highlight","Print","Add_ProgressBar","Add_Attachements","Add_Counter","Add_Upgrade","Colorize"}) do ci[name]=noop end
        cont.cell[idx]=ci;cont.indx_id[id]=idx;cont.indx_sec.medkit[id]=idx;cont.grid[idx]={[1]=false};cont.row_end=math.max(idx,cont.row_end)
        for child in pairs(ci.childs) do cont.indx_id[child]=idx;cont.indx_sec.medkit[child]=idx end
    end
    cell(cc,1,101,stack and {[102]=1} or nil)
    cell(cc,2,103,{[104]=1})
    local function snapshot(remove)
        local snap={by_id={[10]={section="box",access_id=10}},owner_by_id={},item_state_by_id={}}
        for id in pairs(cc.indx_id) do if id~=remove then snap.owner_by_id[id]=10;snap.item_state_by_id[id]="same" end end
        return snap
    end
    inv._trio_nearby={snap=snapshot(),search_full={{ids=stack and {101,102} or {101}},{ids={103,104}}}}
    inv.On_CC_Remove=noop
    function inv:On_CC_DragDrop(bag,idx)
        local id=self.CC[bag].cell[idx].ID
        self.drops[#self.drops+1]=id or false
        if id then world[id].owner=0 end
    end
    local function grab(cont,idx)
        cont:On_Drag(idx,100,true)
        cont.hold.ico:Show(true)
        -- Cursor is already over the destination, before any mouse release.
        cont.hover.idx=false
    end
    local function remove(id)
        local snap=snapshot(id);world[id].owner=20
        assert(env.remove_delta(inv,snap),"removal accepted")
    end
    local function picker(parent)
        local p=container("picker");p.parent={bag="npc_bag",idx=parent}
        local base=parent==1 and 101 or 103
        cell(p,1,base);cell(p,2,base+1)
        return p
    end
    return inv,cc,grab,remove,picker
end

-- Establish the hazard using the actual release implementation and promotion.
do
    local inv,cc,grab=fixture(true)
    grab(cc,1);cc:RemoveItem_byID(101)
    cc:On_Drag(false,700,true)
    check(inv.drops[1]==102,"native simulated release dispatches promoted ID")
end
for _,case in ipairs({{"single",false,101},{"stack representative",true,101},{"stack child",true,102}}) do
    local label,stack,id=unpack(case)
    local inv,cc,grab,remove=fixture(stack)
    grab(cc,1);remove(id)
    check(#inv.drops==0 and world[103].owner==10 and (id~=101 or not stack or world[102].owner==10),label..": no drop or substitute transfer without release")
    check(not cc.hold.idx and cc.hold.tg==700 and not inv.item_in_hold and not cc.hold.ico:IsShown(),label..": capture, owner marker and icon cleared")
    cc:On_Drag(false,0,true)
    check(#inv.drops==0,label..": eventual release remains inert")
    local next_idx=stack and 1 or 2
    local expected=cc.cell[next_idx].ID
    grab(cc,next_idx);cc:On_Drag(false,0,true)
    check(#inv.drops==1 and inv.drops[1]==expected and world[expected].owner==0,label..": next deliberate drag still works")
end
do
    local inv,cc,grab,remove=fixture(true)
    grab(cc,2);remove(101)
    check(cc.hold.idx==2 and inv.item_in_hold=="npc_bag" and cc.hold.ico:IsShown() and #inv.drops==0,"unrelated cell removal preserves current gesture")
    cc:On_Drag(false,0,true)
    check(inv.drops[1]==103,"unrelated capture transfers its original ID on release")
end
do
    local inv,cc,grab,remove,picker=fixture(true)
    local p=picker(1);grab(p,1);remove(101)
    check(#inv.drops==0 and world[102].owner==10,"affected picker cannot dispatch a stale or promoted ID")
    check(not p.hold.idx and not inv.item_in_hold and not p.hold.ico:IsShown() and not p:IsShown() and not p.parent.bag,"affected picker capture and panel cleared")
    p:On_Drag(false,0,true)
    check(#inv.drops==0,"hidden picker release remains inert")
    grab(cc,1);cc:On_Drag(false,0,true)
    check(inv.drops[1]==102,"normal drag works after picker cancellation")
end
do
    local inv,_,grab,remove,picker=fixture(true)
    local p=picker(2);grab(p,1);remove(101)
    check(p.hold.idx==1 and p.hold.ico:IsShown() and p:IsShown() and inv.item_in_hold=="picker" and #inv.drops==0,"unrelated picker capture remains intact")
    p:On_Drag(false,0,true)
    check(inv.drops[1]==103,"unrelated picker releases its original ID")
end
do
    local inv,cc,grab,remove=fixture(true)
    grab(cc,1);cc.disable_drag=true;remove(101)
    check(not cc.hold.idx and not inv.item_in_hold and not cc.hold.ico:IsShown() and #inv.drops==0,"disabled drag still cancels capture without release dispatch")
end
do
    local inv,cc,_,remove=fixture(true)
    local p=inv.CC
    inv.item_in_hold="actor_bag";remove(101)
    check(inv.item_in_hold=="actor_bag" and not cc.hold.idx and #inv.drops==0,"unrelated owner capture marker is preserved")
end
print("nearby drag: "..checks.." checks passed; offline logic only")
