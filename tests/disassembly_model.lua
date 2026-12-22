-- Pure rules of trio_disassembly_model with minimal engine doubles.
-- Run from the repository root: luajit tests/disassembly_model.lua
local function object(sec,cond,extra)
    local o={sec=sec,cond=cond or 1}
    function o:section() return self.sec end;function o:condition() return self.cond end
    function o:id() return 7 end
    function o:weapon_scope_status() return 2 end;function o:weapon_silencer_status() return 1 end
    function o:weapon_grenadelauncher_status() return 0 end
    function o:get_ammo_in_magazine() return 17 end;function o:get_ammo_type() return 1 end
    function o:ammo_get_count() return 15 end
    for k,v in pairs(extra or {}) do o[k]=v end
    return o
end
local ini={wpn={inv_weight=3.3,single_handed=0},pistol={inv_weight=1.1}}
ini_sys={r_float_ex=function(_,s,k) return (ini[s] or {})[k] end,r_string_ex=function() end}
itms_manager={ini_parts={r_float_ex=function() return 40 end}}
function IsItem(k,s)
    if k=='part' then return s:find('^prt_')~=nil end
    if k=='ammo' then return s:find('^ammo')~=nil or nil end
    if k=='multiuse' then return s=='glue' and 5 or nil end
end
function IsWeapon(o) return o.sec=='wpn' or o.sec=='pistol' end
function IsOutfit(o) return o.sec=='outfit' end
function IsHeadgear() return false end
arti_jamming={is_barrel=function(s) return s:find('barrel')~=nil end}
zzzz_arti_jamming_repairs={act_fieldstrip=function() end,sort_parts=function(_,a,b) return a<b end}
local parts={prt_bolt=60,prt_barrel=80,prt_tube=-1,prt_pin=0,wpn=100,other=50}
item_parts={get_parts_con=function() return parts end}
utils_item={has_scope=function() end,addon_attached=function() return true end,
    get_ammo=function() return {'ammo_fmj','ammo_ap'} end,is_degradable=function(_,s) return s:find('^prt_')~=nil end}
utils_data={collect_section=function() return {'prt_i_scrap'} end,
    read_from_ini=function(_,_,key) return key=='scope_name' and 'scope_x' or key end}
trio_bench_craft_logic={outputs=function(o)
        if o.sec:find('^ammo') then return {{sec='powder',amount=2}},true,.45 end
        return {{sec='cloth',amount=1},{sec='cloth',amount=1},{sec='wire',amount=1}}
    end,ammo_table=function() return {r_value=function() return '.001' end} end}
function GetItemList() return {swiss_knife=.09,leatherman_tool=.025} end
local options={consume_warning=true,swiss_limit=10,leatherman_limit=20}
dit_mcm={get_config=function(k) return options[k] end}
local model=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_disassembly_model.script')),model)()
local checks=0
local function check(value,why) assert(value,why);checks=checks+1 end
local function near(a,b) return math.abs(a-b)<1e-9 end
local function by(rows) local t={};for _,r in ipairs(rows) do t[r.sec]=r end;return t end

local rows=model.details(object('wpn',.3))
local r=by(rows)
check(rows[1].sec=='prt_barrel' and rows[2].sec=='prt_bolt','barrel first, then native order')
check(not r.wpn and not r.other,'own section and non-parts skipped')
check(near(r.prt_bolt.chance,.7) and near(r.prt_bolt.cond,.6) and r.prt_bolt.removable and r.prt_bolt.random,'part chance and condition')
check(not r.prt_barrel.removable,'barrel never removable')
check(r.prt_tube.cond==-1 and r.prt_tube.chance==0 and r.prt_tube.max==0 and not r.prt_tube.removable,'taken out part')
check(r.prt_pin.cond==0 and r.prt_pin.chance==0 and not r.prt_pin.removable,'broken part')
check(r.prt_i_scrap.min==0 and r.prt_i_scrap.max==3 and near(r.prt_i_scrap.expect,.6) and r.prt_i_scrap.random,'spare parts by weight')
check(r.scope_x.kind=='addon' and not r.silencer_name,'only attached addons')
check(r.ammo_ap.kind=='mag' and r.ammo_ap.max==17 and not r.ammo_ap.random,'loaded magazine')
check(rows[#rows].sec=='ammo_ap','magazine last')
check(near(model.details(object('wpn',.9))[2].chance,1),'chance is capped')
check(by(model.details(object('pistol',.5))).prt_i_scrap.max==1,'single handed default: one try')

local saved=zzzz_arti_jamming_repairs.act_fieldstrip;zzzz_arti_jamming_repairs.act_fieldstrip=nil
check(not by(model.details(object('wpn'))).prt_bolt.removable,'no field strip module');zzzz_arti_jamming_repairs.act_fieldstrip=saved
r=by(model.details(object('outfit',.5)))
check(r.prt_bolt and not r.prt_bolt.removable and not r.prt_i_scrap,'outfit: parts only')
r=by(model.details(object('ammo_x')))
check(r.powder.max==30 and near(r.powder.expect,13.5) and r.powder.random,'ammo rule per round')
rows=model.details(object('junk'))
check(#rows==2 and rows[1].sec=='cloth' and rows[1].max==2 and not rows[1].random,'equal parts merged')

check(model.amount_text({max=1,expect=1})=='' and model.amount_text({max=3,expect=3})=='3','certain amounts')
check(model.amount_text({max=3,random=true})=='0-3' and model.amount_text({max=30,expect=13.5,random=true})=='~14','random amounts')
check(model.amount_text({max=0,expect=0})=='','nothing for a taken part')
check(model.yield({{sec='a',expect=.5},{sec='b',expect=2},{sec='a',expect=1}},'a')==1.5,'yield sums the section')
check(model.wear(object('wpn'),'leatherman_tool')==.025 and model.wear(object('ammo_x'),'swiss_knife')==.001,'wear by kind')

local knife={sec='swiss_knife',cond=.2}
check(model.tool_ok(knife,.09),'above the limit')
knife.cond=.19;check(not model.tool_ok(knife,.09),'would end at the limit')
check(not model.tool_ok({sec='leatherman_tool',cond=.22},.025),'own limit per kit')
options.consume_warning=false;check(model.tool_ok(knife,.09),'warning off');options.consume_warning=true

local bag={}
local function put(id,sec,cond,count) bag[id]=object(sec,cond,{ammo_get_count=function() return count end}) end
local actor={iterate_inventory=function(_,f) for id,o in pairs(bag) do o.id=function() return id end;f(nil,o) end end}
put(1,'ammo_fmj',1,10);put(2,'wpn',.5);put(3,'cloth',1)
local before=model.snapshot(actor)
bag[2]=nil;put(1,'ammo_fmj',1,27);put(4,'ammo_fmj',1,3);put(5,'prt_bolt',.6);put(6,'prt_bolt',.4);put(7,'cloth',1);put(8,'cloth',1)
rows=model.diff(before,model.snapshot(actor))
check(#rows==4 and rows[1].sec=='prt_bolt' and rows[1].cond==.6 and rows[2].cond==.4,'condition items one by one')
check(rows[3].sec=='ammo_fmj' and rows[3].n==20,'merged and new rounds as one total')
check(rows[4].sec=='cloth' and rows[4].n==2,'other items summed')
print('PASS '..checks..' disassembly model checks')
