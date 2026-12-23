-- Header tabs of the added pages: native UI doubles, no game or save.
-- Run from repository root: luajit tests/bench_tabs.lua
local function noop() end
function GetARGB(a,r,g,b) return a*16777216+r*65536+g*256+b end
local function window()
 local w={shown=true,enabled=true,children={}}
 function w:AttachChild(c) self.children[#self.children+1]=c end
 function w:Show(v) self.shown=v end
 function w:IsShown() return self.shown end
 function w:SetTextureColor(c) self.tint=c end
 function w:Enable(v) self.enabled=v end
 function w:IsEnabled() return self.enabled end
 function w:IsCursorOverWindow() return self.hover or false end
 for _,k in ipairs({'Register','AddCallback','SetWndRect','SetWndPos','SetText','Update','ShowDialog'}) do w[k]=noop end
 return w
end
function CScriptXmlInit()
 local file
 local function control(_,key,parent) local w=window();w.key=file..':'..key;if parent then parent:AttachChild(w) end;return w end
 return {ParseFile=function(_,f) file=f end,InitStatic=control,InitTextWnd=control,Init3tButton=control}
end
local hint
utils_ui={UIHint=function(owner,delay)
 assert(delay==200)
 hint={owner=owner,Update=function(self,t) self.text=t end};return hint
end,UIInfoItem=window,UIInfoUpgr=window}
game={translate_string=function(s) return 'text:'..s end}
ui_events={BUTTON_CLICKED=1,WINDOW_KEY_PRESSED=2}
CUIScriptWnd={Update=noop,OnKeyboard=noop}
local function module(name)
 local env=setmetatable({},{__index=_G})
 setfenv(assert(loadfile('gamedata/scripts/'..name..'.script')),env)()
 _G[name]=env;return env
end
local checks=0
local function check(ok,why) assert(ok,why);checks=checks+1 end

local cut=true
function getFS() return {exist=function(_,root,file)
 assert(root=='$game_textures$' and file=='ui\\trio_bench\\trio_bench_glyphs.dds')
 return cut or nil
end} end

local tabs=module('trio_bench_tabs')
-- Real InitCallBacks wrapper and real attach_disassembly, in the game's order.
ui_workshop={UIWorkshop={InitCallBacks=noop,Close=noop}}
ui_inventory={UIInventory={InitProperties=noop}}
xrr_register_cleanup=noop
trio_service_ui={create=function() return window() end}
trio_bench_disassembly={create=function() return window() end}
local service=module('zzzzzzzz_trio_service');service.on_game_start()
local ui=module('trio_bench_craft_ui')
local owner=window();owner.dialog=window();owner.dlg_craft={_bench_ui={}}
setmetatable(owner,{__index=ui_workshop.UIWorkshop})
owner:InitCallBacks();ui.attach_disassembly(owner)
local at={}
for i,c in ipairs(owner.dialog.children) do at[c.key]=i end
local first=math.min(at['trio_service.xml:nav'],at['trio_bench_disassembly.xml:nav'])
for _,key in ipairs({'service','disassembly'}) do
 local i=at['trio_bench_tabs.xml:'..key]
 check(i and i<first,'picture under both buttons: '..key)
 check(not owner.dialog.children[i].enabled,'picture takes no input: '..key)
end
for _,key in ipairs({'service','disassembly'}) do
 local i=at['trio_bench_tabs.xml:'..key..'_glyph']
 check(i and i>at['trio_bench_tabs.xml:'..key],'icon over its picture: '..key)
 check(i<first,'icon under both buttons: '..key)
 check(not owner.dialog.children[i].enabled,'icon takes no input: '..key)
end

local s=owner._trio_tabs
local function picture()
 local out={}
 for _,key in ipairs({'service','disassembly'}) do
  out[#out+1]=s[key].body.shown and 'on' or 'none'
 end
 return table.concat(out,',')
end
local function icons()
 local out={}
 for _,key in ipairs({'service','disassembly'}) do
  local i=s[key].icon
  out[#out+1]=not i.shown and 'none' or i.tint==GetARGB(255,236,236,236) and 'bright' or i.tint==GetARGB(255,158,158,158) and 'dim' or 'other'
 end
 return table.concat(out,',')
end
local a,b=owner.trio_button,owner.trio_disassembly_nav
tabs.update(owner);check(picture()=='on,on' and hint.text=='' and hint.owner==owner,'native page')
check(icons()=='dim,dim','native page icons')
owner.trio_active=true;a:Enable(false);a.hover=true
tabs.update(owner);check(picture()=='on,on','service page')
check(icons()=='bright,dim','service page icons')
check(hint.text=='text:st_trio_service_title','name over the disabled current tab')
a.hover=false;b.hover=true;owner.dlg_craft._bench_ui.disassembly_open=true;owner.dlg_craft._bench_ui.open=true
a:Enable(true);b:Enable(false)
tabs.update(owner);check(picture()=='on,on','disassembly page over the service page')
check(icons()=='dim,bright','disassembly page icons')
check(hint.text=='text:st_trio_disassembly_nav','page is not a popup')
owner.trio_active=false;owner.dlg_craft._bench_ui.disassembly_open=false
a:Enable(false);b:Enable(false)
tabs.update(owner);check(icons()=='dim,dim' and hint.text=='','popup: disabled buttons are not current, no name')
a:Show(false);b:Show(false);owner.dlg_craft._bench_ui.open=false
tabs.update(owner);check(picture()=='none,none' and hint.text=='','hidden buttons hide tabs and name')
check(icons()=='none,none','icons go with the tabs')

local standalone=window();standalone.trio_standalone=true;standalone.dialog=window()
tabs.attach(standalone);tabs.update(standalone)
check(not standalone._trio_tabs and #standalone.dialog.children==0,'standalone gets nothing')
-- The real standalone window never asks for them.
local asked=0
local attach=tabs.attach;tabs.attach=function() asked=asked+1 end
function class(name) return function(base)
 local cls={};cls.__index=cls;getfenv(2)[name]=cls
 setmetatable(cls,{__call=function() local o=base();o.shown=false;setmetatable(o,{__index=cls});cls.__init(o);return o end})
end end
function super() end
CUIScriptWnd=setmetatable(CUIScriptWnd,{__call=window})
function Frect() return {set=noop} end;function vector2() return {set=noop} end
level={object_by_id=function() return {section=function() return 'gear' end} end}
trio_service_logic={supports=function() return true end,scan=function() return {items={[5]=true}} end}
Register_UI=noop
trio_service_ui={create=function() local p=window();p.open=noop;return p end}
local inv=window();inv.npc_id,inv.item_props=1,window();inv.item_props:Show(false)
service.open_target(inv,5)
check(inv.trio_service_suspended and asked==0,'standalone service window')
tabs.attach=attach

local function rects(file)
 local out={}
 for key,x,y,w,h in io.open('gamedata/configs/ui/'..file):read('*a'):gmatch('<([%w_]+) x="([%d.]+)" y="([%d.]+)" width="([%d.]+)" height="([%d.]+)"') do
  out[key]={x=tonumber(x),y=tonumber(y),w=tonumber(w),h=tonumber(h)}
 end
 return out
end
-- Without the cut pictures the sorter glyphs take their place.
cut=false
local plain=window();plain.dialog=window();tabs.attach(plain)
check(plain.dialog.children[2].key=='trio_bench_tabs.xml:service_icon','drop without the cut file')
check(plain.dialog.children[4].key=='trio_bench_tabs.xml:disassembly_icon','bolt without the cut file')

local art=rects('trio_bench_tabs.xml')
local nav={service=rects('trio_service.xml').nav,disassembly=rects('trio_bench_disassembly.xml').nav}
local xml=io.open('gamedata/configs/ui/trio_bench_tabs.xml'):read('*a')
for name,glyph in pairs({service_icon='<texture x="432" y="1745" width="72" height="58">ui\\ui_actor_menu</texture>',
 disassembly_icon='<texture>ui_inGame2_btn_sort_misc_t</texture>',
 service_glyph='<texture x="0" y="0" width="72" height="58">ui\\trio_bench\\trio_bench_glyphs</texture>',
 disassembly_glyph='<texture x="128" y="0" width="72" height="58">ui\\trio_bench\\trio_bench_glyphs</texture>'}) do
 local key=name:match('^[a-z]+')
 check(xml:find('<'..name..' [^>]->%s*'..glyph,1,false),'glyph of '..name)
 local i,p=art[name],art[key]
 check(i.w==42.7 and i.h==39.9 and math.abs(i.x+i.w/2-(p.x+p.w/2))<.1 and math.abs(i.y+i.h/2-(p.y+p.h/2))<.1,'icon centred: '..key)
end
check(not xml:find('x="256" y'),'one column sheet')
local craft_end=355+53
for key,n in pairs(nav) do
 local p=art[key]
 check(n.w==53 and n.h==26 and n.y==24,'stock tab button size: '..key)
 check(p.x>craft_end and n.x>craft_end,'clear of the craft button: '..key)
 -- The icon sits in the middle of its picture.
 check(math.abs(n.x+n.w/2-(p.x+p.w/2))<1 and math.abs(n.y+n.h/2-(p.y+p.h/2))<1,'button on the icon: '..key)
 check(n.x+n.w<650,'button left of the ticks: '..key)
 -- Only the bottom slanted corner reaches past x 650, by under 3 units.
 check(p.x+p.w<653,'picture ends at the ticks: '..key)
end
print(checks..' bench tab checks PASS')
