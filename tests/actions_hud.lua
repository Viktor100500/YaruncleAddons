-- Run from the mod root: luajit tests/actions_hud.lua
-- Optional argv[1] overrides gamedata/scripts/trio_actions_hud.script.
local m={}; setmetatable(m,{__index=_G})
local total=0
local function check(name,v) assert(v,name); total=total+1 end
local function vec() return {set=function(self,x,y) self.x=x;self.y=y;return self end} end
m.vector2=vec;m.Frect=vec
local wh={width=1920,height=1080}
m.device=function() return wh end
m.SetCursorPosition=function() error('OS cursor warp is forbidden') end
m.GetCursorPosition=function() error('OS cursor read is forbidden') end
local captured=false
m.level={is_input_captured=function() return captured end}
m.game={translate_string=function(s) return s end}
local alive,sitting,worldhud=true,true,true
m.db={actor={alive=function() return alive end,is_talking=function() return false end}}
m.main_hud_shown=function() return worldhud end
m._GUIs={};m.DIK_keys={MOUSE_1=100,DIK_C=46,DIK_O=24,DIK_Z=44}
m.key_bindings={kWPN_FIRE=16}
local played,running={},nil
local ids={'vodka','sausage','bread','energy','guitar','smoke','pda'}
m.trio_pose={ground_idle=function() return sitting end,actions_ready=function() return sitting and #ids>0 end,action_ids=function() return ids end,
current_action_id=function()return running end,
play_action=function(id) played[#played+1]=id;running=id;sitting=false;return true end}
local function wnd()
 local w={}; for _,k in ipairs{'SetWndRect','SetWndSize','SetTextureRect','SetStretchTexture','InitTexture','SetText'} do w[k]=function() end end
 w.SetWndSize=function(self,p) self.w,self.h=p.x,p.y end
 w.SetText=function(self,text) self.text=text end
 w.InitTexture=function(self,texture) self.texture=texture end
 w.Show=function(self,shown) self.visible=shown end
 w.SetWndPos=function(self,p) self.x,self.y=p.x,p.y end
 return w
end
m.CUIWindow=wnd
m.CScriptXmlInit=function() return {ParseFile=function() end,InitStatic=function() return wnd() end,InitTextWnd=function() return wnd() end} end
m.ini_sys={section_exist=function() return true end}
m.utils_xml={get_icons_texture=function() return 'ui\\test' end,get_item_axis=function() return 0,0,50,50 end}
m.SYS_GetParam=function() return 1 end
local draws=0
m.get_hud=function() return {AddDialogToRender=function() draws=draws+1 end,RemoveDialogToRender=function() draws=draws-1 end} end
m.RegisterScriptCallback=function() end
local f=assert(loadfile((arg and arg[1]) or 'gamedata/scripts/trio_actions_hud.script'));setfenv(f,m);f()
local function event(fn,key,disabled)
 local flags={ret_value=true};m[fn](key,0,disabled or false,flags);return flags.ret_value
end
m.update();check('automatic passive HUD',draws==1 and m.HUD and not m.selecting())
for _,key in ipairs{46,24,44,1,101,207} do
 check('unrelated press '..key,event('on_before_key_press',key))
 check('unrelated hold '..key,event('on_before_key_hold',key))
 check('unrelated release '..key,event('on_before_key_release',key))
end
check('LMB start swallowed',not event('on_before_key_press',100) and m.selecting())
check('no accidental selection on start',m.hovered()==nil)
local flags={};m.on_before_mouse_move(30,10,false,flags)
local cx,cy=m.cursor_position()
check('move swallowed with logical scaling',flags.ret_value==true and cx==528 and math.abs(cy-(m.HUD.geometry.y+12+10*768/1080))<0.01)
check('logical cursor is visibly drawn',m.HUD.cursor.visible and m.HUD.cursor.x==cx and m.HUD.cursor.y==cy)
check('LMB hold swallowed',not event('on_before_key_hold',100))
local b=m.HUD.buttons[2]
local function point(x,y)
 local cx,cy=m.cursor_position();local flags={}
 m.on_before_mouse_move((x-cx)*wh.width/1024,(y-cy)*wh.height/768,false,flags)
end
point(b.x+b.w/2,b.y+b.h/2)
check('relative delta drives hover',m.hovered()=='sausage')
check('release swallowed',not event('on_before_key_release',100))
check('one action and one persistent panel',#played==1 and played[1]=='sausage' and m.HUD and draws==1)
check('repeat release has no action',event('on_before_key_release',100) and #played==1)
running=nil;sitting=true;m.update();event('on_before_key_press',100);m._GUIs.C=true;m.on_gui_show()
check('other GUI immediately cancels',not m.HUD and not m.selecting())
flags={};m.on_before_mouse_move(20,10,false,flags);check('menu receives mouse',not flags.ret_value)
check('cancelled held LMB release swallowed',not event('on_before_key_release',100))
m._GUIs={};m.update();check('HUD returns after C without voice stop',m.HUD~=nil)
event('on_before_key_press',100);point(0,0);event('on_before_key_release',100)
check('release outside cancels',#played==1)
event('on_before_key_press',100);sitting=false;m.update()
check('pose loss hides and stops capture',not m.HUD and not m.selecting())
check('pose-loss hold and release still swallowed',not event('on_before_key_hold',100) and not event('on_before_key_release',100))
check('standing world click preserved',event('on_before_key_press',100))
sitting=true;worldhud=false;m.update();check('hidden main HUD hides panel',not m.HUD)
worldhud=true
captured=true;m.update();check('unregistered modal UI hides HUD',not m.HUD)
check('unregistered modal UI keeps LMB',event('on_before_key_press',100))
captured=false;m.update();check('modal closure restores HUD',m.HUD~=nil)
m.level.is_input_captured=nil;m.update();check('older API without input-capture getter supported',m.HUD~=nil)
for _,res in ipairs{{1920,1080},{1280,800}} do
 wh.width,wh.height=res[1],res[2];m.update();local g=m.HUD.geometry
 check('geometry within safe lower center '..wh.width,g.x>200 and g.x+g.w<824 and g.y>=632 and g.y+g.h<=746)
 local buttons=m.HUD.buttons
 local function centered(i,j)
  return math.abs(buttons[i].x+buttons[j].x+buttons[j].w-1024)<.01
 end
 check('first row centered '..wh.width,centered(1,4))
 check('last row centered '..wh.width,centered(5,7))
 for _,b in ipairs(m.HUD.buttons) do check('button fits '..b.id,b.x>=g.x and b.x+b.w<=g.x+g.w and b.y+b.h<=g.y+g.h) end
 event('on_before_key_press',100)
 local b=m.HUD.buttons[7];local cx,cy=m.cursor_position();local flags={}
 -- XTest relative movement rounds to physical integer pixels.
 local dx=math.floor((b.x+b.w/2-cx)*wh.width/1024+0.5)
 local dy=math.floor((b.y+b.h/2-cy)*wh.height/768+0.5)
 m.on_before_mouse_move(dx,dy,false,flags)
 check('integer physical deltas hit button '..wh.width,m.hovered()=='pda' and flags.ret_value)
 cx,cy=m.cursor_position()
 check('rendered pointer matches hit-test '..wh.width,m.HUD.cursor.visible and m.HUD.cursor.x==cx and m.HUD.cursor.y==cy)
 point(0,0);event('on_before_key_release',100)
 print(string.format('%dx%d: panel pixels x=%.2f y=%.2f w=%.2f h=%.2f; 4+3 buttons',wh.width,wh.height,g.x*wh.width/1024,g.y*wh.height/768,g.w*wh.width/1024,g.h*wh.height/768))
end
-- Read the actual two localizations (Russian is CP1251, as passed to the game).
local translations={}
for _,lang in ipairs{'rus','eng'} do
 local file=assert(io.open('gamedata/configs/text/'..lang..'/st_trio_actions.xml','rb'))
 local xml=file:read('*a');file:close();translations[lang]={}
 for id,text in xml:gmatch('<string id="([^"]+)"><text>(.-)</text></string>') do translations[lang][id]=text end
end
local all_ids=ids
local chair_ids={'vodka','sausage','bread','energy','guitar','beer','mineral'}
for _,res in ipairs{{1280,800},{1920,1080}} do
 wh.width,wh.height=res[1],res[2]
 for _,lang in ipairs{'rus','eng'} do
  m.game.translate_string=function(id) return assert(translations[lang][id],id) end
  for _,choices in ipairs{{'smoke'},all_ids,chair_ids} do
   local count=#choices
   m.on_destroy();ids=choices;sitting=true;m.update()
   local hud=m.HUD;local g=hud.geometry;local ratio=(wh.height/wh.width)/.75
   local label=wh.width..' '..lang..' '..count
   -- The accepted seven-action hint box is the minimum text area in both languages.
   check('hint retains full seven-action width '..label,math.abs(hud.hint.w-432*ratio)<.01)
   check('panel contains hint '..label,hud.hint.x>=0 and hud.hint.x+hud.hint.w<=g.w)
   check('general actual localization '..label,hud.hint.text==translations[lang].st_trio_actions_hint)
   check('panel centered '..label,math.abs(g.x+g.w/2-512)<.01 and #hud.buttons==count)
   if count==1 then
    local b=hud.buttons[1]
    check('one centered button, original click size '..label,math.abs(b.x+b.w/2-512)<.01 and b.w==104*ratio and b.h==36)
    check('single row height preserved '..label,g.h==71)
   else
    check('seven panel geometry unchanged '..label,g.w==440*ratio and g.h==110 and g.x==(1024-440*ratio)/2)
    for i,b in ipairs(hud.buttons) do
     local row=math.floor((i-1)/4);local n=math.min(4,7-row*4)
     check('seven button geometry unchanged '..label..' '..i,b.x==g.x+(6+(4-n)*54+((i-1)%4)*108)*ratio and b.y==g.y+26+row*39 and b.w==104*ratio and b.h==36)
    end
   end
   event('on_before_key_press',100)
   check('hint outside click targets '..label,m.hovered()==nil)
   for _,b in ipairs(hud.buttons) do
    point(b.x+b.w/2,b.y+b.h/2)
    check('hover actual localization '..label..' '..b.id,m.hovered()==b.id and hud.hint.text==translations[lang]['st_trio_actions_tip_'..b.id])
   end
   if count==1 then
    local b=hud.buttons[1];point(b.x-1,b.y+b.h/2)
    check('wide background is not a button '..label,m.hovered()==nil)
   end
   point(0,0);event('on_before_key_release',100)
   print(string.format('%dx%d %s %d actions: panel %.2fpx hint %.2fpx button %.2fpx',wh.width,wh.height,lang,count,g.w*wh.width/1024,hud.hint.w*wh.width/1024,hud.buttons[1].w*wh.width/1024))
  end
 end
end
-- The shared controller decides compatibility, including furniture; the HUD
-- must not independently impose a ground-only restriction.
m.on_destroy();m.trio_pose.ground_idle=function() return false end
ids={'bread'};sitting=true;m.update()
check('declared furniture action uses existing passive HUD',m.HUD and #m.HUD.buttons==1 and m.HUD.buttons[1].id=='bread')
event('on_before_key_press',100)
local button=m.HUD.buttons[1];point(button.x+button.w/2,button.y+button.h/2)
local before=#played;event('on_before_key_release',100)
check('furniture HUD dispatches once and stays visible',#played==before+1 and played[#played]=='bread' and m.HUD and draws==1)
running=nil;sitting=true;ids={};m.update()
check('unsupported furniture has no empty panel or mouse capture',not m.HUD and event('on_before_key_press',100))
-- Playtest 1 mode panels: use the shipped catalog, not a duplicate list.
local catalog={};setmetatable(catalog,{__index=_G})
local catfile=assert(loadfile('gamedata/scripts/trio_pose_catalog.script'));setfenv(catfile,catalog);catfile()
m.trio_pose_catalog=catalog
local current='sit_0_idle_2'
local selected={}
m.trio_pose.current_pose_id=function() return current end
m.trio_pose.ground_idle=function() return sitting end
m.trio_pose.select_pose=function(id) selected[#selected+1]=id;current=id;return true end
for _,lang in ipairs{'rus','eng'} do
 local file=assert(io.open('gamedata/configs/text/'..lang..'/ui_st_trio_pose.xml','rb'))
 local xml=file:read('*a');file:close()
 for id,text in xml:gmatch('<string id="([^"]+)">%s*<text>(.-)</text>') do translations[lang][id]=text end
end
local language='rus'
local empty_texts=0
m.game.translate_string=function(id)
 if id=='st_trio_actions_empty' then empty_texts=empty_texts+1 end
 return assert(translations[language][id],id)
end
local function find(id)
 for _,b in ipairs(m.HUD.buttons) do if b.id==id then return b end end
 error('missing button '..id)
end
local function choose(id)
 event('on_before_key_press',100)
 local b=find(id);point(b.x+b.w/2,b.y+b.h/2)
 check('mode hover '..id,m.hovered()==id and b.wnd.texture=='ui_inGame2_big_inventory_button_h')
 event('on_before_key_release',100)
end
m.on_destroy();sitting=true;ids={};m.update()
check('empty crouch keeps three mode panels',m.HUD and #m.HUD.panels==3 and #m.HUD.buttons==8)
check('current family visibly active',find('category:sit').active and find('category:sit').wnd~=nil)
check('current motion active',find('pose:sit_0_idle_2').active)
check('no-action panel uses real localized empty text',empty_texts>0)
check('active is separate from hover',find('pose:sit_0_idle_2').wnd.texture=='ui_inGame2_big_inventory_button_e')
choose('category:sit');check('active family does not reset motion',#selected==0 and current=='sit_0_idle_2')
choose('pose:sit_0_idle_2');check('active motion does not restart',#selected==0)
choose('category:sit_knee');check('family selects first variant',current=='sit_1_idle_0' and #selected==1)
check('dynamic movement choices rebuilt',find('pose:sit_1_idle_0').active and find('category:sit_knee').active)
choose('pose:sit_1_idle_3');check('motion uses shared controller',current=='sit_1_idle_3')
choose('category:rest');check('browsing rest does not replace knee pose',current=='sit_1_idle_3' and #m.HUD.buttons==7)
check('no doze shortcut through raised knees',not pcall(find,'pose:sleep_idle_3'))
choose('pose:sleep_idle_0');check('direct side transition from knee',current=='sleep_idle_0')
choose('category:sit_ass');choose('category:rest')
check('all five rest variants from raised knees',#m.HUD.buttons==9 and find('pose:drink_idle_8'))
choose('pose:sleep_idle_3');check('doze returns only to raised knees',current=='sleep_idle_3'
 and not pcall(find,'category:sit_knee') and not pcall(find,'category:sit') and find('category:sit_ass'))
local stable=m.HUD;m.update();check('unchanged state reuses windows',m.HUD==stable)
current='idle_0_idle_2';ids={'smoke'};m.update()
check('standing has two panels and four variants',#m.HUD.panels==2 and #m.HUD.buttons==5 and find('smoke').kind=='action')
choose('pose:drunk_idle_0');check('standing selection updates active',find('pose:drunk_idle_0').active)
ids={};m.update();check('standing without actions still visible',#m.HUD.panels==2 and #m.HUD.buttons==4)
for _,res in ipairs{{1280,800},{1728,1080},{1920,1080},{3440,1440},{5120,1440}} do
 wh.width,wh.height=res[1],res[2]
 for _,lang in ipairs{'rus','eng'} do
 language=lang;m.on_destroy()
 for _,poseid in ipairs{'sit_2_idle_1','sleep_idle_2','idle_0_idle_4'} do
  current=poseid;ids=catalog.get(poseid).actions;m.update();local hud=m.HUD
  local g=hud.geometry
  check('compact symmetric edge margins',math.abs(g.left-12*g.ratio)<.01 and math.abs(1024-g.w-g.right-g.left)<.01)
  check('fixed size, baseline and hint',g.w==216*g.ratio and g.bottom==504 and hud.hint.y==548 and math.abs(hud.hint.x+hud.hint.w/2-512)<.01)
  for i,p in ipairs(hud.panels) do
   if wh.width>=2*wh.height and p.x<512 then check('below wide minimap',p.y>=282) end
   check('mode panel in screen',p.x>=0 and p.y>=0 and p.x+p.w<=1024 and p.y+p.h<=722)
   check('actor center clear',p.x+p.w<400 or p.x>624)
   for j,q in ipairs(hud.panels) do
    if j>i then check('panels do not overlap',p.x+p.w<=q.x or q.x+q.w<=p.x or p.y+p.h<=q.y or q.y+q.h<=p.y) end
   end
  end
  event('on_before_key_press',100);check('simple press starts outside targets',m.hovered()==nil)
  for _,b in ipairs(hud.buttons) do
   point(b.x+b.w/2,b.y+b.h/2)
   check('every new button hit at '..wh.width,m.hovered()==b.id and b.wnd.x==b.x and b.wnd.y==b.y and b.wnd.w==b.w and b.wnd.h==b.h)
   point(b.x-.5,b.y+b.h/2)
   check('outside button misses at '..wh.width,m.hovered()==nil)
   check('Deck target at least 30 physical pixels',b.h*wh.height/768>=30 and b.w*wh.width/1024>=200)
  end
  point(0,0);event('on_before_key_release',100)
  if #ids>0 then
   local n=#played
   choose(ids[#ids])
   check('release at outer panel dispatches once',#played==n+1 and played[n+1]==ids[#ids])
   running=nil;sitting=true;m.update()
  end
 end
end
end
current='sit_2_idle_0';ids={'bread'};m.update()
local before_actions=#played
choose('bread');check('ordinary action id still dispatched once',#played==before_actions+1 and played[#played]=='bread')
running=nil;sitting=true;m.update();event('on_before_key_press',100);point(find('category:rest').x+10,find('category:rest').y+10)
local before_select=#selected
m._GUIs.C=true;m.on_gui_show();event('on_before_key_release',100)
check('C cancels mode gesture without pose command',not m.HUD and #selected==before_select)
m._GUIs={};m.update();event('on_before_key_press',100);event('on_before_key_release',100)
check('plain click never dispatches mode command',#selected==before_select)
-- Mid-gesture external pose changes cancel stale button dispatch.
event('on_before_key_press',100);current='sleep_idle_0';m.update();event('on_before_key_release',100)
check('state rebuild cancels stale gesture',#selected==before_select and not m.selecting())
current=nil;sitting=true;ids={'bread'};m.update()
check('unknown ground pose falls back to declared actions',not m.HUD.mode and #m.HUD.buttons==1)
sitting=false;m.trio_pose.actions_ready=function() return true end;m.update()
check('furniture exposes actions only',not m.HUD.mode and #m.HUD.buttons==1)
m.trio_pose.actions_ready=function() return false end;m.update()
check('unsupported furniture stays hidden',not m.HUD)

-- Real level_input uses one ret_value for each press, hold and release.
-- A blocked press cannot turn into a click on the next idle or a world shot.
local posed=true
m.trio_pose.is_posed=function()return posed end
m.trio_pose.actions_ready=function()return sitting and #ids>0 end
local function trigger(fn,dik)
 local flags={ret_value=true};m['on_before_key_'..fn](dik,16,false,flags)
 return flags.ret_value
end
local function can_fire()
 local flags={ret_value=true};m.on_before_fire(flags);return flags.ret_value
end
for _,pose in ipairs({'idle_0_idle_2','sit_2_idle_0','chair'}) do
 current=pose~='chair' and pose or nil
 ids=pose=='idle_0_idle_2' and {'smoke'} or pose=='chair' and chair_ids or all_ids
 sitting=true;m.update()
 local panel=m.HUD
 for _,id in ipairs(ids) do
  local before=#played;choose(id)
  check('visible and active '..pose..' '..id, running==id and m.HUD==panel and draws==1
     and panel.active_id==id and not m.selecting() and not can_fire())
  for _,k in ipairs({46,24,207}) do check('non-fire key remains available',event('on_before_key_press',k)) end
  check('alternate fire swallowed',not trigger('press',101) and not trigger('hold',101) and not trigger('release',101))
  check('active LMB never re-arms selection',not trigger('press',100) and not m.selecting())
  running=nil;sitting=true;m.update()
  check('no delayed action '..id,not trigger('hold',100) and not trigger('release',100) and #played==before+1
      and m.HUD==panel and not m.HUD.active_id and draws==1)
 end
end
running='guitar';sitting=false;m.update();m._GUIs.C=true;m.on_gui_show()
check('C owns modal clicks without a world shot',not m.HUD and trigger('press',100) and trigger('release',100) and not can_fire())
m._GUIs={};m.update()
check('active panel restored once after C',m.HUD and m.HUD.active_id=='guitar' and draws==1)
running=nil;m.update()
check('entry/exit with no panel still consumes fire',not m.HUD and not trigger('press',101))
posed=false;m.update()
check('hold through exit stays suppressed',not can_fire() and not trigger('hold',101) and not trigger('press',101))
check('next press is ordinary fire',not trigger('release',101) and can_fire() and trigger('press',101))
local down=1;m.key_state=function()return down end
posed=true;trigger('press',101);posed=false;down=0;m.update()
check('focus loss cannot latch trigger',can_fire() and trigger('press',101))
posed=true;trigger('press',101);m.on_destroy();posed=false
check('no held trigger across actor teardown',can_fire())
local open=true
m.placeable_furniture={RadialGUI={trio_furniture_target={},IsShown=function()return open end}}
check("radial owns fire before arm runs",not can_fire())
down=1;m.claim_pose_click();open=false;m.update()
check("no shot between a radial click and pose start",not can_fire() and not trigger('hold',100))
check("release clears furniture trigger",not trigger('release',100) and can_fire())
print('PASS '..total..' HUD checks')
