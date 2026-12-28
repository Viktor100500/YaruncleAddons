-- Real private catalog/inventory; Lua API stubs exercise key/apply, not the engine.
trio_head_data={}
setfenv(assert(loadfile(assert(os.getenv('HEAD_CATALOG')))),trio_head_data)()
local bare=trio_head_data.bare_only
local inventory=bare and {outfits={},pairs={}} or assert(loadfile(assert(os.getenv('HEAD_INVENTORY'))))()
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
 function a:character_community() return 'actor_dolg' end
 function a:get_shaders()
  local suit
  for _,s in pairs(trio_head_data.suits) do if s.model==self.visual then suit=s end end
  if not suit then return {} end
  local n=suit.parts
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
if not bare then check(#inventory.outfits>0 and #inventory.pairs>0,'nonempty inventory') end
for section,id in pairs(trio_head_data.helmets) do check(entries[id]~=nil,'mapped catalog head '..section) end
local chosen=faces[1];ui_mcm={get=function() return chosen end}
local outfits={};for _,o in ipairs(inventory.outfits) do outfits[o.section]=o end
-- Where every group of parts begins in the outfit's model.
local function layout(suit)
 local at,groups=0,{}
 local function group(name,count) groups[name]={at,count};at=at+count end
 group('core',suit.core);group('up',suit.up);group('down',suit.down)
 for i=1,4 do group('neck'..i,suit.neck[i]) end
 for i=1,4 do group('own'..i,suit.own[i]) end
 for _,h in ipairs(trio_head_data.heads) do group(h.id,h.front);group(h.id..'/back',h.back) end
 local shapes=trio_head_data.shapes+(suit.own[1]+suit.own[2]+suit.own[3]+suit.own[4]>0 and 1 or 0)
 for _,kind in ipairs(trio_head_data.straps) do group('straps/'..kind,2*shapes) end
 for i=1,trio_head_data.cloths do group('cloth'..i,1);group('cloth'..i..'/back',suit.hood and 0 or 1) end
 group('cloth'..trio_head_data.cloths+1,suit.sewn[1]);group('cloth'..trio_head_data.cloths+1 ..'/back',suit.sewn[2])
 group('cowl',1)
 local sets=0;if suit.hoses>0 then sets=2;for _ in pairs(trio_head_data.inlets) do sets=sets+1 end end
 group('hoses',suit.hoses*sets)
 for _,alt in ipairs(suit.bandanafaces or {}) do
  group('alt/'..alt.id,alt.front);group('alt/back/'..alt.id,alt.back)
 end
 group('empty',suit.empty_parts or 0)
 check(at==suit.parts,'part count '..suit.model)
 return groups
end
-- What a person would see: independent of how the script gets there.
local function verify(a,o,value)
 local suit=assert(trio_head_data.suits[norm(o.actor_visual)],o.actor_visual)
 local label=' '..o.section..' '..value
 local first,face=value:match('^([%w]+):([%w]+)$');first=first or value
 if not helmetids[first] then face=first;first=nil end
 local closed=first and not entries[first].open
 if first and (suit.worn==first or (suit.originals or {})[first]) or not first and suit.native and face=='own' then
  check(a.visual==norm(o.actor_visual),'the original already looks like this'..label)
  check(next(a.hidden)==nil,'original without hidden parts'..label)
  return
 end
 check(a.visual==suit.model,'generated body'..label)
 local groups=layout(suit)
 local function seen(name)
  local g,n=groups[name],0;for i=g[1],g[1]+g[2]-1 do if not a.hidden[i] then n=n+1 end end
  return n,g[2]
 end
 local function all(name) local n,of=seen(name);check(n==of,name..' shown'..label) end
 local function none(name) check(seen(name)==0,name..' hidden'..label) end
 local soft=not first or trio_head_data.masks[first]
 all('core')
 if soft then all('up');none('down') else none('up');all('down') end
 local has_own=suit.own[1]+suit.own[2]+suit.own[3]+suit.own[4]>0
 if face=='own' and not has_own then face='f07' end
 if face=='own' and first=='clothmask' and suit.plain~='' then face=suit.plain end
 if face=='own' and not (soft and suit.hood) and suit.twin~='' then check(entries[suit.twin]~=nil and suit.own[1]>0,'twin'..label);face=suit.twin end
 local altface=false
 for _,alt in ipairs(suit.bandanafaces or {}) do
  if first=='bandana' and face==alt.id then
   altface=true;all('alt/'..alt.id);all('alt/back/'..alt.id)
  else none('alt/'..alt.id);none('alt/back/'..alt.id) end
 end
 local empty=not first and face=='own' and (suit.empty_parts or 0)>0
 if empty then all('empty') else none('empty') end
 for _,h in ipairs(trio_head_data.heads) do
  if h.id==first or (h.id==face and not altface) then
   local n,of=seen(h.id)
   check(n==of-((suit.hoses>0 and h.filter>=0) and 1 or 0),h.id..' shown'..label)
   if soft and suit.hood then none(h.id..'/back') else all(h.id..'/back') end
  else none(h.id);none(h.id..'/back') end
 end
 if face=='own' and not altface and not (empty and suit.empty_replace_own) then all('own1') else none('own1');none('own3') end
 -- Something always fills the collar.
 local neck=seen('empty')+seen('neck1')+seen('neck2')+seen('neck3')+seen('neck4')+seen('own1')+seen('own2')+seen('own3')+seen('own4')
 if first~='ssp99' then check(neck>0,'neck'..label) end
 check(not (seen('neck1')>0 and seen('neck3')>0),'one neck only'..label)
 check(seen('cowl')==(first=='ssp99' and 1 or 0),'cloth of the scientists helmet'..label)
 for _,kind in ipairs(trio_head_data.straps) do
  local wanted=first and entries[first].strap==kind and (soft and suit.hood and 1 or 2) or 0
  if wanted>0 and closed then wanted=seen('straps/'..kind) end
  check(seen('straps/'..kind)==wanted,kind..' straps'..label)
 end
 -- One cloth mask, made for just the face that wears it.
 local cloth=first=='clothmask' and (face=='own' and suit.cloth or entries[face].cloth) or 0
 if not first and face=='own' and suit.empty_cloth then cloth=suit.cloth end
 check(first~='clothmask' or cloth>0 and seen('cloth'..cloth)>0,'cloth mask'..label)
 for i=1,trio_head_data.cloths+1 do
  if i==cloth then all('cloth'..i);all('cloth'..i..'/back') else none('cloth'..i);none('cloth'..i..'/back') end
 end
 check(seen('hoses')==suit.hoses,'one set of hoses'..label)
 check(a.armor==0.73,'armor untouched')
end
if bare then
 local skins,sections=0,0
 for _ in pairs(trio_head_data.helmets) do sections=sections+1 end
 for original,suit in pairs(trio_head_data.suits) do
  skins=skins+1
  local o={actor_visual=original,section=original}
  local a=character(o)
  a.slots[7]=nil
  db={actor=a}
  function a:alive() return true end
  check(M.key(a)=='-' and not M.faces_available(),'unchanged without a helmet')
  for sec,id in pairs(trio_head_data.helmets) do
   a.slots[12]=item(sec)
   local key=M.key(a)
   check(key==id or key:match('^'..id..':'),'correct helmet key '..sec)
   M.update()
   verify(a,o,key)
   M.update()
   check(M.key(a)==key,'stable key after applying generated visual')
   local peer=character(o)
   peer.slots[7]=nil
   peer.visual=suit.model -- a late join starts with the equipped wire visual
   M.apply(peer,'',key)
   verify(peer,o,key)
   M.apply(peer,'','-')
   check(peer.visual==original,'restored peer skin '..original)
   a.slots[12]=nil
   M.update()
   check(a.visual==original and next(a.hidden)==nil,'restored local skin '..original)
   pairs_count=pairs_count+1
  end
  a.slots[12]=item('helm_battle');M.update()
  ltx.test_armor={actor_visual='actors\\armor'}
  a.slots[7]=item('test_armor');M.update()
  check(a.visual=='actors\\armor' and M.key(a)=='-','outfit supersedes helmet model')
 end
 check(skins==9 and sections>=21 and pairs_count==skins*sections,'complete unarmored set')
 -- Full roster path with no server-side dummy helpers on a client.
 local original,suit=next(trio_head_data.suits)
 local o={actor_visual=original,section=original}
 local a,b=character(o),character(o)
 a.slots[7],b.slots[7]=nil,nil
 function a:alive() return true end
 b.alive=a.alive
 function b:id() return 23 end
 function b:clsid() return 11 end
 clsid={xrr_avatar=11};db={actor=a};level={object_by_id=function(id)if id==23 then return b end end}
 XrrIsConnected=function()return true end;XrrIsHost=function()return false end
 time_global=function()return 1 end
 local received='sphere'
 XrrPlayers=function()return {GetPeerCount=function()return 1 end,
  GetPeerNetidAt=function()return '77' end,GetPeerLocalIdAt=function()return 23 end,
  GetPeerNicknameAt=function()return 'Host' end,IsPeerHostAt=function()return true end,
  GetPeerOutfitAt=function()return '' end,SetPeerVar=function()end,
  GetPeerVar=function(_,k)assert(k=='trio_head_host');return received end} end
 M.update();verify(b,o,'sphere')
 received='-';M.update();check(b.visual==original,'roster removal')
 print('PASS '..pairs_count..' unarmored combinations on owner and observer, '..checks..' checks')
 return
end
for _,pair in ipairs(inventory.pairs) do
 local o=assert(outfits[pair.outfit]);local id=trio_head_data.helmets[pair.helmet]
 if pair.allowed and id then
  local a=character(o,pair.helmet);db={actor=a}
  local options={'auto'}
  if entries[id].open then for _,f in ipairs(faces) do options[#options+1]=f end end
  for _,f in ipairs(options) do
   chosen=f;local key=M.key(a)
   check(f=='auto' or key==(entries[id].open and id..':'..f or id),'wire key '..pair.helmet)
   M.apply(a,o.section,key);verify(a,o,key)
   if entries[id].open then open_count=open_count+1 end
  end
  pairs_count=pairs_count+1
  a.slots[12]=nil;local key=M.key(a);M.apply(a,o.section,key);verify(a,o,key);removed=removed+1
  a:set_visual_name('actors\\default');M.apply(a,nil,'-');check(a.visual=='actors\\default','removed outfit default');removed=removed+1
 elseif pair.allowed then
  local a=character(o,pair.helmet);db={actor=a};check(M.key(a)=='-','unavailable key fails closed');M.apply(a,o.section,M.key(a));check(a.visual==norm(o.actor_visual),'unavailable retains original');unavailable=unavailable+1
 elseif not pair.allowed then
  local a=character(o,pair.helmet);M.apply(a,o.section,id or '-');check(a.visual==norm(o.actor_visual),'blocked outfit unchanged');blocked=blocked+1
 end
end
-- All playable sections are checked at login without an equipped helmet as well.
for _,o in ipairs(inventory.outfits) do
 local a=character(o,nil);db={actor=a}
 for _,f in ipairs({'auto',unpack(faces)}) do chosen=f;local key=M.key(a);M.apply(a,o.section,key);verify(a,o,key) end
 local suit=trio_head_data.suits[norm(o.actor_visual)]
 if o.section:find("trenchcoat",1,true) then
  local native={greh_trenchcoat_outfit=true,trenchcoat_outfit=true,trenchcoat_brown_outfit=true}
  check(suit.native==(native[o.section]==true),"v8.1.2 trenchcoat policy "..o.section)
 end
 a:set_visual_name('actors\\default');M.apply(a,nil,'-');check(a.visual=='actors\\default','native/login outfit removal '..o.section)
end
-- Every generated body remains covered even if no playable section uses it.
local expected_pairs,expected_open,expected_unavailable,expected_blocked=0,0,0,0
for _,p in ipairs(inventory.pairs) do
 local id=trio_head_data.helmets[p.helmet]
 if p.allowed and id then expected_pairs=expected_pairs+1;if entries[id].open then expected_open=expected_open+#faces+1 end
 elseif p.allowed then expected_unavailable=expected_unavailable+1 else expected_blocked=expected_blocked+1 end
end
check(pairs_count==expected_pairs and pairs_count>0,'exact mapped pair count')
check(open_count==expected_open,'exact open face count')
check(unavailable==expected_unavailable and blocked==expected_blocked,'exact excluded/blocked count')
check(removed==2*expected_pairs,'all removals')
local bodies=0;for _ in pairs(trio_head_data.suits) do bodies=bodies+1 end
print('PASS real catalog checks='..checks..' allowed_pairs='..pairs_count..' open_faces='..open_count..' removals='..removed..' blocked='..blocked..' unavailable='..unavailable..' models='..bodies)
