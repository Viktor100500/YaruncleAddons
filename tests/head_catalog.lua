-- Real private catalog/inventory; Lua API stubs exercise key/apply, not the engine.
trio_head_data={}
setfenv(assert(loadfile(assert(os.getenv('HEAD_CATALOG')))),trio_head_data)()
local inventory=assert(loadfile(assert(os.getenv('HEAD_INVENTORY'))))()
local ltx={actor={visual='actors\\default'}}
for _,o in ipairs(inventory.outfits) do ltx[o.section]={actor_visual=o.actor_visual,helmet_avaliable=o.helmet_avaliable} end
function system_ini() return {
 section_exist=function(_,s) return ltx[s]~=nil end,
 line_exist=function(_,s,k) return ltx[s] and ltx[s][k]~=nil end,
 r_string=function(_,s,k) return ltx[s][k] end,
 r_bool=function(_,s,k) return ltx[s][k] end} end
local M=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_head.script')),M)()
local checks,pairs_count,open_count,removed,blocked,unavailable=0,0,0,0,0,0
local function check(v,label) checks=checks+1;assert(v,label) end
local function norm(v) return v:lower():gsub('/','\\'):gsub('%.ogf$','') end
local function item(s) return s and {section=function() return s end} end
local function character(o,h)
 local a={visual=norm(o.actor_visual),hidden={},slots={[7]=item(o.section),[12]=item(h)},armor=0.73}
 function a:item_in_slot(n) return self.slots[n] end
 function a:get_visual_name() return self.visual end
 function a:set_visual_name(v) self.visual=v;self.hidden={} end
 function a:section() return 'actor' end
 function a:get_shaders()
  local suit
  for _,s in pairs(trio_head_data.suits) do if s.model==self.visual then suit=s end end
  if not suit then return {} end
  local n=suit.body;for _,h in ipairs(trio_head_data.heads) do n=n+h.parts end
  local t={};for i=0,n-1 do t[i]={texture=self.hidden[i] and 'trio\\invisible' or 'visible'} end;return t
 end
 function a:set_shader(i) self.hidden[i]=true end
 function a:reset_shader(i) self.hidden[i]=nil end
 return a
end
local faces,entries={},{}
for _,h in ipairs(trio_head_data.heads) do entries[h.id]=h end
local helmetids={};for _,id in pairs(trio_head_data.helmets) do helmetids[id]=true end
for _,h in ipairs(trio_head_data.heads) do if not helmetids[h.id] then faces[#faces+1]=h.id end end
check(#faces>0,'real catalog contains faces')
check(#inventory.outfits>0 and #inventory.pairs>0,'nonempty inventory')
for section,id in pairs(trio_head_data.helmets) do check(entries[id]~=nil,'mapped catalog head '..section) end
local chosen=faces[1];ui_mcm={get=function() return chosen end}
local outfits={};for _,o in ipairs(inventory.outfits) do outfits[o.section]=o end
local function verify(a,o,value)
 local suit=assert(trio_head_data.suits[norm(o.actor_visual)],o.actor_visual)
 if suit.native and not helmetids[value] and not value:find(':',1,true) then
  check(a.visual==norm(o.actor_visual),'native original '..o.section)
  check(next(a.hidden)==nil,'native shaders reset '..o.section)
  return
 end
 check(a.visual==suit.model,'generated body '..o.section..' '..value)
 local first,face=value:match('^([%w]+):([%w]+)$');first=first or value
 if not helmetids[first] then face=first end
 local expected={};for i=0,suit.body-1 do expected[i]=true end
 if face or suit.collar then for _,i in ipairs(suit.neck) do expected[i]=nil end end
 local at=suit.body
 for _,h in ipairs(trio_head_data.heads) do
  if h.id==first or h.id==face then for i=at,at+h.parts-1 do expected[i]=true end end
  at=at+h.parts
 end
 for i=0,at-1 do check((not a.hidden[i])==(expected[i]==true),'part '..i..' '..o.section..' '..value) end
 check(a.armor==0.73,'armor untouched')
end
for _,pair in ipairs(inventory.pairs) do
 local o=assert(outfits[pair.outfit]);local id=trio_head_data.helmets[pair.helmet]
 if pair.allowed and id then
  local a=character(o,pair.helmet);db={actor=a}
  local options=entries[id].face and faces or {faces[1]}
  for _,f in ipairs(options) do
   chosen=f;local key=M.key(a)
   check(key==(entries[id].face and id..':'..f or id),'wire key '..pair.helmet)
   M.apply(a,o.section,key);verify(a,o,key)
   if entries[id].face then open_count=open_count+1 end
  end
  pairs_count=pairs_count+1
  a.slots[12]=nil;local key=M.key(a);M.apply(a,o.section,key);verify(a,o,key);removed=removed+1
  M.apply(a,nil,'-');check(a.visual=='actors\\default','removed outfit default');removed=removed+1
 elseif pair.allowed then
  local a=character(o,pair.helmet);db={actor=a};check(M.key(a)=='-','unavailable key fails closed');M.apply(a,o.section,M.key(a));check(a.visual==norm(o.actor_visual),'unavailable retains original');unavailable=unavailable+1
 elseif not pair.allowed then
  local a=character(o,pair.helmet);M.apply(a,o.section,id or '-');check(a.visual==norm(o.actor_visual),'blocked outfit unchanged');blocked=blocked+1
 end
end
-- All playable sections are checked at login without an equipped helmet as well.
for _,o in ipairs(inventory.outfits) do
 local a=character(o,nil);db={actor=a};chosen=faces[1]
 local key=M.key(a);M.apply(a,o.section,key);verify(a,o,key)
 local suit=trio_head_data.suits[norm(o.actor_visual)]
 if o.section:find("trenchcoat",1,true) then check(suit.native==true,"native trenchcoat "..o.section) end
 M.apply(a,nil,'-');check(a.visual=='actors\\default','native/login outfit removal '..o.section)
end
-- Every generated body remains covered even if no playable section uses it.
local expected_pairs,expected_open,expected_unavailable,expected_blocked=0,0,0,0
for _,p in ipairs(inventory.pairs) do
 local id=trio_head_data.helmets[p.helmet]
 if p.allowed and id then expected_pairs=expected_pairs+1;if entries[id].face then expected_open=expected_open+#faces end
 elseif p.allowed then expected_unavailable=expected_unavailable+1 else expected_blocked=expected_blocked+1 end
end
check(pairs_count==expected_pairs and pairs_count>0,'exact mapped pair count')
check(open_count==expected_open,'exact open face count')
check(unavailable==expected_unavailable and blocked==expected_blocked,'exact excluded/blocked count')
check(removed==2*expected_pairs,'all removals')
local bodies=0;for _ in pairs(trio_head_data.suits) do bodies=bodies+1 end
print('PASS real catalog checks='..checks..' allowed_pairs='..pairs_count..' open_faces='..open_count..' removals='..removed..' blocked='..blocked..' unavailable='..unavailable..' models='..bodies)
