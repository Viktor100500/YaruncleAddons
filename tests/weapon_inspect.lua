-- Pass the GAMMA mods directory as the first argument, including its trailing slash.
-- LuaJIT 5.1, from repository root. Reads the installed scripts, never writes to the game.
local mods = (...) or "./GAMMA/mods/"
local doom = mods .. "95- Doom-like weapon inspection - Grokitach/gamedata/scripts/"
local var = mods .. "479- Voiced Actor Refined - SaloEater/gamedata/"
local function load_module(path, name)
    local env = setmetatable({}, {__index = _G})
    _G[name] = env
    setfenv(assert(loadfile(path .. name .. ".script")), env)()
    return env
end

local now, current, keys, busy, callbacks, played, starts, switches
local pg = 201
DIK_keys = {DIK_PRIOR=pg, DIK_F=33, DIK_F10=68, DIK_O=24, DIK_P=25, MOUSE_1=337, MOUSE_2=338}
function printf() end
function time_global() return now end
function vector() return {} end
function key_state(k) return keys[k] or 0 end
function dik_to_bind(k) return (busy.bound and k == pg) and 31 or -1 end
function IsWeapon(w) return w.weapon end
function IsMoveState() return busy.sprinting end
function get_actor_true_community() return busy.eng and "killer" or "stalker" end
function RegisterScriptCallback(event, callback)
    callbacks[event] = callbacks[event] or {}
    table.insert(callbacks[event], callback)
end
local function send(event, ...)
    for _, fn in ipairs(callbacks[event] or {}) do fn(...) end
end
db = {actor={
    alive=function() return not busy.dead end, is_talking=function() return busy.talking end,
    get_attached_vehicle=function() return busy.car end, active_item=function() return current end,
    item_in_slot=function(_,slot) return slot==12 and busy.helmet end,
}}
ini_sys = {r_string_ex=function(_,s) return s:match("^([^:]+)") end}
function ini_file_ex() return {collect_section=function() return {eng="_eng",rus=""} end} end
function device() return {is_paused=function() return busy.paused end} end
level = {is_input_captured=function() return busy.captured end}
game = {hud_motion_allowed=function() return not busy.motion end}
actor_menu = {is_hud_free=function() return not busy.menu end}
trio_pose = {is_posed=function() return busy.pose end}
trio_health = {animating=function() return busy.items end}
axr_main = {}
function XrrPlayers() return {IsLocalWounded=function() return busy.wounded end} end
ui_mcm = {get_conflict=function(_,k) assert(k==pg) return busy.mcm end}
varefined_mcm = {get_generated_chance=function() return nil end}
sound_object = setmetatable({s2d=1}, {__call=function(_,path)
    return {
        stop=function() end,
        play_no_feedback=function()
            assert(path=="grok\\grok_doom_inspect")
            starts=starts+1
        end,
        play=function()
            local f = assert(io.open(var.."sounds/"..path:gsub("\\","/")..".ogg","rb"))
            assert(f:read(4)=="OggS")
            f:close()
            played[#played+1]=path
        end,
    }
end})

local function weapon(id,sec)
    return {weapon=true,state=0,id=function() return id end,section=function() return sec end,
        get_state=function(w) return w.state end,
        switch_state=function(w,s)
            assert(w==current and (s==4 or s==0), "unexpected input or weapon")
            switches=switches+1
            if not busy.no_motion then w.state=s end
        end}
end
local function update(dt) now=now+(dt or 16) send("actor_on_update") end
local function down(k) keys[k]=1 send("on_key_press",k) end
local function up(k) keys[k]=0 send("on_key_release",k) end
local function tap(k) down(k) up(k) end
local function finish()
    current.state=0
    send("actor_on_hud_animation_end",current,current:section(),"anm_bore",4,1)
    update()
end
local function expect(n)
    assert(#played==n and starts==n, ("expected %d, got %d voices, %d starts"):format(n,#played,starts))
end

local function run(reverse)
    now,current,keys,busy,callbacks,played,starts,switches=0,nil,{},{},{},{},0,0
    local va=load_module(var.."scripts/","agdd_voiced_actor")
    va.init_languages()
    local g=load_module(doom,"grok_doom_weapons_inspect")
    load_module(var.."scripts/","grok_doom_weapons_inspect_varefined")
    local addon=load_module("gamedata/scripts/","trio_weapon_inspect")
    if reverse then addon.on_game_start() g.on_game_start() else g.on_game_start() addon.on_game_start() end
    local first,old,new=weapon(1,"a"),weapon(2,"a:scope"),weapon(3,"b")
    local history=g.inspected_weapons
    current=first
    send("actor_item_to_slot",first)
    update() tap(pg) update(800) expect(0)
    assert(switches==0 and history.a==1)
    update(1) tap(pg) update() expect(0)
    update() expect(1)
    assert(g.block_repeat and g.inspect_id==1)
    tap(pg) finish() update(1000) expect(1)
    current=old
    send("actor_item_to_slot",old) update(1000)
    assert(not g.flag_weapon_id and switches==1)
    down(pg) down(pg) update() update() expect(2)
    finish() down(pg) update() expect(2)
    assert(switches==2)
    up(pg) tap(pg) update() update() expect(3) finish()
    local saved={} send("save_state",saved)
    assert(saved.inspected_weapons==history and history.a==1 and not history.b)
    send("load_state",saved)
    assert(g.inspected_weapons==history)
    local before=switches
    tap(33) tap(33) tap(68) tap(337)
    for _,name in ipairs({"bound","mcm","dead","talking","car","paused","captured","menu","pose","items","sprinting","motion"}) do
        busy[name]=true tap(pg) busy[name]=nil
    end
    XrrSessionActive=true busy.wounded=true tap(pg) busy.wounded=nil XrrSessionActive=false
    axr_main.weapon_is_zoomed=true tap(pg) axr_main.weapon_is_zoomed=false
    for _,k in ipairs({337,338}) do down(k) tap(pg) up(k) end
    for _,state in ipairs({1,2,3,4,5,6,7,8}) do old.state=state tap(pg) end
    old.state=0 current=nil tap(pg) current={weapon=false} tap(pg)
    current=old update(1000) update() expect(3)
    assert(switches==before and not g.arm_id)
    busy.menu=true down(pg) busy.menu=nil down(pg)
    keys[pg]=0 update() -- release swallowed by a modal window
    busy.no_motion=true tap(pg) update(501) busy.no_motion=nil
    assert(not g.arm_id and switches==before+1)
    tap(pg) update() old.state=0 update(501) expect(3)
    assert(not g.arm_id and not g.block_repeat)
    tap(pg) update() current=first update() expect(3)
    assert(not g.arm_id)
    old.state=0
    -- Press immediately after Grok cancelled the previous arm, in either callback order.
    tap(pg) update() update() expect(4)
    current=old update() assert(not g.block_repeat)
    tap(pg) update() update() expect(5)
    update(20001) assert(old.state==0 and not g.block_repeat)
    -- A different, newly slotted gun must retain its one automatic draw.
    send("actor_item_to_slot",new)
    tap(pg) update() update() expect(6) finish()
    assert(g.flag_weapon_id==3 and history.b==1)
    current=new update() update(801) update() update() expect(7) finish()
    send("actor_item_to_slot",new) update(900) expect(7)
    assert(not g.flag_weapon_id)
    for _,english in ipairs({false,true}) do
        for _,helmet in ipairs({false,true}) do
            busy.eng=english busy.helmet=helmet
            -- Align with a fresh shuffle bag, then check every recorded variant.
            for _=1,(-#played)%11 do tap(pg) update() update() finish() end
            local seen={}
            for i=1,11 do
                local n=#played
                tap(pg) update() update() expect(n+1) finish()
                assert(g.inspected_weapons==history)
                seen[played[n+1]]=true
            end
            for i=1,11 do
                assert(seen["grok\\"..(helmet and "m_" or "").."actor_"..i..(english and "_eng" or "")])
            end
        end
    end
    print(("OK %s: %d starts / %d comments, 44 voice assets; first, repeat, hold, busy, cancel, switch, timeout, save"):format(
        reverse and "addon first" or "Grok first", starts,#played))
end
run(false)
run(true)
