-- Run from the repository root: luajit tests/tooltip.lua
local m = {}; assert(loadfile('gamedata/scripts/trio_tooltip.script'))();
for _,k in ipairs({'geometry','composition','layout','page','keyboard','install'}) do m[k]=_G[k] end
local n=0
local function check(ok,msg) n=n+1;assert(ok,msg) end
vector2=function() return {set=function(self,x,y) self.x,self.y=x,y;return self end} end
local function wnd(w,h)
 return {w=w or 485,h=h or 20,x=0,y=0,shown=true,
  SetWndPos=function(s,p)s.x,s.y=p.x,p.y end,GetWndPos=function(s)return {x=s.x,y=s.y} end,
  SetWndSize=function(s,p)s.w,s.h=p.x,p.y end,GetWidth=function(s)return s.w end,GetHeight=function(s)return s.h end,
  Show=function(s,v)s.shown=v end,IsShown=function(s)return s.shown end,SetText=function(s,t)s.text=t;s.writes=(s.writes or 0)+1 end,
  -- Both engine newline parsers recognize the two bytes backslash+n.
  -- CUITextWnd::SetText passes the string through without converting LF.
  AdjustHeightToText=function(s)s.h=20*(1+select(2,s.text:gsub('\\n',''))) end,IsCursorOverWindow=function()return true end}
end
local sys={r_string_ex=function(_,sec,key) if sec=='quest' and key=='kind' then return 'i_quest' end;if sec=='scope' and key=='parent_section' then return 'item' end end,section_exist=function(_,sec)return sec~='bad' end}
local rows=m.composition('item',{sys=sys,ini={},list={'wire','cloth','wire','bad'}})
check(#rows==2 and rows[1].section=='cloth' and rows[2].count==2,'duplicates count, invalid sections removed, stable order')
check(#m.composition('quest',{sys=sys,ini={},list={'wire'}})==0,'quest excluded like Details')
check(#m.composition('item',{sys=sys,ini={},list={}})==0,'no empty composition')
local x,y,view,max,off=m.geometry(1000,755,485,400,0)
check(x>=8 and x+485<=1016 and y>=8 and y+400<=760,'bottom right clamped after final height')
local _,sy,v,mx=m.geometry(10,760,485,1424,0)
check(sy==8 and v==724 and mx==700,'oversize geometry uses reserved footer')
local cursor={x=1010,y=750};GetCursorPosition=function()return cursor end
game={translate_string=function(k) return ({st_trio_tooltip_pages='PgUp / PgDn (%d/%d)',st_trio_tooltip_composition='Disassembly',st_trio_tooltip_uncertain='Normal recovery rules.'})[k] or k end}
ui_item={get_sec_name=function(s)return s end};ini_sys=sys;itms_manager={ini_parts={}};parse_list=function(_,_,s)return s=='empty' and {} or {'wire','cloth','wire'} end
CScriptXmlInit=function()return {ParseFile=function()end,InitTextWnd=function()return wnd()end,InitFrame=function()return wnd()end} end
local callback
RegisterScriptCallback=function(_,fn)callback=fn end
local native_calls=0
utils_ui={UIInfoItem={
 __init=function(s)s.dialog=wnd();s.frame=wnd(485,1200);s.desc=wnd(453,100);s.desc.y=60;s.stats_dialog=wnd();s.stats_dialog:Show(false);s.ammo=wnd();s.ammo:Show(false) end,
 Update=function(s,obj,sec)if not obj and not sec then s:Reset();s:Show(false);return end;s.id=obj and obj:id();s.section=sec or obj:section();s.frame.h=1200;s:Show(true) end,
 Reset=function(s)s.id,s.section=nil,nil end,Show=function(s,v)s.dialog:Show(v)end,
 IsShown=function(s)return s.dialog:IsShown()end},
 UICellContainer={OnKeyboard=function()native_calls=native_calls+1;return 'native' end}}
DIK_keys={DIK_NEXT=209,DIK_PRIOR=201};ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=0}
m.install();local c=utils_ui.UIInfoItem
local info=setmetatable({},{__index=c});info:__init();info:Update(nil,'item')
local st=info._trio_tooltip
check(st.text and st.parts:IsShown() and st.parts.text=='Disassembly\\ncloth  x1\\nwire  x2\\nNormal recovery rules.',
 'header, each component with quantity, and note use engine newline tokens')
check(not st.parts.text:find('\n',1,true),'SetText receives no raw LF')
check(st.parts:GetHeight()==80 and st.height==1296 and info.frame:GetHeight()==1324,
 'four explicit engine lines contribute full composition height before layout')
local writes=st.parts.writes;info:Update(nil,'item');check(st.parts.writes==writes,'same item does not rebuild text each frame')
-- Force exactly the regression geometry: 0 -> 664 -> 700 -> 664 -> 0.
st.height=1424;st.offset,st.index=0,0;m.layout(info)
local cell=wnd();cell.section='item'
local cc={owner={item_info=info},hover={idx=1},cell={[1]=cell}}
local key=utils_ui.UICellContainer.OnKeyboard
check(key(cc,209,1)==true and st.offset==664,'first page advances')
key(cc,209,1);check(st.offset==664,'same press delivered twice advances once')
key(cc,209,0);key(cc,209,1);check(st.offset==700 and st.index==2,'last page clamps')
key(cc,209,0);key(cc,201,1);check(st.offset==664 and st.index==1,'reverse returns previous exact page')
key(cc,201,0);key(cc,201,1);check(st.offset==0 and st.index==0,'reverse returns first page')
check(st.band:IsShown() and st.band.y+info.dialog.y==732,'opaque footer at visible edge')
check(key(cc,30,1)=='native' and native_calls==1,'ordinary keys pass through')
cell.section='other';check(key(cc,209,1)=='native','another cell cannot page the hint');cell.section='item'
key(cc,201,0);key(cc,209,1)
cell.section='other';key(cc,209,0);cell.section='item';key(cc,209,1)
check(st.offset==700,'release away from hovered cell clears page latch')
key(cc,209,0)
trio_search_ui={focused=function()return true end};check(key(cc,209,1)=='native','text input retains page keys');trio_search_ui=nil
info:Update(nil,'empty');check(not st.parts:IsShown() and st.text==nil and st.offset==0,'switch resets page and clears empty block')
info.owner={IsShown=function()return false end};info:Update(nil,'item');st.offset=100;callback();check(st.offset==0 and not info:IsShown(),'owner close callback resets page')
info:Update();check(not st.nav:IsShown() and not st.band:IsShown() and st.offset==0,'close/reset clears navigation')
print('PASS tooltip: '..n..' checks; geometry, native wrapper, composition, key latch, reverse pages, reset')
