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
 trio_bench_disassembly={create=function(_,on_break,on_strip,on_back)
  local v={panel=widget(),on_break=on_break,on_strip=on_strip,on_back=on_back,updates=0}
  function v:open(rows,context,stock) self.rows=rows;self.context=context;self.stock=stock;self.panel:Show(true) end
  function v:update() self.updates=self.updates+1 end
  function v:key() return false end
  function v:result(r) self.got=r;self.pending=false end
  function v:close() self.panel:Show(false) end
  function v:busy(value) self.pending=value end
  function v:error(text) self.message=text end
  return v
 end}
 h:InitCallBacks()
 return h,w,w._bench_ui.disassembly
end
pass('standalone nav opens with no recipe under the usable header and returns to same page',function()
 object(1,'rounds',1,0,nil,6);object(3,'swiss_knife',1)
 local h,w,v=owner();h.callbacks.trio_disassembly_nav()
 assert(w._bench_ui.disassembly_open and not w:IsShown() and #v.rows==1 and v.context==nil)
 assert(not h.dlg_state:IsShown() and h.info_ico:IsShown() and not h.cap_tab:IsShown())
 assert(h.btn_tab_state:IsShown() and h.btn_tab_state:IsEnabled() and h.btn_tab_craft:IsShown() and h.btn_tab_craft:IsEnabled())
 assert(h.trio_button:IsShown() and h.trio_button:IsEnabled())
 assert(h.trio_disassembly_nav:IsShown() and not h.trio_disassembly_nav:IsEnabled())
 h:Update();assert(not h.native_updates and v.updates==1)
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
 local c=v.context.components[1]
 assert(v.context.filter=='powder' and v.context.sec=='rag' and c.sec=='powder' and c.need==2 and c.have==0 and #v.rows==1)
 -- No native selection fixture is needed for this preservation assertion.
 local old=hook.refresh;hook.refresh=noop;v.on_back();hook.refresh=old
 assert(w._bench_recipe==r and w._bench_pins==pins and w.CC.list.scroll_pos==13)
end)
pass('ammo ingredient counts use native recipe round units',function()
 object(1,'rounds',1,0,nil,6);object(3,'swiss_knife',1)
 local h,w,v=owner();w._bench_recipe={sec='rag',[1]={'rounds',2}}
 ui.open(w,1,true);local c=v.context.components[1]
 assert(v.context.filter=='rounds' and c.need==20 and c.have==6 and v.stock.rounds==6)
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
-- Messages of the game about the running action are kept for the page.
local sent={}
local function tip(_,text,_,sender) sent[#sent+1]=text..'|'..tostring(sender) end
local function say(_,_,text) news_manager.send_tip(db.actor,text,nil,'leatherman_tool',6000) end
local function scenario(name,f)
 pass(name,function()
  local news,action,make=actor_menu.set_item_news,item_parts.func_disassembly,create_ammo
  news_manager.send_tip=tip;actor_menu.set_item_news=say;sent={}
  f()
  actor_menu.set_item_news,item_parts.func_disassembly,create_ammo=news,action,make
 end)
end
local function ammo_page()
 object(1,'rounds',1,0,nil,6);object(3,'swiss_knife',1)
 local h,w,v=owner();h.callbacks.trio_disassembly_nav();return h,w,v
end
scenario('own result message is caught, the page finishes 250 ms later and other tips pass',function()
 create_ammo=function(sec,_,_,_,_,n) object(200+(sec=='powder' and 1 or 2),sec,1,0,nil,n) end
 local is=IsItem
 IsItem=function(k,s,o) if k=='ammo' and (s=='powder' or s=='bullet') then return 100 end return is(k,s,o) end
 local h,w,v=ammo_page();object(5,'powder',1,0,nil,2);v.on_break(v.rows[1])
 assert(news_manager.send_tip~=tip and #sent==0 and v.pending)
 news_manager.send_tip(db.actor,'other',nil,'duty');assert(sent[1]=='other|duty')
 set_clock(100);h:Update();assert(v.pending and not v.got)
 set_clock(260);h:Update();assert(not v.pending and news_manager.send_tip==tip and not v.got.message)
 local got={};for _,r in ipairs(v.got.rows) do got[r.sec]=r.n end
 IsItem=is
 assert(v.got.target_sec=='rounds' and got.powder==6 and got.bullet==6,'new rounds are compared as totals')
end)
scenario('refused native gate shows its text, silence falls back after the old wait',function()
 local h,w,v=ammo_page()
 item_parts.func_disassembly=function() actor_menu.set_item_news('success','detail','st_awr_ctrl','hold the key') end
 v.on_break(v.rows[1]);set_clock(260);h:Update()
 assert(v.got.message=='st_awr_ctrl' and #v.got.rows==0 and world()[1] and #sent==0)
 item_parts.func_disassembly=noop
 v.on_break(v.rows[1]);set_clock(3000);h:Update();assert(v.pending)
 set_clock(3700);h:Update();assert(v.got.message=='st_trio_craft_breakdown_unfinished' and news_manager.send_tip==tip)
end)
scenario('tips are restored after a Lua error, after Close and after the deadline',function()
 local h,w,v=ammo_page()
 item_parts.func_disassembly=function() error('native broke') end
 v.on_break(v.rows[1]);assert(news_manager.send_tip==tip and not w._bench_recheck and v.message:find('error',1,true))
 item_parts.func_disassembly=noop
 v.on_break(v.rows[1]);assert(news_manager.send_tip~=tip)
 h:Close();assert(news_manager.send_tip==tip and not w._bench_recheck)
 h.callbacks.trio_disassembly_nav();v.on_break(v.rows[1]);set_clock(9000)
 news_manager.send_tip(db.actor,'late',nil,'swiss_knife')
 assert(sent[#sent]=='late|swiss_knife' and news_manager.send_tip==tip)
 h:Close()
end)
scenario('strip takes each chosen part once, never the barrel, and leaves the weapon in its box',function()
 local save,calls,moved=trio_disassembly_model.details,{},0
 trio_disassembly_model.details=function() return {{sec='prt_bolt',removable=true},{sec='prt_tube',removable=true},{sec='prt_barrel',removable=false}} end
 zzzz_arti_jamming_repairs={act_fieldstrip=function(id,part)
  assert(id==5 and part);calls[#calls+1]=part;object(300+#calls,part,.5)
  news_manager.send_tip(db.actor,'stripped',nil,'swiss_knife')
 end}
 local degradable=utils_item.is_degradable
 utils_item.is_degradable=function(o,s) return s:find('^prt_')~=nil or degradable(o,s) end
 object(5,'rifle',.7,90);world()[90].transfer_item=function() moved=moved+1 end
 local h,w,v=owner();h.callbacks.trio_disassembly_nav()
 local row={item=trio_bench_craft_logic.scan(90).items[5]}
 for _,parts in ipairs({{},{'prt_barrel'},{'prt_bolt','prt_unknown'}}) do v.on_strip(row,parts);assert(#calls==0) end
 -- A recipe behind the page stays short of material: its notice is not ours.
 w._bench_recipe={sec='rag',[1]={'powder',2}};w.recipes={{w._bench_recipe}};w.last_type,w.selected_index=1,1
 w.toolkits_workshop={};w.CC.list={scroll_pos=0,Scroll_SetPos=noop};v.message=nil
 v.on_strip(row,{'prt_bolt','prt_tube'})
 assert(table.concat(calls,',')=='prt_bolt,prt_tube' and moved==0 and world()[5].owner==90 and #sent==0)
 set_clock(260);h:Update()
 assert(#v.got.rows==2 and v.got.rows[1].cond==.5 and not v.got.message and news_manager.send_tip==tip)
 assert(w._bench_reason=='missing' and not v.message)
 trio_disassembly_model.details,zzzz_arti_jamming_repairs,utils_item.is_degradable=save,nil,degradable
end)
scenario('a tab or the service button leaves the page first, but not while it works',function()
 local h,w,v=ammo_page()
 item_parts.func_disassembly=noop;v.on_break(v.rows[1])
 h:OnButton_state();zzzzzzzz_trio_service.open(h)
 assert(w._bench_ui.disassembly_open and not h.native_tab and not h.service_opened)
 set_clock(3700);h:Update()
 h:OnButton_craft();assert(not w._bench_ui.disassembly_open and h.native_tab=='craft' and h.trio_disassembly_nav:IsEnabled())
 h.callbacks.trio_disassembly_nav();zzzzzzzz_trio_service.open(h)
 assert(not w._bench_ui.disassembly_open and h.service_opened and h.dlg_state:IsShown())
end)
print('15 disassembly flow groups PASS; native ammo_maker/DIT used, no game/network claim.')
