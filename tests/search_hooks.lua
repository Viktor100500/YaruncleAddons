-- From the installation root: luajit <mod>/tests/search_hooks.lua <mod>
-- Narrow integration check, including the actual Fast Transfer and YaruncleAddons 01 hooks.
local root = (arg[1] or "YaruncleAddons").."/gamedata/scripts/"
local function load(name,path)
    local env = setmetatable({}, {__index=_G})
    setfenv(assert(loadfile(path or root..name..".script")),env)()
    _G[name] = env
    return env
end
local function noop() end
local function yes() return true end
local function no() return false end
local held,keys,moved,bulk = false,0,0,0
local overlap=false
local native_six,sorted=0,0
local detector_animation=false
local source=assert(io.open("GAMMA/mods/447- FDDA Redone - lizzardman/gamedata/scripts/liz_fdda_redone_consumables.script")):read("*a")
local handler=assert(source:match("function on_before_key_press%b().-\nend"))
-- FDDA versions with a menu guard consume the key only in gameplay.
-- Reproduce that path first; the inventory wrapper is tested separately.
local detector=setmetatable({actor_menu={get_last_mode=function()return 0 end},check_anim={anim_playing=false},key_bindings={kDETECTOR=21},
    dik_to_bind=function()return 21 end,printf=function()end},{__index=_G})
setfenv(assert(loadstring(handler,"@active-FDDA/detector")),detector)()
DIK_keys={DIK_6=7,DIK_5=6,DIK_7=8,DIK_LSHIFT=42,DIK_RSHIFT=54,DIK_LCONTROL=29,DIK_ESCAPE=1,DIK_RETURN=28,MOUSE_1=256,MOUSE_2=257,MOUSE_3=258}
ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=2}
function key_state(k) return k==42 and held and 1 or 0 end
function Overlapped_UI() return overlap end
RegisterScriptCallback=noop
local function game_key(dik)
    keys=keys+1
    if detector_animation and dik==7 then
        local flags={ret_value=true}
        detector.check_anim.anim_playing=true
        detector.on_before_key_press(dik,21,false,flags)
        return not flags.ret_value
    end
    return false
end
level_input={on_key_press=game_key,on_key_hold=game_key,on_key_release=game_key}
CUIScriptWnd={OnKeyboard=function(_,dik,action)
    if dik==7 and action==1 then native_six=native_six+1 end
    return true
end}
local obj={id=function() return 18 end,section=function() return "bolt" end}
level={object_by_id=function(id) if id==18 then return obj end end}
utils_ui={UICellContainer={On_Hover=noop}}
local class={Reset=noop,Update=noop,OnKeyboard=game_key,Close=noop,IsShown=yes,UnHighlight_All=noop,
    GetPartner=yes,ValidOwner=yes,Cond_Move=yes,Picker_Toggle=noop,LMode_RefreshInventories=noop,
    Action_Move=function(_,o) assert(o==obj); moved=moved+1 end,
    LMode_TakeAll=function() bulk=bulk+1 end}
local function bag(id)
    return {ID=id,indx_id={},cell={},idxer=0,Reset=noop,disable_callback={},Scroll_Reinit=noop}
end
local cc=bag("npc_bag")
local inv=setmetatable({mode="loot",npc_is_box=true,npc_id=3,hover={},CC={npc_bag=cc,actor_bag=bag("actor_bag")}}, {__index=class})
for _,name in ipairs({"actor_trade_bag","npc_trade_bag","actor_trade","npc_trade"}) do inv.CC[name]=bag(name) end
ui_inventory={UIInventory=class,GUI=inv}
load("ish_fast_transfer","GAMMA/mods/G.A.M.M.A. Fast Transfer fix/gamedata/scripts/ish_fast_transfer.script").on_game_start()
load("trio_bolt_loot").on_game_start()
local ui=load("trio_search_ui")
load("trio_search_lists")
-- Controls and projection are exercised separately in search_ui and search_lists.
local s={keys={},blocked={},enabled=true,
    actor_bag={visible=true,search={IsCursorOverWindow=yes,CaptureFocus=noop}},
    npc_bag={visible=true,search={IsCursorOverWindow=no,CaptureFocus=noop}}}
ui.init=function(i,on_change) i._trio_search_ui=s; s.on_change=on_change end
ui.reset=function(_,on) s.enabled=on end
ui.update, ui.counts=noop,noop
ui.close=function(i) s.enabled=false end
load("zzzz_trio_search").on_game_start()
inv:Reset()
-- Editing the right bag cannot invalidate an existing hover in the left bag.
inv.hover.bag, inv.hover.idx="npc_bag",1
held=true
s.on_change(inv,"actor_bag","med",true)
assert(inv.hover.idx==1 and inv.CC.actor_bag._trio_hold and not cc._trio_hold)
s.on_change(inv,"actor_bag","",false)
held=false; inv:Update()
assert(not inv.CC.actor_bag._trio_hold)
assert(not level_input.on_key_press(256))
for _,k in ipairs({24,44,42}) do
    assert(level_input.on_key_press(k) and level_input.on_key_hold(k) and level_input.on_key_release(k))
end
assert(keys==0 and s.focus=="actor_bag")
ui_inventory.show_full_stats=true -- Ctrl was pressed before focus
assert(level_input.on_key_hold(29) and not level_input.on_key_release(29))
assert(not ui_inventory.show_full_stats and keys==1)
keys=0
cc.cell[1]={ID=18,indx=1,section="bolt",IsShown=yes,IsCursorOverWindow=yes}
cc.GetObj=function() return obj end
cc.indx_id[18]=1
held=true
cc:On_Hover(1)
assert(level_input.on_key_press(1) and level_input.on_key_release(1) and not s.focus)
cc:On_Hover(1)
assert(moved==0 and not level_input.on_key_press(24) and keys==1)
held=false; inv:Update()
held=true; cc.indx_id[18]=nil; cc:On_Hover(1); assert(moved==0)
cc.indx_id[18]=1; cc._trio_projected=true
inv:LMode_RefreshInventories()
cc:On_Hover(1); assert(moved==0,"held Shift used a recycled index")
held=false; inv:Update(); cc:On_Hover(1)
held=true; cc:On_Hover(1); cc:On_Hover(1); assert(moved==1)
cc.deferred=true; inv:LMode_TakeAll(); assert(bulk==0)
cc.deferred=false; inv:LMode_TakeAll(); assert(bulk==1)
inv:Close(); assert(not s.enabled and not cc._trio_projected)
-- A focused trade edit must protect both unfiltered baskets from Shift hover.
inv.mode="trade";s.enabled=true;s.focus="actor_trade_bag"
for _,name in ipairs({"actor_trade","npc_trade"}) do
    local basket=inv.CC[name]
    basket.cell[1]={ID=18,indx=1,IsShown=yes,IsCursorOverWindow=yes}
    basket.indx_id[18]=1;basket.GetObj=function()return obj end
    held=true;inv._trio_hold=false
    basket:On_Hover(1)
    assert(moved==1 and inv._trio_hold,"typing Shift moved a basket item")
end
-- Actor trade sources keep actor ownership when the guard delegates.
held=false;inv:Update();held=true;s.focus=nil
local actor_source=inv.CC.actor_trade_bag
actor_source.cell[1]={ID=18,indx=1,IsShown=yes,IsCursorOverWindow=yes}
actor_source.indx_id[18]=1;actor_source.GetObj=function()return obj end
local current_hover=utils_ui.UICellContainer.On_Hover
local delegated=false
utils_ui.UICellContainer.On_Hover=function()delegated=true end
inv.ValidOwner=function(_,_,is_actor)assert(is_actor);return true end
actor_source:On_Hover(1);assert(delegated,"actor trade source rejected as NPC")
utils_ui.UICellContainer.On_Hover=current_hover;inv.ValidOwner=yes
held=false;inv:Update();inv.mode="loot"
-- The early wrapper resolves only a real sixth tab, before detector callbacks.
s.enabled=true;s.focus=nil;inv.sort_btn={[6]={}}
class.On_Sort=function(_,ii,ignore) assert(ii==6);if not ignore then sorted=sorted+1 end end
keys=0;detector_animation=true
assert(game_key(7),"active FDDA handler must reproduce consumed detector key")
keys=0
assert(level_input.on_key_press(7) and sorted==1 and keys==0)
detector_animation=false
assert(level_input.on_key_hold(7) and level_input.on_key_release(7) and sorted==1)
assert(not level_input.on_key_press(6) and not level_input.on_key_press(8) and keys==2)
s.focus="actor_bag";keys=0
assert(level_input.on_key_press(7) and level_input.on_key_release(7))
assert(native_six==1 and sorted==1 and keys==0,"edit must receive exactly one 6")
-- Losing focus before key-up must still clear the edit's capture bookkeeping.
s.focus="actor_bag";level_input.on_key_press(7);s.focus=nil
assert(s.blocked[7] and s.keys[7])
assert(level_input.on_key_release(7) and not s.blocked[7] and not s.keys[7] and sorted==1)
overlap=true;assert(not level_input.on_key_press(7));overlap=false;keys=0
s.focus=nil;inv.sort_btn[6]=nil
assert(not level_input.on_key_press(7) and keys==1,"missing category must not be invented")
inv.sort_btn[6]={};inv.mode="repair"
assert(not level_input.on_key_press(7) and keys==2,"unrelated UI keeps detector binding")
inv.mode="loot";inv.IsShown=no
assert(not level_input.on_key_press(7) and keys==3,"closed inventory keeps detector binding")
inv.IsShown=yes
s.enabled=false;inv:Reset();assert(s.enabled)
print("PASS actual FDDA detector interception: animation callback consumes k6; early category path bypasses only inside supported inventory")
print("PASS physical-6 boundary: existing category, exactly one edit dispatch, hold/release, adjacent digits, absent/closed/repair passthrough")
print("PASS search_hooks: input boundary, Shift focus and stale index, 01 exactly once, deferred bulk")
