-- A client's releases reach it after the one native refresh. The open recipe
-- must recount when they do, and nothing may be spent twice in between.
-- Run from the repository root: luajit tests/bench_craft_recount.lua
local function noop() end
local clock,world,shown,created=0,{},nil,0
function time_continual() return clock end
function printf() end
function SYS_GetParam() end
local info={rag={},rounds={box=10}}
function IsItem(k,s,o) local d=info[s or o:section()] or {}; if k=='ammo' then return d.box elseif k=='multiuse' then return d.uses end end
local actor={id=function() return 0 end,alive=function() return true end}
function actor:iterate_inventory(f) for _,o in pairs(world) do f(self,o) end end
db={actor=actor}
level={name=function() return 'l' end,object_by_id=function(id) return world[id] end}
local function object(id,sec,rounds)
 world[id]={id=function() return id end,section=function() return sec end,parent=function() return actor end,
  condition=function() return 1 end,ammo_get_count=function() return rounds end}
end
trio_nearby_storage={scan=function() return {items={}} end}
local function raw()
 local inv={items={}}
 for id,o in pairs(world) do inv.items[id]={id=id,sec=o:section()} end
 return inv
end
local recipe={sec='thing',tool=1,{'rag',1},{'rounds',5}}
trio_bench_craft_logic={scan=raw,toolkits=function() return {true} end,validate=function() return true end,
 plan=function() local cost={}
  if world[1] then cost[#cost+1]={item={id=1,sec='rag',owner=0},count=1,stock=1} end
  if world[2] then cost[#cost+1]={item={id=2,sec='rounds',owner=0},count=5,stock=10,ammo=true} end
  return {recipe=recipe,cost=cost,missing=#cost<2} end}
trio_bench_craft_ui={paint=noop,close=noop,reset=noop,hide_background=noop,init=function(w) w._bench_ui={} end,attach_disassembly=noop}
trio_service_logic={ownership_ready=function() return true end}
game={translate_string=function(s) return s end}
-- Client: requests only. The objects stay until the host answers.
local releases={}
function alife_release_id(id) releases[#releases+1]=id; return true end
function alife_create_item() created=created+1; return true end
XrrSessionActive=true
function XrrIsConnected() return true end
function XrrIsHost() return false end
function XrrIsHosted() return false end
function XrrNet() return {PeerChainWindow=function() return false end,SetPeerChainWindow=noop} end
CUIScriptWnd={Update=noop,OnKeyboard=noop}
item_weapon={ammo_aggregation=noop}
local cls={InitControls=noop,Reset=noop,Update=noop,OnKeyboard=noop,Close=noop,ListItems=noop}
function cls:On_CC_Mouse1()
 local rags,rounds=0,0
 for _,o in pairs(world) do
  if o:section()=='rag' then rags=rags+1 else rounds=rounds+o:ammo_get_count() end
 end
 shown=rags..'/1 '..rounds..'/5'
 self.craft_item_r,self.craft_allow_r,self.selected_index={'thing',1},true,1
end
ui_workshop={UIWorkshopCraft=cls}
local crafts=0
craft_use_low_cond={base_craft=function() crafts=crafts+1 end}
local e=setmetatable({},{__index=_G}); setfenv(assert(loadfile('gamedata/scripts/zzzzzzzzzz_trio_bench_craft.script')),e)()
e.on_game_start()
local enabled
local w=setmetatable({stashId=90,owner={},recipes={{recipe}},last_type=1,selected_index=1,last_idx=1,
 CC={list={Scroll_SetPos=noop}},btn_craft={Enable=function(_,v) enabled=v end},IsShown=function() return true end},{__index=cls})
w:InitControls()
local function tick(ms) clock=clock+ms; w:Update() end
object(1,'rag'); object(2,'rounds',10)
w:On_CC_Mouse1('list',1); assert(shown=='1/1 10/5')
w:Craft()
assert(crafts==1 and #releases==2 and created==1,'one craft: two releases and one ammo remainder')
assert(shown=='1/1 10/5' and w._bench_reason=='pending','no forecast is shown as fact')
tick(100); w:Craft(); assert(crafts==1 and #releases==2,'a second click spends nothing')
-- The host answers 1.5 s later, after the native 0.1 s refresh has long passed.
tick(1400); world[1],world[2]=nil,nil; object(3,'rounds',5); tick(100)
assert(shown=='0/1 5/5' and not w._bench_settle,'recounted: '..shown)
-- Another player adds a material while the recipe stays open.
object(4,'rag'); tick(500); assert(shown=='1/1 5/5','recounted: '..shown)
-- A refusal: nothing ever leaves. After the deadline the real stock is shown.
world={}; object(1,'rag'); object(2,'rounds',10); tick(500); assert(shown=='1/1 10/5')
w:Craft(); assert(crafts==2); tick(4000); assert(w._bench_settle)
tick(4100); assert(not w._bench_settle and shown=='1/1 10/5' and w._bench_reason==nil)
print('PASS bench recount')
