-- LuaJIT checks of the HUD adapters and the PT3 preset migration, no game data.
local function loadmod(name)
 local env=setmetatable({},{__index=_G})
 setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),env)()
 return env
end
local events={}
function RegisterScriptCallback(k,f) events[k]=f end
function UnregisterScriptCallback(k,f) if events[k]==f then events[k]=nil end end
DIK_keys={DIK_H=35,DIK_F8=66,DIK_ESCAPE=1,DIK_O=24,DIK_Z=44,DIK_END=207,MOUSE_1=256}
function getFS() return {exist=function() return true end} end
local mcm=loadmod('zzzz_trio_health_mcm')
local function keys(a,b,c)
 local saved={['trio_pose/health_key']=a,['body_health_system/hud_toggle_key_bind']=b,['exo_power/keybind']=c,other=99}
 local pages={}
 for i,k in ipairs({'trio_pose/health_key','body_health_system/hud_toggle_key_bind','exo_power/keybind'}) do
  local id,name=k:match("([^/]+)/(.+)")
  pages[i]={id=id,gr={{id=name,type="key_bind"}}}
 end
 local count=0
 axr_main={config={r_value=function(_,g,k)return saved[k] end,w_value=function(_,g,k,v)saved[k]=v end,save=function()count=count+1 end}}
 mcm.on_mcm_load(pages);mcm.on_mcm_load(pages)
 for i,k in ipairs({35,66,66}) do assert(pages[i].gr[1].def==k) end
 assert(saved.other==99 and count<=1)
 return table.concat({saved['trio_pose/health_key'],saved['body_health_system/hud_toggle_key_bind'],saved['exo_power/keybind']},',')
end
assert(keys(66,35,35)=='35,66,66' and keys(40,35,35)=='40,35,35' and keys()=='35,66,66' and keys(35,66,66)=='35,66,66')
print("MCM: 3 paths, saved/reloaded, fresh and hand-edited profiles OK")
function GetARGB(a,r,g,b)return r*65536+g*256+b end
function vector2()return {set=function(_,x,y)return {x=x,y=y} end} end
function device() return {width=1728,height=1117} end
local function wnd(x,y)
 return {p={x=x or 0,y=y or 0},GetWndPos=function(self)return self.p end,SetWndPos=function(self,v)self.p=v end,
 SetWndSize=function(self,v)self.size=v end,Show=function(self,b)self.visible=b end,SetTextureColor=function(self,c)self.tint=c end,
 SetText=function(self,s)self.str=s end,SetAutoDelete=function()end}
end
local controls={}
function CScriptXmlInit()return {ParseFile=function()end,InitStatic=function(_,id)controls[id]=wnd();return controls[id] end}end
local panel=wnd(5,600)
local hud={GetCustomStatic=function(_,name)if name=='body_health_system_1610' then return {wnd=function()return panel end} end end}
function get_hud()return hud end
local dose=wnd(8,-4);dose:Show(false)
ui_sidhud_mcm={HUD={dialog=wnd(),radhealthwindow=dose}}
factionid_hud_mcm={HUD=wnd()}
ui_mcm={get=function(path) if path=='trio_pose/health_key' then return 35 end end}
local health=1
arszi_psy={get_psy_health=function()return health end}
db={actor={radiation=0}}
trio_status=loadmod('trio_status')
trio_status.on_game_start();events.actor_on_first_update();events.actor_on_update()
local base=controls.brain.tint
assert(base==dose.tint and base==0xe2dfce)
for _,size in ipairs({{1728,1117},{1920,1080}}) do
 function device()return {width=size[1],height=size[2]} end
 events.on_screen_resolution_changed();events.actor_on_update()
 local x=(factionid_hud_mcm.HUD.p.x+99)*size[1]/1024
 assert(x>215*size[2]/1117)
 print('NPC at',size[1],x,'panel right',215*size[2]/1117)
end
health=0.45;db.actor.radiation=0.12;events.actor_on_update()
assert(controls.brain.tint==0xedb74a and dose.tint==controls.brain.tint)
trio_status.treatment(true);events.actor_on_update();assert(panel.p.x<0 and dose.p.x<0 and not controls.psy.visible)
trio_status.treatment(false);assert(panel.p.x==5 and dose.p.x==8 and dose.visible==false and controls.psy.visible)
health=1;db.actor.radiation=0;events.actor_on_update()
assert(controls.brain.tint==base and dose.tint==base)
print("PSY/RAD normal, warning, recovery and retained hidden state OK")
