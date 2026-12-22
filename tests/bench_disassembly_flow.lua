-- Invoked by bench_craft.lua with the same native GAMMA/DIT runtime.
local function widget()
 local o={enabled=true,shown=true,text=''}
 for _,k in ipairs({'SetWndPos','SetWndSize','SetWndRect','ShowSelectedItem','RemoveAll','AddExistingItem','SetTextColor','SetTextComplexMode','SetEllipsis','AttachChild'}) do o[k]=noop end
 function o:Show(v) self.shown=v;self.enabled=v end;function o:IsShown() return self.shown end
 function o:Enable(v) self.enabled=v end;function o:IsEnabled() return self.enabled end
 function o:SetText(v) self.text=v end;function o:TextControl() return self end
 function o:GetWndPos() return {x=0,y=0} end
 function o:GetWidth() return 100 end;function o:GetHeight() return 78 end
 return o
end
local xml={ParseFile=noop,InitWindow=noop}
for _,k in ipairs({'InitTextWnd','Init3tButton','InitStatic','InitListBox','InitScrollView'}) do xml[k]=widget end
CScriptXmlInit=function() return xml end
CUIScriptWnd=setmetatable({Update=noop,OnKeyboard=noop},{__call=widget})
function vector2() return {set=function() return {} end} end
Frect=vector2;GetARGB=function() return 1 end
ui_events={BUTTON_CLICKED=1,LIST_ITEM_CLICKED=2,WINDOW_KEY_PRESSED=3,WINDOW_KEY_RELEASED=4}
DIK_keys={DIK_ESCAPE=1,MOUSE_1=100,MOUSE_2=101}
ui_workshop.list_element=function() local w=widget();w.text=widget();return w end
ui_item={get_sec_name=function(s) return s end}
CreateTimeEvent=function(_,_,_,f,...) return f(...) end
item_parts.menu_disassembly=noop -- fixture has ammo targets and native-tool-only other items
local ui=env(work..'trio_bench_craft_ui.script')
trio_bench_craft_ui=ui;zzzzzzzzzz_trio_bench_craft=hook
local eq=env(work..'trio_nearby_equipped.script');trio_nearby_equipped=eq
local function owner()
 local h=widget();h.dialog=widget();h.cap_tab=widget();h.info_ico=widget();h.trio_button=widget();h.stashId=90
 h.Register=noop;h.callbacks={};function h:AddCallback(k,_,f) self.callbacks[k]=f end
 h.dlg_state=widget();h.dlg_repair=widget();h.dlg_upgrade=widget()
 h.dlg_repair:Show(false);h.dlg_upgrade:Show(false)
 for _,k in ipairs({'btn_tab_state','btn_tab_repair','btn_tab_upgrade','btn_tab_craft'}) do h[k]=widget() end
 h.item_info={Update=noop,Show=function(_,v) assert(not v) end};h.upgr_info=h.item_info
 setmetatable(h,{__index=ui_workshop.UIWorkshop})
 local w=widget();w.owner=h;w.btn_craft=widget();w.itm_b={widget(),widget(),widget(),widget()};w.CC={};w.list_menu=widget()
 w.Register=noop;w.AddCallback=function(_,k,_,f) h.callbacks[k]=f end
 w._bench_pins={};setmetatable(w,{__index=ui_workshop.UIWorkshopCraft});h.dlg_craft=w;w:Show(false)
 ui.init(w)
 trio_bench_disassembly={create=function(_,on_break,on_back)
  local v={panel=widget(),breakdown=widget(),on_break=on_break,on_back=on_back}
  function v:open(rows,context) self.rows=rows;self.context=context;self.pending=false;self.panel:Show(true) end
  function v:update_search() end
  function v:close() self.panel:Show(false) end
  function v:busy(value) self.pending=value end
  function v:error(text) self.message=text end
  return v
 end}
 h:InitCallBacks()
 return h,w,w._bench_ui.disassembly
end
pass('standalone nav opens with no recipe, hides pages/info and returns to same page',function()
 object(1,'rounds',1,0,nil,6);object(3,'swiss_knife',1)
 local h,w,v=owner();h.callbacks.trio_disassembly_nav()
 assert(w._bench_ui.disassembly_open and not w:IsShown() and #v.rows==1 and v.context==nil)
 assert(not h.dlg_state:IsShown() and not h.info_ico:IsShown() and not h.cap_tab:IsShown())
 assert(not h.btn_tab_state:IsShown() and not h.btn_tab_craft:IsShown())
 assert(not h.trio_button:IsShown() and not h.trio_disassembly_nav:IsShown())
 h:Update();assert(not h.native_updates)
 h:OnKeyboard(1,3);assert(not w._bench_ui.open and h.dlg_state:IsShown() and h.info_ico:IsShown())
 assert(h.btn_tab_state:IsShown() and h.btn_tab_craft:IsShown() and h.btn_tab_state:IsEnabled())
 assert(h.trio_button:IsShown() and h.trio_disassembly_nav:IsShown() and h.trio_disassembly_nav:IsEnabled())
 h:Update();assert(h.native_updates==1)
 ui.ingredient_menu(w,1) -- no recipe: leaves navigation alone
 assert(h.trio_disassembly_nav:IsShown())
end)
pass('inventory service refuses disassembly navigation',function()
 local h,w=owner();h.trio_standalone=true;ui.open_disassembly(w)
 assert(not w._bench_ui.disassembly_open)
end)
pass('service page is hidden and restored without reentering or resetting it',function()
 local h,w=owner();h.dlg_state:Show(false);h.trio_active=true;h.trio_panel=widget()
 h.trio_button:Enable(false)
 local refreshes=0;h.trio_panel.refresh=function(_,reset) assert(reset==false);refreshes=refreshes+1 end
 h.callbacks.trio_disassembly_nav();assert(not h.trio_panel:IsShown())
 ui.close(w);assert(h.trio_active and h.trio_panel:IsShown() and refreshes==1)
 assert(h.trio_button:IsShown() and not h.trio_button:IsEnabled() and h.trio_disassembly_nav:IsEnabled())
end)
pass('recipe context limits output material and back preserves recipe/pins/list position',function()
 object(1,'rounds',1,0,nil,6);object(3,'swiss_knife',1)
 local h,w,v=owner();w._bench_recipe={sec='rag',[1]={'powder',2}};local r=w._bench_recipe
 w._bench_pins={[1]={{id=77}}};local pins=w._bench_pins;w.CC.list={scroll_pos=13}
 w._bench_recipe=nil;ui.open_disassembly(w);assert(v.context==nil);ui.close(w)
 w._bench_recipe=r;ui.open(w,1,true)
 assert(v.context.material=='powder' and v.context.recipe=='rag' and v.context.missing==2 and #v.rows==1)
 -- No native selection fixture is needed for this preservation assertion.
 local old=hook.refresh;hook.refresh=noop;v.on_back();hook.refresh=old
 assert(w._bench_recipe==r and w._bench_pins==pins and w.CC.list.scroll_pos==13)
end)
pass('ammo ingredient deficit uses native recipe round units',function()
 object(1,'rounds',1,0,nil,6);object(3,'swiss_knife',1)
 local h,w,v=owner();w._bench_recipe={sec='rag',[1]={'rounds',2}}
 ui.open(w,1,true);assert(v.context.missing==14 and v.context.material=='rounds')
 local old=hook.refresh;hook.refresh=noop;v.on_back();hook.refresh=old
end)
pass('shared target filter keeps stash tools while excluding stash targets',function()
 object(1,'rounds',1,90,nil,6);object(2,'rounds',1,0,nil,4);object(3,'swiss_knife',1,90)
 local h,w,v=owner();h.callbacks.trio_disassembly_nav();assert(#v.rows==2)
 eq.set_inventory(h,true);assert(#v.rows==1 and v.rows[1].item.id==2 and v.rows[1].tool.id==3)
end)
pass('back refreshes only restored Repair or Upgrade after shared-filter change',function()
 for _,kind in ipairs({'dlg_repair','dlg_upgrade'}) do
  local h,w,v=owner();h.dlg_state:Show(false);h[kind]:Show(true)
  local resets=0;h[kind].Reset=function() resets=resets+1 end
  ui.open_disassembly(w);eq.set_inventory(h,true);v.on_back()
  assert(h[kind]:IsShown() and resets==1 and not h.dlg_state:IsShown())
  ui.open_disassembly(w);v.on_back();assert(resets==1)
 end
end)
pass('hidden craft page completes explicit alternate-tool TAKE once, refreshes screen and blocks double click/Esc',function()
 object(1,'rounds',1,90,nil,6);object(2,'rounds',1,0,nil,4);object(3,'swiss_knife',1);object(4,'swiss_knife',.9)
 world()[90].transfer_item=function(_,o) o.owner=0;o.server_owner=90;item_weapon.ammo_aggregation(o) end
 local h,w,v=owner();h.callbacks.trio_disassembly_nav();local row=v.rows[1];row.tool=row.tools[2]
 assert(row.tool.id==4);v.on_break(row);assert(w._bench_tx and v.pending)
 v.on_break(row);h:OnKeyboard(1,3);assert(w._bench_ui.disassembly_open and world()[1])
 world()[1].server_owner=0;set_clock(100);h:Update()
 assert(not world()[1] and world()[2].rounds==4 and world()[3].c==1 and world()[4].c<.9 and #outputs()==2 and outputs()[1].n==6)
 v.on_break(row);assert(#outputs()==2)
 set_clock(3600);h:Update();assert(w._bench_ui.disassembly_open and #v.rows==1 and v.rows[1].item.id==2 and not v.pending)
 v.on_back();assert(h.dlg_state:IsShown())
end)
pass('lost selected tool fails closed with visible error and no replacement/debit',function()
 object(1,'rounds',1,0,nil,6);object(3,'swiss_knife',1);object(4,'swiss_knife',.9)
 local h,w,v=owner();h.callbacks.trio_disassembly_nav();local row=v.rows[1];world()[row.tool.id]=nil
 v.on_break(row);assert(world()[1] and #outputs()==0 and v.message:find('salvage_tool',1,true))
end)
pass('owner Close cancels pending hidden TAKE and cannot resume consumption',function()
 object(1,'rounds',1,90,nil,6);object(3,'swiss_knife',1)
 world()[90].transfer_item=noop
 local h,w,v=owner();h.callbacks.trio_disassembly_nav();v.on_break(v.rows[1]);assert(w._bench_tx)
 h:Close();assert(h.closed and not w._bench_tx and not w._bench_ui.disassembly_open)
 set_clock(100);h:Update();assert(world()[1] and #outputs()==0)
end)
print('10 disassembly flow groups PASS; native ammo_maker/DIT used, no game/network claim.')
