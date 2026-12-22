-- luajit tests/favorites.lua: state roundtrip and shared renderer contracts.
local checks=0
local function check(v,msg) checks=checks+1;assert(v,msg) end
local function module(path,env)
 local f=assert(loadfile('gamedata/scripts/'..path..'.script'));setfenv(f,env);f();return env
end
local env=setmetatable({},{__index=_G})
env.ini_sys={section_exist=function(_,s)return s=='wire' or s=='wire_worn' or s=='kit' end}
env.trio_favorites=env
local state=module('trio_favorites',env)
check(not state.has('wire') and not state.has(nil),'empty/missing keys false')
check(state.toggle('wire') and not state.has('wire_worn'),'exact sections only')
check(not state.toggle('missing') and not state.toggle(123),'invalid keys rejected')
local saved={};state.save_state(saved);state.toggle('wire')
check(saved.trio_favorites_v1.wire,'save snapshot detached')
local file=os.tmpname();local f=assert(io.open(file,'w'))
-- Serialize the actual saved map, reopen it, recreate the module.
f:write('return {trio_favorites_v1={')
for sec,v in pairs(saved.trio_favorites_v1) do f:write(string.format('[%q]=%s,',sec,tostring(v))) end
f:write('}}');f:close();local restored=assert(loadfile(file))();os.remove(file)
env=setmetatable({ini_sys=env.ini_sys},{__index=_G});env.trio_favorites=env
state=module('trio_favorites',env);state.load_state(restored)
check(state.has('wire'),'state survives reopened data and fresh module')
restored.trio_favorites_v1.wire=nil;check(state.has('wire'),'loaded copy detached')
local function wnd(w,h)
 return {w=w or 40,h=h or 40,shown=true,children={},GetWidth=function(s)return s.w end,GetHeight=function(s)return s.h end,
 GetWndPos=function(s)return {x=s.x or 0,y=s.y or 0}end,
 SetWndSize=function(s,p)s.w,s.h=p.x,p.y end,
 SetWndPos=function(s,p)s.x,s.y=p.x,p.y end,Show=function(s,v)s.shown=v end,IsShown=function(s)return s.shown end}
end
env.vector2=function()return {set=function(s,x,y)s.x,s.y=x,y;return s end}end
-- One stock texture, and one overlay even after a native layer refresh.
local xf=assert(io.open('gamedata/configs/ui/ui_trio_favorites.xml'))
local texture=xf:read('*a'):match('<texture>(.-)</texture>');xf:close()
check(texture==[[ui\sortingplus\icon-favourite]],'SortingPlus icon')
local xmlcount=0
env.CScriptXmlInit=function()return {ParseFile=function(_,file)check(file=='ui_trio_favorites.xml','own UI')end,
 InitStatic=function(_,path,parent)assert(path=='star');local w=wnd();parent.children[#parent.children+1]=w;xmlcount=xmlcount+1;return w end}end
env.rax_icon_layers={add_texture_layer=function(_,layer)layer:Show(true)end}
local native=0
local cls={Set=function(s,sec)native=native+1;if sec=='invalid' then return false end;s.section=sec;s:Update();return true end,
 Update=function()return true end,Reset=function(s)s.section=nil end}
local function ci()return setmetatable({cell=wnd()},{__index=cls})end
env.utils_ui={UICellItem=cls}
env.utils_xml={screen_ratio=function()return .8 end,set_icon=function(sec,hidden,temp,box)box:Show(sec~=nil)end,set_upgr_icon=function()end}
local repair={Reset=function()end,ListPartScheme=function(s)env.utils_xml.set_icon('kit',false,nil,s.itm_ico[1])end}
local craft={UpdateItem=function()native=native+1 end}
env.ui_workshop={UIWorkshopRepair=repair,UIWorkshopCraft=craft}
local ui=setmetatable({},{__index=env});env.trio_favorites_ui=ui
module('trio_favorites_ui',ui);ui.install();ui.install()
local a,b,c,d=ci(),ci(),ci(),ci();a.ID=1;a.condition=.2;b.ID=2;b.condition=.9;c.showcase=1
for _,s in ipairs({a,b,c}) do s:Set('wire') end;d:Set('wire_worn')
local function badge(w)return w.children[1]end
check(badge(a.cell).shown and badge(b.cell).shown and badge(c.cell).shown,'all same-section instances/showcase')
check(#d.cell.children==0,'unmarked sections allocate no badge')
local function clearance(w,label,static)
 local b=assert(badge(w));local eps=1e-6
 -- 14 upper units: count + DURA/MIL; 12 lower: condition + stock symbols.
 local top,bottom=14,12
 if w.h<35 then top,bottom=w.h*.4,w.h*12/35 end
 if static then top,bottom=w.h*.18,w.h*.18 end
 check(b.h>0 and math.abs(b.w/b.h-.8)<eps and b.x>=0 and b.x+b.w<=w.w+eps and b.y>=top-eps and b.y+b.h<=w.h-bottom+eps,label..' free middle band')
 check(#w.children==1,label..' single badge')
end
check(badge(a.cell).x==1 and badge(a.cell).y==14,'left middle placement')
clearance(a.cell,'40 cell')
-- Resizing/reuse must rescale from XML once, without accumulating shrinkage.
for _,size in ipairs({{28,35},{32,40},{64,80},{112,140},{16,20},{24,30},{32,40}}) do
 a.cell.w,a.cell.h=size[1],size[2];a:Set('wire');clearance(a.cell,'resized cell')
end
check(badge(a.cell).h==14,'reuse restores original badge size')
local count,before=xmlcount,native
check(not state.toggle('wire'),'toggle returns new false')
check(not badge(a.cell).shown and not badge(b.cell).shown and not badge(c.cell).shown,'immediate removal everywhere')
check(native==before and xmlcount==count,'no rebuild or allocation on removal')
clearance(a.cell,'removed badge retains safe geometry')
a:Reset();state.toggle('wire');check(not badge(a.cell).shown,'reset stays empty')
a:Set('wire_worn');check(not badge(a.cell).shown,'reused cell clears star')
a:Set('wire');check(badge(a.cell).shown,'reused marked cell shown');clearance(a.cell,'reused marked cell')
a:Set('invalid');state.toggle('kit');check(not badge(a.cell).shown,'failed Set no stale resurrection')
local box=wnd(60);env.utils_xml.set_icon('wire',false,nil,box);check(badge(box).shown,'static preview adapter');clearance(box,'static preview',true)
box.w,box.h=16,20;env.utils_xml.set_icon('wire',false,nil,box);clearance(box,'short static preview',true)
env.utils_xml.set_icon('wire_worn',false,nil,box);check(not badge(box).shown,'reused static clears star')
env.utils_xml.set_upgr_icon({section=function()return 'wire' end},'wire_worn',box,nil)
check(badge(box).shown,'upgraded preview exact object section')
local r={itm_ico={box,wnd()}};repair.ListPartScheme(r);check(badge(box).shown,'repair slot kit')
repair.Reset(r);check(not badge(box).shown,'repair disabled placeholder clear')
local recipe={itm_ico={wnd()},itm_ico_r=wnd(),itm_ico_t=wnd()}
craft.UpdateItem(recipe,1,'wire',1,false);check(badge(recipe.itm_ico[1]).shown,'recipe ingredient')
craft.UpdateItem(recipe,nil,'wire',1,true,1,'kit')
check(badge(recipe.itm_ico_r).shown and badge(recipe.itm_ico_t).shown,'recipe output and tool')
state.toggle('wire');check(not badge(recipe.itm_ico[1]).shown and not badge(recipe.itm_ico_r).shown,'recipe immediate removal')
state.load_state({});check(not badge(recipe.itm_ico_t).shown,'legacy save clears overlays')
state.load_state({trio_favorites_v1={wire=true,kit=1,missing=true}})
check(state.has('wire') and not state.has('kit') and not state.has('missing'),'load validates saved keys')
local callbacks={};env.RegisterScriptCallback=function(name,fn)callbacks[name]=fn end;state.on_game_start()
check(callbacks.save_state==state.save_state and callbacks.load_state==state.load_state,'save/load wired')
check(callbacks.actor_on_first_update==callbacks.GUI_on_show and callbacks.GUI_on_show,'late install wired')
local layer=wnd()
env.rax_icon_layers.add_texture_layer(b,layer,nil,'wire',{texture=texture})
check(not layer.shown and badge(b.cell).shown,'one visible star when native layers are on')
env.rax_icon_layers.add_texture_layer(b,layer,nil,'wire',{texture='other'})
check(layer.shown,'leave unrelated layers alone')

-- Optional: exercise actual installed SortingPlus code, including private
-- tables shared with Put All. Pass the directory containing the scripts.
if arg[1] then
 local file=assert(io.open(arg[1]..'/zzz_rax_sortingplus_mcm.script'))
 local stock=file:read('*a'):gsub('\r','');file:close()
 local src={'local favorite_itms,junk_itms,PUTALL={},{},false'}
 for fn in ('save_state load_state is_favorite set_favorite is_junk set_junk fav_menu_action junk_menu_action ActorMenu_on_item_before_move'):gmatch('%S+') do
  src[#src+1]=assert(stock:match('function '..fn..'%b().-\nend%f[%W]'),fn)
 end
 src[#src+1]=assert(stock:match('function ui_inventory.UIInventory:LMode_PutAll%b().-\nend%f[%W]'))
 local function fresh()
  local sp={rax_icon_layers={refresh=function()end},BLOCKPUTALLFAVS=true,ui_inventory={UIInventory={}}}
  setfenv(assert(loadstring(table.concat(src,'\n'))),sp)()
  env.zzz_rax_sortingplus_mcm=sp
  state=module('trio_favorites',env)
  state.on_game_start()
  return sp
 end
 local obj={section=function()return 'wire' end}
 for _,first in ipairs({true,false}) do
  local sp=fresh()
  local data={trio_favorites_v1={wire=true,kit=true},rax_favorite_itms={wire_worn='favorites'},rax_junk_itms={kit='junk'}}
  if first then state.load_state(data);sp.load_state(data) else sp.load_state(data);state.load_state(data) end
  callbacks.actor_on_first_update()
  check(sp.is_favorite('wire') and state.has('wire_worn'),'migration and existing sorting marks')
  check(not state.has('kit') and sp.is_junk('kit'),'respect prior junk exclusion')
  local function visible(want)
   for _,parent in ipairs({b.cell,c.cell,recipe.itm_ico[1],recipe.itm_ico_r}) do
    check(badge(parent).shown==want and #parent.children==1,'inventory, showcase and recipe agree')
   end
  end
  visible(true);sp.fav_menu_action(obj);visible(false)
  check(state.toggle('wire') and sp.is_favorite('wire'),'recipe writes SortingPlus')
  visible(true)
  local function put_all(enabled)
   sp.BLOCKPUTALLFAVS=enabled
   local flags={ret_value=true}
   sp.ui_inventory.UIInventory.LMode_PutAll({LMode_PutAllBase=function()
    sp.ActorMenu_on_item_before_move(flags,1,obj,'loot',1)
   end})
   return flags.ret_value
  end
  check(not put_all(true) and put_all(false),'respect Put All policy')
  sp.junk_menu_action(obj);visible(false)
  check(not state.has('wire') and sp.is_junk('wire') and put_all(true),'junk clears favorite')
  state.toggle('wire');check(not sp.is_junk('wire'),'favorite clears junk')
  local save={}
  state.save_state(save);sp.save_state(save)
  check(save.trio_favorites_v1==nil and save.rax_favorite_itms.wire=='favorites','one save key')
  sp=fresh();sp.load_state(save);state.load_state(save);callbacks.actor_on_first_update()
  b:Update();visible(true)
  check(state.has('wire') and not state.toggle('wire'),'new session can remove mark')
  visible(false)
 end
end
print('favorites: '..checks..' checks PASS')
