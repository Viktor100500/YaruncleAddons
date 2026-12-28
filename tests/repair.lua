-- Fast tests of the shipped service module. No game/UI/network simulation.
-- Run from this checkout: luajit tests/repair.lua
local script=arg[1] or "gamedata/scripts/trio_service_logic.script"
local function noop() end
local settings={
    glue_e={repair_tool=true,repair_only="outfit_novice",repair_min_condition=.7,repair_max_condition=.99,
        repair_add_condition=.05,repair_use_parts=true,repair_parts_sections="duct_tape",max_uses=2},
    duct_tape={repair_part_bonus=.03},bolt={class="II_BOLT"},
    cleaning_kit_r5={repair_tool=true,repair_only="bolt",repair_min_condition=.6,repair_max_condition=.99,
        repair_add_condition=.4,max_uses=5},
    toolkit_r5={repair_tool=true,repair_only="bolt",repair_min_condition=.01,repair_max_condition=.99,
        repair_add_condition=1,max_uses=3},
    novice_outfit={class="E_STLK",repair_type="outfit_novice"},wpn_ak74={class="WP_AK74",repair_type="rifle_5"},prt_w_bolt_6={kind="i_part",repair_type="bolt"},
    helm_test={class="E_HLMET",repair_type="helmet"},wpn_knife={class="WP_KNIFE",kind="w_melee",repair_type="knife"},
    prt_o_fabrics_1={kind="i_part",repair_type="fabrics"},af_medusa={class="SCRPTART",kind="i_arty"},
    af_container={kind="i_arty_cont"},
    itm_artefactskit={repair_tool=true,repair_only="af_medusa",repair_use_parts=true,
        repair_min_condition=0,repair_max_condition=.99,repair_add_condition=0,repair_parts_match=true,max_uses=10},
    condition_tool={repair_tool=true,repair_only="outfit_novice",repair_min_condition=.1,repair_max_condition=.99,repair_add_condition=.1}
}
ini_sys={r_float_ex=function(_,s,k) return settings[s] and settings[s][k] end,
    r_string_ex=function(_,s,k) return settings[s] and settings[s][k] end,
    r_bool_ex=function(_,s,k) return settings[s] and settings[s][k] end}
function parse_list(_,s,k)
    local r={}; for name in tostring(settings[s] and settings[s][k] or ""):gmatch("[^, ]+") do r[name]=true end
    return r
end
function IsItem(kind,sec,obj)
    sec=sec or obj:section()
    if kind=="repair" then return settings[sec] and settings[sec].repair_tool end
    if kind=="multiuse" then return settings[sec] and settings[sec].max_uses end
    if kind=="part" then return settings[sec] and settings[sec].kind=="i_part" end
    if kind=="artefact" then return settings[sec] and settings[sec].class=="SCRPTART" end
end
function GetItemList(kind)
    local result={}
    for sec in pairs(settings) do if IsItem(kind,sec) then result[sec]={} end end
    return result
end
local world,parts={},{}
local actor={id=function() return 0 end}
function actor:iterate_inventory(f) for _,o in pairs(world) do if o.owner==0 and o.sec and not o.hidden then f(self,o) end end end
local function box(id)
    local b={id=function() return id end,clsid=function() return 1 end}
    function b:iterate_inventory_box(f) for _,o in pairs(world) do if o.owner==id and o.sec then f(self,o) end end end
    world[id]=b; return b
end
-- Fixtures for the shared storage contract; access logic itself is covered by
-- nearby_storage.lua. The service must consume only its accepted sources.
trio_nearby_storage={}
function trio_nearby_storage.scan(stashId)
    local snap={range=10,sources={},by_id={},owner_by_id={}}
    for _,id in ipairs({90,91}) do
        local b=world[id]
        if b and not b.denied and (not b.requires_stash or stashId==id) then
            local src={id=id,items={}};snap.by_id[id]=src;snap.sources[#snap.sources+1]=src
            for oid,o in pairs(world) do
                if o.owner==id and o.sec then src.items[#src.items+1]=o;snap.owner_by_id[oid]=id end
            end
        end
    end
    return snap
end
function trio_nearby_storage.check_item(stashId,boxId,itemId,from_actor,snap)
    snap=snap or trio_nearby_storage.scan(stashId)
    local o=world[itemId]
    if snap.by_id[boxId] and o and o.owner==(from_actor and 0 or boxId) then return o,snap.by_id[boxId] end
end
function alife_object(id)
    local o=world[id]
    return o and {parent_id=o.server_owner or o.owner}
end
function get_object_by_id(id) return world[id] end
function GetStashesInRange(range) assert(range==10); return {90,91,90} end
clsid={inventory_box_s=1}; db={actor=actor}; world[0]=actor
arti_jamming={has_parts=function(o) return o.sec=="wpn_ak74" end,is_part=function(s) return s:find("prt_w_",1,true) end,
    is_barrel=function(s) return s:find("barrel",1,true) end}
-- The same steps as GAMMA's routine for a part dragged onto a weapon.
local swaps={}
function arti_jamming.try_replace_part(wpn,table_,part,using_tool)
    local sec,old=part:section(),nil
    old=table_[sec]; table_[sec]=math.floor(part:condition()*100)
    if old==-1 then world[part:id()]=nil else part:set_condition(old/100) end
    item_parts.set_parts_con(wpn:id(),table_)
    swaps[#swaps+1]={id=part:id(),tool=using_tool}
    if wpn:condition()>.6 then wpn:set_condition(wpn:condition()-(using_tool and .06 or .16)) end
end
item_parts={get_parts_con=function(o,_,evaluate) assert(not evaluate); return parts[o:id()] end,
    set_parts_con=function(id,p) parts[id]=p end}
zzzz_arti_jamming_repairs={current_id=function() return -1 end,reset_cgd=noop}
item_repair={}; game_achievements={has_achievement=function() return false end}
game_statistics={increment_statistic=noop}; utils_obj={play_sound=noop}; GetActorMenu=function() end
-- Adapters represent the engine API only; all selection, price and repair calculations run from the shipped script.
utils_item={get_cond_static=function(c) return c end}
local debits={}
function alife_release(o)
    debits[#debits+1]=o:id(); world[o:id()]=nil; return true
end
function utils_item.discharge(o)
    debits[#debits+1]=o:id()
    if o.uses and o.uses>1 then o.uses=o.uses-1; return o.uses end
    world[o:id()]=nil; return 0
end
function utils_item.degrade(o,n)
    debits[#debits+1]=o:id()
    if o.c>n then o.c=math.max(.01,math.min(.99,o.c-n)); return o.c end
    world[o:id()]=nil; return 0
end
local function object(id,sec,c,owner,uses)
    local o={sec=sec,c=c,owner=owner,uses=uses}
    function o:id() return id end
    function o:section() return self.sec end
    function o:parent() return world[self.owner] end
    function o:condition() return self.c end
    function o:set_condition(cn) self.c=cn end
    function o:get_remaining_uses() return self.uses end
    function o:get_max_uses() return settings[self.sec].max_uses end
    function o:set_remaining_uses(n) self.uses=n end
    world[id]=o; return o
end
local service={}; setmetatable(service,{__index=_G})
setfenv(assert(loadfile(script)),service)()
local function reset(c,uses)
    world={ [0]=actor }; parts={}; debits={}; box(90); box(91)
    object(1,"novice_outfit",c or .82,0)
    object(2,"glue_e",1,90,uses or 2)
    object(3,"glue_e",1,0,2)
    object(4,"duct_tape",1,91)
end
local function preview(sel) return service.view(service.scan(90),sel or {target=1,tool=2,bonus=4}) end
local function move(plan)
    for _,k in ipairs({"target","tool","bonus"}) do if plan[k] then world[plan[k].id].owner=0 end end
end
local function near(a,b) assert(math.abs(a-b)<.000001,tostring(a).." != "..tostring(b)) end
local function pass(name,f) f(); print("PASS "..name) end
pass("1 armor preview 82 -> 90 and exact cost",function()
    reset(); local v=preview(); assert(v.ok); near(v.before,82); near(v.after,90)
    assert(v.cost[1].before==2 and v.cost[1].after==1 and v.cost[2].removed)
    assert(#v.targets==1 and #v.tools==2); assert(world[2].uses==2 and world[4])
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); near(world[1].c,.9)
    assert(world[2].uses==1 and world[3].uses==2 and not world[4])
end)
pass("2 WPO bolt 72 -> 99 weapon 83 -> 93 kit 5 -> 4",function()
    reset(); object(10,"wpn_ak74",.83,90); object(11,"cleaning_kit_r5",1,91,5)
    parts[10]={prt_w_bolt_6=72,wpn_ak74=83}
    local v=preview({target=10,tool=11,part="prt_w_bolt_6"}); assert(v.ok)
    near(v.before,83); near(v.after,93); assert(v.part_before==72 and v.part_after==99)
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); near(world[10].c,.93)
    assert(parts[10].prt_w_bolt_6==99 and world[11].uses==4)
end)
pass("3 detached bolt 60 -> 100 kit 5 -> 4",function()
    reset(); object(10,"prt_w_bolt_6",.60,90); object(11,"cleaning_kit_r5",1,91,5)
    object(12,"bolt",1,0); assert(not service.scan(90).items[12])
    local v=preview({target=10,tool=11}); assert(v.ok); assert(v.after==100)
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); near(world[10].c,1); assert(world[11].uses==4)
end)
pass("4 selected box ID only; duplicate actor kit untouched",function()
    reset(); local v=preview(); local moved={}; assert(service.validate(service.scan(90),v.plan,moved))
    world[2].owner=0; assert(not service.validate(service.scan(90),v.plan,moved))
    moved[2]=true; assert(service.validate(service.scan(90),v.plan,moved))
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); assert(debits[1]==2 and world[3].uses==2)
end)
pass("5 last charge removed and duplicate/repeated confirm untouched",function()
    reset(nil,1); local v=preview(); move(v.plan)
    assert(service.commit(service.scan(90),v.plan)); assert(not world[2] and world[3].uses==2)
    assert(not service.commit(service.scan(90),v.plan)); assert(#debits==2)
end)
pass("6 no tool gives reason and zero debit",function()
    reset(); world[2]=nil; world[3]=nil
    local v=preview(); assert(not v.ok and v.reason=="no_tool" and #debits==0)
    near(world[1].c,.82); assert(world[4])
end)
pass("7 below minimum 62 < 70 gives reason and zero debit",function()
    reset(.62); local v=preview(); assert(not v.ok and v.reason=="below_min" and v.min==70)
    assert(#debits==0 and world[2].uses==2 and world[4]); near(world[1].c,.62)
end)
pass("missing resource before confirm: no free repair and no lost bonus",function()
    reset(); local v=preview(); move(v.plan); world[2]=nil
    assert(not service.commit(service.scan(90),v.plan)); near(world[1].c,.82)
    assert(world[4] and #debits==0 and world[3].uses==2)
end)
pass("changed state/price/bonus/parts rejected",function()
    reset(); local v=preview(); move(v.plan); world[4].c=.5
    assert(not service.commit(service.scan(90),v.plan)); assert(#debits==0)
    reset(); v=preview(); move(v.plan); settings.glue_e.repair_add_condition=.06
    assert(not service.commit(service.scan(90),v.plan)); assert(#debits==0)
    settings.glue_e.repair_add_condition=.05
    reset(); object(10,"wpn_ak74",.83,0); object(11,"cleaning_kit_r5",1,0,5)
    parts[10]={prt_w_bolt_6=72}; v=preview({target=10,tool=11,part="prt_w_bolt_6"})
    parts[10].prt_w_bolt_6=71; assert(not service.commit(service.scan(90),v.plan)); assert(#debits==0)
end)
pass("WPO thresholds and cleaner priority",function()
    reset(); object(10,"wpn_ak74",.83,0); object(11,"cleaning_kit_r5",1,0,5); object(12,"toolkit_r5",1,0,3)
    parts[10]={prt_w_bolt_6=59}
    assert(preview({target=10,tool=11,part="prt_w_bolt_6"}).reason=="below_min")
    assert(preview({target=10,tool=12,part="prt_w_bolt_6"}).ok)
    parts[10].prt_w_bolt_6=72
    assert(preview({target=10,tool=12,part="prt_w_bolt_6"}).reason=="cleaner_priority")
    parts[10].prt_w_bolt_6=98
    assert(preview({target=10,tool=11,part="prt_w_bolt_6"}).reason=="above_max")
end)
pass("condition tool debit and actor-only commit gate",function()
    reset(); object(5,"condition_tool",.5,90)
    local v=preview({target=1,tool=5}); assert(v.ok); near(v.cost[1].after,30)
    assert(not service.commit(service.scan(90),v.plan)); assert(#debits==0)
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); near(world[5].c,.3)
end)
pass("resource failure cannot improve target or spend bonus",function()
    reset(); local v=preview(); move(v.plan)
    local original=utils_item.discharge; utils_item.discharge=function() return nil end
    assert(not service.commit(service.scan(90),v.plan)); near(world[1].c,.82); assert(world[4])
    utils_item.discharge=original
end)
pass("471 lowest-condition bonus by section, stable exact ID",function()
    reset(); object(6,"duct_tape",.5,90)
    local v=preview({target=1,tool=2,bonus=6}); assert(v.ok and #v.bonuses==1 and v.bonuses[1].id==6)
    assert(preview().ok and preview({target=1,tool=2}).bonuses[1].id==6)
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); assert(world[4] and not world[6])
end)
pass("release refused cannot improve target or spend bonus",function()
    reset(nil,1); local v=preview(); move(v.plan)
    local old=alife_release; alife_release=function() return false end
    local ok,reason=service.commit(service.scan(90),v.plan)
    assert(not ok and reason=="error");near(world[1].c,.82)
    assert(world[4] and world[2].uses==1 and world[3].uses==2)
    alife_release=old
end)
pass("ceil, achievement and detached-part condition policy",function()
    reset(.821); local v=preview(); assert(v.before==83 and v.after==91)
    game_achievements.has_achievement=function() return true end
    v=preview(); assert(v.bonus==5 and v.after==93)
    game_achievements.has_achievement=function() return false end
    reset(); object(10,"prt_w_bolt_6",.61,0); object(11,"cleaning_kit_r5",1,0,5)
    local old=utils_item.get_cond_static; utils_item.get_cond_static=function(c) return c<=75 and 75 or 100 end
    v=preview({target=10,tool=11}); assert(v.after==100)
    utils_item.get_cond_static=old
end)
pass("stale xrRazom server ownership rejects before last-use debit",function()
    reset(nil,1); local v=preview(); move(v.plan)
    XrrIsConnected=function() return true end; xrr_is_host_owned=function(id) return id==2 end
    assert(not service.commit(service.scan(90),v.plan)); assert(world[2].uses==1 and #debits==0 and world[4])
    XrrIsConnected=nil; xrr_is_host_owned=nil
end)
pass("missing installed part follows native repair-kit path, no donor",function()
    reset(); object(10,"wpn_ak74",.83,0); object(12,"toolkit_r5",1,0,3)
    parts[10]={prt_w_bolt_6=-1}
    local v=preview({target=10,tool=12,part="prt_w_bolt_6"}); assert(v.ok and v.part_before==-1)
    assert(service.commit(service.scan(90),v.plan)); assert(parts[10].prt_w_bolt_6==99 and world[12].uses==2)
end)

local function target_row(v,id)
    for _,row in ipairs(v.targets) do if row.id==id then return row end end
    error("missing target "..id)
end
pass("five target categories, helmet and knife, installed parts stay in parent",function()
    reset(); object(10,"wpn_ak74",.83,90); parts[10]={prt_w_bolt_6=72}
    object(11,"prt_w_bolt_6",.6,91); object(12,"prt_o_fabrics_1",.6,90)
    object(13,"helm_test",.8,0); object(14,"wpn_knife",.8,0); object(15,"af_medusa",.4,91)
    object(16,"af_container",1,0) -- a container is not an artifact target
    local old=settings.condition_tool.repair_only
    settings.condition_tool.repair_only=old..",helmet,knife,fabrics"
    local v=preview({})
    local expected={[1]="armor",[10]="weapon",[11]="weapon_parts",[12]="armor_parts",[13]="armor",[14]="weapon",[15]="artifacts"}
    local seen={}
    for _,row in ipairs(v.targets) do
        assert(not seen[row.id] and expected[row.id]==row.category and type(row.available)=="boolean")
        seen[row.id]=true
    end
    -- The weapon has no kit, but the loose bolt can be swapped into it.
    assert(#v.targets==7 and target_row(v,1).available and target_row(v,10).available)
    for id in pairs(expected) do assert(seen[id]) end
    settings.condition_tool.repair_only=old
end)
pass("ordinary UIRepair path accepts no optional bonus and preserves valid bonus",function()
    reset(); local v=preview({target=1,tool=2})
    assert(v.ok and v.bonus==0 and v.after==87 and #v.cost==1 and target_row(v,1).available)
    local b=preview(); assert(b.ok and b.after==90 and #b.cost==2)
    world[4]=nil; v=preview({target=1,tool=2}); assert(v.ok and target_row(v,1).available)
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); near(world[1].c,.87)
end)
pass("availability disappears after final matching tool, target remains listed",function()
    reset(nil,1); world[3]=nil
    local v=preview({target=1,tool=2}); assert(v.ok and target_row(v,1).available)
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); assert(not world[2])
    v=preview({target=1}); assert(#v.targets==1 and not target_row(v,1).available and v.reason=="no_tool")
end)
pass("native melter donor formula, charge and artefact state",function()
    reset(); object(20,"itm_artefactskit",1,90,3); object(21,"af_medusa",.4,91)
    object(22,"af_medusa",.37,0)
    local v=preview({target=21,tool=20})
    assert(v.artifact_recipe and not v.ok and v.reason=="donor_required")
    assert(target_row(v,21).category=="artifacts" and #v.tools==1)
    v=preview({target=21,tool=20,bonus=22})
    assert(v.ok and v.plan.operation=="melter" and v.bonus==37 and v.after==77)
    zz_item_artefact={cond_t={}}
    move(v.plan);assert(service.commit(service.scan(90),v.plan))
    near(world[21].c,.77);near(zz_item_artefact.cond_t[21],.77)
    assert(world[20].uses==2 and not world[22])
    world[20].uses=1
    v=preview({target=21,tool=20});assert(not v.ok and v.reason=="melter_charge")
    zz_item_artefact=nil
end)
pass("melter junk achievement is applied before floor and division",function()
    reset()
    settings.af_junk_a={class="SCRPTART",kind="i_arty_junk"}
    settings.af_junk_b={class="SCRPTART",kind="i_arty_junk"}
    settings.itm_artefactskit.repair_only="af_medusa,af_junk_a"
    settings.itm_artefactskit.repair_parts_sections="af_junk_b"
    object(20,"itm_artefactskit",1,90,3);object(21,"af_junk_a",.89,0);object(22,"af_junk_b",.345,91)
    game_achievements.has_achievement=function() return true end
    local v=preview({target=21,tool=20,bonus=22})
    assert(v.ok and v.bonus==12 and v.after==98)
    game_achievements.has_achievement=function() return false end
    settings.af_junk_a,settings.af_junk_b=nil,nil
    settings.itm_artefactskit.repair_only="af_medusa"
    settings.itm_artefactskit.repair_parts_sections=nil
end)
pass("compatible ordinary artifact recipe support does not require held tool",function()
    reset(); object(21,"af_medusa",.4,91)
    -- Fixture only: the active GAMMA profile has no such ordinary recipe.
    settings.artifact_test_tool={repair_tool=true,repair_only="af_medusa",repair_min_condition=0,
        repair_max_condition=.99,repair_add_condition=.1,max_uses=2}
    local v=preview({target=21})
    assert(v.artifact_recipe and not target_row(v,21).available and v.reason=="no_tool")
    object(22,"artifact_test_tool",1,90,2)
    v=preview({target=21,tool=22}); assert(v.artifact_recipe and v.ok and v.after==50 and target_row(v,21).available)
    settings.artifact_test_tool=nil
end)
pass("WPO rejects bonus without debit, keeps 99 and +10 cap rules",function()
    reset(); object(10,"wpn_ak74",.95,0); object(11,"cleaning_kit_r5",1,0,5)
    parts[10]={prt_w_bolt_6=72}
    local v=preview({target=10,tool=11,part="prt_w_bolt_6",bonus=4})
    assert(not v.ok and v.reason=="invalid_bonus" and not v.plan and #debits==0)
    assert(target_row(v,10).available and parts[10].prt_w_bolt_6==72 and world[11].uses==5)
    v=preview({target=10,tool=11,part="prt_w_bolt_6"})
    assert(v.ok and v.part_after==99); near(v.after,99.9)
    assert(service.commit(service.scan(90),v.plan)); assert(parts[10].prt_w_bolt_6==99 and world[11].uses==4 and world[4])
    near(world[10].c,.999)
end)

-- Exercise the real dialog's pending TAKE path with a local, delayed owner change.
-- No peer, network transport or alternative implementation of service rules.
local function pending_take()
    reset()
    local clock, requests, result=0,{},{}
    local hidden={IsShown=function() return false end}
    local window={trio_active=true,stashId=90,IsShown=function() return true end,
        dlg_state=hidden, dlg_repair=hidden, dlg_upgrade=hidden, dlg_craft=hidden}
    local class={InitCallBacks=noop,Update=noop,Close=noop,OnKeyboard=noop}
    local entry=setmetatable({
        ui_workshop={UIWorkshop=class},ui_inventory={UIInventory={InitProperties=noop}}, trio_service_logic=service,
        XrrIsHosted=function() return false end, XrrIsConnected=function() return false end,
        level={name=function() return "room" end,object_by_id=get_object_by_id},
        time_continual=function() return clock end, xrr_register_cleanup=noop, itms_manager={},
        printf=function(_,err) error(err) end
    },{__index=_G})
    actor.alive=function() return true end
    local function take(holder,ob,who)
        assert(who==actor and holder:id()==ob.owner)
        requests[#requests+1]=ob:id()
    end
    world[90].transfer_item=take; world[91].transfer_item=take
    local entry_script=script:gsub("trio_service_logic%.script$","zzzzzzzz_trio_service.script")
    setfenv(assert(loadfile(entry_script)),entry)()
    entry.on_game_start()
    local function done(ok,reason,moved)
        assert(result.reason==nil)
        result.ok,result.reason,result.moved=ok,reason,moved
    end
    entry.confirm(window,preview().plan,done)
    entry.confirm(window,preview().plan,done)
    assert(#requests==1 and requests[1]==2 and #debits==0)
    local function tick(t) clock=t;class.Update(window) end
    return tick,result,requests,window,class,entry
end
pass("partial transfer then timeout; late item does not spend",function()
    local tick,result,requests=pending_take()
    world[2].owner=0;tick(100)
    assert(#requests==2 and requests[2]==4 and #debits==0)
    tick(5101);assert(result.ok==false and result.reason=="timeout" and result.moved)
    world[4].owner=0;tick(5200)
    assert(world[2].uses==2 and world[4] and #debits==0);near(world[1].c,.82)
end)
pass("resource removed while waiting: no debit or late retry",function()
    local tick,result,requests=pending_take()
    world[2]=nil;tick(99);tick(300)
    assert(not result.ok and result.reason=="transfer_failed" and #requests==1)
    assert(world[3].uses==2 and world[4] and #debits==0);near(world[1].c,.82)
end)
pass("closing a pending dialog cancels even if TAKE later arrives",function()
    local tick,result,requests,w,class=pending_take()
    w.trio_panel={close=noop};w.trio_button={Enable=noop}
    news_manager={send_tip=noop};game={translate_string=noop}
    class.Close(w)
    world[2].owner=0;tick(120)
    assert(w.trio_tx==nil and not result.reason and #requests==1)
    assert(world[2].uses==2 and world[4] and #debits==0);near(world[1].c,.82)
end)
pass("unrelated inventory mutation preserves exact selected plan",function()
    reset();local v=preview()
    object(31,"glue_e",.73,0,1)
    world[3].uses=1
    assert(service.validate(service.scan(90),v.plan))
    world[2].uses=1
    assert(not service.validate(service.scan(90),v.plan))
    assert(#debits==0 and world[4]);near(world[1].c,.82)
end)
pass("shared denied box never supplies a target, tool or bonus",function()
    reset();world[90].denied=true
    assert(not service.scan(90).items[2])
    local v=preview();assert(not v.ok and not v.plan)
    assert(#debits==0 and world[2].uses==2)
end)
pass("TAKE waits for server parent and actor inventory enumeration",function()
    local tick,result,requests=pending_take()
    world[2].owner=0;world[2].server_owner=90;tick(100)
    assert(not result.reason and #requests==1 and #debits==0)
    world[2].server_owner=0;world[2].hidden=true;tick(200)
    assert(not result.reason and #requests==1 and #debits==0)
    world[2].hidden=nil;tick(300)
    assert(not result.reason and #requests==2 and requests[2]==4)
    world[4].owner=0;tick(400)
    assert(result.ok and result.reason=="ok" and world[2].uses==1 and not world[4])
    near(world[1].c,.9)
end)
pass("access revoked before TAKE causes no transfer or resource debit",function()
    local tick,result,requests=pending_take()
    world[91].denied=true;world[2].owner=0;tick(100)
    assert(not result.ok and result.reason=="changed" and #requests==1)
    assert(world[2].uses==2 and world[4] and #debits==0)
end)
pass("native battery swap returns old cell and consumes chosen ID",function()
    reset()
    settings.pda_test={class="D_PDA"};settings.battery_test={}
    item_device={device_battery="battery_test",dev_consumption={pda_test={1}},dev_critical={pda_test=.05}}
    object(40,"pda_test",.27,90);object(41,"battery_test",.84,91);object(42,"battery_test",.96,0)
    local created
    alife_create_item=function(sec,holder,opts) created={sec=sec,cond=opts.cond};return {} end
    local v=preview({target=40,tool=41})
    assert(v.ok and v.plan.operation=="battery" and v.after==84 and service.supports("pda_test"))
    assert(target_row(v,40).category=="devices")
    move(v.plan);assert(service.commit(service.scan(90),v.plan))
    near(world[40].c,.84);assert(not world[41] and world[42])
    assert(created.sec=="battery_test");near(created.cond,.27)
    world[42].c=.7;v=preview({target=40,tool=42});assert(not v.ok and v.reason=="battery_weaker")
    item_device=nil;alife_create_item=nil
end)
pass("real panel confirm ignores unrelated changes but rejects selected charge change",function()
    reset()
    local env=setmetatable({CUIScriptWnd={},trio_service_logic=service,time_continual=function() return 0 end,
        game={translate_string=function(k) return k end}},{__index=_G})
    env.class=function(name) return function() env[name]={} end end
    local ui_script=script:gsub("trio_service_logic%.script$","trio_service_ui.script")
    setfenv(assert(loadfile(ui_script)),env)()
    local called=false
    env.zzzzzzzz_trio_service={confirm=function(_,plan) assert(plan.tool.id==2 and plan.bonus.id==4);called=true end}
    local p=setmetatable({active=true,v=preview(),owner={stashId=90},epoch=1,
        render=noop,summary=function() return "preview" end},{__index=env.TrioServicePanel})
    object(50,"glue_e",1,0,1)
    p:confirm();assert(called and p.pending and #debits==0)
    called=false;p.pending=false;p.v=preview();world[2].uses=1
    p.refresh=function() end
    p:confirm();assert(not called and p.receipt=="st_trio_service_changed" and #debits==0)
end)
pass("nearby All property and open share the linked stash context",function()
    local _,_,_,_,_,entry=pending_take()
    world[90].requires_stash=true;world[1].owner=90
    local inv={npc_id=false,_trio_nearby={stash=90}}
    assert(entry.source_context(inv)==90)
    assert(entry.ui_inventory.UIInventory.TrioServiceAvailable(inv,world[1]))
    assert(not entry.ui_inventory.UIInventory.TrioServiceAvailable({npc_id=false},world[1]))
end)
pass("missing server entity blocks every mutation",function()
    reset(nil,1);local v=preview();move(v.plan)
    local old=alife_object;alife_object=function(id) if id~=2 then return old(id) end end
    assert(not service.commit(service.scan(90),v.plan))
    assert(world[2].uses==1 and world[4] and #debits==0);near(world[1].c,.82)
    alife_object=old
end)
pass("ignored target setter never produces a success receipt",function()
    reset();local v=preview();move(v.plan)
    world[1].set_condition=noop
    local ok,reason=service.commit(service.scan(90),v.plan)
    assert(not ok and reason=="error");near(world[1].c,.82)
    assert(world[2].uses==2 and world[4] and #debits==0)
end)
pass("ignored WPO part write never reports success",function()
    reset();object(10,"wpn_ak74",.83,0);object(11,"cleaning_kit_r5",1,0,5)
    parts[10]={prt_w_bolt_6=72}
    local v=preview({target=10,tool=11,part="prt_w_bolt_6"})
    local old=item_parts.set_parts_con;item_parts.set_parts_con=noop
    local ok,reason=service.commit(service.scan(90),v.plan)
    assert(not ok and reason=="error" and parts[10].prt_w_bolt_6==72)
    near(world[10].c,.83);assert(world[11].uses==5 and #debits==0)
    item_parts.set_parts_con=old
end)
pass("second resource refusal restores reversible first charge",function()
    reset();local v=preview();move(v.plan)
    local old=alife_release;alife_release=function() return false end
    assert(not service.commit(service.scan(90),v.plan))
    assert(world[2].uses==2 and world[4] and #debits==1);near(world[1].c,.82)
    assert(not service.commit(service.scan(90),v.plan));assert(world[2].uses==2)
    alife_release=old
end)
pass("accepted material deletion is never recreated after exhausted tool refusal",function()
    reset(nil,1);local v=preview();move(v.plan)
    local old=alife_release;alife_release=function(o) if o:id()==2 then return false end return old(o) end
    local ok,reason=service.commit(service.scan(90),v.plan)
    assert(not ok and reason=="partial_error")
    assert(world[2].uses==1 and not world[4] and #debits==1);near(world[1].c,.82)
    assert(not service.commit(service.scan(90),v.plan));assert(#debits==1)
    alife_release=old
end)
pass("ignored last-use zero refuses before deleting material",function()
    reset(nil,1);local v=preview();move(v.plan)
    world[2].set_remaining_uses=noop
    assert(not service.commit(service.scan(90),v.plan))
    assert(world[2].uses==1 and world[4] and #debits==0);near(world[1].c,.82)
end)
pass("failed debit restores WPO condition and installed parts",function()
    reset();object(10,"wpn_ak74",.83,0);object(11,"cleaning_kit_r5",1,0,5)
    parts[10]={prt_w_bolt_6=72}
    local v=preview({target=10,tool=11,part="prt_w_bolt_6"})
    local old=utils_item.discharge;utils_item.discharge=function() return nil end
    assert(not service.commit(service.scan(90),v.plan))
    near(world[10].c,.83);assert(parts[10].prt_w_bolt_6==72 and world[11].uses==5)
    utils_item.discharge=old
end)
pass("throwable bolt is not a service context target",function()
    assert(not service.supports("bolt"));assert(service.supports("prt_w_bolt_6"))
end)
pass("ordinary repair normalizes float32 ceil at 83 plus 8 plus 2 and refreshes from actual 93",function()
    reset(.83000004291534)
    settings.glue_e.repair_add_condition=.08;settings.duct_tape.repair_part_bonus=.02
    local target=world[1]
    target.set_condition=function(self,c) self.c=tonumber(require("ffi").new("float",c)) end
    local v=preview()
    assert(v.ok and v.before==83 and v.base==8 and v.bonus==2 and v.after==93)
    move(v.plan);assert(service.commit(service.scan(90),v.plan))
    assert(target.c>.93 and #debits==2)
    v=preview({target=1,tool=2})
    assert(v.ok and v.before==93 and v.display_before==93 and v.after==100)
    settings.glue_e.repair_add_condition=.05;settings.duct_tape.repair_part_bonus=.03
end)
pass("display float32 noise is normalized without changing native melter arithmetic",function()
    near(service.display_percent(.98000001907349),98)
    near(service.display_percent(.10000000149012),10)
    near(service.display_percent(.20000000298023),20)
    near(service.display_percent(.821),82.1)
    reset();object(10,"af_medusa",.20000000298023,0)
    object(11,"itm_artefactskit",1,0,4);object(12,"af_medusa",.6700000166893,0)
    local v=preview({target=10,tool=11,bonus=12})
    assert(v.ok and v.before==21 and v.display_before==20 and v.after==88)
    assert(service.commit(service.scan(90),v.plan));near(world[10].c,.88)
end)
local function panel_env()
    local env=setmetatable({CUIScriptWnd={},trio_service_logic=service,
        utils_xml={get_color_con=function() return "" end,get_color=function() return "" end,screen_ratio=function() return .75 end},
        vector2=function() return {set=function(self,x,y) self.x=x;self.y=y;return self end} end,
        game={translate_string=function(k) return k end}},{__index=_G})
    env.class=function(name) return function() env[name]={} end end
    local path=script:gsub("trio_service_logic%.script$","trio_service_ui.script")
    setfenv(assert(loadfile(path)),env)()
    return env
end
pass("service summary distinguishes charge and native artifact restoration",function()
    local env=panel_env()
    local p=setmetatable({inv={items={}},category="devices"},{__index=env.TrioServicePanel})
    local text=p:summary({before=10.000000149012,display_before=10,after=89.999997615814,operation="battery",bonus=0,cost={},ok=true})
    assert(text:find("st_trio_service_charge 10%% > 90%%") and not text:find("st_trio_service_condition"))
    text=p:summary({before=11,display_before=10,after=11,bonus=0,cost={},ok=false,reason="no_tool"})
    assert(text=="st_trio_service_charge 10%")
    p.category="artifacts"
    text=p:summary({before=21,display_before=20,after=88,operation="melter",base=0,bonus=67,cost={},ok=true,artifact_recipe=true})
    assert(text:find("20%% > 88%%") and text:find("st_trio_service_bonus_gain %+67%%"))
end)
pass("service badge owns separate controls and preserves native overlays",function()
    local env=panel_env()
    local function control()
        return {shown=false,Show=function(self,b) self.shown=b end,SetText=function(self,t) self.text=t end,
            IsShown=function(self) return self.shown end,AdjustWidthToText=function(self) self.width=#self.text*7 end,
            GetWidth=function(self) return self.width end,SetWndSize=function(self,v) self.width=v.x;self.height=v.y end}
    end
    local ci={ID=4,flags={info=8},cell={},ctxt=control(),cond_text=control(),IsShown=function() return true end}
    ci.ctxt.text="native other icon";ci.cond_text.text="70%"
    local p=setmetatable({CC={bonus={cell={ci}}},xml={
        InitStatic=function(_,path) assert(path=="bonus_badge:bg");return control() end,
        InitTextWnd=function(_,path) assert(path=="bonus_badge:text");return control() end}},{__index=env.TrioServicePanel})
    p:bonus_labels()
    assert(ci._trio_bonus_text.text=="+8" and ci._trio_bonus_text.shown and ci._trio_bonus_bg.width==18)
    assert(ci.ctxt.text=="native other icon" and ci.cond_text.text=="70%")
    ci.flags.info=.5;p:bonus_labels();assert(ci._trio_bonus_text.text=="+0.5")
    ci.flags.info=nil;p:bonus_labels();assert(not ci._trio_bonus_text.shown and not ci._trio_bonus_bg.shown)
end)
pass("service grid normalizes visible snapshot text without world reads or charge overwrite",function()
    local env=panel_env();env.get_object_by_id=function() error("unexpected world lookup") end
    local writes=0
    local function text(value) return {value=value,IsShown=function() return true end,
        GetText=function(self) return self.value end,SetText=function(self,v) self.value=v;writes=writes+1 end} end
    local cell={ID=1,IsShown=function() return true end,cond_text=text("99%")}
    local charge={ID=2,IsShown=function() return true end,cond_text=text("4 charges")}
    local p=setmetatable({CC={target={cell={cell,charge}}},inv={items={[1]={cond=.98000001907349},[2]={uses=4,cond=1}}}},{__index=env.TrioServicePanel})
    p:grid_percentages();assert(cell.cond_text.value=="98%" and charge.cond_text.value=="4 charges" and writes==1)
    p:grid_percentages();assert(writes==1)
end)
pass("donor grid expands cached cells then restores ordinary material dimensions",function()
    local env=panel_env()
    local cell={grid_size=35,grid_line=2}
    local cc={cell={cell},Reset=noop,scroll={GetWidth=function() return 233 end},SetGridSpecs=function(self,size,line) self.grid_size=size;self.grid_line=line end,
        Scroll_Reinit=noop,Show=noop,On_Select=noop,GetCell_ID=function() return false end}
    local p=setmetatable({CC={bonus=cc},v={operation="melter"},sel={},bonus_labels=noop},{__index=env.TrioServicePanel})
    p:fill("bonus",{});assert(cc.grid_size==50 and cell.grid_size==50 and cell.grid_line==2)
    p.v.operation="repair";p:fill("bonus",{});assert(cc.grid_size==35 and cell.grid_size==35 and cell.grid_line==2)
    p.v.operation="melter";p:fill("bonus",{});assert(cell.grid_size==50)
end)
pass("donor condition has its own middle row while ordinary condition position stays native",function()
    local env=panel_env()
    local function control(text,x,y) return {text=text,pos={x=x,y=y},IsShown=function() return true end,
        GetText=function(self) return self.text end,SetText=function(self,v) self.text=v end,
        GetWndPos=function(self) return self.pos end,SetWndPos=function(self,v) self.pos=v end} end
    local ordinary={ID=1,IsShown=function() return true end,cond_text=control("70%",0,25)}
    local donor={ID=2,IsShown=function() return true end,cond_text=control("67%",20,0),cond_text_bg=control("",19,0)}
    local p=setmetatable({v={operation="melter"},CC={target={cell={ordinary}},bonus={cell={donor}}},
        inv={items={[1]={cond=.7},[2]={cond=.67}}}},{__index=env.TrioServicePanel})
    p:grid_percentages()
    assert(donor.cond_text.pos.x==3 and donor.cond_text.pos.y==21 and donor.cond_text_bg.pos.y==21)
    assert(ordinary.cond_text.pos.y==25 and donor.cond_text.text=="67%")
end)
pass("service equipped label uses shared filter without changing owner or shared flag",function()
    local env=panel_env();local wearable=true;local object={}
    env.get_object_by_id=function(id) assert(id==7);return object end
    env.trio_nearby_equipped={filter=function(mode,obj) assert(mode._trio_equipped==true and obj==object);return wearable end}
    env.utils_xml.set_upgr_icon=noop
    env.ui_item={get_sec_name=function(s) return s end}
    local d={};for _,key in ipairs({"name","source","stock","effect","reason","icon","temp"}) do
        d[key]={SetText=function(self,t) self.text=t end,Show=noop}
    end
    local row={id=7,source="actor",owner=0,sec="novice_outfit",cond=.82}
    local p=setmetatable({drawn={},details={target=d},v={},owner={_trio_equipped=false}},{__index=env.TrioServicePanel})
    p:detail("target",row);assert(not d.source.text:find("ID") and not d.source.text:find("#") and d.source.text:find("st_trio_service_equipped") and row.owner==0 and row.source=="actor" and p.owner._trio_equipped==false)
    wearable=false;p.drawn={};p:detail("target",row);assert(d.source.text:find("st_trio_service_actor"))
    row.source="stash";row.source_label="Workshop supplies";p.drawn={};p:detail("target",row)
    assert(d.source.text=="st_trio_service_stash | Workshop supplies")
end)
pass("physical service open renders empty selection and category changes before selecting a target",function()
    reset()
    local env=panel_env()
    env.time_global=function() return 0 end
    env.GetARGB=function() return 0 end
    local clock=0;env.time_continual=function() return clock end
    env.ui_item={get_sec_name=function(sec) return sec end}
    env.utils_xml.set_upgr_icon=noop;env.utils_xml.set_icon=noop
    local function control()
        local c={}
        function c:Show(b) assert(type(b)=="boolean","Show requires boolean");self.shown=b end
        function c:Enable(b) assert(type(b)=="boolean","Enable requires boolean");self.enabled=b end
        function c:SetText(t) assert(type(t)=="string","SetText requires string");self.text=t end
        c.SetCheck=c.Show;c.SetWndPos=noop;c.SetTextColor=noop;c.SetWndSize=noop
        c.AdjustWidthToText=noop;c.GetWidth=function(self) return #(self.text or "")*4 end
        c.TextControl=function(self) return self end
        return c
    end
    local function grid()
        local cc=control();cc.cell={};cc.ids={}
        function cc:Reset() self.cell={};self.ids={} end
        function cc:AddItem(obj)
            local idx=#self.cell+1
            self.ids[obj:id()]=idx
            self.cell[idx]={ico={SetTextureColor=noop},IsShown=function() return false end}
            return idx
        end
        cc.SetGridSpecs=noop;cc.Scroll_Reinit=noop;cc.Scroll_SetPos=noop;cc.AdjustWnd=noop
        cc.scroll={GetWidth=function() return 233 end}
        cc.GetCell_ID=function(self,id) return self.ids[id] end
        cc.On_Select=function(self,idx) self.selected=idx end
        return cc
    end
    local p=setmetatable({epoch=0,owner={stashId=90,item_info={Update=noop}},
        CC={},details={},headings={},wells={},category_buttons={},parts={},preview={},
        Show=control().Show,filter_check=control(),filter_label=control(),empty_text=control(),
        range=control(),parts_bg=control(),split=false,fits={},measure=control(),
        tool_bg=control(),tool_wide=control(),spare_bg=control(),spare_empty=control(),confirm_button=control(),back_button=control(),hint=control()},
        {__index=env.TrioServicePanel})
    for _,kind in ipairs({"target","tool","bonus"}) do
        p.CC[kind]=grid();p.details[kind]={};p.headings[kind]=control();p.wells[kind]=control()
        for _,key in ipairs({"name","source","stock","effect","reason","temp","icon"}) do p.details[kind][key]=control() end
    end
    p.headings.part=control();p.headings.spare=control();p.CC.spare=grid()
    for _,cat in ipairs({"armor","weapon","weapon_parts","armor_parts","artifacts","devices"}) do p.category_buttons[cat]=control() end
    for i=1,6 do
        p.parts[i]={}
        for _,key in ipairs({"slot","button","text","icon","temp","take"}) do p.parts[i][key]=control() end
    end
    for i=1,4 do p.preview[i]=control() end
    p:open()
    assert(not p.sel.target and not p.v.ok and #p.visible_targets==1 and p.CC.target.ids[1])
    assert(not p.confirm_button.enabled and #debits==0)
    assert(p.category_buttons.armor.enabled and not p.category_buttons.armor.text:find("*",1,true))
    assert(p.category_buttons.armor.text:find("%c[255,241,195,121]",1,true)==1)
    p.owner._trio_inventory=true;p:update_focus();assert(p.headings.target.text=="trio_nearby_inventory")
    p.owner._trio_equipped=true;p:update_focus();assert(p.headings.target.text=="trio_nearby_equipped")
    p.owner._trio_inventory=false;p:update_focus();assert(p.headings.target.text=="trio_nearby_equipped")
    p.owner._trio_equipped=false;p:update_focus();assert(p.headings.target.text=="st_trio_service_target_heading")
    p:set_category("weapon");assert(#p.visible_targets==0 and not p.sel.target)
    assert(p.category_buttons.armor.enabled and p.category_buttons.weapon.enabled)
    assert(not p.category_buttons.armor.text:find("%c[",1,true) and p.category_buttons.weapon.text:find("%c[255,241,195,121]",1,true)==1)
    p:set_category("armor");assert(#p.visible_targets==1 and not p.sel.target)
    p:pick("target",1);assert(p.sel.target==1 and #p.v.tools>0 and #debits==0)
    p:close();p:open(1)
    assert(p.sel.target==1 and p.category=="armor" and #p.v.tools>0 and #debits==0)
    -- Exercise the workshop entry itself, including hiding its native pages.
    local _,_,_,w,_,entry=pending_take()
    w.trio_tx=nil;w.trio_active=false;w.trio_panel=p;p.owner=w
    w.item_info={Update=noop};w.upgr_info={Update=noop};w.cap_tab=control()
    for _,key in ipairs({"dlg_state","dlg_repair","dlg_upgrade","dlg_craft"}) do w[key].Show=noop end
    entry.game=env.game
    entry.open(w)
    assert(w.trio_active and not p.sel.target and not p.confirm_button.enabled and #debits==0)
    w.trio_active=false;p:close();entry.open(w,1)
    assert(w.trio_active and p.sel.target==1 and #p.v.tools>0 and #debits==0)
    -- Real callback must discard the sender/event, including numeric event codes.
    w.trio_active=false;p:close()
    local callback
    w.Register=noop
    w.AddCallback=function(_,_,_,fn) callback=fn end
    entry.ui_events={BUTTON_CLICKED=1}
    entry.CScriptXmlInit=function() return {ParseFile=noop,Init3tButton=function() return control() end} end
    local attached=0
    w.trio_panel=nil
    entry.trio_service_ui={create=function(owner) assert(owner==w);attached=attached+1;return p end}
    entry.ui_workshop.UIWorkshop.InitCallBacks(w)
    assert(attached==1 and w.trio_panel==p)
    w.trio_button:Show(true)
    callback({},99)
    assert(attached==1 and w.trio_button.shown and not w.trio_button.enabled)
    assert(w.trio_active and not p.sel.target and not p.confirm_button.enabled)
    w.trio_active=false;p:close();entry.open(w,{id=1})
    assert(not p.sel.target and not p.v.ok and #debits==0)
    -- Success runs the real commit, refresh and render; it is never an old receipt.
    p:pick("target",1);p:pick("tool",3);p:pick("bonus",4)
    assert(p.v.ok and p.sel.tool==3)
    env.zzzzzzzz_trio_service={confirm=function(_,plan,done)
        move(plan)
        local ok,reason=service.commit(service.scan(90),plan)
        done(ok,reason)
    end}
    p:confirm()
    assert(not p.pending and not p.receipt and p.sel.tool==3 and not p.sel.bonus)
    near(world[1].c,.9);assert(world[3].uses==1 and #debits==2)
    assert(p.preview[1].text:find("90%% > 95%%") and not p.preview[2].shown)
    p:confirm();assert(#debits==2) -- rapid duplicate does not debit again
    clock=500;p:confirm()
    near(world[1].c,.95);assert(not world[3] and not p.sel.tool and #debits==3)
    assert(p.preview[1].text=="st_trio_service_condition 95%" and not p.confirm_button.enabled)
    assert(not p.hint.shown and not p.range.shown)
    p:pick("tool",2);assert(p.v.ok)
    env.zzzzzzzz_trio_service.confirm=function(_,_,done) done(false,"timeout") end
    clock=1000;p:confirm()
    assert(p.receipt=="st_trio_service_timeout" and p.preview[2].shown and #debits==3)
    assert(p.confirm_button.enabled) -- no separate acknowledgement required
end)
local function weapon(c,part)
    reset(); object(10,"wpn_ak74",c or .83,0); parts[10]={prt_w_bolt_6=part or 20,prt_w_barrel_1=30,wpn_ak74=83}
    swaps={}
end
local function sel(tool,part) return preview({target=10,tool=tool,part=part or "prt_w_bolt_6"}) end
pass("spare parts from any source are offered for the chosen part, best first",function()
    weapon(); object(20,"prt_w_bolt_6",.45,91); object(21,"prt_w_bolt_6",.9,90); object(22,"prt_w_barrel_1",.9,0)
    object(11,"cleaning_kit_r5",1,0,5)
    local v=preview({target=10,part="prt_w_bolt_6"})
    assert(#v.tools==3 and v.tools[1].id==11 and v.tools[2].id==21 and v.tools[3].id==20)
    assert(v.spares and v.tools[2].swap and v.tools[2].available and not v.tools[2].gain)
    assert(v.parts[1].sec=="prt_w_barrel_1" and v.parts[1].spares==0 and v.parts[2].spares==2)
end)
pass("a spare alone makes the weapon available, a barrel spare never",function()
    weapon(); object(20,"prt_w_barrel_1",.9,0)
    local v=preview({target=10}); assert(v.reason=="no_tool")
    for _,row in ipairs(v.targets) do if row.id==10 then assert(not row.available) end end
    v=sel(20,"prt_w_barrel_1"); assert(v.barrel and not v.ok and #v.tools==0)
    object(21,"prt_w_bolt_6",.5,90); v=preview({target=10})
    assert(v.reason=="part_required")
    for _,row in ipairs(v.targets) do if row.id==10 then assert(row.available) end end
end)
pass("swap preview and commit change the two parts and keep the spare",function()
    weapon(); object(20,"prt_w_bolt_6",.45,91)
    local v=sel(20); assert(v.ok and v.operation=="replace" and v.part_before==20 and v.part_after==45)
    near(v.before,83); near(v.after,80); near(v.after_min,67); assert(not v.multitool and #v.cost==0)
    move(v.plan); assert(service.commit(service.scan(90),v.plan))
    assert(parts[10].prt_w_bolt_6==45 and world[20] and #debits==0 and #swaps==1 and not swaps[1].tool)
    near(world[20].c,.2)
    assert(not service.commit(service.scan(90),v.plan)); assert(#swaps==1)
end)
pass("a multitool nearby counts, an empty place takes the spare whole",function()
    weapon(.83,-1); object(20,"prt_w_bolt_6",.7,91); object(30,"leatherman_tool",1,90)
    local v=sel(20); assert(v.ok and v.multitool and v.part_before==-1 and v.part_after==70)
    near(v.after_min,77); assert(v.cost[1].id==20 and v.cost[1].removed)
    move(v.plan); assert(service.commit(service.scan(90),v.plan))
    assert(not world[20] and world[30] and swaps[1].tool and parts[10].prt_w_bolt_6==70)
end)
pass("a worn weapon below 60 loses nothing more",function()
    weapon(.5); object(20,"prt_w_bolt_6",.45,0)
    local v=sel(20); near(v.after,50); near(v.after_min,50)
end)
pass("changed spare or lost multitool rejects the swap, a failed one reports it",function()
    weapon(); object(20,"prt_w_bolt_6",.45,0); object(30,"leatherman_tool",1,90)
    local v=sel(20); world[30]=nil
    assert(not service.commit(service.scan(90),v.plan)); assert(#swaps==0)
    v=sel(20); world[20].c=.3
    assert(not service.commit(service.scan(90),v.plan)); assert(#swaps==0)
    v=sel(20); local old=item_parts.set_parts_con; item_parts.set_parts_con=noop
    local ok,reason=service.commit(service.scan(90),v.plan)
    assert(not ok and reason=="error"); near(world[20].c,.3); assert(parts[10].prt_w_bolt_6==20)
    item_parts.set_parts_con=old
end)
pass("panel: a swap is picked by hand, named, and not offered back",function()
    weapon(); object(20,"prt_w_bolt_6",.45,0)
    local env=panel_env()
    local p=setmetatable({active=true,owner={stashId=90},epoch=1,category="weapon",sel={target=10,part="prt_w_bolt_6"},
        CC={target={}},render=noop,hide_info=noop,cursor={}},{__index=env.TrioServicePanel})
    env.time_global=function() return 0 end; env.time_continual=function() return 0 end
    env.get_object_by_id=get_object_by_id
    p:refresh(true); assert(not p.sel.tool,"never picked automatically")
    p.sel.tool=20; p:refresh(true)
    local text=p:summary(p.v)
    assert(text:find("st_trio_service_swap_part 20%% > 45%%") and text:find("67%% %- 80%%"))
    assert(text:find("st_trio_service_swap_note") and text:find("st_trio_service_swap_no_multitool"))
    env.zzzzzzzz_trio_service={confirm=function(_,plan,done) move(plan); done(service.commit(service.scan(90),plan)) end}
    p:confirm(); assert(not p.receipt and not p.sel.tool and p.sel.part=="prt_w_bolt_6" and #swaps==1)
    assert(p.v.tools[1].id==20 and p.v.tools[1].cond==.2)
end)
local function strip_stub()
    local calls={}
    zzzz_arti_jamming_repairs.act_fieldstrip=function(id,part)
        calls[#calls+1]={id=id,part=part}
        object(60,part,parts[id][part]/100,0); parts[id][part]=-1
    end
    return calls
end
pass("a part comes out by GAMMA's field strip, the weapon stays in its box",function()
    weapon(); world[10].owner=91; local calls=strip_stub()
    local v=preview({target=10,part="prt_w_bolt_6"})
    assert(v.parts[2].removable and not v.parts[1].removable,"never the barrel")
    assert(not service.strip_plan(service.scan(90),10,"prt_w_barrel_1"))
    local plan=service.strip_plan(service.scan(90),10,"prt_w_bolt_6")
    assert(service.commit(service.scan(90),plan))
    assert(#calls==1 and calls[1].part=="prt_w_bolt_6" and world[10].owner==91 and parts[10].prt_w_bolt_6==-1)
    assert(not service.commit(service.scan(90),plan) and #calls==1 and #debits==0)
    v=preview({target=10,part="prt_w_bolt_6"})
    assert(not v.parts[2].removable and v.parts[2].spares==1 and v.tools[1].id==60,"the removed part is a spare now")
    assert(not service.strip_plan(service.scan(90),10,"prt_w_bolt_6"),"an empty place gives nothing")
end)
pass("a changed part or a refused strip reports instead of taking everything",function()
    weapon(); local calls=strip_stub()
    local plan=service.strip_plan(service.scan(90),10,"prt_w_bolt_6"); parts[10].prt_w_bolt_6=-1
    assert(not service.commit(service.scan(90),plan) and #calls==0)
    weapon(); plan=service.strip_plan(service.scan(90),10,"prt_w_bolt_6")
    zzzz_arti_jamming_repairs.act_fieldstrip=noop
    local ok,reason=service.commit(service.scan(90),plan); assert(not ok and reason=="error")
    zzzz_arti_jamming_repairs.act_fieldstrip=nil
    assert(not preview({target=10,part="prt_w_bolt_6"}).parts[2].removable,"no field strip, no button")
end)
pass("panel: a weapon splits kits and spares, the take button strips one part",function()
    weapon(); object(11,"cleaning_kit_r5",1,0,5); object(20,"prt_w_bolt_6",.45,0); local calls=strip_stub()
    local env=panel_env()
    local filled,p={}
    p=setmetatable({active=true,owner={stashId=90},epoch=1,category="weapon",sel={target=10,part="prt_w_bolt_6"},
        CC={target={}},render=noop,hide_info=noop,cursor={}},{__index=env.TrioServicePanel})
    env.time_global=function() return 0 end; env.time_continual=function() return 0 end
    env.get_object_by_id=get_object_by_id
    p:refresh(true)
    env.zzzzzzzz_trio_service={confirm=function(_,plan,done) done(service.commit(service.scan(90),plan)) end}
    p:take_part(1); assert(#calls==0,"barrel row has nothing to press")
    p:take_part(2); assert(#calls==1 and not p.receipt and not p.sel.tool and p.sel.part=="prt_w_bolt_6")
    assert(p.v.parts[2].spares==2 and not p.v.parts[2].removable)
    -- A long name is shortened only when it really does not fit its row.
    local width=0
    p.measure={SetText=function(_,t) width=#t*6 end,AdjustWidthToText=noop,GetWidth=function() return width end}
    p.fits={}; env.utils_xml.get_color_con=function() return "" end
    env.ui_item={get_sec_name=function(sec) return sec=="long" and string.rep("x",90) or "Short bolt name" end}
    assert(p:part_label({sec="long",cond=.5,spares=1,available=true},false,false):find("x%.%.%.  50%%"))
    assert(p:part_label({sec="s",cond=.5,spares=0,available=true},false,false)=="Short bolt name  50%")
end)
print("Service logic and dialog checks passed; engine/UI/network require separate acceptance")
