-- luajit tests/nearby_target_filters.lua; no game, no changes to stock repair tests.
local checks=0
local function check(ok,msg) assert(ok,msg);checks=checks+1;print('PASS '..msg) end
local function module(name)
 local env=setmetatable({},{__index=_G})
 env.class=function(name) return function() env[name]={} end end
 local f=assert(loadfile('gamedata/scripts/'..name..'.script'));setfenv(f,env);f();_G[name]=env;return env
end
local world={}
local function item(id,owner)
 local o={owner=owner};function o:id() return id end;function o:parent() return world[self.owner] end
 function o:section() return 'gear' end;function o:condition() return .5 end;world[id]=o;return o
end
local actor=item(0);local box=item(10)
local equipped=item(1,0);local pack=item(2,0);local nearby=item(3,10);local belt=item(4,0)
function actor:item_in_slot(slot) if slot==2 then return equipped end end
function actor:iterate_belt(fn) fn(self,belt) end
db={actor=actor};get_object_by_id=function(id) return world[id] end
local eq=module('trio_nearby_equipped')
local function ids(rows) local t={};for _,o in ipairs(rows) do t[#t+1]=type(o.id)=='function' and o:id() or o.id end;return table.concat(t,',') end
local function filtered(w) local rows={};for _,o in ipairs({equipped,pack,nearby,belt}) do if eq.filter(w,o) then rows[#rows+1]=o end end;return ids(rows) end
local w={}
check(filtered(w)=='1,2,3,4','default permits actor and nearby targets')
eq.set_inventory(w,true);check(filtered(w)=='1,2,4','inventory includes backpack, equipment and belt')
eq.set(w,true);check(filtered(w)=='1,4','both choices mean equipped only')
eq.set_inventory(w,false);check(filtered(w)=='1,4','equipped alone includes slots and belt')
eq.reset(w);check(filtered(w)=='1,2,3,4','new open resets both choices')
-- Production service refresh; stub only rendering and scan/view boundaries.
local service=module('trio_service_ui')
local p=setmetatable({owner=w,category='armor',sel={target=3},cursor={},hide_unavailable=false},{__index=service.TrioServicePanel})
function p:hide_info() end;function p:render() end
local tool={id=99};local inv={items={[1]={id=1},[2]={id=2},[3]={id=3},[4]={id=4}}}
for _,r in pairs(inv.items) do r.sec='gear' end
local targets={{id=1,category='armor'},{id=2,category='armor'},{id=3,category='armor'},{id=4,category='armor'}}
trio_service_logic={scan=function() return inv end,view=function() return {targets=targets,parts={},tools={tool},bonuses={tool}} end}
time_global=function() return 0 end
w.trio_active,w.trio_panel=true,p;eq.set_inventory(w,true)
check(p.sel.target==nil and ids(p.visible_targets)=='1,2,4','real service refresh clears hidden nearby selection')
check(p.v.tools[1]==tool and p.v.bonuses[1]==tool,'service tools and bonuses survive inventory filter')
eq.set(w,true);check(ids(p.visible_targets)=='1,4','service equipped targets share state')
-- Native wrappers: fake only list-building and UI edges.
local function cc() return {Reinit=function(self,rows) self.rows=rows end,GetCell_Selected=function(self) return self.selected end} end
local repair={IsShown=function(p) return p.shown end,Update=function() end,Close=function() end,Repair=function() error('stale target executed') end}
local upgrade={IsShown=repair.IsShown,Update=repair.Update,Close=repair.Close,Upgrade=repair.Repair}
function repair:ListInventory() self.CC.inventory:Reinit({equipped,pack,nearby}) end
function upgrade:LoadInventory() self.CC:Reinit({equipped,pack,nearby}) end
function repair:Reset() self.CC.inventory.selected=nil;self:ListInventory() end
function upgrade:Reset() self.CC.selected=nil;self:LoadInventory() end
ui_workshop={UIWorkshop={InitCallBacks=function() end,Reset=function() end,Update=function() end,Close=function() end},UIWorkshopRepair=repair,UIWorkshopUpgrade=upgrade}
trio_nearby_storage={scan=function() return {items={nearby,belt}} end}
ini_sys={r_string_ex=function(_,_,key) if key=='upgrades' then return 'upgrades' end end}
itms_manager={ini_parts={r_string_ex=function() return 'parts' end}};eq.install()
local wn={};local rp=setmetatable({owner=wn,shown=true,CC={inventory=cc()}},{__index=repair})
local up=setmetatable({owner=wn,shown=false,CC=cc()},{__index=upgrade});wn.dlg_repair,wn.dlg_upgrade=rp,up
rp:ListInventory();up:LoadInventory()
check(ids(rp.CC.inventory.rows)=='1,2,3,4' and ids(up.CC.rows)=='1,2,3,4','native Repair and Upgrades default include eligible nearby targets')
rp.CC.inventory.selected=nearby;eq.set_inventory(wn,true)
check(rp.CC.inventory.selected==nil and ids(rp.CC.inventory.rows)=='1,2','native Repair resets hidden selection')
rp.shown,up.shown=false,true;up:LoadInventory()
check(ids(up.CC.rows)=='1,2' and eq.inventory(wn),'choice survives native tab change')
up.CC.selected=nearby;eq.set(wn,true)
check(up.CC.selected==nil and ids(up.CC.rows)=='1','native Upgrades resets hidden selection and equipped wins')
up.CC.selected=nearby;up:Upgrade();check(up.CC.selected==nil,'native gate refuses hidden stale target')
local controls={}
local function control(key,parent)
 local c={parent=parent,enabled=true,shown=true}
 function c:SetCheck(v) self.checked=v end;function c:GetCheck() return self.checked end
 function c:Show(v) self.shown=v end;function c:Enable(v) self.enabled=v end;controls[key]=c;return c
end
CScriptXmlInit=function() return {ParseFile=function() end,InitCheck=function(_,k,p) return control(k,p) end,Init3tButton=function(_,k,p) return control(k,p) end,InitStatic=function(_,k,p) return control(k,p) end} end
ui_events={BUTTON_CLICKED=1}
local function host(standalone)
 local h={trio_standalone=standalone,callbacks={},dialog={frame=true},Update=function() end}
 function h:Register() end;function h:AddCallback(key,_,fn) self.callbacks[key]=fn end
 eq.attach(h,h.dialog);return h
end
local h=host(false);eq.update(h)
check(controls.equipped.parent==h.dialog and controls.equipped_label.parent==h.dialog and controls.inventory.parent==h.dialog and controls.inventory_label.parent==h.dialog and not controls.target_filters_bg,'header filters belong to the frame, without a footer strip')
check(controls.equipped.shown and not controls.equipped.enabled and not controls.inventory_label.enabled,'non-target tabs keep disabled filters at same position')
h.trio_active=true;h.trio_panel={refresh=function() end};eq.update(h)
h.callbacks.trio_inventory_label();h.callbacks.trio_equipped_label()
check(eq.inventory(h) and eq.only(h) and controls.inventory.checked and controls.equipped.checked,'both clickable labels sync checkbox state')
for _,lock in ipairs({'service','repair','upgrade','craft_tx','craft_modal'}) do
 h.trio_tx=lock=='service' and {} or nil
 h.dlg_repair={_trio_native_tx=lock=='repair' and {} or nil,IsShown=function() return false end}
 h.dlg_upgrade={_trio_native_tx=lock=='upgrade' and {} or nil,IsShown=function() return false end}
 h.dlg_craft={_bench_tx=lock=='craft_tx' and {} or nil,_bench_ui={open=lock=='craft_modal'}}
 eq.update(h);h.callbacks.trio_inventory_label();h.callbacks.trio_equipped_label()
 check(not controls.equipped.enabled and not controls.inventory_label.enabled and eq.inventory(h) and eq.only(h),'both callbacks and controls blocked during '..lock)
end
local solo=host(true);solo:Update()
check(not controls.equipped.shown and not controls.inventory_label.shown,'standalone hides filters without active service')
check(eq.inventory(solo) and not eq.only(solo) and controls.inventory.checked,'inventory service opens with backpack targets only')
eq.set_inventory(solo,false);eq.reset(solo)
check(eq.inventory(solo) and not eq.inventory({}),'inventory reentry resets independently of workshop')
solo.trio_active=true;solo:Update();check(controls.inventory.shown and controls.inventory_label.enabled,'standalone shows meaningful filters')
solo.trio_tx={};solo:Update();check(not controls.inventory.enabled,'standalone disables filters while pending')
-- Item descriptions: one tick on every page, kept in the save.
local state={};alife_storage_manager={get_state=function() return state end}
local shown={}
local function info_box() return {Update=function(_,obj,sec) shown[#shown+1]=obj or sec or 'hidden' end} end
local function quiet_host(standalone)
 local q={trio_standalone=standalone,callbacks={},dialog={},Update=function() end,item_info=info_box()}
 function q:Register() end;function q:AddCallback(key,_,fn) self.callbacks[key]=fn end
 eq.attach(q,q.dialog);return q
end
local q=quiet_host(false);eq.update(q)
check(controls.quiet.shown and controls.quiet_label.shown and not controls.quiet.checked,'description tick is off by default and shown at the bench')
q.item_info:Update('gun');check(shown[#shown]=='gun','descriptions appear while the tick is off')
q.trio_tx={};q.callbacks.trio_quiet_label()
check(state.trio_no_item_info==true and controls.quiet.checked and shown[#shown]=='hidden','ticking hides the open description, even mid-operation')
q.item_info:Update('gun');q.item_info:Update(nil,'part');check(shown[#shown]=='hidden' and shown[#shown-1]=='hidden','no description for items or parts')
local other=quiet_host(true);other.trio_active=true;other:Update()
check(controls.quiet.shown and controls.quiet.checked,'the choice carries to the inventory service window')
controls.quiet.checked=false;other.callbacks.trio_quiet();other.item_info:Update('gun')
check(state.trio_no_item_info==false and shown[#shown]=='gun','unticking brings descriptions back')
print('PASS '..checks..' target-filter groups')
