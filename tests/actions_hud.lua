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
m._GUIs={};m.DIK_keys={MOUSE_1=100,DIK_O=24,DIK_Z=44}
local played={}
local ids={'vodka','sausage','bread','energy','guitar','smoke','pda'}
m.trio_pose={ground_idle=function() return sitting end,actions_ready=function() return sitting and #ids>0 end,action_ids=function() return ids end,
play_action=function(id) played[#played+1]=id;sitting=false;return true end}
local function wnd()
 local w={}; for _,k in ipairs{'SetWndRect','SetWndSize','SetTextureRect','SetStretchTexture','InitTexture','SetText'} do w[k]=function() end end
 w.SetWndSize=function(self,p) self.w,self.h=p.x,p.y end
 w.SetText=function(self,text) self.text=text end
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
for _,key in ipairs{24,44,1,101,207} do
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
check('one action and panel gone',#played==1 and played[1]=='sausage' and not m.HUD and draws==0)
check('repeat release has no action',event('on_before_key_release',100) and #played==1)
sitting=true;m.update();event('on_before_key_press',100);m._GUIs.O=true;m.on_gui_show()
check('other GUI immediately cancels',not m.HUD and not m.selecting())
flags={};m.on_before_mouse_move(20,10,false,flags);check('menu receives mouse',not flags.ret_value)
check('cancelled held LMB release swallowed',not event('on_before_key_release',100))
m._GUIs={};m.update();check('HUD returns after O without voice stop',m.HUD~=nil)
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
for _,res in ipairs{{1280,800},{1920,1080}} do
 wh.width,wh.height=res[1],res[2]
 for _,lang in ipairs{'rus','eng'} do
  m.game.translate_string=function(id) return assert(translations[lang][id],id) end
  for _,count in ipairs{1,7} do
   m.on_destroy();ids=count==1 and {'smoke'} or all_ids;sitting=true;m.update()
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
check('furniture HUD dispatches through shared controller once',#played==before+1 and played[#played]=='bread' and not m.HUD)
sitting=true;ids={};m.update()
check('unsupported furniture has no empty panel or mouse capture',not m.HUD and event('on_before_key_press',100))
print('PASS '..total..' HUD checks')
