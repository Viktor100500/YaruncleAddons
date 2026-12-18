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
    novice_outfit={repair_type="outfit_novice"},wpn_ak74={repair_type="rifle_5"},prt_w_bolt_6={repair_type="bolt"},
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
    if kind=="part" then return sec:find("prt_w_",1,true) end
end
function GetItemList() return {glue_e={},cleaning_kit_r5={},toolkit_r5={},condition_tool={}} end
local world,parts={},{}
local actor={id=function() return 0 end}
function actor:iterate_inventory(f) for _,o in pairs(world) do if o.owner==0 and o.sec then f(self,o) end end end
local function box(id)
    local b={id=function() return id end,clsid=function() return 1 end}
    function b:iterate_inventory_box(f) for _,o in pairs(world) do if o.owner==id and o.sec then f(self,o) end end end
    world[id]=b; return b
end
function get_object_by_id(id) return world[id] end
function GetStashesInRange(range) assert(range==10); return {90,91,90} end
clsid={inventory_box_s=1}; db={actor=actor}; world[0]=actor
arti_jamming={has_parts=function(o) return o.sec=="wpn_ak74" end,is_part=function(s) return s:find("prt_w_",1,true) end}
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
    assert(preview().reason=="invalid_bonus")
    move(v.plan); assert(service.commit(service.scan(90),v.plan)); assert(world[4] and not world[6])
end)
pass("release refused cannot improve target or spend bonus",function()
    reset(nil,1); local v=preview(); move(v.plan)
    local old=alife_release; alife_release=function() return false end
    assert(not service.commit(service.scan(90),v.plan)); near(world[1].c,.82)
    assert(world[4] and world[2].uses==0 and world[3].uses==2)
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

-- Exercise the real dialog's pending TAKE path with a local, delayed owner change.
-- No peer, network transport or alternative implementation of service rules.
local function pending_take()
    reset()
    local clock, requests, result=0,{},{}
    local hidden={IsShown=function() return false end}
    local window={trio_active=true,stashId=90,IsShown=function() return true end,
        dlg_state=hidden, dlg_repair=hidden, dlg_upgrade=hidden, dlg_craft=hidden}
    local class={Update=noop,Close=noop,OnKeyboard=noop}
    local entry=setmetatable({
        ui_workshop={UIWorkshop=class}, trio_service_logic=service,
        XrrIsHosted=function() return false end, XrrIsConnected=function() return false end,
        level={name=function() return "room" end,object_by_id=get_object_by_id},
        time_continual=function() return clock end, xrr_register_cleanup=noop,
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
    return tick,result,requests,window,class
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
    w.trio_panel={close=noop};w.trio_button={Show=noop}
    news_manager={send_tip=noop};game={translate_string=noop}
    class.Close(w)
    world[2].owner=0;tick(120)
    assert(w.trio_tx==nil and not result.reason and #requests==1)
    assert(world[2].uses==2 and world[4] and #debits==0);near(world[1].c,.82)
end)
print("20 service tests passed; engine/UI/network require separate acceptance")
