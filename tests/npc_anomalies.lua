-- Lua 5.1 from bottle root: lua <work>/tests/npc_anomalies.lua <work> drive_c/Games
-- Actual NDA scripts and AMCM option trees, engine objects and time simulated.
local root, games = arg[1] or ".", arg[2]
local callbacks, online, zones, options, now, tick = {}, {}, {}, {}, 1000
local function vec(x)
    return {x=x,y=0,z=0,set=function(_,v) return vec(v) end,
        distance_to=function(a,b) return math.abs(a.x-b.x) end}
end
local env=setmetatable({
    clsid={script_stalker=1,stalker=2,actor=3,script_actor=4,obj_bolt=5},AC_ID=0,
    move={walk=1,stand=2,run=3},vector=vec,debug=false,
    time_global=function() return now end,
    printf=function(f,...) assert(not f:find("FAIL"),string.format(f,...)) end,
    db={OnlineStalkers={},storage={}},bind_anomaly_field={fields_by_names={}},
    level={object_by_id=function(id) return online[id] end,name=function() return "l01_escape" end},
    alife_object=function(id) return zones[id] end,
    CreateTimeEvent=function(_,name,_,f) assert(name=="nda_tick") tick=f end,
    ResetTimeEvent=function() end, RemoveTimeEvent=function() tick=nil end,
    RegisterScriptCallback=function(k,f) assert(not callbacks[k],k) callbacks[k]=f end,
    axr_main={config={r_value=function(_,group,key,kind,default)
        assert(group=="mcm")
        if options[key]~=nil then return options[key] end
        return default
    end}},
    XrrPlayers=function() return {IsPlayerDummy=function(_,id) return id==99 end} end,
    get_object_story_id=function(id) return id==31 end,
    IsStalker=function(o) return o:clsid()<=4 end,
    IsTrader=function() return false end,
    SYS_GetParam=function(_,_,k) assert(k=="shock_protection") return 0.25 end,
    ranks={get_obj_rank_name=function(n) return n.rank or "novice" end},
    xr_eat_medkit={consume_medkit=function() return "used" end},
    xr_corpse_detection={evaluator_corpse={find_valid_target=function() return true end}},
}, {__index=_G})
local function load(name)
    local mod=setmetatable({}, {__index=env})
    env[name]=mod
    setfenv(assert(loadfile(root.."/gamedata/scripts/"..name..".script")),mod)()
    return mod
end
load("trio_npc_anomalies")
local mcm=load("zzzz_trio_npc_anomalies_mcm")
local pages={{id="other",gr={}},{id="trio_pose",gr={{id="voice"}}}}
mcm.on_mcm_load(pages)
mcm.on_mcm_load(pages)
local row=pages[2].gr[2]
assert(#pages==2 and #pages[1].gr==0 and #pages[2].gr==2)
assert(row.id=="npc_anomalies" and row.type=="check" and row.def==true)
for _,name in ipairs({"npc_settings","anomalies_settings","location_settings","mcm","main","heal_guard","loot_guard"}) do
    local mod=load("zz_priler_nda_"..name)
    if mod.on_game_start then mod.on_game_start() end
end
local nda=env.zz_priler_nda_mcm
for _,group in ipairs(nda.on_mcm_load().gr) do
    for _,o in ipairs(group.gr) do
        assert(o.id~="mod_enabled" and o.id~="clear_avoid_restrictors")
        if o.def~=nil then assert(nda.get_config(o.id)==o.def,o.id) end
    end
end
local function npc(id,class)
    local n={x=0,mode=1,blocked="quest_lock",enabled=false,feel=false,
        id=function() return id end,clsid=function() return class or 1 end,
        invulnerable=function(o) return o.protected end,alive=function(o) return not o.dead end,
        profile_name=function() return "generic" end,section=function() return "stalker" end,
        name=function() return "npc"..id end,position=function(o) return vec(o.x) end,
        get_enable_anomalies_damage=function(o) return o.enabled end,
        set_enable_anomalies_damage=function(o,v) o.enabled=v end,
        get_enable_anomalies_pathfinding=function(o) return o.feel end,
        set_enable_anomalies_pathfinding=function(o,v) o.feel=v end,
        inside_anomaly=function() return false end,
        movement_type=function(o) return o.mode end,set_movement_type=function(o,v) o.mode=v end,
        character_community=function() return "stalker" end,
        best_enemy=function(o) return o.enemy end,has_info=function(o,i) return o[i] end,
        item_in_slot=function() return {section=function() return "suit" end} end,
        in_restrictions=function(o) return o.blocked end,
        add_restrictions=function(o,_,v) o.blocked=o.blocked..","..v end,
        remove_restrictions=function(o,_,v)
            assert(not v:find("quest_lock")) o.blocked=o.blocked:gsub(","..v,"")
        end
    }
    online[id]=n
    table.insert(env.db.OnlineStalkers,id)
    return n
end
local function zone(id)
    local z={id=function() return id end,name=function() return "electra_"..id end,
        section=function() return "zone_mine_electric" end,position=function() return vec(8) end,
        is_enabled_anomaly=function(o) return not o.disabled end,is_anomaly=function() return true end}
    z.section_name=z.section
    env.bind_anomaly_field.fields_by_names[id]={object=z}
    zones[id]=z
    return z
end
local z=zone(101)
local function step(ms) now=now+(ms or 2100) assert(tick()==false) end
local function hit(n)
    local h,f={draftsman=z,power=1},{ret_value=true}
    callbacks.npc_on_before_hit(n,h,0,f)
    return h.power
end
local function contact(n,ok)
    local f={ret_value=ok~=false}
    callbacks.anomaly_on_before_activate(z,n,f)
    return f.ret_value
end
local function toggle(v)
    options["trio_pose/npc_anomalies"]=v
    callbacks.on_option_change()
end
local actor=npc(0,3)
env.db.actor=actor
local ordinary,body,story,friend=npc(17),npc(18),npc(31),npc(32)
local mutant,avatar,guard,runner=npc(33,6),npc(99),npc(35),npc(36,2)
local prior=npc(37)
prior.enabled,prior.feel=true,true
body.dead=true
guard.mode=2
runner.mode=3
friend.npcx_is_companion=true
ordinary.rank="veteran"
env.XrrSessionActive,env.XrrOwnsWorld=true,true
callbacks.on_game_load()
callbacks.actor_on_first_update()
for _,o in pairs(online) do callbacks.npc_on_net_spawn(o) end
assert(ordinary.enabled and runner.enabled and not guard.enabled)
for _,o in ipairs({actor,avatar,body,story,friend,mutant}) do assert(not o.enabled) end
assert(not contact(friend) and not contact(story) and hit(friend)==0 and hit(story)==0)
assert(hit(actor)==1 and hit(avatar)==1 and hit(mutant)==1)
assert(not contact(ordinary,false))
math.randomseed(19)
options["nda/ranks/rank_veteran_miss_chance"]=1
step()
assert(ordinary.feel and not friend.feel and not avatar.feel and not mutant.feel)
assert(env.xr_eat_medkit.consume_medkit(ordinary)=="used")
ordinary.x=8
assert(env.xr_eat_medkit.consume_medkit(ordinary)==nil)
local looter={object=ordinary,a={vertex_position=vec(8)}}
assert(not env.xr_corpse_detection.evaluator_corpse.find_valid_target(looter))
ordinary.x=0
for id=102,104 do zone(id) end
step()
assert(not ordinary.feel and ordinary.blocked:find("electra_"))
toggle(false)
assert(not ordinary.enabled and not ordinary.feel and ordinary.blocked=="quest_lock")
assert(prior.enabled and prior.feel)
assert(hit(ordinary)==1 and env.xr_corpse_detection.evaluator_corpse.find_valid_target(looter))
ordinary.x=8
assert(env.xr_eat_medkit.consume_medkit(ordinary)=="used")
ordinary.x=0
for _,o in pairs(zones) do o.disabled=true end
toggle(true)
step()
assert(not ordinary.feel and ordinary.enabled)
z.disabled=false
step()
assert(contact(ordinary) and hit(ordinary)==0.75)
assert(contact(runner))
env.XrrOwnsWorld=false
local peer=npc(80)
callbacks.npc_on_net_spawn(peer)
step()
assert(not peer.enabled and not peer.feel and hit(peer)==1)
env.XrrOwnsWorld=true
for i=41,43 do
    local v=npc(i)
    callbacks.npc_on_net_spawn(v)
    assert(v.enabled and contact(v))
    v.dead=true
end
step()
assert(not contact(runner) and hit(runner)==0)
step(61000)
assert(contact(runner))
callbacks.npc_on_net_destroy(runner)
env.XrrSessionActive=false
env.XrrOwnsWorld=nil
local fresh=npc(36)
callbacks.npc_on_net_spawn(fresh)
assert(fresh.enabled)
print("NDA: switches, host/peer, exclusions, protection, avoidance modes, guards, armor, minute cap passed")
if not games then return end

-- Execute the installed Lua vetoes, with a synthetic spherical shape and distance.
-- This cannot exercise the native contact, hit, particles or network code.
local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r","")
    f:close()
    return s
end
local mods = games.."/GAMMA/mods/"
local field = read(mods.."190- Screen Space Shaders 24 - Ascii1457/gamedata/scripts/bind_anomaly_field.script")
local fixes = read(games.."/Anomaly/gamedata/scripts/aaaa_script_fixes_mp.script")
local function method(s, name)
    return assert(s:match("function "..name.."%b().-\nend%f[%W]"), name)
end
local ctx = {
    math=math, AC_ID=0, clsid=env.clsid,
    IsStalker=function(o) return o:clsid() <= 4 end,
    IsMonster=function(o) return o:clsid() == 6 end,
    alife_object=function(id) return id end,
    utils_stpk={get_anom_zone_data=function() return {shapes={{radius=3}}} end}
}
local source = method(field, "anomaly_on_before_activate").."\n"..
    method(fixes,"is_outside_damage_radius").."\n"..method(fixes,"anomaly_on_before_activate_pathfinding")
setfenv(assert(loadstring(source)), ctx)()
local function allowed(section, obj, distance, initial)
    local zone = {id=function() return 85 end, section=function() return section end,
        position=function() return {distance_to_sqr=function(_,d) return d.x*d.x end} end}
    obj.position = function() return vec(distance) end
    local flags = {ret_value=initial}
    ctx.anomaly_on_before_activate(zone, obj, flags)
    ctx.anomaly_on_before_activate_pathfinding(zone, obj, flags)
    zone.name=zone.section
    callbacks.anomaly_on_before_activate(zone,obj,flags)
    return flags.ret_value
end
for _,case in ipairs({
    {"234- Dynamic Anomalies Overhaul - Demonized","zone_mine_electric","shock"},
    {"158- ABF - Jurkonov","zone_mine_thermal","light_burn"},
    {"G.A.M.M.A. Actor Damage Balancer","zone_mine_gravitational","strike","_weak"}
}) do
    local name = case[2]..(case[4] or "")
    local cfg = read(mods..case[1].."/gamedata/configs/zones/"..case[2]..".ltx")
    local section = assert(cfg:match("%["..name.."%]([^%[]+)"))
    assert(section:match("hit_type%s*=%s*([%w_]+)") == case[3])
    assert(section:match("blowout_particles%s*=%s*[%w_]"))
    assert(allowed(name,ordinary,0.5,true))
    assert(not allowed(name,ordinary,2.5,true))
    assert(not allowed(name,ordinary,3.5,true))
    assert(not allowed(name,ordinary,0.5,false))
    assert(not allowed(name,body,0.5,true))
    assert(allowed(name,actor,2.5,true))
    assert(allowed(name,mutant,0.5,true) and not allowed(name,mutant,2.5,true))
    print(name,case[3],"Lua vetoes passed, native activation untested")
end
