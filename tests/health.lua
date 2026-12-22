-- Focused read-only model and native application boundary tests. No game/network.
local now=10000
function time_global() return now end
local objects,events={},{}
local flags={alive=true,talking=false,wounded=false,vehicle=false,captured=false,anim=false,queue=false,mode=0,conflict=false}
local actor={health=.6,power=.7,satiety=.3,radiation=0,bleeding=.1}
function actor:id() return 1 end
function actor:alive() return flags.alive end
function actor:is_talking() return flags.talking end
function actor:get_attached_vehicle() return flags.vehicle end
function actor:has_info() return false end
function actor:iterate_inventory(fn) for _,o in pairs(objects) do fn(self,o) end end
function actor:cast_Actor() return self end
function actor:conditions() return self end
function actor:BoosterForEach(fn) fn(5,20,.001) end
local eaten,gates=0,0
function actor:eat(obj) eaten=eaten+1;obj.uses=obj.uses-1 end
db={actor=actor}
level={object_by_id=function(id) return objects[id] end,is_input_captured=function() return flags.captured end}
local defs={
 medkit={kind='i_medical',max_uses=2,boost_health_restore=.003,boost_radiation_restore=.00065,boost_time=33.4},
 water={kind='i_drink',eat_thirstiness=-2.89,boost_radiation_restore=.00042},
 chlor={kind='i_medical',boost_chemburn_protection=.009},
 bread={kind='i_food',eat_satiety=.109},
 raw={kind='i_mutant_raw',eat_health=-.2,eat_satiety=.2},
 antirad={kind='i_medical',boost_radiation_restore=.008,eat_health=-.02},
 bandage={kind='i_medical',boost_bleeding_restore=.004},
 custom={kind='custom_kind',boost_health_restore=.001},
 nonfood={kind='i_medical'},usb={kind='i_device'}
}
ini_sys={r_float_ex=function(_,sec,key) return defs[sec][key] end,r_string_ex=function(_,sec,key) return defs[sec][key] end}
function IsItem(kind,sec) return kind=='consumable' and sec~='nonfood' end
utils_item={get_item_remaining_uses=function(o) return o.uses end}
ui_item={get_obj_name=function(o) return o.sec end}
local function item(id,sec)
 local o={i=id,sec=sec,uses=2,cond=1,owner=actor}
 function o:id() return self.i end
 function o:section() return self.sec end
 function o:parent() return self.owner end
 function o:condition() return self.cond end
 objects[id]=o;return o
end
local med=item(10,'medkit');local water=item(11,'water');local chlor=item(12,'chlor');item(13,'bread');item(14,'raw');item(15,'antirad');item(16,'bandage');item(17,'custom');item(18,'nonfood')
zzz_player_injuries={health={head=11,torso=11,leftarm=1,rightarm=5,leftleg=5,rightleg=5},maxhp={head=11,torso=11,leftarm=5,rightarm=5,leftleg=5,rightleg=5},timedhp={head=0,torso=0,leftarm=0,rightarm=0,leftleg=0,rightleg=0},medkits={medkit={head=5,torso=5,leftarm=2,rightarm=2,leftleg=2,rightleg=2,timeregen=60000},lastregen=9000,timedhealth=60000},healhelp={chlor={leftarm=1,rightarm=1}}}
actor_status_thirst={get_water_deprivation=function() return .65 end};actor_status_sleep={get_sleep_deprivation=function() return .3 end};arszi_psy={get_psy_health=function() return .8 end}
local function load_module(name)
 local env=setmetatable({},{__index=_G});local f=assert(loadfile('gamedata/scripts/'..name..'.script'));setfenv(f,env);f();return env
end
trio_health_model=load_module('trio_health_model');local m=trio_health_model
local count=0
local function check(v,label) assert(v,label);count=count+1;print('PASS '..label) end
local snap=m.snapshot();local before=zzz_player_injuries.health.leftarm
local preview=m.preview(m.record(med),snap)
check(preview.parts.leftarm.base==1 and preview.parts.leftarm.temp==2,'temporary preview preserves base')
check(zzz_player_injuries.health.leftarm==before and zzz_player_injuries.timedhp.leftarm==0,'preview never mutates BHS')
check(m.benefit(m.record(med),snap),'medkit helpful at zero radiation through BHS/general HP')
check(m.benefit(m.record(water),snap),'water helpful for thirst at zero radiation')
check(m.benefit(m.record(objects[16]),snap),'bandage helpful for existing bleeding')
check(m.record(objects[17]).category=='medicine','native consumable custom kind remains available')
check(m.record(objects[18])==nil,'kind alone cannot include a nonconsumable');local usb=item(19,'usb');check(m.record(usb)==nil,'native II_FOOD USB without state effects is not medicine');objects[19]=nil
local _,reason=m.benefit(m.record(chlor),snap,'head');check(reason=='part_unaffected','body filter explains wrong part')
-- chlor itself also protects: in the explicit body filter, it still needs aid.
_,reason=m.benefit(m.record(chlor),snap,'leftarm');check(reason=='need_aid','body filter explains absent temporary aid')
check(m.benefit(m.record(chlor),snap),'protection available with full/untimed parts')
zzz_player_injuries.health.leftarm=3;zzz_player_injuries.timedhp.leftarm=2;snap=m.snapshot()
preview=m.preview(m.record(chlor),snap);check(preview.parts.leftarm.base==2 and preview.parts.leftarm.temp==1,'stabilizer preview fixes exactly one existing HP')
check(snap.decay_ms==59000 and snap.interval_ms==60000,'timer comes from live shared BHS clock')
check(#snap.boosters==1 and snap.boosters[1].seconds==20,'boosters are live engine entries')
defs.proph={kind='i_medical',boost_radiation_protection=.001}
for i=101,120 do item(i,'proph') end
local ranked=m.inventory('all',nil,snap)
local med_index
for i,r in ipairs(ranked) do if r.sec=='medkit' then med_index=i end end
check(ranked[1].sec=='bandage' and med_index and med_index<=7,'bleeding and injuries lead 28-item mixed list ahead of 20 protectors')
for i=101,120 do objects[i]=nil end
check(#m.inventory('drink',nil,snap)==1 and #m.inventory('food',nil,snap)==2,'water, food and harmful raw meat use native inventory')
check(m.record(objects[14]).effects.eat_health==-.2,'harm survives configuration read')
local r=m.record(med);med.owner=nil;check(not m.resolve(r),'ownership loss invalidates choice');med.owner=actor
med.uses=1;check(not m.resolve(r),'charge loss invalidates choice');med.uses=2
med.cond=.5;check(not m.resolve(r),'condition change invalidates choice');med.cond=1
actor_menu={get_last_mode=function() return flags.mode end}
lam2={is_running=function() return flags.anim end,has_queued_actions=function() return flags.queue end}
function XrrPlayers() return {IsLocalWounded=function() return flags.wounded end} end
_GUIs={}
function Register_UI(n,path,instance) _GUIs[n]={path=path,instance=instance} end
function Unregister_UI(n) _GUIs[n]=nil end
local win
trio_health_ui={TrioHealthWindow=function()
 win={shown=false};function win:ShowDialog(v) self.shown=v;flags.captured=v end
 function win:HideDialog() self.shown=false;flags.captured=false end
 function win:Show(v) self.shown=v end
 function win:RefreshDetails() end
 return win
end}
DIK_keys={DIK_F8=66,DIK_O=24,DIK_Z=44,DIK_END=207,DIK_ESCAPE=1}
local binding=66
ui_mcm={get=function(path) if path=='trio_pose/health_key' then return binding end end,get_conflict=function() return flags.conflict end}
function dik_to_bind(k) return k==1000 and 'unbound' or k==66 and 'unbound' or 'native' end
function RegisterScriptCallback(k,f) events[k]=f end
function CInventory__eat(o) gates=gates+1;return true end
trio_health=load_module('trio_health');local h=trio_health;h.on_game_start()
check(h.open() and h.select_item(10),'open and select actor item')
check(h.apply_selected() and gates==1 and eaten==1 and not win.shown and not _GUIs.TrioHealth,'one native gate then eat after releasing owned UI')
check(not h.apply_selected() and gates==1 and eaten==1,'duplicate apply is rejected')
check(not h.open(),'immediate reopen locked against duplicate input');now=now+600
check(h.open() and h.select_item(10),'later reopen refreshes selection')
-- Replace the current global gate after module load: no cached or double path.
function CInventory__eat(o) gates=gates+1;check(not h.apply_selected(),'reentrant apply cannot duplicate');flags.anim=true;return false end
check(h.apply_selected() and gates==2 and eaten==1,'FDDA false gate is never followed by eat or retry')
now=now+1000;check(not h.open(),'active native animation blocks reopening');flags.anim=false;flags.queue=true;check(not h.open(),'queued native animation blocks reopening');flags.queue=false
now=now+1000;check(h.open() and h.select_item(10),'reopen once native action complete');h.close();check(not h.apply_selected(),'cancel invalidates selection')
check(h.open() and h.select_item(10),'select before stale inventory');med.uses=0;check(not h.apply_selected() and gates==2,'stale charge blocks native gate');h.close();med.uses=1
for _,key in ipairs({'talking','wounded','vehicle','mode','captured'}) do
 flags[key]=key=='mode' and 1 or true;check(not h.open(),'blocks '..key);flags[key]=key=='mode' and 0 or false
end
_GUIs.Other=true;check(not h.open(),'foreign GUI blocks');_GUIs.Other=nil
check(h.key()==66 and not h.key_conflict(66),'F8 uses actual unbound sentinel')
flags.conflict=true;check(h.key_conflict(66),'MCM conflict is authoritative');flags.conflict=false
check(h.key_conflict(24) and h.key_conflict(44) and h.key_conflict(207),'O Z End not intercepted')
binding=-1;check(h.key()==-1 and h.key_conflict(h.key()),'MCM unbind retained');binding=66
check(h.open() and h.select_item(10),'open before lifecycle close');events.actor_on_net_destroy();check(not h.debug_snapshot().open and not h.selected(),'destroy clears GUI and stale token')
-- Syntax-load native class module without constructing engine controls.
function class(name) return function(base) _G[name]={};setmetatable(_G[name],{__index=base}) end end
CUIScriptWnd={};check(loadfile('gamedata/scripts/trio_health_ui.script')~=nil,'native UI syntax loads')

-- Native dialog contract: instantiate the real controller hierarchy against minimal engine controls.
-- Deliberately disjoint native types. A button/static has NO SetText method.
local function window(kind)
 local c={native_kind=kind,shown=true,enabled=true,over=false,width=295,height=44,pos={x=0,y=0}}
 function c:SetWndPos(v) self.pos=v end
 function c:GetWndPos() return self.pos end
 function c:SetWndSize(v) self.size=v;self.width=v.x;self.height=v.y end
 function c:GetWidth() return self.width end
 function c:GetHeight() return self.height end
 function c:SetAutoDelete(v) self.auto=v end
 function c:Enable(v) self.enabled=v end
 function c:Show(v) self.shown=v end
 function c:IsShown() return self.shown end
 function c:IsCursorOverWindow() return self.over end
 return c
end
local text_calls,button_calls=0,0
local function text_window()
 local c=window('CUITextWnd');c.text=''
 function c:SetText(...)
  assert(select('#',...)==1,'CUITextWnd:SetText expects one argument')
  local v=(...);assert(type(v)=='string');self.text=v;text_calls=text_calls+1
 end
 function c:AdjustHeightToText() self.adjusted=true end
 return c
end
local function static(kind)
 local c=window(kind or 'CUIStatic')
 local lines={text=''}
 function lines:SetText(...)
  assert(select('#',...)==1,'CUILines:SetText expects one argument')
  local v=(...);assert(type(v)=='string');self.text=v;button_calls=button_calls+1
 end
 function c:TextControl() return lines end
 function c:InitTexture(v) self.texture=v end
 function c:SetTextureRect(v) self.texture_rect=v end
 function c:SetStretchTexture(v) self.stretch=v end
 function c:GetHeading() return 0 end
 return c
end
local function progress()
 local c=window('CUIProgressBar')
 function c:SetProgressPos(v) assert(type(v)=='number');self.progress=v end
 return c
end
local function scroll()
 local c=window('CUIScrollView')
 function c:AddWindow(v,auto) assert(v.native_kind=='CUITextWnd');assert(auto==true);self.child=v end
 return c
end
function vector2() return {set=function(_,x,y) return {x=x,y=y} end} end
function Frect() return {set=function(_,...) return {...} end} end
function device() return {width=1280,height=800} end
get_item_axis=nil
utils_xml={get_icons_texture=function() return 'ui\\ui_icon_equipment' end,get_item_axis=function() return 0,0,50,50 end}
utils_ui={stats_table={booster={}},UIHint=function() return {Update=function(self,v) self.value=v end} end}
ui_item.get_obj_desc=function(o) return 'native description '..o.sec end
game={translate_string=function(k) return k end}
ui_events={BUTTON_CLICKED=1,WINDOW_KEY_PRESSED=2}
CScriptXmlInit=function() return {
 ParseFile=function(_,p) assert(p=='trio_health.xml') end,
 InitStatic=function() return static() end,
 Init3tButton=function() return static('CUI3tButton') end,
 InitTextWnd=function() return text_window() end,
 InitProgressBar=function() return progress() end,
 InitScrollView=function() return scroll() end,
} end
CUIScriptWnd={}
function CUIScriptWnd:SetAutoDelete() end
function CUIScriptWnd:SetWndRect(r) self.rect=r end
function CUIScriptWnd:Register(c,n) self.registered=self.registered or {};self.registered[n]=c end
function CUIScriptWnd:AddCallback(n,e,fn) self.callbacks=self.callbacks or {};self.callbacks[n]=fn end
function CUIScriptWnd:ShowDialog(v) self.shown=v;flags.captured=v end
function CUIScriptWnd:HideDialog() self.shown=false;flags.captured=false end
function CUIScriptWnd:Show(v) self.shown=v end
function CUIScriptWnd:IsShown() return self.shown end
function CUIScriptWnd:Update() end
function CUIScriptWnd:OnKeyboard() return false end
function super() end
function class(name)
 return function(base)
  local cls={};cls.__index=cls
  setmetatable(cls,{__index=base,__call=function(t) local o=setmetatable({},t);o:__init();return o end})
  _G[name]=cls
 end
end
trio_health_ui=load_module('trio_health_ui')
check(h.open(),'real native dialog constructs')
local w=_G.TrioHealthWindow -- class exists, instance is reached by the constructor wrapper below
h.close()
local constructor=trio_health_ui.TrioHealthWindow
trio_health_ui.TrioHealthWindow=function() win=constructor();return win end
check(h.open(),'native dialog reopens with fresh controls')
check(win.filters.all.SetText==nil and win.filters.all:TextControl().text:find('> ',1,true)==1,'CUI3tButton text uses CUILines, never direct SetText');check(win.title.TextControl==nil and text_calls>0 and button_calls>0,'CUITextWnd keeps its distinct one-argument SetText API');
check(win.pages.text=='1 / 2','all actor consumables are paginated without dropping excess rows')
check(win.parts.leftarm_bars.base.progress==20 and win.parts.leftarm_bars.temp.progress==60,'native bars show real base and total layers')
win.callbacks.health_filter_drink()
check(#win.rows==1 and win.rows[1].sec=='water','drinks filter exposes water')
win.callbacks.health_item_1()
check(h.selected().sec=='water' and win.detail_text.text:find('native description water',1,true),'actual item selection shows stock description')
check(win.apply.enabled,'water apply remains available with thirst and zero rads')
win.callbacks.health_filter_food()
check(not h.selected() and not win.apply.enabled,'filter change clears hidden selection');check(#win.rows==2,'food filter includes normal food and raw mutant meat')
win.callbacks.health_part_head()
check(win.part=='head' and win.category=='medicine','part selection changes contextual filter');check(win.parts.head:TextControl().text:find('\\n',1,true)~=nil,'multiline part label reaches CUILines as X-Ray escaped newline')
local old_eaten=eaten
win:OnKeyboard(DIK_keys.DIK_ESCAPE,ui_events.WINDOW_KEY_PRESSED)
check(not h.debug_snapshot().open and eaten==old_eaten,'Esc releases dialog without consuming')
events.on_key_press(66)
check(not h.debug_snapshot().open,'same-frame global key cannot reopen after dialog closes')
now=now+300;events.on_key_press(66)
check(h.debug_snapshot().open,'later configured key opens dialog')
check(rawequal(h.GUI,win) and _GUIs.TrioHealth.path=='trio_health' and _GUIs.TrioHealth.instance=='GUI','native registry resolves the sole live GUI instance')
-- MT-TEST dispatches the same press to the newly opened dialog before its first Update.
local function delivered_twice(k)
 local opened=h.GUI
 check(opened:OnKeyboard(k,ui_events.WINDOW_KEY_PRESSED),'opening press is consumed by the dialog')
 check(rawequal(opened,h.GUI) and opened:IsShown() and flags.captured and _GUIs.TrioHealth,
  'forwarded opening press keeps the same dialog and capture')
 opened:Update()
 check(rawequal(opened,h.GUI) and opened:IsShown(),'dialog survives its first rendered update')
end
delivered_twice(66)
now=now+145;events.on_key_press(66);delivered_twice(66)
now=now+155
win:OnKeyboard(66,ui_events.WINDOW_KEY_PRESSED)
events.on_key_press(66)
check(not h.GUI and not flags.captured and not _GUIs.TrioHealth,'dialog-first second press closes once without reopening')
now=now+300;events.on_key_press(66);delivered_twice(66)
now=now+300
local closing=win
events.on_key_press(66);closing:OnKeyboard(66,ui_events.WINDOW_KEY_PRESSED)
check(not h.GUI and not flags.captured,'global-first second press closes once')
local prior_bind=dik_to_bind
binding=65
dik_to_bind=function(k) if k==65 then return 'unbound' end return prior_bind(k) end
now=now+300;events.on_key_press(66)
check(not h.GUI,'F8 does not open after reassignment')
events.on_key_press(binding);delivered_twice(binding)
win:OnKeyboard(DIK_keys.DIK_ESCAPE,ui_events.WINDOW_KEY_PRESSED)
check(not h.GUI and not flags.captured and eaten==old_eaten,'Esc closes immediately even in the opening frame without use')
binding=66;dik_to_bind=prior_bind
now=now+300;events.on_key_press(66)
local old=win
old:Close()
local closed_epoch=h.debug_snapshot().epoch
old:Close()
check(h.debug_snapshot().epoch==closed_epoch,'repeated native Close is inert')
now=now+300;check(h.open(),'new dialog opens after native Close')
local current=win
check(h.select_item(10,current),'new dialog owns a fresh valid item selection')
_G.TrioHealthWindow.__eq=function() error('native overloaded equality must not be used for instance identity') end
old:Close()
check(rawequal(h.GUI,current) and h.debug_snapshot().open,'stale Close cannot close a new dialog and uses raw identity')
local prior_eaten=eaten
old.callbacks.health_apply()
check(rawequal(h.GUI,current) and eaten==prior_eaten and h.selected().id==10,'stale apply callback cannot use or clear a new dialog selection')
current:Close()
_G.TrioHealthWindow.__eq=nil
-- Native display contract: actual positive/negative fixtures from active utils_ui / ish overrides.
now=now+1000;check(h.open(),'open for radiation display regression')
local display=win
local translate_before=game.translate_string
local labels={ui_inv_radiation='Radiation',ui_inv_outfit_radiation_protection='Radiation protection',
 trio_health_effect_boost_radiation_restore='Radiation removal',trio_health_effect_boost_radiation_protection='Radiation protection',st_msv_sec='mSv/s',st_msv='mSv',st_perc='%'}
game.translate_string=function(k) return labels[k] or translate_before(k) end
local native_calls=0
-- These are native-formatted expected outputs, independently checked against the real function outside Git.
utils_ui.get_stats_string_value=function(obj,sec,meta,stat,to_text)
 assert(obj:id()==h.selected().id and sec==obj:section() and to_text==true)
 native_calls=native_calls+1
 return meta.native_output
end
for _,fixture in ipairs({{magnitude=30000,water='-13 mSv/s',medkit='-20 mSv/s',reverse='+12 mSv/s',protection='+22 mSv',pm=12000,pu='st_msv'},
 {magnitude=23204,water='-10 mSv/s',medkit='-16 mSv/s',reverse='+9 mSv/s',protection='+26 %',pm=14285.7,pu='st_perc'}}) do
 local meta={name='ui_inv_radiation',unit='st_msv_sec',magnitude=fixture.magnitude,sign=true,sign_inverse_txt=true,native_output=fixture.water}
 utils_ui.stats_table.booster={boost_radiation_restore=meta}
 h.select_item(11,display)
 check(display.detail_text.text:find('Radiation: '..fixture.water,1,true)~=nil,'water uses native removal direction/magnitude '..fixture.magnitude)
 meta.native_output=fixture.medkit;h.select_item(10,display)
 check(display.detail_text.text:find('Radiation: '..fixture.medkit,1,true)~=nil,'medkit uses native removal direction/magnitude '..fixture.magnitude)
 -- The inverse field may also be negative: native generic Radiation text then becomes positive.
 local selected=h.selected();selected.effects.boost_radiation_restore=-.00042;meta.native_output=fixture.reverse;display:RefreshDetails()
 check(display.detail_text.text:find('Radiation: '..fixture.reverse,1,true)~=nil,'negative removal preserves native reverse sign '..fixture.magnitude)
 local protection={name='ui_inv_outfit_radiation_protection',unit=fixture.pu,magnitude=fixture.pm,sign=true,native_output=fixture.protection}
 utils_ui.stats_table.booster={boost_chemburn_protection=nil,boost_radiation_protection=protection}
 h.select_item(12,display);h.selected().effects={boost_radiation_protection=.0018};display:RefreshDetails()
 check(display.detail_text.text:find('Radiation protection: '..fixture.protection,1,true)~=nil,'protection remains separate and positive '..fixture.pm)
end
utils_ui.stats_table.booster={};h.select_item(11,display)
check(display.detail_text.text:find('Radiation removal: 0.00042',1,true)~=nil and not display.detail_text.text:find('Radiation: ',1,true),'missing metadata uses explicit removal meaning and raw coefficient')
utils_ui.stats_table.booster={boost_radiation_restore={name='ui_inv_radiation',magnitude=30000,sign_inverse_txt=true}}
display:RefreshDetails()
check(display.detail_text.text:find('Radiation removal: 0.00042',1,true)~=nil,'nil native value retains explicit removal effect')
utils_ui.stats_table.booster.boost_radiation_restore.native_output='';display:RefreshDetails()
check(display.detail_text.text:find('Radiation removal: 0.00042',1,true)~=nil,'empty native value retains explicit removal effect')
check(native_calls>=10,'available native formatter receives actual item and metadata')
display:Close();game.translate_string=translate_before
-- Existing single-use tests above exercise the controller after the GUI reference change.
print('health: '..count..' checks passed')
