-- View contract test: uses an explicit native UI double, never touches a save.
-- Run from repository root: luajit tests/bench_disassembly_ui.lua
trio_search_lists=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_search_lists.script')),trio_search_lists)()
local clock=0
function time_continual() return clock end
function clamp(v,a,b) return math.max(a,math.min(b,v)) end
function vector2() return {set=function(_,x,y) return {x=x,y=y} end} end
function GetARGB(a,r,g,b) return a*16777216+r*65536+g*256+b end
local function window()
 local w={shown=true,enabled=true,text='',callbacks={},w=0,h=0}
 function w:AttachChild() end
 function w:Show(v) self.shown=v;self.enabled=v end
 function w:IsShown() return self.shown end
 function w:Enable(v) self.enabled=v end
 function w:GetText() return self.text end
 function w:SetText(v) self.text=v end
 function w:TextControl() return self end
 function w:SetWndPos(p) self.pos=p end
 function w:SetWndSize(s) self.w,self.h=s.x,s.y end
 function w:GetWidth() return 10 end
 function w:GetHeight() return self.h end
 function w:AdjustHeightToText() self.h=math.ceil(#self.text*8/self.w)*16 end
 function w:SetTextColor(v) self.color=v end
 function w:SetTextureColor(v) self.tint=v end
 function w:SetEllipsis() end
 function w:AdjustWidthToText() end
 function w:InitTexture(v) self.texture=v end
 function w:IsCursorOverWindow() return self.hover or false end
 function w:Register(c,id) self.callbacks[id]={control=c} end
 function w:AddCallback(id,_,fn) self.callbacks[id].fn=fn end
 return w
end
CUIScriptWnd=window
function class(name)
 return function(base)
  local cls={};cls.__index=cls
  setmetatable(cls,{__call=function(_,...)
   local o=base();local methods={}
   for k,v in pairs(o) do methods[k]=v end
   setmetatable(o,{__index=cls});cls.__init(o,...);return o end})
  getfenv(2)[name]=cls
 end
end
function super() end
local made={}
function CScriptXmlInit()
 local function control(_,key) local w=window();made[key]=(made[key] or 0)+1;return w end
 return {ParseFile=function(_,file) assert(file=='trio_bench_disassembly.xml') end,InitWindow=function() end,
  InitStatic=control,InitTextWnd=control,InitEditBox=control,Init3tButton=control}
end
ui_events={BUTTON_CLICKED=1,WINDOW_KEY_PRESSED=3,WINDOW_KEY_RELEASED=4}
DIK_keys={DIK_ESCAPE=1,MOUSE_1=100,MOUSE_2=101}

local worn={}
local weapons={rifle=true};local outfits={vest=true}
function IsItem(kind,sec) if kind=='ammo' and sec=='ammo' then return 30 end end
function IsWeapon(o) return weapons[o.sec] end
function IsOutfit(o) return outfits[o.sec] end
function IsHeadgear() return false end
game={translate_string=function(key) if key=='st_trio_disassembly_decimal' then return ',' end return (key:gsub('st_trio_disassembly_','')) end}
ui_item={get_sec_name=function(sec) return 'Name '..sec end}
ini_sys={r_float_ex=function() return 3.3 end}
utils_item={is_degradable=function() return false end}
utils_xml={screen_ratio=function() return .75 end,get_color_con=function(x) return x end,set_icon=function(sec,_,_,image) image.sec=sec;image:Show(true) end}
db={actor={id=function() return 0 end}}
local world={}
level={object_by_id=function(id) return world[id] end}
trio_nearby_equipped={filter=function(_,o) return worn[o:id()]==true end}
arti_jamming={is_barrel=function(s) return s=='barrel' end}
function GetItemList() return {grooming=.09,swiss_knife=.09,leatherman_tool=.025} end

local function part(sec,extra)
 local r={sec=sec,kind='part',cond=.6,chance=.8,expect=.8,min=0,max=1,random=true,removable=true}
 for k,v in pairs(extra or {}) do r[k]=v end
 return r
end
local parts={
 rifle={part('barrel',{removable=false}),part('bolt'),part('tube',{cond=-1,chance=0,expect=0,max=0,random=false,removable=false}),
  {sec='scrap',kind='scrap',chance=.2,expect=.6,min=0,max=3,random=true,removable=false}},
 vest={part('cloth',{removable=false,random=false,chance=1,expect=1})},
 ammo={{sec='powder',kind='ammo',chance=.45,expect=13.5,min=0,max=30,random=true}},
 radio={{sec='scrap',kind='item',chance=1,expect=2,min=2,max=2,random=false}},
}
trio_disassembly_model=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_disassembly_model.script')),trio_disassembly_model)()
trio_disassembly_model.details=function(o) return parts[o.sec] or {} end
trio_disassembly_model.tool_ok=function(t) return not t.breaks end

trio_bench_craft_logic={ammo_table=function() return {r_value=function() return '.001' end} end}

local bag
local function container(_,owner)
 local cc={cell={},scroll_pos=0,prof=window(),hover={idx=false}}
 cc.scroll={GetWidth=function() return 343 end}
 function cc:SetGridSpecs(size,line) self.size,self.line=size,line end
 function cc:Reset() self.cell={};self.scroll_pos=0;self.selected=nil end
 function cc:AddItem(o)
  if not self.disable_stack then
   for _,ci in ipairs(self.cell) do if ci.section==o.sec and o.sec=='radio' then ci.childs[o:id()]=1;return ci.indx end end
  end
  local ci=window();ci.ID,ci.section,ci.childs,ci.indx=o:id(),o.sec,{},#self.cell+1
  ci.ico,ci.cell=window(),window();self.cell[ci.indx]=ci;return ci.indx
 end
 function cc:Reinit(list) self:Reset();for _,o in ipairs(list) do self:AddItem(o) end end
 function cc:Scroll_Reinit() end
 function cc:Scroll_SetPos(y) self.scroll_pos=y end
 function cc:Show() end
 function cc:GetCell_ID(id,only)
  for i,ci in ipairs(self.cell) do if ci.ID==id or ci.childs[id] then if only then return i end return ci end end
 end
 function cc:On_Select(i) self.selected=i or nil end
 function cc:Update() return self.hover.idx~=false end
 function cc:OnKeyboard(dik,action) self.keys=(self.keys or 0)+1 end
 bag=cc;return cc
end
local hint
utils_ui={UICellContainer=container,UIHint=function() hint={Update=function(self,t) self.text=t end};return hint end}

local owner=window();owner.dialog=window();owner.xml=CScriptXmlInit()
local spent,strips,backs={},{},0
local env=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_bench_disassembly.script')),env)()
local view=env.create(owner,function(row) spent[#spent+1]=row end,
 function(row,list) strips[#strips+1]={row=row,parts=list} end,function() backs=backs+1 end)
local checks=0
local function check(value,why) assert(value,why);checks=checks+1 end
local function click(key) view.callbacks['trio_disassembly_'..key].fn() end
local function text(c) return c.text end

local a={id=91,sec='grooming',cond=.9};local b={id=92,sec='swiss_knife',cond=.5};local c={id=93,sec='leatherman_tool',cond=.4,breaks=true}
local function row(id,sec,owner_id,tools)
 world[id]={sec=sec,id=function() return id end,condition=function() return .46 end,section=function() return sec end}
 return {item={id=id,sec=sec,source=owner_id==0 and 'bag' or 'Box',owner=owner_id,cond=sec~='radio' and sec~='ammo' and .46 or nil,
  rounds=sec=='ammo' and 15 or nil},tools=tools or {a,b,c}}
end
local function list() return {row(1,'rifle',9),row(2,'vest',0),row(3,'ammo',0),row(4,'radio',0),row(5,'radio',0),row(6,'rifle',0,{})} end
local stock={scrap=4,bolt=1}
check(not view:IsShown(),'initially hidden')
view:open(list(),nil,stock)
check(view:IsShown() and #bag.cell==5,'all items listed, equal ones stacked')
check(bag.can_select and bag.disable_drag and not bag.disable_stack and bag.disable_info and bag.deferred==false and bag.size==35 and bag.cols==12,'grid settings: cells fill the well on 16:9')
check(not view.recipe.group.shown and view.tabs.all.button.shown and not view.chip.shown,'bench entry: tabs, no recipe')
check(not view.back.shown,'no way back to show at the bench')
check(not view.action.enabled and view.item.none.shown,'explicit selection required')
check(made.tab==5 and made.part==14 and made.comp==4,'controls created up front')
check(view.tabs.all.icon.texture=='ui_inGame2_btn_sort_all_t' and view.tabs.all.icon.tint~=view.tabs.ammo.icon.tint,'active category is brighter')
for category,glyph in pairs({all='all',weapon='weapon',outfit='outfit',ammo='ammo',misc='utility'}) do
 check(view.tabs[category].icon.texture=='ui_inGame2_btn_sort_'..glyph..'_t','white sorter glyph: '..category)
end

view.search:SetText('aMMo');view:update()
check(#bag.cell==1 and view.clear.shown and not view.placeholder.shown,'folded name query')
click('tab_weapon');check(#bag.cell==0 and view.empty.shown,'empty intersection')
click('tab_ammo');view:On_CC_Mouse1(nil,1)
check(view.chosen==3 and view.action.enabled and text(view.action)=='breakdown','choose after category change')
view.search:SetText('[');view:update()
check(view.empty.shown and not view.chosen and not view.action.enabled,'literal query drops the hidden choice')
click('clear');click('tab_all');check(#bag.cell==5 and not view.clear.shown,'clear query')
click('tab_outfit');check(#bag.cell==1 and bag.cell[1].ID==2,'armour tab')
click('tab_misc');check(#bag.cell==1 and bag.cell[1].ID==4,'everything else tab')
click('tab_all')
check(bag.cell[5].ico.tint==GetARGB(255,255,255,255),'a removable part keeps a toolless weapon bright')

view:choose(1)
check(text(view.action)=='breakdown_all' and view.item.source.text=='Box' and view.item.line.text=='46 %   3,30 kg','item card')
worn[1]=true;view:choose(2);check(view.item.source.text=='actor','backpack source')
worn[2]=true;view:render();check(view.item.source.text=='equipped','worn source')
view:choose(1)
local cells=view.parts.cells
check(cells[1].name.text=='Name barrel' and cells[2].amount.text=='60%' and cells[1].bg.shown and cells[3].amount.shown==false,'parts: percentages and gone part')
check(cells[4].amount.shown and cells[4].amount.text=='0-3' and cells[5].name.shown==false,'random amount, rest hidden')
check(made['workshop:repair:pic_item_1_b']==14 and cells[4].amount.pos.y+cells[4].amount.h<=cells[4].name.pos.y,'native slot, quantity separate from name')
check(cells[1].name.pos.y+cells[1].name.h<=cells[3].hit.pos.y,'caption fits before next row')
ui_item.get_sec_name=function(sec) return 'Supercharger with Hammer from Double-barreled shotgun and especially long localized name '..sec end
view:render()
check(cells[1].name.text:sub(-2)=='..' and math.ceil(#cells[1].name.text*8/cells[1].name.w)*16<=cells[1].name.h,'measured name fits')
ui_item.get_sec_name=function(sec) return 'Name '..sec end
view:render()
check(view.tool.name.text=='Name grooming' and view.tool.change.shown,'first fitting kit')
click('change');check(view.tool.name.text=='Name swiss_knife','cycles the kits')
click('change');check(view.tool.name.text=='Name grooming','a kit that would break is skipped')
click('change');click('action')
check(spent[1].item.id==1 and spent[1].tool==b,'callback receives the exact item and kit')
view:busy(true)
local before=view.category
click('change');click('action');click('back');click('tab_ammo');click('part_2');view:choose(2)
check(#spent==1 and backs==0 and view.category==before and view.chosen==1 and not next(view.marks),'busy prevents callbacks and selection')
check(not view.action.enabled and not view.back.enabled and not view.tool.change.enabled and not view.search.enabled,'busy disables controls')
check(view:key(100,3)==false and not bag.keys,'busy ignores the grid mouse')
view:error('Changed');view:busy(false)
check(view.got_text.shown and view.got_text.text=='Changed' and view.chosen==1,'adapter error shown, choice kept')

click('part_2')
check(view.marks.bolt and text(view.action)=='strip' and view.action.enabled and view.tool.note.text=='tool_free','mark a removable part')
check(cells[2].frame.shown and not cells[1].frame.shown and view.tool.change.shown==false,'marked frame, no tool')
click('part_2');check(not view.marks.bolt and text(view.action)=='breakdown_all','second click unmarks')
click('part_2');click('action')
check(strips[1].row.item.id==1 and #strips[1].parts==1 and strips[1].parts[1]=='bolt','strip gets the marked parts')
view:open(list(),nil,stock)
view:result({target_sec='rifle',rows={{sec='bolt',n=1,cond=.6}}})
check(view.chosen==nil and not view.action.enabled,'nothing stays chosen after a strip')
check(view.got_title.text:find('got',1,true) and view.got_title.text:find('Name rifle',1,true) and view.got_cells[1].icon.image.sec=='bolt' and not view.got_cells[2].area.shown,'result strip')
click('action');check(#strips==1 and #spent==1,'a second press does nothing')

view:choose(4);click('action')
check(spent[2].item.id==4 and not view.got,'the next action clears the result')
local rest=list();table.remove(rest,4)
view:open(rest,nil,stock);view:result({target_sec='radio',rows={}})
check(view.chosen==5 and view.action.enabled,'the next of the same stack stays chosen')
check(view.got_title.text=='nothing' and view.got_title.shown,'nothing came')
view:open(list(),nil,stock);view:choose(2);view.did='break';view:result({target_sec='vest',rows={},message='%c[255,1,2,3]hold the key'})
check(view.chosen==2 and view.got_text.text=='hold the key','refused gate: text without colour codes, choice kept')

click('part_1')
check(view.filter=='cloth' and view.chip.shown and not view.tabs.all.button.shown and view.chip_name.text=='Name cloth','click on another part filters')
check(#bag.cell==1,'bag filtered by yield')
click('chip_clear');check(not view.filter and #bag.cell==5,'chip removes the filter')
view:choose(1);view.parts.cells[2].hit.hover=true
check(view:key(101,3)==true and view.filter=='bolt','right click filters by a removable part')
view.parts.cells[2].hit.hover=false
view:set_filter(nil);view:choose(1);view.parts.cells[4].hit.hover=true;view:key(101,3);view.parts.cells[4].hit.hover=false
check(view.filter=='scrap' and #bag.cell==3 and bag.cell[1].ID==4,'best yield first')
view:update()
check(bag.cell[1]._trio_yield.text=='+2' and bag.cell[2]._trio_yield.text=='0-3','yield badges')

view.search:SetText('rifle');view:update();view:choose(6);bag.scroll_pos=38;view.got={sec='rifle',rows={}}
view:open(list(),nil,stock)
check(view.filter=='scrap' and view.query=='rifle' and view.chosen==6 and bag.scroll_pos==38 and view.got,'refresh keeps filter, search, scroll, choice and result')
view:open({row(1,'rifle',9)},nil,stock)
check(view.chosen==nil,'a vanished item is not replaced')
view.search:SetText('');view:set_filter(nil);view:open(list(),nil,stock)

view:choose(2);bag.hover.idx=1;view:update()
check(view.viewed.item.id==1 and view.item.name.text=='Name rifle' and view.chosen==2,'hover shows the item at once')
bag.hover.idx=false;view:update();check(view.viewed.item.id==2,'leaving returns to the chosen one')
view:choose(1);view.parts.cells[2].hit.hover=true;view:update()
check(hint.text:find('Name bolt\\ncondition: 60 %\\nchance: 80 %\\nhave: 1\\nclick_take\\nrclick_find',1,true),'part hover text')
view.parts.cells[2].hit.hover=false;view.parts.cells[1].hit.hover=true;view:update()
check(hint.text:find('barrel',1,true) and hint.text:find('click_find',1,true),'barrel only by full disassembly')
view.parts.cells[1].hit.hover=false;view:choose(2)
view:choose(1);view:choose(6);view:render()
check(cells[2].amount.text=='60%' and cells[2].amount.color==60,'uses repair condition colour')
view:choose(6);view.marks={};view:set_category('weapon');view.parts.cells[1].hit.hover=false
world[6].sec='vest';view.rows[6].details,view.rows[6].fit=nil,nil;view:render()
check(view.tool.note.text=='need_tool','no kit at all')
world[6].sec='rifle';view.rows[6].tools={c};view.rows[6].fit=nil;view:render()
check(view.tool.note.text=='tool_breaks' and not view.action.enabled,'every kit would break')

view:close()
local context={sec='detector',filter='scrap',components={{sec='scrap',need=4,have=2},{sec='radio',need=1,have=2}}}
view:open(list(),context,stock)
check(view.filter=='scrap' and view.recipe.group.shown and view.recipe.name.text=='Name detector','opened from a recipe component')
check(view.back.shown and view.back.text=='recipe_back' and view.item.group.pos.y==134 and view.parts.group.pos.y==214,'recipe layout')
local comps=view.recipe.comps
check(comps[1].count.text=='2/4' and comps[2].count.text=='2/1' and not comps[3].count.shown,'component counts')
view:choose(4)
check(comps[1].ahead.to==1 and comps[1].have.to==.5 and comps[2].loss.to==1 and comps[2].have.to==1,'forecast and own loss')
click('comp_1');check(not view.filter,'component again removes the filter')
click('comp_2');check(view.filter=='radio','component filters')
click('back');check(backs==1,'return callback')
view:open({},nil,{});view:close();view:open({},nil,{})
check(view.empty.shown and not view.action.enabled and not view.back.shown,'empty bench page')
view:close();click('action')
check(not view:IsShown() and #spent==2 and #strips==1 and view:key(100,3)==false,'close removes actionable selection')
print('PASS '..checks..' disassembly view checks')
