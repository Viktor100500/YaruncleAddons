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
 SetTextAlignment=function(s,a)s.align=a end,
 AdjustHeightToText=function(s)
  local lines=0
  for line in (s.text:gsub('%%c%[.-%]','')..'\\n'):gmatch('(.-)\\n') do lines=lines+math.max(1,math.ceil(#line/50)) end
  s.h=20*lines
 end,IsCursorOverWindow=function()return true end}
end
local raw=('one two three four five six seven eight nine ten '):rep(60)
local features='\\n%c[255,100,200,100]Features: complete technical values\\nPower 100%'
local cut_features=features:sub(3)
local descriptions={long=raw..features,short='A short sleeping bag.'}
descriptions.st_craft_used_for='%c[d_orange] \149 %c[pda_white]Used for crafting:%c[ui_gray_2]'
game={translate_string=function(k)return ({st_trio_tooltip_ellipsis='...',st_trio_tooltip_toggle='Expand / hide - PgDn'})[k] or descriptions[k] or k end}
ini_sys={r_string_ex=function(_,sec,k)
 assert(sec,'ini lookup without a section')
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
local hint='%c[yellow]Expand / hide - PgDn'
check(short=='Condition 67%\\none two three four five...\\n'..hint..'\\n%c[default]'..cut_features..'\\nGenerated suffix','only five lore words; header/features/generated footer byte intact')
local gun='Model-2 - compact 9-mm automatic weapon, built in 1999'
check(shortened('%c[ui_gray_2]'..gun..'\\nNext',gun)==
 '%c[ui_gray_2]Model-2 - compact 9-mm automatic weapon...\\n'..hint..'\\n%c[ui_gray_2]Next',
 'standalone dash is not a word and yellow ends at the end of the prompt')
check(shortened(full,'missing')==full,'unknown formatter never truncates technical data')
-- Synthetic prose with the game's single-byte quote/ellipsis encoding.
local punctuated='one two three four \171five\187. six seven'..features
local translate=game.translate_string
game.translate_string=function(k)return k=='st_trio_tooltip_ellipsis' and '\133' or translate(k)end
check(shortened('Header\\n'..punctuated..'\\nFooter',punctuated)==
 'Header\\none two three four \171five\187\133\\n'..hint..'\\n%c[default]'..cut_features..'\\nFooter',
 'sentence dot removed before one ellipsis; closing quote, header and technical suffix retained')
game.translate_string=translate
-- Shape of the installed Remington 700 text: literal \n between lore paragraphs,
-- then a blank paragraph and tagged data lines with real line feeds and tabs.
local lore='one two three four five six.\\nSecond lore paragraph.\\nThird lore paragraph.'
local data='\\n \\n\n\t\t%c[0,255,255,255]PRODUCTION:\\n\n\t\t%c[d_cyan] \149 Country\\n\n\t\t%c[d_orange] \149 Penetration +5\\n'
check(shortened('State\\n'..lore..data..'Footer',lore..data)==
 'State\\none two three four five...\\n'..hint..'\\n%c[default]'..data:sub(3)..'Footer',
 'every later lore paragraph is cut, the whole data block stays with its blank line')
check(shortened('one two three\\nmore lore\\nstill lore','one two three\\nmore lore\\nstill lore')==
 'one two three...\\n'..hint..'%c[default]','lore-only description leaves start and hint')
local lf='one two three four five six\nsecond paragraph\\n\149 Data'
check(shortened(lf,lf)=='one two three four five...\\n'..hint..'\\n%c[default]\149 Data',
 'a real line feed also ends the first paragraph')
local compat='%c[0,255,255,255]COMPATIBILITY:\\n%c[d_cyan] \149 %c[ui_gray_2] 5.45mm\\n Silencer modified for this round.'
check(shortened(compat,compat)==compat,'a text that opens with data is never cut')
local tagged='%c[ui_gray_2]one two three four five six.\\nMore lore: in prose.\\n%c[ui_gray_1]TRAILERS:\\nplain row'
check(shortened(tagged,tagged)=='%c[ui_gray_2]one two three four five...\\n'..hint..
 '\\n%c[ui_gray_2]%c[ui_gray_1]TRAILERS:\\nplain row','tagged prose collapses; a tagged heading starts the data')
local typo='one two three.\\n \\n\n\t\t%%c[ui_gray_1]SPECS:\\nrow'
check(shortened(typo,typo):find('SPECS:',1,true),'doubled percent heading is kept')
local blankstart='\\n \\n%c[ui_gray_1]one two three four five six.\\n \\nMore lore.'
check(shortened(blankstart,blankstart)=='\\n \\n%c[ui_gray_1]one two three four five...\\n'..hint..'%c[ui_gray_1]',
 'leading empty lines keep the start of the text')
local bonus='one two three.\\nSecond.\n\t\t\\n\n\t\t%c[0,209,172,56]Damage reduction +5%\\n'
check(shortened(bonus,bonus):find('reduction +5%',1,true) and not shortened(bonus,bonus):find('Second',1,true),
 'a tagged percent bonus is item data')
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
  if s.switching then
   -- Native Pass resets the previous ID; an outer extension can already
   -- re-show the dialog before the next update populates the new fields.
   s:Reset();s:Show(false);s:Show(true);return
  end
  if s.section~=sec then s.desc:SetText(game.translate_string(sec)) end
  s.section=sec;s:Show(true)
 end,
 Reset=function(s)s.section=nil end,
 Show=function(s,v)
  if not v then
   s.stats_dialog:Show(false)
   if s.ammo then s.ammo:Show(false) end
  end
  s.dialog:Show(v)
 end,IsShown=function(s)return s.dialog:IsShown()end}}
DIK_keys={DIK_NEXT=209,DIK_PRIOR=201};ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=0,WINDOW_KEY_HOLD=2}
GetCursorPosition=function()return {x=1010,y=750}end
local sheet={AddText=function(_,xml,path,offset,text)return text,offset end}
ui_itm_details={UIItemSheet=sheet}
function utils_ui.UIInfoItem:MovePartsRightVertical()
 self.parts.x,self.parts.w,self.parts_txt.align=300,100,2
end
function utils_ui.UIInfoItem:SyncRecipesText(vertical,cont,header)
 local text=game.translate_string(header):gsub('%%c%[.-%]',''):gsub('^%s*','')
 self[cont..'_txt']:SetText(text)
end
install()
local c=utils_ui.UIInfoItem
local info=setmetatable({},{__index=c});info:__init();info:Update(nil,'short')
local s=info._trio_tooltip
check(not s.overflow and info.desc.text==descriptions.short,'fitting hint leaves native description intact')
check(s.cc.grid_size==35 and s.cc.grid_line==5 and s.cc.disable_stack and #s.cc.list==3,'native Details grid and individual quantity icons')
check(info.recipes_txt.align==2 and info.recipes_txt.x*2+info.recipes_txt.w==info.frame.w,'craft caption centred on full card')
check(info.recipes.y==info.recipes_txt.y+info.recipes_txt.h+4,'caption above actual icon block')
check(s.caption.y==info.recipes.y+240+10,'composition follows last row including tall mattress')
check(s.parts.y==s.caption.y+s.caption.h+4 and info.frame.h==s.parts.y+240+10,'final height uses real renderer extent')
local h,cy=info.frame.h,s.caption.y
info:Update(nil,'short')
check(info.frame.h==h and s.caption.y==cy and s.cc.calls==1,'same item early return does not accumulate geometry or recreate icons')
info:Update(nil,'long')
check(s.overflow and not s.expanded and info.desc.text:find('one two three four five...',1,true),'overflow automatically collapses lore')
check(info.desc.text:find(cut_features,1,true) and not s.parts:IsShown(),'features retained and empty composition removed')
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
-- The original full-height overflow fallback would put the grid in a
-- narrow right column. Preserve all five cells and measure an uneven row.
local guninfo=setmetatable({},{__index=c});guninfo:__init()
guninfo.recipes:Show(false)
guninfo.stats_dialog:Show(true);guninfo.stats_dialog.h=360
guninfo.ammo=wnd(350,110)
guninfo.parts,guninfo.parts_txt=wnd(456,1000),wnd(456,35,'Parts')
local parts=container();guninfo.CC.part=parts;parts.row_end=2;parts.prof.h=40
parts.cell={}
for i=1,6 do
 local w=wnd(32,i==3 and 76 or 35);w.y=i==6 and 900 or 5
 parts.cell[i]={cell=w,IsShown=function(row)return row.cell.shown end}
 if i==6 then w:Show(false) end
end
guninfo:MovePartsRightVertical()
guninfo:Update(nil,'long')
local gs=guninfo._trio_tooltip
check(gs.overflow and not gs.expanded and guninfo.desc.text:find(hint,1,true),'folded, only prompt yellow')
check(guninfo.parts.x==guninfo.desc.x and guninfo.parts_txt.x==guninfo.desc.x and
 guninfo.parts.w==456 and guninfo.parts_txt.align==0,'left aligned, wide native parts grid')
check(guninfo.parts.h==81 and guninfo.parts.y+81<=guninfo.frame.h and
 guninfo.dialog.y+guninfo.frame.h<=768,'tallest visible part is above the bottom of the screen')
check(guninfo.ammo.y>=guninfo.stats_dialog.y+360 and guninfo.parts_txt.y>=guninfo.ammo.y+110,'no stats/ammo overlap')
local h0=gs.height
check(toggle(guninfo) and gs.height>768 and not guninfo.desc.text:find('PgDn',1,true),'expanded prose can exceed screen')
check(toggle(guninfo) and gs.height==h0 and guninfo.parts.h==81,'re-folded geometry stable')
local heading=descriptions.st_craft_used_for
local other='\149 Other'
local tx,offset=sheet:AddText(nil,'caption',15,other..heading..other)
check(tx==other..'%c[d_orange]%c[pda_white]Used for crafting:%c[ui_gray_2]'..other and offset==15,
 'only the exact localized crafting heading changes; markers on both sides preserved')
local x0=guninfo.recipes_txt.x
guninfo:SyncRecipesText(false,'recipes','st_craft_used_for')
check(guninfo.recipes_txt.text=='Used for crafting:' and guninfo.recipes_txt.x==x0,'same left alignment, no crafting bullet')
guninfo:SyncRecipesText(false,'recipes',other)
check(guninfo.recipes_txt.text==other,'unlocks and other bullets untouched')
guninfo.switching=true
guninfo:Update(nil,'short')
check(not guninfo:IsShown() and not gs.key and not gs.overflow,'transition has no stale card and no INI read')
guninfo.switching=false
guninfo:Update(nil,'short')
check(guninfo:IsShown() and guninfo.section=='short' and guninfo.desc.text==descriptions.short,
 'next native update loads the new description after the transient reset')
print('PASS tooltip '..n..' focused checks')
