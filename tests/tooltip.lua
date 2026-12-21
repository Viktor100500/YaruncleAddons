-- Run from repository root: luajit tests/tooltip.lua (UI contracts, no game).
assert(loadfile('gamedata/scripts/trio_tooltip.script'))()
local n=0
local function check(v,msg) n=n+1;assert(v,msg) end
vector2=function()return {set=function(s,x,y)s.x,s.y=x,y;return s end}end
local function wnd(w,h,text)
 return {w=w or 400,h=h or 20,x=12,y=0,text=text or '',shown=true,
 GetWndPos=function(s)return {x=s.x,y=s.y}end,SetWndPos=function(s,p)s.x,s.y=p.x,p.y end,
 GetWidth=function(s)return s.w end,GetHeight=function(s)return s.h end,
 SetWndSize=function(s,p)s.w,s.h=p.x,p.y end,Show=function(s,v)s.shown=v end,IsShown=function(s)return s.shown end,
 SetText=function(s,t)s.text=t end,GetText=function(s)return s.text end,
 AdjustHeightToText=function(s)
  local lines=0
  for line in (s.text..'\\n'):gmatch('(.-)\\n') do lines=lines+math.max(1,math.ceil(#line/50)) end
  s.h=20*lines
 end,IsCursorOverWindow=function()return true end}
end
local raw=('one two three four five six seven eight nine ten '):rep(60)
local features='\\n%c[255,100,200,100]Features: complete technical values\\nPower 100%'
local descriptions={long=raw..features,short='A short sleeping bag.'}
game={translate_string=function(k)return ({st_trio_tooltip_ellipsis='...',st_trio_tooltip_toggle='Expand / hide - PgDn'})[k] or descriptions[k] or k end}
ini_sys={r_string_ex=function(_,sec,k)
 if k=='description' then return sec end
 if k=='kind' and sec=='quest' then return 'i_quest' end
 if k=='parent_section' and sec=='scope' then return 'short' end
 end,section_exist=function(_,sec)return sec~='invalid' end}
itms_manager={ini_parts={}};parse_list=function(_,_,sec)return sec=='short' and {'mattress','wire','wire'} or {} end
local arr=composition('short')
check(#arr==3 and arr[2]==arr[3],'duplicate components retained as Details icons')
check(#composition('quest')==0 and #composition('long')==0,'empty/quest sections have no block')
check(#composition('scope')==3,'parent section uses same source as Details')
local full='Condition 67%\\n'..descriptions.long..'\\nGenerated suffix'
local short=shortened(full,descriptions.long)
check(short=='Condition 67%\\none two three four five...\\nExpand / hide - PgDn'..features..'\\nGenerated suffix','only five lore words; header/features/generated footer byte intact')
check(shortened(full,'missing')==full,'unknown formatter never truncates technical data')
-- Synthetic prose with the game's single-byte quote/ellipsis encoding.
local punctuated='one two three four \171five\187. six seven'..features
local translate=game.translate_string
game.translate_string=function(k)return k=='st_trio_tooltip_ellipsis' and '\133' or translate(k)end
check(shortened('Header\\n'..punctuated..'\\nFooter',punctuated)==
 'Header\\none two three four \171five\187\133\\nExpand / hide - PgDn'..features..'\\nFooter',
 'sentence dot removed before one ellipsis; closing quote, header and technical suffix retained')
game.translate_string=translate
local callback
RegisterScriptCallback=function(_,fn)callback=fn end
CScriptXmlInit=function()return {ParseFile=function()end,InitStatic=function()return wnd()end,InitTextWnd=function()return wnd()end}end
local function container()
 return {prof=wnd(),scroll=wnd(),row_end=0,EnableScrolling=function()end,
 SetGridSpecs=function(s,a,b)s.grid_size,s.grid_line=a,b end,
 Reinit=function(s,list)s.list=list;s.calls=(s.calls or 0)+1;s.row_end=#list>0 and 2 or 0 end,
 -- Tall mattress spans rows: the renderer's actual height must be used.
 AdjustHeightToCell=function(s)s.prof.h=s.row_end*120 end}
end
local native=0
local native_call
local ccclass={OnKeyboard=function(self,dik,action)
 native=native+1;native_call={self,dik,action};return 'native'
end}
setmetatable(ccclass,{__call=function()return container()end})
utils_ui={UICellContainer=ccclass,UIInfoItem={
 __init=function(s)
  s.frame=wnd(480,20);s.dialog=wnd();s.desc=wnd(456,20);s.desc.y=50
  s.stats_dialog=wnd(250,90);s.stats_dialog:Show(false)
  s.recipes=wnd(350,500);s.recipes.y=900
  s.recipes_txt=wnd(350,500,'Used for crafting');s.recipes_txt.y=900
  s.CC={recipes=container()};s.CC.recipes.row_end=2;s.CC.recipes.prof.h=240
 end,
 Update=function(s,obj,sec)
  if not sec then s:Reset();s:Show(false);return end
  if s.section~=sec then s.desc:SetText(game.translate_string(sec)) end
  s.section=sec;s:Show(true)
 end,
 Reset=function(s)s.section=nil end,
 Show=function(s,v)s.dialog:Show(v)end,IsShown=function(s)return s.dialog:IsShown()end}}
DIK_keys={DIK_NEXT=209,DIK_PRIOR=201};ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=0,WINDOW_KEY_HOLD=2}
GetCursorPosition=function()return {x=1010,y=750}end
install()
local c=utils_ui.UIInfoItem
local info=setmetatable({},{__index=c});info:__init();info:Update(nil,'short')
local s=info._trio_tooltip
check(not s.overflow and info.desc.text==descriptions.short,'fitting hint leaves native description intact')
check(s.cc.grid_size==35 and s.cc.grid_line==5 and s.cc.disable_stack and #s.cc.list==3,'native Details grid and individual quantity icons')
check(info.recipes.y==info.recipes_txt.y+info.recipes_txt.h+4,'caption above actual icon block')
check(s.caption.y==info.recipes.y+240+10,'composition follows last row including tall mattress')
check(s.parts.y==s.caption.y+s.caption.h+4 and info.frame.h==s.parts.y+240+10,'final height uses real renderer extent')
local h,cy=info.frame.h,s.caption.y
info:Update(nil,'short')
check(info.frame.h==h and s.caption.y==cy and s.cc.calls==1,'same item early return does not accumulate geometry or recreate icons')
info:Update(nil,'long')
check(s.overflow and not s.expanded and info.desc.text:find('one two three four five...',1,true),'overflow automatically collapses lore')
check(info.desc.text:find(features,1,true) and not s.parts:IsShown(),'features retained and empty composition removed')
local compact=info.frame.h
local cell=wnd();cell.section='long'
local cc={owner={item_info=info},hover={idx=1},cell={cell}}
local key=ccclass.OnKeyboard
-- PgUp must reach the previous handler with exact arguments and return value,
-- without touching the tooltip or the PgDn latch, even between press/release.
local function prior_passthrough(label)
 local expanded,text,height=s.expanded,info.desc.text,info.frame.h
 local down,prior=s.key_down[209],s.key_down[201]
 for _,action in ipairs({1,2,0}) do
  local calls=native
  check(key(cc,201,action)=='native' and native==calls+1 and
   native_call[1]==cc and native_call[2]==201 and native_call[3]==action,
   label..': PgUp phase '..action..' forwarded exactly once')
  check(s.expanded==expanded and info.desc.text==text and info.frame.h==height and
   s.key_down[209]==down and s.key_down[201]==prior,
   label..': PgUp phase '..action..' leaves tooltip/latches intact')
 end
end
prior_passthrough('collapsed, idle')
check(key(cc,209,1)==true and s.expanded and info.desc.text==descriptions.long,
 'PgDn press expands original text')
check(info.frame.h>752 and info.dialog.y==8,'overflowing full text allowed')
prior_passthrough('expanded, PgDn still pressed')
check(key(cc,209,1)==true and s.expanded,'repeated PgDn press is latched')
check(key(cc,209,2)==true and s.expanded,'held PgDn does not toggle')
check(key(cc,209,0)==true and s.expanded and not s.key_down[209],
 'PgDn release clears latch without toggling')
prior_passthrough('expanded, idle')
check(key(cc,209,1)==true and not s.expanded and info.frame.h==compact,
 'same PgDn press collapses and recomputes total height')
prior_passthrough('collapsed, PgDn still pressed')
check(key(cc,209,1)==true and not s.expanded,'collapsed repeat press is latched')
check(key(cc,209,2)==true and not s.expanded,'collapsed hold does not toggle')
check(key(cc,209,0)==true and not s.expanded and not s.key_down[209],
 'collapsed release clears latch without toggling')
trio_search_ui={focused=function()return true end};check(key(cc,209,1)=='native','search input retains keys');trio_search_ui=nil
cell.section='other';check(key(cc,209,1)=='native','unrelated hovered item cannot toggle');cell.section='long'
key(cc,209,1);cell.section='other';key(cc,209,0);cell.section='long';key(cc,209,1)
check(not s.expanded,'release away from cell clears latch')
info:Update(nil,'short');check(not s.expanded and not s.overflow and info.desc.text==descriptions.short,'switch item recalculates collapse eligibility')
check(key(cc,209,1)=='native','fitting hint does not intercept page keys')
info:Update(nil,'long');info.owner={IsShown=function()return false end};callback()
check(not info:IsShown() and not s.parts:IsShown() and not s.expanded,'owner close clears state')
print('PASS tooltip '..n..' focused checks')
