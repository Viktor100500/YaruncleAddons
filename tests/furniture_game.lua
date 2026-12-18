-- xrRazom solo host, isolated copy only. A live military save, -dbg and F12.
-- The three cases use the same patch of ground and native HF objects, one at a time.
return { save = "trio09_live", timeout = 210, host = function(t)
    local function log(fmt, ...) t.log(string.format(fmt, ...)) end
    local function v(x,y,z) return vector():set(x,y,z) end
    local function xyz(p) return string.format("(%.3f,%.3f,%.3f)", p.x,p.y,p.z) end
    local function press(key)
        t.main(function() level.press_action(key); level.release_action(key) end)
    end
    local function shot(tag)
        log("shot %s", tag)
        t.main(function() level.press_action(DIK_keys.DIK_F12) end)
        t.wait(.15)
        t.main(function() level.release_action(DIK_keys.DIK_F12) end)
        t.wait(.35)
    end
    local function floor(x, y, z)
        local ray = ray_pick()
        ray:set_flags(rq_target.rqtStatic)
        ray:set_position(v(x,y+1,z))
        ray:set_direction(v(0,-1,0))
        ray:set_range(2)
        if ray:query() then return y+1-ray:get_distance() end
    end
    -- Check the graph against actual static geometry, including the four approaches.
    local function flat(p)
        local y = floor(p.x,p.y,p.z)
        if not y then return end
        for _, b in pairs(bind_campfire.campfires_all or {}) do
            if b.object and p:distance_to(b.object:position()) < 8 then return end
        end
        for i = 0,7 do
            local x, z = math.cos(i*math.pi/4), math.sin(i*math.pi/4)
            local h = floor(p.x+1.35*x,y,p.z+1.35*z)
            if not h or math.abs(h-y) > .05 then return end
            local ray = ray_pick()
            ray:set_flags(rq_target.rqtBoth)
            ray:set_ignore_object(db.actor)
            ray:set_position(v(p.x,y+.65,p.z))
            ray:set_direction(v(x,0,z))
            ray:set_range(2.3)
            if ray:query() then return end
        end
        return v(p.x,y,p.z)
    end
    local function stage()
        local a = db.actor:position()
        for r = 4,44,2 do
            for i = 0,23 do
                local u = i*math.pi/12
                local q = v(a.x+r*math.cos(u), a.y, a.z+r*math.sin(u))
                local id = level.vertex_id(q)
                if id and id ~= 4294967295 then
                    local p = level.vertex_position(id)
                    if t.flat_distance(q,p) < 1 and math.abs(a.y-p.y) < 5 then
                        local place = flat(p)
                        if place then return place end
                    end
                end
            end
        end
        t.fail("no clear, level ground around the fixture")
    end
    local function to_world(p, h, x, y, z)
        local c,s = math.cos(h), math.sin(h)
        return v(p.x+x*c-z*s,p.y+y,p.z+z*c+x*s)
    end
    local function to_local(o, q)
        local p, h = o:position(), o:angle().x
        local x,z = q.x-p.x,q.z-p.z
        return v(x*math.cos(h)+z*math.sin(h), q.y-p.y, z*math.cos(h)-x*math.sin(h))
    end
    local function settle()
        t.wait_until(function() return bit.band(level.actor_moving_state(), 0x1F8F) == 0 end, 8, "standing")
        t.wait(.45)
    end
    local function face(p)
        t.main(function()
            local d = vector():set(p):sub(device().cam_pos):normalize()
            db.actor:set_actor_direction(-d:getH(),-d:getP())
        end)
        t.wait(.55)
    end
    local function on_target(o)
        local w = placeable_furniture.get_wrapper_at_crosshair()
        return w and w.object:id() == o:id()
    end
    local function menu_click(o, kind, tag)
        local p,h = o:position(),o:angle().x
        local aim = kind == "chair" and {{-.17,.52,0},{-.40,.75,0},{-.18,.35,0}}
            or {{0,.10,0},{0,.08,.18},{.1,.09,-.2}}
        for _,q in ipairs(aim) do
            face(to_world(p,h,unpack(q)))
            if on_target(o) then break end
        end
        local target = level.get_target_obj()
        if not t.check(on_target(o), tag.." HF crosshair",target and target:section() or "none") then
            log("eye=%s dir=%s",xyz(device().cam_pos),xyz(device().cam_dir))
            shot(tag.."-target-miss")
            return false
        end
        local key = bind_to_dik(key_bindings.kUSE)
        local function opened()
            return placeable_furniture.RadialGUI and placeable_furniture.RadialGUI:IsShown()
        end
        t.main(function() level.press_action(key) end)
        local deadline = time_global()+1800
        repeat
            t.main(function() level.hold_action(key) end)
        until opened() or time_global() > deadline
        t.main(function() level.release_action(key) end)
        if not t.check(opened(), tag.." hold Use opens HF radial") then return false end
        local m = placeable_furniture.RadialGUI
        local opt = m:GetOption("trio_furniture_pose")
        local title = kind == "chair" and "st_trio_furniture_sit" or "st_trio_furniture_lie"
        local i
        for index,data in ipairs(m.option_data) do if data == opt then i = index end end
        t.check(m:GetOption("opt_pickup") and not m:GetOption("opt_pickup"):IsState(arm.States.DISABLED)
            and m:GetOption("opt_freeze") and m:GetOption("opt_use"), tag.." HF options kept")
        if not t.check(i and opt:GetText().title == game.translate_string(title)
                and opt:GetText().title ~= title, tag.." localized option", i) then
            t.main(function() m:Close() end)
            return false
        end
        t.main(function()
            local angle = m.options[i].angle
            SetCursorPosition(vector2():set(m.center.x + 110 * math.sin(angle), m.center.y - 110 * math.cos(angle)))
        end)
        t.wait(.3)
        if tag ~= "chair-turn" then shot(tag.."-menu") end
        log("%s radial option=%d hover=%s",tag,i,tostring(m.hovered_option_i))
        t.main(function() m:OnButtonClick(i) end)
        return true
    end
    local function bones(o, tag, kind)
        local function bone(s) return to_local(o,db.actor:bone_position("bip01_"..s)) end
        local hips, head, knee, foot = bone("pelvis"),bone("head"),bone("l_calf"),bone("l_foot")
        log("%s local root=%s hips=%s head=%s knee=%s foot=%s cam=%d headDistance=%.2f",
            tag,xyz(to_local(o,db.actor:position())),xyz(hips),xyz(head),xyz(knee),xyz(foot),
            level.get_active_cam(),device().cam_pos:distance_to(db.actor:bone_position("bip01_head")))
        if kind == "chair" then
            t.check(hips.x > -.37 and hips.x < .04 and math.abs(hips.z) < .21
                and hips.y > .53 and hips.y < .74 and head.y > 1 and knee.x > hips.x+.20,
                tag.." hip over seat, knees forward",xyz(hips))
        else
            t.check(math.abs(hips.x)<1 and math.abs(hips.z)<.46 and hips.y>.11 and hips.y<.43
                and math.abs(head.x)<1.05 and math.abs(head.z)<.47 and head.y>.11 and head.y<.55
                and math.abs(foot.x)<1.05 and math.abs(foot.z)<.47,
                tag.." lying across mattress",xyz(hips))
        end
    end
    t.cmd("g_god on")
    t.wait(4)
    if not db.actor:alive() or db.actor.health < .5 or not XrrIsHosted() then
        t.fail("need a live protected host")
    end
    log("level=%s hp=%.3f actor=%s",level.name(),db.actor.health,db.actor:get_visual_name())
    local start = stage()
    log("stage=%s",xyz(start))
    local sleep_calls = 0
    local normal = ui_sleep_dialog.sleep_bag
    t.main(function()
        ui_sleep_dialog.sleep_bag = function(...)
            sleep_calls = sleep_calls + 1
            return normal(...)
        end
    end)
    t.defer(function() ui_sleep_dialog.sleep_bag = normal; exec_console_cmd("g_god off") end)
    local function run(tag,kind,rotation,walk)
        local section = kind == "chair" and "placeable_chair" or "placeable_bed_1"
        t.main(function()
            level.set_active_cam(0)
            db.actor:set_actor_position(v(start.x+1.4,start.y+.08,start.z))
        end)
        t.wait(1)
        settle()
        local id = t.main(function()
            return placeable_furniture.create_object(section, v(start.x,start.y+.008,start.z), v(0,rotation,0))
        end)
        if not id then t.fail("HF could not place "..section) end
        t.wait_until(function() return bind_hf_base.get_wrapper(id) end,8,"HF binder")
        t.wait(1)
        local o = level.object_by_id(id)
        local p,h = o:position(),o:angle().x
        log("%s section=%s id=%d pos=%s angle=%s frozen=%s",tag,o:section(),id,xyz(p),xyz(o:angle()),
            tostring(bind_hf_base.get_wrapper(id).is_frozen))
        t.check(o:section()==section and math.abs(math.cos(h)-math.cos(rotation))<.02,tag.." model and rotation")
        local q = kind=="chair" and to_world(p,h,1.28,.08,0) or to_world(p,h,0,.08,1.38)
        t.main(function() db.actor:set_actor_position(q) end)
        t.wait(1)
        settle()
        local before = db.actor:position()
        local plan, reason = trio_furniture.prepare(o,kind)
        log("%s approach=%s preflight=%s yaw=%s",tag,xyz(before),plan and xyz(plan.target) or tostring(reason),
            tostring(plan and plan.yaw))
        local factor, when, real = level.get_time_factor(),game.get_game_time(),time_global()
        local entered = menu_click(o, kind, tag)
        t.wait(.3)
        log("%s after click kind=%s phase=%s root=%s moving=%s",tag,tostring(trio_pose.kind()),
            tostring(trio_pose.phase()),xyz(to_local(o,db.actor:position())),tostring(level.actor_moving_state()))
        t.wait(3)
        if t.check(entered and trio_pose.kind()=="furniture" and trio_pose.phase()=="idle"
                and trio_furniture_motion.occupied(o),tag.." occupied and in idle") then
            t.check(not trio_pose.ground_idle(),tag.." ground panel gate closed")
            t.check(level.get_active_cam()==2,tag.." third person",level.get_active_cam())
            bones(o,tag,kind)
            shot(tag.."-default")
            t.main(function()
                db.actor:set_actor_direction(-h + (kind=="bed" and .13 or -.24), kind=="bed" and .80 or .42)
            end)
            t.wait(.85)
            shot(tag.."-side")
            log("%s repeated idle hips=%s",tag,xyz(to_local(o,db.actor:bone_position("bip01_pelvis"))))
            t.check(trio_pose.kind()=="furniture" and not trio_pose.ground_idle(),tag.." idle repeats")
            if kind=="bed" then
                local elapsed = game.get_game_time():diffSec(when)
                local expected = (time_global()-real)*factor/1000
                log("bed game seconds=%.2f expected=%.2f factor=%.2f hp=%.3f",elapsed,expected,factor,db.actor.health)
                t.check(sleep_calls==0 and not Check_UI("UISleep") and not has_alife_info("actor_is_sleeping"),
                    "lie down never called sleep or opened sleep UI")
                t.check(level.get_time_factor()==factor and math.abs(elapsed-expected)<factor*1.5,
                    "normal time rate and no skip",elapsed)
            end
            if walk then
                local key = bind_to_dik(key_bindings.kBACK)
                t.main(function() level.press_action(key) end)
                local end_at = time_global()+650
                repeat t.main(function() level.hold_action(key) end) until time_global() > end_at
                t.main(function() level.release_action(key) end)
            else
                press(DIK_keys.DIK_END)
            end
            t.wait(2.7)
            settle()
            t.check(not trio_pose.is_posed() and not trio_furniture_motion.occupied(o),tag.." free after exit")
            t.check(level.get_active_cam()==0,tag.." first person restored",level.get_active_cam())
            local dist = t.flat_distance(before, db.actor:position())
            t.check((walk and dist>.08) or (not walk and dist<.16),tag..(walk and " walked away" or " returned to approach"),dist)
            if tag~="chair-turn" then shot(tag.."-exit") end
        else
            shot(tag.."-refusal")
            t.main(function()
                if trio_pose.kind()=="furniture" then trio_pose.stop("cancel") end
                if placeable_furniture.RadialGUI and placeable_furniture.RadialGUI:IsShown() then
                    placeable_furniture.RadialGUI:Close()
                end
            end)
        end
        if kind=="bed" then
            t.main(function() bind_hf_base.get_wrapper(id):use_callback_simple() end)
            t.wait(.35)
            t.check(sleep_calls==1,"original short-use sleep handler reachable")
            t.main(function() if Check_UI("UISleep") then ui_sleep_dialog.GUI:Close() end end)
        end
        if not trio_furniture_motion.occupied(o) then
            t.main(function() placeable_furniture.pickup_obj(o) end)
            t.wait(.8)
            t.check(not level.object_by_id(id),tag.." native pickup after release")
        end
    end
    run("chair","chair",0,false)
    run("chair-turn","chair",math.pi/2,true)
    run("bed","bed",.7,false)
    t.check(db.actor:alive() and db.actor.health>.5,"live protected actor at end")
end }
