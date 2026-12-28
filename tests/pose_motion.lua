-- Check of trio_pose_motion on stubs. Run from the copy root: luajit tests/pose_motion.lua
-- No game, no network. Reads the real gamedata/scripts/trio_pose_motion.script.
local root = (arg and arg[0] or "tests/pose_motion.lua"):gsub("tests[/\\][^/\\]*$", "")
if root == "" then root = "./" end

local failures, total = 0, 0
local function check(name, ok, extra)
    total = total + 1
    if not ok then failures = failures + 1 end
    print(("%s %s%s"):format(ok and "PASS" or "FAIL", name, (not ok and extra) and (" :: " .. tostring(extra)) or ""))
end

-- stubs
local clock = 1000
local played = {}
local actor_alive = true
local actor = {
    alive = function() return actor_alive end,
    get_visual_name = function() return "actors\\stalker_hero\\stalker_hero_1" end,
    play_cycle = function(_, name, mix) played[#played + 1] = { name, mix } end,
}
local net_calls = 0
local players = { SendPeerAnim = function() net_calls = net_calls + 1 end }
local fs_has = true

local function load_module()
    local E = setmetatable({}, { __index = _G })
    E._G = E
    E.time_global = function() return clock end
    E.db = { actor = actor }
    E.XrrIsHosted = function() return true end
    E.XrrIsConnected = function() return false end
    E.XrrPlayers = function() return players end
    E.getFS = function() return { exist = function() return fs_has end } end
    local f = assert(loadfile(root .. "gamedata/scripts/trio_pose_motion.script"))
    setfenv(f, E)
    f()
    return E
end

local M = load_module()

-- contract
check("BASE is nil (no phased base)", M.BASE == nil)
local c = M.clips()
check("api anim", c.api == "anim")
check("exact NPC names", c.enter == "idle_0_to_sit_2" and c.idle == "sit_2_idle_0" and c.exit == "sit_2_to_idle_0")
check("source names file and state", c.source:find("xr_campfire_point.script", 1, true) and c.source:find("sit_ass", 1, true))
check("no phased base in clips()", c.base == nil)
check("fresh table every call", M.clips() ~= c)
check("durations present", c.enter_sec > 2 and c.idle_sec > 10 and c.exit_sec > 2)
check("phase_at", M.phase_at(0.5) == "enter" and M.phase_at(3) == "idle")

-- available()
local ok, why = M.available()
check("available in a session", ok == true, why)
actor_alive = false
ok, why = M.available()
check("not available when dead", ok == false and why == "actor dead", why)
actor_alive = true
fs_has = false
ok, why = M.available()
check("not available without the omf", ok == false and tostring(why):find("omf missing"), why)
fs_has = true
do
    local E2 = load_module()
    -- session off: both predicates false and no global flag
    local env = getfenv(E2.available)
    env.XrrIsHosted = function() return false end
    env.XrrIsConnected = function() return false end
    env.XrrPlayers = nil
    ok, why = E2.available()
    check("local playback without a session or peer facade", ok == true, why)
    env.XrrSessionActive = true
    ok = E2.available()
    check("stale flag does not require peer playback", ok == true)
    env.XrrIsConnected = function() return true end
    check("connected still requires peer facade", not E2.available())
    env.XrrPlayers = function() return {} end
    check("connected still requires SendPeerAnim", not E2.available())
end

-- local play
M = load_module()
played = {}
check("enter replaces weapon partitions", M.play_local() == true and played[1][1] == "idle_0_to_sit_2" and played[1][2] == false)
check("is_playing_local", M.is_playing_local())
check("tick before the in clip ends keeps enter", M.tick_local() == "enter" and #played == 1)
clock = clock + 2300
check("tick near the end of in switches to idle", M.tick_local() == "idle" and played[2][1] == "sit_2_idle_0")
clock = clock + 5000
M.tick_local()
check("idle is not replayed early", #played == 2)
clock = clock + 5000
M.tick_local()
check("idle is replayed when it ends", #played == 3 and played[3][1] == "sit_2_idle_0" and played[3][2] == true)
check("stop_local plays out", M.stop_local() == true and played[4][1] == "sit_2_to_idle_0")
check("stop_local twice is safe", M.stop_local() == true and #played == 4)
clock = clock + 2400
check("state cleared after out", M.tick_local() == nil and not M.is_playing_local())
check("stop_local with nothing playing", M.stop_local() == false and #played == 4)
for _, step in ipairs({{"idle","sit_2_idle_0"},{"action","item_2_attack_0"},{"idle","sit_2_idle_0"},
                       {"idle","idle_0_idle_2"},{"action","stoya_kurit_2"},{"idle","idle_0_idle_2"}}) do
    check("replace without mixing "..step[2], M.play_local({[step[1]]=step[2]},step[1]) and
        played[#played][1]==step[2] and played[#played][2]==false)
end
M.reset_local()
check("no network calls", net_calls == 0)

-- a failing play_cycle must not throw
actor.play_cycle = function() error("boom") end
local r, err = M.play_local()
check("play_local reports an error", r == false and tostring(err):find("boom"), err)
check("no state after a failed play", not M.is_playing_local())
M.reset_local()

print(("%d/%d passed"):format(total - failures, total))
os.exit(failures == 0 and 0 or 1)
