-- Shared pose regression, in-game: one solo host (no peers), throwaway copy only.
-- Scenarios: 1 sit/stand far from a campfire, 2 movement cancels the pose beside a campfire,
-- 3 going wounded while seated hands the camera to the wounded system. Peer visibility is
-- the manual cross-PC check in gamma-plan/notes/07-lead.md.
local CAM_FIRST, CAM_LOOK_AT, CAM_FREE = 0, 1, 2

-- SAVE: a live-actor save copied into the test copy as trio07_live (see gamma-plan/notes/07-lead.md).
return { save = "trio07_live", timeout = 240, host = function(t)
    local function log(fmt, ...) t.log(string.format(fmt, ...)) end
    local function cam() return level.get_active_cam() end
    local function shot(tag)
        log("shot %s", tag)
        t.main(function() level.press_action(DIK_keys.DIK_F12) end)
        t.wait(0.12)
        t.main(function() level.release_action(DIK_keys.DIK_F12) end)
    end
    local function nearest_fire()
        local best, bd
        for id, b in pairs(bind_campfire.campfires_all or {}) do
            local o = b and b.object
            if o then
                local d = db.actor:position():distance_to(o:position())
                if not bd or d < bd then best, bd = id, d end
            end
        end
        return best, bd
    end
    local function settle()
        t.wait_until(function() return bit.band(level.actor_moving_state(), 0x0F) == 0 end, 10, "actor still")
        t.wait(1)
    end

    -- Needs a save whose actor is alive and healthy. The marsh fixture loads with hp 0 (runs 701,
    -- 702): a dead actor makes every pose check meaningless, so stop at once and say why.
    t.cmd("g_god on")
    t.defer(function() exec_console_cmd("g_god off") end)
    t.wait(5)
    local hp = db.actor.health
    log("start hp=%.3f rad=%.3f alive=%s", hp, db.actor.radiation, tostring(db.actor:alive()))
    if not db.actor:alive() or hp < 0.5 then t.fail("fixture actor is dead or dying, hp=" .. hp) end
    t.check(XrrIsHosted(), "session hosted", "XrrIsHosted false")
    local c = trio_pose_motion.clips()
    log("level=%s clips base=%s enter=%s idle=%s exit=%s api=%s source=%s", level.name(), tostring(c and c.base),
        tostring(c and c.enter), tostring(c and c.idle), tostring(c and c.exit), tostring(c and c.api), tostring(c and c.source))
    t.main(function() level.set_active_cam(CAM_FIRST) end)
    t.wait(1)
    local function body() return get_console():get_integer("show_actor_body") end
    local original_body = body()
    local function restored() return cam() == CAM_FIRST and body() == original_body end
    local function radius()
        local p = db.actor:position()
        p.y = p.y + 0.50
        return p:distance_to(device().cam_pos)
    end

    local function end_key()
        t.main(function()
            level.press_action(DIK_keys.DIK_END)
            level.release_action(DIK_keys.DIK_END)
        end)
    end

    -- 1. Far from any campfire: sit, hold, stand on the same command.
    local fire, fd = nearest_fire()
    -- Pick an open patch of the AI graph. Compare the floor on both axes
    -- and keep clear of all loaded fires, even when the save starts in camp.
    local origin = db.actor:position()
    local function floor_at(x, z)
        local v = level.vertex_id(vector():set(x, origin.y, z))
        if not v or v == 4294967295 then return end
        local p = level.vertex_position(v)
        if math.abs(p.x - x) < 0.8 and math.abs(p.z - z) < 0.8 then return p end
    end
    local function flat(p)
        if not p or math.abs(p.y - origin.y) > 2 then return false end
        for _, b in pairs(bind_campfire.campfires_all or {}) do
            if b.object and p:distance_to(b.object:position()) <= 11 then return false end
        end
        for _, d in ipairs({{1.4,0},{-1.4,0},{0,1.4},{0,-1.4}}) do
            local q = floor_at(p.x + d[1], p.z + d[2])
            if not q or math.abs(q.y - p.y) > 0.18 then return false end
        end
        return true
    end
    if not flat(origin) then
        local target
        for r = 4, 24, 4 do
            for i = 0, 11 do
                local a = i * math.pi / 6
                local p = floor_at(origin.x + r * math.cos(a), origin.z + r * math.sin(a))
                if flat(p) then target = p; break end
            end
            if target then break end
        end
        if not target then t.fail("no level ground clear of fires") end
        t.main(function() db.actor:set_actor_position(vector():set(target.x, target.y + 0.3, target.z)) end)
        t.wait(3)
        settle()
        fire, fd = nearest_fire()
    end
    log("s1 nearest campfire id=%s dist=%.1f", tostring(fire), fd or -1)
    t.check(not fd or fd > 10, "s1 far from campfire", fd)
    end_key()
    t.check(trio_pose.is_posed(), "s1 posed")
    t.wait(0.95)
    shot("s1-enter")
    local custom = level.set_cam_custom_position_direction ~= nil
    t.check((custom and cam() == CAM_FIRST and body() == 1) or (not custom and cam() == CAM_FREE),
        "s1 full body during entry", cam())
    t.wait(5)
    shot("s1-idle")
    t.check(trio_pose.is_posed(), "s1 still posed after 6 s")
    -- The actor camera has a world-space effector in xrRazom. Mode alone
    -- cannot prove a close orbit, so measure the view actually rendered.
    if custom then
        local d = radius()
        t.check(d > 0 and d <= 1.90, "s1 close orbit", d)
    end
    local yaw = -device().cam_dir:getH()
    t.wait(7)
    if custom then
        local dx = math.floor(0.57 * 50 / get_console():get_float("mouse_sens") + 0.5)
        t.main(function() level_input.on_mouse_move(dx, 0, false) end)
    elseif cam() == CAM_FREE then
        t.main(function() db.actor:set_actor_direction(yaw - math.pi / 2, 0.38) end)
    end
    t.wait(1)
    if custom then
        t.check(math.abs(device().cam_dir:getH() + yaw) > 0.1 and radius() <= 1.90, "s1 mouse orbit")
    end
    shot("s1-idle-repeat")
    t.wait(1.2)
    end_key()
    t.wait(1.25)
    shot("s1-exit")
    if cam() == CAM_FREE then
        t.main(function() db.actor:set_actor_direction(yaw, 0) end)
    end
    t.wait(3)
    t.check(not trio_pose.is_posed(), "s1 stood up")
    t.check(restored(), "s1 camera and body restored", cam())
    t.check(t.main(function() return trio_pose.stop("command") end) == false, "s1 repeated cancel is a no-op")
    shot("s1-after")

    -- 2. Beside a campfire: the same command, then movement cancels.
    if fire then
        t.cmd("xrr_goto " .. fire)
        t.wait(3)
        settle()
        local _, near = nearest_fire()
        log("s2 campfire id=%s dist=%.1f", tostring(fire), near or -1)
        t.check(near and near < 6, "s2 beside campfire", near)
    else
        t.check(false, "s2 campfire on level")
    end
    end_key()
    t.check(trio_pose.is_posed(), "s2 posed")
    t.wait(6)
    shot("s2-idle")
    t.main(function() level.press_action(bind_to_dik(key_bindings.kBACK)) end)
    local before = db.actor:position()
    local until_ms = time_global() + 900
    repeat
        t.main(function() level.hold_action(bind_to_dik(key_bindings.kBACK)) end)
    until time_global() >= until_ms
    t.main(function() level.release_action(bind_to_dik(key_bindings.kBACK)) end)
    t.wait(2)
    local moved = t.flat_distance(before, db.actor:position())
    log("s2 moved %.2f m", moved)
    t.check(moved > 0.05, "s2 controls move actor", moved)
    t.check(not trio_pose.is_posed(), "s2 movement stood up")
    t.check(restored(), "s2 camera and body restored", cam())
    settle()
    shot("s2-after")

    -- 3. Seated, then wounded: the pose ends, the camera stays the wounded system's.
    end_key()
    t.check(trio_pose.is_posed(), "s3 posed")
    t.wait(5)
    -- Stock controlled health threshold, with debug solo gate; god protection remains on.
    t.cmd("xrr_wounded_debug on")
    t.main(function() db.actor.health = 0.1 end)
    t.defer(function() exec_console_cmd("xrr_wounded_debug exit"); exec_console_cmd("xrr_wounded_debug off") end)
    t.wait(2)
    t.check(XrrPlayers():IsLocalWounded(), "s3 wounded")
    t.check(not trio_pose.is_posed(), "s3 pose ended on wound")
    t.check(cam() == CAM_LOOK_AT and body() == original_body, "s3 camera is the wounded one", cam())
    shot("s3-wounded")
    t.check(t.main(trio_pose.toggle) == false, "s3 cannot sit while wounded")
    t.main(function() db.actor.health = 1 end)
    t.cmd("xrr_wounded_debug exit")
    t.cmd("xrr_wounded_debug off")
    t.wait(3)
    t.check(not XrrPlayers():IsLocalWounded(), "s3 recovered")
    t.check(not trio_pose.is_posed(), "s3 no stuck pose")
    t.check(restored(), "s3 camera and body restored after recovery", cam())
    log("s3 cam after recovery=%s", tostring(cam()))
end }
