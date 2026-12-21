-- Data model + deployed Playtest 1 predicates/arithmetic, without a game launch.
-- Run from the repository root: luajit tests/bench_disassembly.lua <scripts-dir>
-- scripts-dir contains the deployed native scripts; shipped scripts load from this checkout.
local scripts=assert(arg[1],'Usage: luajit tests/bench_disassembly.lua <scripts-dir>')..'/'
local function read(p) local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local world,blocked={},{}
local defs={junk={nor='scrap,scrap'},gun={weapon=true,con='barrel,trigger'},outfit={outfit=true,con='cloth'},helmet={helmet=true,con='cloth'},con_only={con='scrap'},af_af_test_iam={nor='scrap'},ammo={ammo=15,parts='casing,2,powder,3'},ammo_custom={ammo=15,parts='casing,1',salvage=.8},unsupported={ammo=15,nor='scrap'},malformed={ammo=15,parts='casing,wrong'},grooming={},swiss_knife={},leatherman_tool={}}
local costs={grooming=.01,swiss_knife=.02,leatherman_tool=.03}
function str_explode(s,sep) local r={};for v in s:gmatch('[^'..sep..']+') do r[#r+1]=v:match('^%s*(.-)%s*$') end;return r end
ini_sys={r_string_ex=function(_,s,k) return (defs[s] or {})[k] end}
itms_manager={ini_parts={r_string_ex=function(_,k,s) return (defs[s] or {})[k=='nor_parts_list' and 'nor' or 'con'] end}}
local lookup={section_exist=function(_,s) return defs[s] and defs[s].parts~=nil end,r_value=function(_,s,k) return defs[s][k] end,r_float_ex=function(_,s,k) return defs[s][k] end}
function ini_file_ex() return lookup end
function GetItemList() return costs end
function IsItem(k,s,o) return k=='ammo' and (defs[s or o:section()] or {}).ammo end
function IsWeapon(o) return defs[o:section()].weapon end
function IsOutfit(o) return defs[o:section()].outfit end
function IsHeadgear(o) return defs[o:section()].helmet end
game={translate_string=function(s) return s end};game_achievements={has_achievement=function() return false end}
local outfit_knife=true;dit_mcm={get_config=function() return outfit_knife end}
db={actor={id=function() return 0 end}};level={object_by_id=function(id) return world[id] end}
XrrSessionActive=true
function XrrWorld() return {IsItemIntentPending=function(_,id) return blocked[id] end} end
local src=read(scripts..'item_parts.script')
local native=setmetatable({ini_parts=itms_manager.ini_parts,string_find=string.find},{__index=_G})
setfenv(assert(loadstring(assert(src:match('(function menu_disassembly.-)function func_disassembly')))),native)()
setfenv(assert(loadstring(assert(src:match('(function is_suitable_dtool.-)function create_disassemble_list')))),native)()
item_parts=native
local logic=setmetatable({},{__index=_G});setfenv(assert(loadfile('gamedata/scripts/trio_bench_craft_logic.script')),logic)()
local inv={items={},belt={}}
local function add(id,sec,owner,cond,uses,rounds)
 local o={sec=sec,owner=owner or 0,cond=cond or .9,uses=uses,rounds=rounds}
 function o:id() return id end;function o:section() return self.sec end;function o:condition() return self.cond end
 function o:parent() return self.owner and {id=function() return o.owner end} end
 function o:get_remaining_uses() return self.uses end;function o:ammo_get_count() return self.rounds end
 world[id]=o;inv.items[id]={id=id,sec=sec,owner=o.owner,cond=o.cond,uses=uses,rounds=rounds,access=o.owner~=0 and o.owner or nil,source=o.owner==0 and 'Backpack' or 'Box '..o.owner};return o
end
add(1,'junk');add(2,'junk',90);add(3,'gun',90);add(4,'outfit');add(5,'helmet');add(6,'ammo',90,nil,nil,7);add(7,'ammo_custom',0,nil,nil,2)
add(8,'unsupported',0,nil,nil,3);add(9,'malformed',0,nil,nil,3);add(10,'con_only');add(11,'af_af_test_iam');add(12,'ammo',0,nil,nil,0);add(13,'junk',0,nil,0);add(14,'junk');blocked[14]=true
add(20,'grooming',90,.5);add(21,'grooming',0,.9);add(22,'grooming',90,.9);add(23,'swiss_knife',90,.8);add(24,'leatherman_tool',0,.7);add(25,'grooming',0,.9,0);add(26,'grooming');blocked[26]=true;add(27,'grooming');world[27].owner=91
local count=0;local function pass(s) count=count+1;print('PASS '..s) end
local function find(rows,id) for _,r in ipairs(rows) do if r.item.id==id then return r end end end
local function ids(rows) local t={};for _,r in ipairs(rows) do t[#t+1]=r.id end;return table.concat(t,',') end
local rows=logic.salvage(inv)
assert(#rows==7 and rows[1].item.id==1 and rows[7].item.id==7)
assert(find(rows,2).item.source=='Box 90' and find(rows,6).item.rounds==7)
pass('standalone native-disassemblable targets; exact sources/rounds; unsafe targets omitted')
local row=find(rows,1)
assert(ids(row.tools)=='21,22,20,23,24' and row.tool==row.tools[1] and logic.tool(inv,world[1])==row.tool)
assert(ids(logic.salvage(inv)[1].tools)==ids(row.tools));pass('all real tools, stable ordering, legacy recommendation, stale/empty omitted')
assert(ids(find(rows,3).tools)=='24' and ids(find(rows,4).tools)=='23,24' and ids(find(rows,5).tools)=='23,24')
outfit_knife=false;assert(#find(logic.salvage(inv),4).tools==5);outfit_knife=true;pass('native weapon and configured DIT outfit/headgear restrictions')
local filtered=logic.salvage(inv,'scrap');assert(#filtered==2 and #filtered[1].tools==5)
assert(#logic.salvage(inv,'powder')==1 and logic.salvage(inv,'powder')[1].item.id==6 and #logic.salvage(inv,'absent')==0)
pass('ingredient filter preserves all compatible tools')
assert(find(rows,6).rate==.45 and find(rows,6).random and find(rows,6).outputs[2].amount==3 and find(rows,7).rate==.8)
pass('ammo per-round quantities and native default/override chances')
local ok,chosen=logic.validate_salvage(inv,row,23,'scrap');assert(ok and chosen.tool.id==23 and row.tool.id==21)
assert(not logic.validate_salvage(inv,row,999));assert(not logic.validate_salvage(inv,find(rows,3),23));pass('explicit alternate tool; immutable old row; no substitution')
local old=inv.items[23];inv.items[23]={id=23,sec=old.sec,owner=91,cond=old.cond};assert(not logic.validate_salvage(inv,row,23));inv.items[23]=old
world[23].cond=.4;assert(not logic.validate_salvage(inv,row,23));world[23].cond=.8
blocked[23]=true;assert(not logic.validate_salvage(inv,row,23));blocked[23]=nil
world[1].owner=90;assert(not logic.validate_salvage(inv,row,21));world[1].owner=0
world[6].rounds=6;assert(not logic.validate_salvage(inv,find(rows,6),21));world[6].rounds=7
pass('moved, changed, pending selection and changed ammo count rejected')
local removed={};for id,r in pairs(inv.items) do if costs[r.sec] then removed[id]=r;inv.items[id]=nil end end
local disabled=find(logic.salvage(inv),6);assert(disabled and #disabled.tools==0 and disabled.tool==nil and not logic.validate_salvage(inv,disabled,21))
for id,r in pairs(removed) do inv.items[id]=r end;pass('no-tool target remains safely displayable')
local lookups,n=0,0
for _ in pairs(inv.items) do n=n+1 end
local lookup_object=level.object_by_id
level.object_by_id=function(id) lookups=lookups+1;return lookup_object(id) end
logic.salvage(inv);level.object_by_id=lookup_object
assert(lookups<=2*n);pass('standalone tool engine lookups grow linearly with snapshot size')
local ammo_src=read(scripts..'ammo_maker.script');local made={}
local ammo_env=setmetatable({part_lookup=lookup,ui_item={get_sec_name=function(s) return s end},is_empty=function(t) return next(t)==nil end,utils_item={discharge=function(o) made.spent=o:id() end,degrade=function(o,n) made.degrade=n end},math=setmetatable({random=function() return 0 end},{__index=math})},{__index=_G})
setfenv(assert(loadstring(assert(ammo_src:match('(function do_breakdown.-)function timer_disassembly_item')))),ammo_env)()
local actual=ammo_env.do_breakdown({world[6]},world[21]);assert(actual.casing==14 and actual.powder==21 and made.spent==6 and made.degrade==.0001)
ammo_env.math.random=function() return 1 end;assert(next(ammo_env.do_breakdown({world[6]},world[21]))==nil)
assert(ammo_src:find('or 0.45',1,true) and ammo_src:find('if math.random() < salvage_coef',1,true));pass('deployed ammo_maker arithmetic and unchanged consumption/degradation')
print(count..' groups PASS (data model only; no game launch)')
