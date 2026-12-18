-- Task 07, in-game: one solo host (no peers), throwaway copy only. xrRazom test runner spec.
-- Scenarios: 1 sit/stand far from a campfire, 2 movement cancels the pose beside a campfire,
-- 3 going wounded while seated hands the camera to the wounded system. Peer visibility is
-- the manual cross-PC check in gamma-plan/notes/07-lead.md.
local CAM_FIRST, CAM_LOOK_AT = 0, 1

-- SAVE: a live-actor save copied into the test copy as trio07_live (see gamma-plan/notes/07-lead.md).
return { save = "trio07_live", timeout = 240, host = function(t)
    local function log(fmt, ...) t.log(string.format(fmt, ...)) end
    local function cam() return level.get_active_cam() end
    local function shot(tag) t.cmd("screenshot"); log("shot %s", tag) end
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

    -- 1. Far from any campfire: sit, hold, stand on the same command.
    local fire, fd = nearest_fire()
    log("s1 nearest campfire id=%s dist=%.1f", tostring(fire), fd or -1)
    t.check(not fd or fd > 10, "s1 far from campfire", fd)
    t.check(t.main(trio_pose.toggle) ~= false, "s1 toggle sits")
    t.check(trio_pose.is_posed(), "s1 posed")
    t.wait(1)
    t.check(cam() == CAM_LOOK_AT, "s1 third person", cam())
    t.wait(5)
    shot("s1-idle")
    t.check(trio_pose.is_posed(), "s1 still posed after 6 s")
    t.main(trio_pose.toggle)
    t.check(not trio_pose.is_posed(), "s1 stood up")
    t.wait(4)
    t.check(cam() == CAM_FIRST, "s1 camera restored", cam())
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
    t.main(trio_pose.toggle)
    t.check(trio_pose.is_posed(), "s2 posed")
    t.wait(6)
    shot("s2-idle")
    t.main(function() level.press_action(bind_to_dik(key_bindings.kFWD)) end)
    t.wait(1.5)
    t.main(function() level.release_action(bind_to_dik(key_bindings.kFWD)) end)
    t.wait(2)
    t.check(not trio_pose.is_posed(), "s2 movement stood up")
    t.check(cam() == CAM_FIRST, "s2 camera restored", cam())
    settle()

    -- 3. Seated, then wounded: the pose ends, the camera stays the wounded system's.
    t.main(trio_pose.toggle)
    t.check(trio_pose.is_posed(), "s3 posed")
    t.wait(5)
    t.cmd("xrr_wounded_debug enter")
    t.defer(function() exec_console_cmd("xrr_wounded_debug exit"); exec_console_cmd("xrr_wounded_debug off") end)
    t.wait(2)
    t.check(XrrPlayers():IsLocalWounded(), "s3 wounded")
    t.check(not trio_pose.is_posed(), "s3 pose ended on wound")
    t.check(cam() == CAM_LOOK_AT, "s3 camera is the wounded one", cam())
    shot("s3-wounded")
    t.check(t.main(trio_pose.toggle) == false, "s3 cannot sit while wounded")
    t.cmd("xrr_wounded_debug exit")
    t.cmd("xrr_wounded_debug off")
    t.wait(3)
    t.check(not XrrPlayers():IsLocalWounded(), "s3 recovered")
    t.check(not trio_pose.is_posed(), "s3 no stuck pose")
    log("s3 cam after recovery=%s", tostring(cam()))
end }
