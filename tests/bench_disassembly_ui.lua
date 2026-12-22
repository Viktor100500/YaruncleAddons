-- View contract test: uses an explicit native UI double, never touches a save.
-- Run from repository root: luajit tests/bench_disassembly_ui.lua
trio_search_lists=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_search_lists.script')),trio_search_lists)()
local function window()
 local w={shown=true,enabled=true,text='',children={},items={},callbacks={},color=0}
 function w:AttachChild(c) self.children[#self.children+1]=c end
 function w:Show(v) self.shown=v end
 function w:IsShown() return self.shown end
 function w:Enable(v) self.enabled=v end
 function w:GetText() return self.text end
 function w:SetText(v) self.text=v end
 function w:SetEllipsis(v) self.ellipsis=v end
 function w:SetTextColor(v) self.color=v end
 function w:TextControl() return self end
 function w:GetTextItem() return self end
 function w:ShowSelectedItem(v) self.highlight=v end
 function w:Register(c,id) self.callbacks[id]={control=c} end
 function w:AddCallback(id,event,fn) self.callbacks[id].fn=fn end
 function w:Clear() self.items={} end
 function w:RemoveAll() self.items={}; self.selected=nil end
 function w:ClearList() self.items={} end
 function w:AddItem(label,id) self.items[#self.items+1]={label=label,id=id} end
 function w:SetCurrentIdx(i) self.current=i end
 function w:CurrentID() return self.items[self.current+1].id end
 function w:AddExistingItem(c) self.items[#self.items+1]=c end
 function w:AddWindow(c,auto_delete)
  assert(not (auto_delete and c.lua_owned),'scroll view and Lua cannot both own the same row')
  self.items[#self.items+1]=c
 end
 function w:GetSelectedItem() return self.items[self.selected] end
 return w
end
CUIScriptWnd=window; CUIListBoxItem=window
function CUIStatic() local c=window(); c.lua_owned=true; return c end
function class(name)
 return function(base)
  local cls={}; cls.__index=cls
  setmetatable(cls,{__call=function(_,...) local o=base(); setmetatable(o,cls); cls.__init(o,...); return o end})
  _G[name]=cls
 end
end
function super() end
local nodes={}
function CScriptXmlInit()
 return {ParseFile=function(_,file) assert(file=='trio_bench_disassembly.xml') end,
 InitWindow=function(_,key,_,w) nodes[key]=w end,
 InitStatic=function(_,key,parent)
  local w=window(); nodes[key]=w
  -- ScriptXMLInit attaches native rows to a scroll view's pad automatically.
  if parent and parent.scroll then parent:AddWindow(w,true)
  elseif parent then parent:AttachChild(w) end
  return w
 end,
 InitEditBox=function(_,key,parent) local w=window(); parent:AttachChild(w); return w end,
 InitTextWnd=function(_,key,parent) local w=window(); nodes[key]=w; if parent then parent:AttachChild(w) end; return w end,
 InitListBox=function(_,key,parent) local w=window(); nodes[key]=w; parent:AttachChild(w); return w end,
 InitScrollView=function(_,key,parent) local w=window(); w.scroll=true; nodes[key]=w; parent:AttachChild(w); return w end,
 InitComboBox=function(_,key,parent) local w=window(); nodes[key]=w; parent:AttachChild(w); return w end,
 Init3tButton=function(_,key,parent) local w=window(); nodes[key]=w; parent:AttachChild(w); return w end}
end
ui_events={BUTTON_CLICKED=1,LIST_ITEM_CLICKED=2,LIST_ITEM_SELECT=3}
function GetARGB(a,r,g,b) return a+r+g+b end
function IsItem(kind,sec) return kind=='ammo' and sec=='ammo' end
game={translate_string=function(key) return key end}
ui_item={get_sec_name=function(sec) return 'Name '..sec end}
local icons={}
utils_xml={set_icon=function(sec,hidden,temp,image) icons[#icons+1]=sec; image:Show(true) end}
local env=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_bench_disassembly.script')),env)()
-- Engine modules have their own namespaces; class() exports into global table
-- in this double so the module can resolve its newly declared row class.
local owner={dialog=window()}; local spent,backs={},0
local view=env.create(owner,function(row) spent[#spent+1]=row end,function() backs=backs+1 end)
local checks=0
local function check(value,why) assert(value,why); checks=checks+1 end
local function click(key) view.panel.callbacks['trio_disassembly_'..key].fn() end
local a={id=11,sec='knife',owner=0,source='Backpack',cond=.9}
local b={id=12,sec='knife',owner=9,source='Box',cond=.4}
local function row(id,sec,owner,tool)
 return {item={id=id,sec=sec,source=owner==0 and 'Backpack' or 'Box',owner=owner,cond=.67,rounds=sec=='ammo' and 15 or nil},tool=tool,tools=tool and {a,b} or {},outputs={{sec='part',amount=2}},random=true,rate=.4}
end
local rows={row(1,'weapon',9,a),row(2,'ammo',0,a),row(3,'ammo',9,a),row(4,'junk',0)}
check(not view.panel.shown,'initially hidden')
local well_index,name_index
for i,child in ipairs(view.panel.children) do
 if child==nodes.tool_well then well_index=i elseif child==nodes.tool_name then name_index=i end
end
check(well_index<name_index,'well is behind tool text')
view:open(rows,nil)
check(view.panel.shown and #view.visible==4,'standalone includes equipment and ammo')
check(not view.recipe.shown and not view.missing.shown,'standalone has no recipe labels')
check(view.back.text=='st_trio_disassembly_back','standalone back')
check(not view.breakdown.enabled,'explicit selection required')
view.search:SetText('aMMo');view:update_search()
check(#view.visible==2 and view.clear.shown,'folded name query')
click('filter_items');check(view.empty.shown and #view.visible==0,'empty intersection')
click('filter_ammo');view.list.selected=2;click('list')
check(view.selected==rows[3] and view.tool_state.text:find('Backpack  90%%'),'choose after category change, tool source separated')
view.search:SetText('[');view:update_search()
check(view.empty.shown and not view.selected,'literal query clears previous selection')
click('clear');click('filter_all');check(#view.visible==4 and not view.clear.shown,'clear query')
view.list.selected=3; click('list')
check(view.selected==rows[3] and view.breakdown.enabled,'concrete pack selected')
check(#view.outputs.items==1 and icons[#icons]=='part','real output icon rendered')
rows[1].outputs={{sec='cloth',amount=1},{sec='metal',amount=3}}
for _,idx in ipairs({1,3,1,3}) do
 view.list.selected=idx; click('list'); collectgarbage('collect')
 local expected=rows[idx].outputs
 check(#view.outputs.items==#expected and view.outputs.items[#expected]==nodes.output_row
  and nodes.output_name.text=='Name '..expected[#expected].sec,'replace native output rows on selection')
end
click('change'); check(view.selected.tool==b,'select alternate exact tool')
click('breakdown'); check(spent[1]==rows[3] and spent[1].tool==b,'callback receives exact pack and tool')
view:busy(true)
click('change'); click('breakdown'); click('back'); click('filter_items')
check(#spent==1 and backs==0 and view.category=='all' and rows[3].tool==b,'busy prevents callbacks and selection')
check(not view.sources.enabled and not view.change.enabled and not view.back.enabled,'busy disables controls')
view:error('Changed'); check(view.message.text=='Changed','adapter error shown')
view:busy(false)
click('filter_items'); check(#view.visible==2 and view.visible[1]==rows[1],'items filter')
check(not view.breakdown.enabled,'filter clears stale concrete selection')
click('filter_ammo'); check(#view.visible==2 and view.visible[1]==rows[2],'ammo filter')
view.sources:SetCurrentIdx(1); click('sources') -- first source owner=9
check(#view.visible==1 and view.visible[1]==rows[3],'source and category compose')
view.sources:SetCurrentIdx(2); click('sources')
check(view.source_id==0 and #view.visible==1 and view.visible[1]==rows[2],'backpack owner zero is not all')
check(nodes.row_source.text=='Backpack' and not nodes.row_state.text:find('Backpack',1,true),'source has its own row line')
view.sources:SetCurrentIdx(0); click('sources')
check(#view.visible==2,'all sources restored')
click('filter_items'); view.list.selected=2; click('list')
check(not view.breakdown.enabled and not view.change.enabled,'no tool cannot disassemble')
check(view.tool_name.text=='st_trio_disassembly_no_tool','no tool empty state')
click('back'); check(backs==1,'return callback')
view:open(rows,{recipe='Recipe',material='Cases',missing=2})
check(view.recipe.shown and view.missing.shown and view.missing.text:find('Cases',1,true),'ingredient context')
check(view.back.text=='st_trio_disassembly_recipe_back','return to recipe caption')
view:open(rows,{recipe='Recipe',material='Cases',missing=0})
check(not view.missing.shown,'zero shortage hidden')
view:open({},nil); check(view.empty.shown and not view.breakdown.enabled,'empty standalone')
view:close(); click('breakdown'); check(not view.panel.shown and #spent==1,'close removes actionable selection')
print('PASS '..checks..' disassembly view checks')
