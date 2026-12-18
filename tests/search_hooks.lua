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
DIK_keys={DIK_LSHIFT=42,DIK_RSHIFT=54,DIK_LCONTROL=29,DIK_ESCAPE=1,DIK_RETURN=28,MOUSE_1=256,MOUSE_2=257,MOUSE_3=258}
ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=2}
function key_state(k) return k==42 and held and 1 or 0 end
function Overlapped_UI() return false end
RegisterScriptCallback=noop
local function game_key() keys=keys+1; return false end
level_input={on_key_press=game_key,on_key_hold=game_key,on_key_release=game_key}
CUIScriptWnd={OnKeyboard=yes}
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
ui.reset, ui.update, ui.counts=noop,noop,noop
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
inv.mode="trade"; inv:Reset(); assert(not s.enabled)
print("PASS search_hooks: input boundary, Shift focus and stale index, 01 exactly once, deferred bulk, trade")
