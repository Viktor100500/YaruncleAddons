-- Optional local check: HEAD_CATALOG=/local/trio_head_data.script luajit tests/head_catalog.lua
-- The catalog and meshes stay outside Git. This runs the real Lua renderer with
-- catalog-sized shader tables for two existing rc.4 bodies, not a game/network.
local catalog=assert(os.getenv('HEAD_CATALOG'),'HEAD_CATALOG required')
trio_head_data={}
setfenv(assert(loadfile(catalog)),trio_head_data)()
local checks=0
local function check(v,label) checks=checks+1;assert(v,label) end
local visuals={'actors\\stalker_neutral\\stalker_neutral_1','actors\\stalker_bandit\\stalker_bandit1b'}
local ltx={}
for i,v in ipairs(visuals) do ltx['suit'..i]={actor_visual=v} end
ltx.blocked={actor_visual='actors\\unsupported',helmet_avaliable=false}
ltx.actor={visual='actors\\default'}
function system_ini() return {
 section_exist=function(_,s) return ltx[s]~=nil end,
 line_exist=function(_,s,k) return ltx[s] and ltx[s][k]~=nil end,
 r_string=function(_,s,k) return ltx[s][k] end,
 r_bool=function(_,s,k) return ltx[s][k] end} end
local M=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_head.script')),M)()
db={}
local function character(v)
 local o={visual=v,hidden={},armor=0.73,body=v}
 function o:get_visual_name() return self.visual end
 function o:set_visual_name(v) self.visual=v;self.hidden={} end
 function o:section() return 'actor' end
 function o:get_shaders()
  local suit
  for _,s in pairs(trio_head_data.suits) do if s.model==self.visual then suit=s end end
  if not suit then return {} end
  local n=suit.body
  for _,h in ipairs(trio_head_data.heads) do n=n+h.parts end
  local t={};for i=0,n-1 do t[i]={texture=self.hidden[i] and 'trio\\invisible' or 'visible'} end
  return t
 end
 function o:set_shader(i) self.hidden[i]=true end
 function o:reset_shader(i) self.hidden[i]=nil end
 function o:get_legs_shaders() return self:get_shaders() end
 function o:set_legs_shader(i) self:set_shader(i) end
 function o:reset_legs_shader(i) self:reset_shader(i) end
 return o
end
local function expected(s,key)
 local first,face=key:match('^(%w+):(%w+)$');first=first or key
 if first=='f07' then face='f07' end
 local want={};for i=0,s.body-1 do want[i]=true end
 if face then for _,i in ipairs(s.neck) do want[i]=nil end end
 local at=s.body
 for _,h in ipairs(trio_head_data.heads) do
  if h.id==first or h.id==face then for i=at,at+h.parts-1 do want[i]=true end end
  at=at+h.parts
 end
 return want,at
end
for i,v in ipairs(visuals) do
 local s=assert(trio_head_data.suits[v]);local a,b=character(v),character(v);db.actor=a
 for _,key in ipairs({'f07','steel:f07','sphere','f07'}) do
  M.apply(a,'suit'..i,key);M.apply(b,'suit'..i,key)
  local want,n=expected(s,key)
  for j=0,n-1 do
   check(not a.hidden[j]==not not want[j],'local child '..j..' '..key)
   check(a.hidden[j]==b.hidden[j],'remote matches local child '..j)
  end
  check(a.armor==0.73 and b.armor==0.73,'armor intact')
 end
 M.apply(a,'blocked','sphere');check(a.visual=='actors\\unsupported','unsupported suit restores actual body')
 M.apply(b,'suit'..i,'sphere:f07');check(b.visual==v,'invalid closed+face restores native body')
end
local a=character(visuals[1]);db.actor=a
M.apply(a,'suit1','steel:f07');M.apply(a,'suit2','sphere')
check(a.visual==trio_head_data.suits[visuals[2]].model,'switch generated body')
M.apply(a,nil,'-');check(a.visual=='actors\\default','remove outfit restores default')
a.visual='actors\\custom';M.apply(a,'suit1','f07');check(a.visual=='actors\\custom','preserve external body')
print('PASS head_catalog '..checks)
