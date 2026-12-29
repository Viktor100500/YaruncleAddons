-- Engine stubs for tests and tools/preview.py. Only what the addon calls; unknown calls fail loudly.
local ROOT,FIX=...
T={now=1000,cursor={x=0,y=0},screen={width=1728,height=1117},callbacks={},eaten={},hud={},log={}}

local Widget={}
Widget.__index=Widget
local function widget(kind,parent,extra)
 local w={kind=kind,x=0,y=0,w=0,h=0,shown=true,children={},scroll=0}
 for k,v in pairs(extra or {}) do w[k]=v end
 setmetatable(w,Widget)
 if parent then w.parent=parent;parent.children[#parent.children+1]=w end
 return w
end
function Widget:SetWndPos(v) self.x,self.y=v.x,v.y end
function Widget:SetWndSize(v) assert(v.x>=0 and v.y>=0,"negative size");self.w,self.h=v.x,v.y end
function Widget:SetWndRect(r) self.x,self.y,self.w,self.h=r.x1,r.y1,r.x2-r.x1,r.y2-r.y1 end
function Widget:Show(v) assert(type(v)=="boolean","Show needs a boolean");self.shown=v end
function Widget:Enable(v) assert(type(v)=="boolean");self.enabled=v end
function Widget:IsShown() return self.shown end
function Widget:InitTexture(n) assert(type(n)=="string");self.tex=n;self.rect=nil end
function Widget:SetTextureRect(r) self.rect={r.x1,r.y1,r.x2,r.y2} end
function Widget:SetStretchTexture() end
function Widget:SetTextureColor(c) assert(type(c)=="table");self.color=c end
function Widget:SetText(s) assert(type(s)=="string","SetText needs a string");self.text=s end
function Widget:SetTextColor(c) assert(type(c)=="table");self.textcolor=c end
function Widget:SetAutoDelete() end
function Widget:AllowMovement(v) self.movement=v end
function Widget:ShowDialog() self.dialog=true;self.shown=true end
function Widget:HideDialog() self.dialog=false end
function Widget:AddWindow(c) assert(self.kind=="scroll");c.parent=self;self.children[#self.children+1]=c end
function Widget:Clear() self.children={};self.scroll=0;self.cleared=(self.cleared or 0)+1 end
function Widget:content() local h=0;for _,c in ipairs(self.children) do h=h+c.h end return h end
function Widget:clampscroll(v) return math.max(0,math.min(v,math.ceil(self:content()-self.h-0.5))) end
function Widget:GetCurrentScrollPos() return self.scroll end
function Widget:SetScrollPos(v) self.scroll=self:clampscroll(v) end
function Widget:ScrollToEnd() self.scroll=self:clampscroll(1e9) end

local function read(path) local f=assert(io.open(path,"rb"),path);local s=f:read("*a");f:close();return s end
function CScriptXmlInit()
 local nodes,x={},{}
 function x:ParseFile(name)
  local s=read(ROOT.."/gamedata/configs/ui/"..name)
  for tag,attrs,rest in s:gmatch("\n <([%w_]+)([^>]-)(/?)>") do
   local n={}
   for k,v in attrs:gmatch('([%w_]+)="([^"]*)"') do n[k]=v end
   if rest~="/" then
    local body=s:match("<"..tag.."[^>]->(.-)</"..tag..">")
    n.wrap=body and body:find('complex_mode="1"') and true;n.font=body and body:match('font="([^"]+)"');n.align=body and body:match(' align="([^"]+)"')
   end
   nodes[tag]=n
  end
 end
 local function make(kind,name,parent)
  local n=assert(nodes[name],"no xml node "..name)
  return widget(kind,parent,{x=tonumber(n.x),y=tonumber(n.y),w=tonumber(n.width),h=tonumber(n.height),font=n.font,wrap=n.wrap,align=n.align,template=name})
 end
 function x:InitStatic(name,parent) return make("static",name,parent) end
 function x:InitTextWnd(name,parent) return make("text",name,parent) end
 function x:InitScrollView(name,parent) return make("scroll",name,parent) end
 return x
end

local Base={Update=function() end,OnKeyboard=function() return false end}
CUIScriptWnd=Base
function class(name)
 local env=getfenv(2)
 local C={}
 setmetatable(C,{__call=function(_,...)
  local o=widget("window",nil)
  setmetatable(o,{__index=function(_,k) if C[k]~=nil then return C[k] end return Widget[k] end})
  env.super=function() end
  C.__init(o,...)
  return o
 end})
 env[name]=C
 return function() end
end

function vector2() return {set=function(s,x,y) s.x,s.y=x,y;return s end} end
function Frect() return {set=function(s,a,b,c,d) s.x1,s.y1,s.x2,s.y2=a,b,c,d;return s end} end
function GetARGB(a,r,g,b) return {a,r,g,b} end
function GetCursorPosition() return {x=T.cursor.x,y=T.cursor.y} end
function device() return T.screen end
function time_global() return T.now end
DIK_keys={DIK_F8=66,DIK_H=35,DIK_O=24,DIK_Z=44,DIK_END=207,DIK_ESCAPE=1,MOUSE_1=337}
ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=2}
local strings={}
for k,v in read(ROOT.."/gamedata/configs/text/rus/ui_st_trio_health.xml"):gmatch('id="([^"]+)"><text>(.-)</text>') do strings[k]=v end
game={translate_string=function(k) return strings[k] or FIX.strings[k] or k end}

-- ini: sections come from the fixture table FIX.items
ini_sys={}
function ini_sys:r_float_ex(sec,key) local s=FIX.items[sec];return s and tonumber(s[key]) end
function ini_sys:r_string_ex(sec,key) local s=FIX.items[sec];local v=s and s[key];return v and tostring(v) end
function ini_file() return {r_float_ex=function() return 2000 end} end
function IsItem(_,sec) return FIX.items[sec]~=nil and not FIX.items[sec].not_consumable end

local nextid=10
local Item={}
Item.__index=Item
function Item:section() return self.sec end
function Item:id() return self.iid end
function Item:condition() return 1 end
function Item:parent() return self.owner end
utils_item={get_item_remaining_uses=function(o) return o.left end}
utils_xml={get_icons_texture=function(sec) return "ui_icon_equipment:"..sec end,get_item_axis=function(sec) return 0,0,50,50 end}
ui_item={get_obj_name=function(o) return FIX.items[o.sec].title end}

local outfit_items={}
local actor={health=0.44,power=0.67,satiety=0.61,radiation=0.38,bleeding=0.24,inv={},boosters={},slots={},talking=false,dead=false}
function actor:id() return 0 end
function actor:alive() return not self.dead end
function actor:is_talking() return self.talking end
function actor:get_attached_vehicle() return nil end
function actor:has_info() return false end
function actor:iterate_inventory(f) local copy={};for i,o in ipairs(self.inv) do copy[i]=o end for _,o in ipairs(copy) do f(self,o) end end
function actor:iterate_belt() end
function actor:item_in_slot(n) return self.slots[n] end
function actor:get_total_weight() return 46.8 end
function actor:get_actor_max_weight() return 50 end
function actor:eat(o)
 assert(o.owner==self,"eat of an item that is not owned")
 T.eaten[#T.eaten+1]=o.sec
 if T.on_eat then T.on_eat(o) end
 o.left=o.left-1
 if o.left<=0 then T.drop(o) end
end
function actor:cast_Actor()
 local me=self
 return {conditions=function() return {GetAlcohol=function() return 0.35 end,
  BoosterForEach=function(_,f) for _,b in ipairs(me.boosters) do f(b[1],b[2],b[3]) end end} end}
end
db={actor=actor}
function T.give(sec,uses)
 nextid=nextid+1
 local o=setmetatable({sec=sec,iid=nextid,left=uses or 1,owner=actor},Item)
 actor.inv[#actor.inv+1]=o
 return o
end
function T.drop(o)
 o.owner=nil
 for i,v in ipairs(actor.inv) do if v==o then table.remove(actor.inv,i);break end end
end
level={object_by_id=function(id) for _,o in ipairs(actor.inv) do if o.iid==id then return o end end end,
 is_input_captured=function() return false end}
function CInventory__eat(o) if T.gate then return T.gate(o) end return true end

local hud={AddDialogToRender=function(_,w) T.hud[w]=true end,RemoveDialogToRender=function(_,w) T.hud[w]=nil end}
function get_hud() return hud end
_GUIs={}
function Register_UI(n) _GUIs[n]=true end
function Unregister_UI(n) _GUIs[n]=nil end
function RegisterScriptCallback(n,f) T.callbacks[n]=T.callbacks[n] or {};table.insert(T.callbacks[n],f) end
function T.fire(n,...) for _,f in ipairs(T.callbacks[n] or {}) do f(...) end end

actor_status_thirst={get_water_deprivation=function() return 0.42 end}
actor_status_sleep={get_sleep_deprivation=function() return 0.46 end}
arszi_psy={get_psy_health=function() return 0.63 end}
zzz_player_injuries=FIX.bhs
utils_ui={stats_table={booster=FIX.stats,outfit={}}}
function utils_ui.get_stats_string_value(obj,sec,gr,stat)
 local value=ini_sys:r_float_ex(sec,stat)
 if not value then return end
 local v=math.ceil(value*gr.magnitude)
 local unit=gr.unit~="" and game.translate_string(gr.unit) or ""
 local bad=v<0
 local sign=v>0 and "+" or ""
 if gr.sign_inverse_txt then if v>0 then sign="-" elseif v<0 then v=-v;sign="+" end end
 return sign..v.." "..unit,bad
end

-- load the addon scripts, each into its own namespace as the engine does
function T.load(name)
 local env=setmetatable({},{__index=_G})
 local chunk=assert(loadfile(ROOT.."/gamedata/scripts/"..name..".script"))
 setfenv(chunk,env);chunk()
 _G[name]=env
 return env
end
for _,n in ipairs({"trio_health_atlas","trio_health_model","trio_health_ui","trio_health"}) do T.load(n) end
trio_health.on_game_start()
function T.tick(ms) T.now=T.now+(ms or 16);T.fire("actor_on_update");local g=trio_health.GUI;if g then g:Update() end end
function T.run(ms,step) step=step or 50;for _=1,math.ceil(ms/step) do T.tick(step) end end
-- cursor in layer px (the prototype's coordinates)
function T.move(x,y) local k=trio_health.GUI.k;T.cursor={x=k.x(x),y=k.y(y)} end
function T.click(x,y,delay)
 local g=assert(trio_health.GUI,"window closed")
 T.now=T.now+(delay or 400)
 T.move(x,y)
 g:OnKeyboard(DIK_keys.MOUSE_1,ui_events.WINDOW_KEY_PRESSED)
 g:OnKeyboard(DIK_keys.MOUSE_1,ui_events.WINDOW_KEY_RELEASED)
end
function T.double_click(x,y) T.click(x,y);T.click(x,y,120) end
return T
