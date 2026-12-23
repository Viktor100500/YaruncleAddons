-- luajit tests/parts_condition.lua <YA root> <GAMMA/mods>
-- Real installed GAMMA cache paths, synthetic objects; no game/network proof.
local root, mods = arg[1] or ".", assert(arg[2], "GAMMA/mods path required")
local function read(path)
    local f=assert(io.open(path)); local s=f:read("*a"); f:close(); return s:gsub("\r", "")
end
local function noop() end
local tick, renders, headers = 1000, 0, 0
XrrSessionActive=true
local callbacks={}
game={translate_string=function(s)return s end}
utils_xml={get_color=function()return '' end,get_color_con=function()return '' end,get_name_cond=function(c)return tostring(c)..'%' end}
ini_sys={r_bool_ex=function(_,s,k)return k=='cond_part' end,r_string_ex=function()return 'description' end}
function IsItem()return false end
function IsOutfit()return false end
function IsHeadgear()return false end
function IsInvbox()return false end
function is_empty(t)return next(t)==nil end
function se_load_var()return nil end
function RegisterScriptCallback(name,f)callbacks[name]=f end
function get_time()return tick end
function sync_cursor()end
function round_100(n)return n end
function XrrIsConnected()error("per-frame session crossing") end
function XrrIsHosted()error("per-frame session crossing") end
stats_table={};ui_inventory={show_full_stats=false,UIInventory={}}
local src=read(mods..'/G.A.M.M.A. Guns Have No Condition/gamedata/scripts/ui_item.script')
-- Emulate only the shipped engine unlocalizer declaration, before compilation.
local config=read(root..'/gamedata/configs/unlocalizers/unlocalizer_trio_parts_condition.ltx')
assert(config:find('%[ui_item%]') and config:find('last_d_id'))
local n; src,n=src:gsub('local last_d_id%s*=%s*nil', 'last_d_id = nil',1); assert(n==1)
ui_item=setmetatable({}, {__index=_G})
setfenv(assert(loadstring(src,'@ui_item.script')),ui_item)()
ui_item.on_game_start()
ui_item.build_desc_footer=function(_,_,s)return s end
local header=ui_item.build_desc_header
ui_item.build_desc_header=function(...)headers=headers+1;return header(...) end
local original_desc=ui_item.item_description
local desc_calls=0
ui_item.item_description=function(...)desc_calls=desc_calls+1;return original_desc(...), 'hook-return' end
utils_ui={UIInfoItem={}}
local u=read(mods..'/G.A.M.M.A. Guns Have No Condition/gamedata/scripts/utils_ui.script')
local env=setmetatable({UIInfoItem=utils_ui.UIInfoItem},{__index=_G})
for _,name in ipairs({'Update','Pass','Reset'}) do
    local fn=assert(u:match('function UIInfoItem:'..name..'%b().-\nend%f[%W]'),name)
    setfenv(assert(loadstring(fn,'@utils_ui.script')),env)()
end
local pass_calls=0
local pass=utils_ui.UIInfoItem.Pass
utils_ui.UIInfoItem.Pass=function(...)pass_calls=pass_calls+1;return pass(...) end
local inventory_src=read(mods..'/G.A.M.M.A. Accurate Defense Values/gamedata/scripts/ui_inventory.script')
local native_refresh=assert(inventory_src:match('function UIInventory:LMode_RefreshInventories%b().-\nend%f[%W]'))
setfenv(assert(loadstring(native_refresh)),setmetatable({UIInventory=ui_inventory.UIInventory},{__index=_G}))()
local refresh_calls=0
local refresh=ui_inventory.UIInventory.LMode_RefreshInventories
ui_inventory.UIInventory.LMode_RefreshInventories=function(self,...)
    refresh_calls=refresh_calls+1;refresh(self,...);return 'native',nil,'tail'
end
utils_ui.UICellContainer={}
local updateitem=assert(u:match('function UICellContainer:UpdateItem%b().-\nend%f[%W]'))
setfenv(assert(loadstring(updateitem)),setmetatable({UICellContainer=utils_ui.UICellContainer},{__index=_G}))()
local fix=setmetatable({}, {__index=_G})
setfenv(assert(loadfile(root..'/gamedata/scripts/trio_parts_condition.script')),fix)()
fix.on_game_start();local wrapped=ui_item.item_description;fix.on_game_start();assert(wrapped==ui_item.item_description)
local function text()return{SetText=function(self,s)self.value=s;renders=renders+1 end,Show=noop,AdjustHeightToText=noop}end
local info=setmetatable({timer=0,delay=500,name=text(),weight=text(),value=text(),note=text(),desc=text(),stats_dialog=text(),ammo=text(),GetType=function()return 'test' end,Sync_Finale=function()return true end,Show=function(self,b)self.shown=b end},{__index=utils_ui.UIInfoItem})
local function obj(id,sec,raw)
    return {raw=raw,id=function()return id end,section=function()return sec end,condition=function(self)return self.raw end,weight=function()return 1 end}
end
local part=obj(701,'prt_o_fabrics_2',1)
info:Update(part);assert(info.desc.value:find('100%%'))
local r,h=renders,headers
-- A new Lua wrapper for the same ID/value must keep both fast paths intact.
local same=obj(701,'prt_o_fabrics_2',1)
info:Update(same);assert(renders==r and headers==h)
tick=1001;same.raw=.05
info:Update(same) -- nil sec, inside delay, already accepted tooltip
assert(info.desc.value:find('5%%') and info.id==701 and info.timer==1000)
assert(renders>r and headers==h+1)
r,h=renders,headers;info:Update(same);assert(renders==r and headers==h)
print('PASS same ID live 100->5%, nil sec, 1ms into 500ms delay; unchanged/new wrapper keeps fast path')
-- Simulated parent transfer does not alter identity or introduce UI delay.
same.parent=1;info:Update(same);same.parent=42;same.raw=.06;info:Update(same)
assert(info.desc.value:find('6%%') and same.parent==42 and same.raw==.06)
-- Direct engine callback invalidates its own cache and preserves other hooks.
local result,extra=ui_item.item_description(same,'description');assert(extra=='hook-return')
same.raw=.07;result=ui_item.item_description(same,'description');assert(result:find('7%%'))
info:Update(same);assert(info.desc.value:find('7%%'))
print('PASS transfer/return state untouched; engine description and UI cache both refresh; prior hooks retained')
info:Update();tick=1002;info:Update(same);assert(info.id==nil)
tick=1501;info:Update(same);assert(info.id==701 and info.desc.value:find('7%%'))
print('PASS close/rehover retains native first-hover delay')
-- A reused ID with another part section and another raw must refresh.
local reused=obj(701,'prt_o_retardant_5',.33)
info:Update(reused);assert(info.section=='prt_o_retardant_5' and info.desc.value:find('33%%'))
local other=obj(702,'prt_o_fabrics_2',.37)
info:Update(other);tick=2001;info:Update(other);assert(info.id==702 and info.desc.value:find('37%%'))
info:Update(reused);tick=2501;info:Update(reused);assert(info.desc.value:find('33%%') and other.raw==.37)
XrrSessionActive=false;reused.raw=.44;r,h=renders,headers;info:Update(reused)
assert(renders==r and headers==h and info.desc.value:find('33%%'))
XrrSessionActive=true
local nonpart=obj(800,'prt_w_barrel_1',.2)
ui_item.item_description(nonpart,'description');h=headers;nonpart.raw=.8
ui_item.item_description(nonpart,'description');assert(headers==h)
-- Previously excluded section reused as a costume part, same numeric ID.
info:Update(nonpart);tick=3001;info:Update(nonpart)
assert(info.id==800)
local replacement=obj(800,'prt_o_fabrics_2',.19)
info:Update(replacement)
assert(info.id==800 and info.section=='prt_o_fabrics_2' and info.desc.value:find('19%%'))
local old_engine=obj(900,'prt_w_barrel_1',1)
ui_item.item_description(old_engine,'description')
local new_engine=obj(900,'prt_o_fabrics_2',.23)
assert(ui_item.item_description(new_engine,'description'):find('23%%'))
print('PASS reused ID/other ID, excluded->costume section reuse, outside session and non-costume defaults; no setters/transport available')
assert(desc_calls>0 and pass_calls>0)
print('BOUNDARY: real GAMMA header/Update/Pass/Reset with synthetic objects; footer/colors mocked; no visual or H/A/B network acceptance')

-- Redraw selection at the native container event; rendering is a narrow stub.
local objects={}
level={object_by_id=function(id)return objects[id] end}
function IsStalker(o)return o.stalker end
local actor={id=function()return 1 end}
local npc={stalker=true,id=function()return 42 end,alive=function(self)return self.living end}
db={actor=actor}
local function item(id,sec,raw,owner)
    local o=obj(id,sec,raw);o.owner=owner;o.parent=function(self)return self.owner end;objects[id]=o;return o
end
local target=item(701,'prt_o_fabrics_2',1,npc)
local top=item(702,'prt_o_fabrics_2',1,npc)
local wrong=item(703,'prt_o_fabrics_2',.11,actor)
local hidden=item(704,'prt_o_fabrics_2',.12,npc)
local weapon=item(705,'prt_w_barrel_1',.13,npc)
local stale=item(706,'prt_o_fabrics_2',.14,npc)
local function icon(o)
    return {ID=o:id(),section=o:section(),showcase=0,shown=true,count=0,
    IsShown=function(self)return self.shown end,
    Update=function(self)self.count=self.count+1;self.percent=math.ceil(objects[self.ID].raw*100) end}
end
local adds,removes=0,0
local function bag()
    return setmetatable({cell={},indx_id={},shown=true,IsShown=function(self)return self.shown end,
    GetID=function(_,o)return o:id() end,GetCell_ID=function(self,id)return self.cell[self.indx_id[id]] end,
    AddItem=function()adds=adds+1 end,RemoveItem_byID=function()removes=removes+1 end}, {__index=utils_ui.UICellContainer})
end
local function put(b,o)
    local c=icon(o);local idx=#b.cell+1;b.cell[idx]=c;b.indx_id[o:id()]=idx;c:Update();return c
end
local nb,ab,pk=bag(),bag(),bag()
local tc=put(nb,target);local wc=put(nb,wrong);local hc=put(nb,hidden);hc.shown=false
local nc=put(nb,weapon);local sc=put(nb,stale);sc.section='prt_o_retardant_5'
local topc=put(nb,top);topc.childs={[701]=true}
-- Target remains an independent visible cell for the first event.
local pc=put(pk,target);pk.parent={bag='npc_bag',idx=1}
local inv=setmetatable({mode='loot',shown=true,CC={npc_bag=nb,actor_bag=ab,picker=pk},
IsShown=function(self)return self.shown end,GetPartner=function()return npc end,
ParseInventory=function(_,who)
    local result={};for id,o in pairs(objects)do
        -- Keep intentionally wrong-owner stale mappings present in the native input.
        if who==npc then result[id]=o end
    end;return result
end}, {__index=ui_inventory.UIInventory})
target.raw=.05
local a,b,c=inv:LMode_RefreshInventories()
assert(a=='native' and b==nil and c=='tail' and refresh_calls==1)
assert(tc.percent==5 and pc.percent==5 and topc.percent==100 and adds==0 and removes==0)
assert(wc.count==1 and hc.count==1 and nc.count==1 and sc.count==1)
-- A native redraw between refresh events must not make a YA snapshot stale.
target.raw=1;nb:UpdateItem(target,target:section());assert(tc.percent==100)
target.raw=.05;inv:LMode_RefreshInventories();assert(tc.percent==5, 'native redraw invalidated YA icon snapshot')
-- Stacked child must never replace the 100% representative; picker has its own cell.
nb.cell[1]=nil;nb.indx_id[701]=6;pk.parent.idx=6
target.raw=.06;inv:LMode_RefreshInventories()
assert(topc.ID==702 and topc.percent==100 and pc.ID==701 and pc.percent==6)
-- Same top moved to actor_bag: owner and source picker must agree.
nb.indx_id[701]=nil;topc.childs={};local ac=put(ab,target);target.owner=actor
pk.parent={bag='actor_bag',idx=1}
inv.ParseInventory=function(_,who)
    if who==actor then return {[701]=target} end
    return {[702]=top,[703]=wrong,[704]=hidden,[705]=weapon,[706]=stale}
end
target.raw=.07;inv:LMode_RefreshInventories();assert(ac.percent==math.ceil(target.raw*100));assert(pc.percent==ac.percent)
local prior=ac.count;inv:LMode_RefreshInventories();assert(ac.count==prior+1)
local picker_count=pc.count;pk.parent.idx=99;target.raw=.08
inv:LMode_RefreshInventories();assert(pc.count==picker_count)
pk.parent.idx=1;inv:LMode_RefreshInventories();assert(pc.percent==math.ceil(target.raw*100))
target.raw=.07;inv:LMode_RefreshInventories();prior=ac.count
XrrSessionActive=false;inv:LMode_RefreshInventories();assert(ac.count==prior)
XrrSessionActive=true;npc.living=true;inv:LMode_RefreshInventories();assert(ac.count==prior)
npc.living=false;npc.stalker=false;inv:LMode_RefreshInventories();assert(ac.count==prior)
npc.stalker=true;inv.mode='trade';inv:LMode_RefreshInventories();assert(ac.count==prior)
inv.mode='loot';inv.shown=false;inv:LMode_RefreshInventories();assert(ac.count==prior)
inv.shown=true;ab.shown=false;pk.shown=false;inv:LMode_RefreshInventories();assert(ac.count==prior)
assert(target.raw==.07 and target.owner==actor and other.raw==.37)
print('PASS event-only native refresh/UpdateItem, existing visible top IDs, picker child, actor transfer, external native redraw recurrence, detached picker skip, hook returns preserved')
print('PASS excluded hidden/wrong section/owner, no session/live npc/non-stalker/trade/hidden UI+bag; no list rebuild or top substitution')
