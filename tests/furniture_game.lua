-- xrRazom solo host, isolated copy only. A live military save, -dbg and F12.
-- The three cases use the same patch of ground and native HF objects, one at a time.
return { save = "trio09_live", timeout = 330, host = function(t)
    local function log(fmt, ...) t.log(string.format(fmt, ...)) end
    local function v(x,y,z) return vector():set(x,y,z) end
    local function xyz(p) return string.format("(%.3f,%.3f,%.3f)", p.x,p.y,p.z) end
    local function pose_matches(o)
        local chair=trio_furniture.models[o:section()].kind=="chair"
        return trio_pose.kind()=="furniture" and (not not trio_furniture_motion.occupied(o))==chair
    end
    local function open_end(o, tag, hold)
        local phase = trio_pose.phase()
        local key = ui_mcm and ui_mcm.get and ui_mcm.get("trio_pose/keybind")
        if key==nil then key = DIK_keys.DIK_END end
        if not key or key<=0 then t.fail(tag.." pose key disabled") end
        local w = t.main(function()
            level.press_action(key)
            return trio_pose_wheel.GUI
        end)
        if not w then t.fail(tag.." End press did not open wheel immediately") end
        t.check(w:IsShown() and trio_pose.kind()=="furniture" and pose_matches(o),
            tag.." press opens wheel and keeps furniture")
        if hold then
            t.wait(.7)
            t.main(function() level.hold_action(key) end)
            t.check(trio_pose_wheel.GUI==w and trio_pose.phase()==phase and pose_matches(o),
                tag.." hold keeps same wheel and furniture")
        end
        t.main(function() level.release_action(key) end)
        t.check(trio_pose_wheel.GUI==w and w:IsShown() and trio_pose.phase()==phase
            and pose_matches(o), tag.." release has no second action")
        for _, option in ipairs(w.options) do
            t.check(option.sector.kind=="exit" or option.sector.kind=="cancel", tag.." furniture cannot switch pose")
        end
        return w
    end
    local function cancel_end(o, tag, key)
        local w = open_end(o, tag)
        t.main(function() w:OnKeyboardCallback(key, ui_events.WINDOW_KEY_PRESSED) end)
        t.check(not trio_pose_wheel.GUI and trio_pose.phase()=="idle" and pose_matches(o),
            tag.." cancel keeps furniture pose")
    end
    local function exit_end(o, tag)
        local w = open_end(o, tag, true)
        for _, option in ipairs(w.options) do
            if option.sector.kind=="exit" and option.sector.id==nil then
                t.main(function() option:OnClick() end)
                t.check(not trio_pose_wheel.GUI, tag.." explicit exit closes wheel")
                return
            end
        end
        t.fail(tag.." missing exit sector")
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
        ray:set_flags(2)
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
            ray:set_flags(3)
            ray:set_ignore_object(db.actor)
            ray:set_position(v(p.x,y+.65,p.z))
            ray:set_direction(v(x,0,z))
            ray:set_range(2.3)
            if ray:query() then return end
        end
        return v(p.x,y,p.z)
    end
    local function stage()
        -- Horizontal concrete triangles on l07_military (Expanded & Fixed Maps).
        -- Recheck their surfaces and headroom in the running level before use.
        if level.name() ~= "l07_military" then t.fail("wrong level for the live fixture") end
        local pads = {{32.64,-47.42}, {41.54,-47.32}, {21.42,-47.28}, {51.81,-47.13},
                      {36.81,-50.07}, {61.03,-49.69}, {-6.11,-8.67}, {-6.05,-13.11},
                      {29.58,1.30}, {44.80,2.97}, {73.82,-12.82}, {-7.88,-37.86}}
        for _,xz in ipairs(pads) do
            local q = v(xz[1],-8.87,xz[2])
            local place = flat(q)
            if place then return place end
        end
        t.fail("no unobstructed concrete pad on military")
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
        for index,data in ipairs(m.option_data) do
            if data.callback_id == "trio_furniture_pose" then i = index end
        end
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
        t.check(m.hovered_option_i == i,tag.." HF hovered option",m.hovered_option_i)
        t.main(function() m:OnButtonClick(m.hovered_option_i) end)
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
    local chair_actions = {"vodka", "sausage", "bread", "energy", "guitar", "beer", "mineral"}
    local function angle_error(a,b) return math.abs(math.atan2(math.sin(a-b),math.cos(a-b))) end
    local function hud_action(id, tag)
        local hud = trio_actions_hud
        t.main(hud.update)
        local button
        for _, b in ipairs(hud.HUD and hud.HUD.buttons or {}) do
            if b.id==id then button=b; break end
        end
        if not button then t.fail(tag.." missing HUD action "..id) end
        -- Real input callbacks, not play_action(), cursor warps or state injection.
        t.main(function() level.press_action(DIK_keys.MOUSE_1) end)
        t.check(hud.selecting(),tag.." LMB owns HUD gesture")
        t.main(function()
            level.hold_action(DIK_keys.MOUSE_1)
            local x,y = hud.cursor_position()
            SendScriptCallback("on_before_mouse_move",(button.x+button.w/2-x)*device().width/1024,
                (button.y+button.h/2-y)*device().height/768,false,{ret_value=false})
        end)
        t.check(hud.hovered()==id,tag.." cursor over "..id)
        t.main(function() level.release_action(DIK_keys.MOUSE_1) end)
        -- SetActorDirection turns the camera first; the body follows on updates.
        t.wait_until(function() return trio_pose.phase()=="action" end,3,tag.." action after alignment "..id)
        t.check(not hud.selecting(),tag.." release finishes HUD gesture")
    end
    local function action_contact(o, tag)
        local hips = db.actor:bone_position("bip01_pelvis")
        local q = to_local(o,hips)
        -- PT3 frozen chairs can be transparent to ray_pick. Check the actual
        -- skeleton relative to the selected prop, including the occupied pose.
        t.check(trio_furniture.seated_at(o,db.actor),tag.." seated on this chair during action")
        t.check(q.x>-.37 and q.x<.04 and math.abs(q.z)<.21 and q.y>.53 and q.y<.82,
            tag.." pelvis remains over seat",xyz(q))
        t.check(trio_pose.kind()=="furniture" and trio_furniture_motion.occupied(o)
            and not trio_pose.ground_idle(),tag.." action keeps furniture lease")
        t.check(get_console():get_integer("show_actor_body")==1,tag.." action keeps third person")
        local yaw = -db.actor:direction():getH()
        t.check(angle_error(yaw,math.pi/2-o:angle().x)<.06,tag.." action body aligned",yaw)
        log("%s action root=%s pelvis=%s yaw=%.3f camera=%s dir=%s",tag,
            xyz(to_local(o,db.actor:position())),xyz(q),yaw,xyz(device().cam_pos),xyz(device().cam_dir))
    end
    local function chair_action(o, id, tag, complete)
        local root = vector():set(db.actor:position())
        local yaw = -db.actor:direction():getH()
        local eye,dir = vector():set(device().cam_pos),vector():set(device().cam_dir)
        local prop,rotation = vector():set(o:position()),vector():set(o:angle())
        hud_action(id,tag)
        t.wait(.55)
        action_contact(o,tag.." "..id)
        local action_root = vector():set(db.actor:position())
        t.wait(.35)
        t.check(action_root:distance_to(db.actor:position())<.035,
            tag.." action root stays anchored "..id)
        t.check(eye:distance_to(device().cam_pos)<.08 and dir:distance_to(device().cam_dir)<.04,
            tag.." action keeps chosen camera "..id)
        t.check(prop:distance_to(o:position())<.01 and rotation:distance_to(o:angle())<.01,
            tag.." furniture anchor unchanged")
        t.wait(id=="guitar" and 3 or (id=="sausage" or id=="bread") and 2.2 or 6.6)
        action_contact(o,tag.." main "..id)
        if id=="vodka" or id=="guitar" then shot(tag.."-"..id) end
        if not complete then return end
        t.wait_until(function() return trio_pose.phase()=="idle" end,22,tag.." return after "..id)
        t.wait(.4)
        t.check(root:distance_to(db.actor:position())<.035 and trio_furniture_motion.occupied(o),
            tag.." returns to reserved furniture root "..id)
        t.check(angle_error(-db.actor:direction():getH(),yaw)<.06,
            tag.." restores actual pre-action body heading "..id)
        t.check(eye:distance_to(device().cam_pos)<.08 and dir:distance_to(device().cam_dir)<.04,
            tag.." restores camera position and direction "..id)
        bones(o,tag.." returned "..id,"chair")
    end
    t.cmd("g_god on")
    t.wait(4)
    if not db.actor:alive() or db.actor.health < .5 or not XrrIsHosted() then
        t.fail("need a live protected host")
    end
    log("level=%s hp=%.3f actor=%s origin=%s",level.name(),db.actor.health,db.actor:get_visual_name(),xyz(db.actor:position()))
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
    -- Use the same debug threshold as the protected solo test of the shared pose.
    local function wound(o)
        if not t.check(t.main(function() return trio_furniture_pose.request(o,"bed") end),
                "released bed accepts another request") then return end
        t.wait(5.9)
        if not t.check(trio_pose.kind()=="furniture" and trio_pose.phase()=="idle",
                "lying on bed before wound") then return end
        t.cmd("xrr_wounded_debug on")
        t.defer(function() exec_console_cmd("xrr_wounded_debug exit"); exec_console_cmd("xrr_wounded_debug off") end)
        t.main(function() db.actor.health=.1 end)
        t.wait(2)
        t.check(XrrPlayers():IsLocalWounded() and level.get_active_cam()==1,"wounded system owns camera")
        t.check(not trio_pose.is_posed() and not trio_furniture_motion.occupied(o),"wound releases bed")
        t.main(function() db.actor.health=1 end)
        t.cmd("xrr_wounded_debug exit")
        t.cmd("xrr_wounded_debug off")
        t.wait(3)
        t.check(not XrrPlayers():IsLocalWounded() and level.get_active_cam()==0,"camera after recovery")
    end
    local function run(tag,kind,rotation,walk)
        local section = kind == "chair" and "placeable_chair" or "placeable_bed_1"
        t.main(function()
            level.set_active_cam(0)
            db.actor:set_actor_position(v(start.x+1.4,start.y+.08,start.z))
        end)
        t.wait(2)
        settle()
        log("%s fixture position=%s",tag,xyz(db.actor:position()))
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
        local body = get_console():get_integer("show_actor_body")
        local hp = db.actor.health
        menu_click(o, kind, tag)
        t.wait(.3)
        log("%s after click kind=%s phase=%s root=%s moving=%s",tag,tostring(trio_pose.kind()),
            tostring(trio_pose.phase()),xyz(to_local(o,db.actor:position())),tostring(level.actor_moving_state()))
        t.wait(kind=="bed" and 5.7 or 4.7)
        if t.check(trio_pose.kind()=="furniture" and trio_pose.phase()=="idle"
                and pose_matches(o),tag.." correct seat state and in idle") then
            t.check(not trio_pose.ground_idle(),tag.." ground pose switching gate closed")
            local expected, count = {}, 0
            -- Verify the player's exact choices independently of the runtime catalogue.
            for _, action in ipairs(kind=="chair" and chair_actions or {}) do
                expected[action], count = true, count+1
            end
            local ids = trio_pose.action_ids()
            t.check(#ids==count, tag.." only compatible furniture actions")
            for _, action in ipairs(ids) do
                t.check(expected[action]==true, tag.." explicitly supported action "..action)
                expected[action] = false
            end
            for action, missing in pairs(expected) do
                t.check(not missing,tag.." required action present "..action)
                expected[action] = true
            end
            if kind=="bed" then t.check(#ids==0, tag.." bed has no actions") end
            local hud = rawget(_G, "trio_actions_hud")
            if hud then
                t.main(hud.update)
                t.check(hud.available()==(#ids>0) and (hud.HUD~=nil)==(#ids>0) and not hud.selecting(),
                    tag.." HUD follows compatible action availability")
                t.check(#(hud.HUD and hud.HUD.buttons or {})==#ids, tag.." HUD has each compatible action")
                for _, button in ipairs(hud.HUD and hud.HUD.buttons or {}) do
                    t.check(expected[button.id]==true, tag.." HUD has no unsupported actions")
                end
            end
            cancel_end(o, tag.." Esc", DIK_keys.DIK_ESCAPE)
            cancel_end(o, tag.." RMB", DIK_keys.MOUSE_2)
            local focus = vector():set(db.actor:position())
            focus.y = focus.y + .82
            local radius = focus:distance_to(device().cam_pos)
            log("%s camera pos=%s dir=%s radius=%.2f",tag,xyz(device().cam_pos),xyz(device().cam_dir),radius)
            -- The shared effector uses mode 0 to render from outside with the full body.
            t.check(get_console():get_integer("show_actor_body")==1 and math.abs(radius-1.85)<.06,
                tag.." third person near furniture",radius)
            if kind=="chair" then
                local binder = bind_hf_base.get_wrapper(id)
                t.main(function() binder:set_frozen(false) end)
                t.check(binder.is_frozen,tag.." cannot unfreeze occupied furniture")
                t.check(t.main(function() return placeable_furniture.pickup_obj(o) end)==false and level.object_by_id(id),
                    tag.." cannot pick up occupied furniture")
            end
            bones(o,tag,kind)
            shot(tag.."-default")
            local cam_before = vector():set(device().cam_pos)
            t.main(function()
                local console = get_console()
                local scale = console:get_float("mouse_sens") / 50
                local y = scale * console:get_float("mouse_sens_vertical") * .75
                if console:get_bool("mouse_invert") then y = -y end
                local delta = device().cam_dir:getH() - h - (kind=="bed" and .10 or .16)
                local tilt = device().cam_dir:getP() + (kind=="bed" and .82 or .32)
                SendScriptCallback("on_before_mouse_move",math.atan2(math.sin(delta), math.cos(delta))/scale,
                    tilt/y,false,{ret_value=false})
            end)
            t.wait(.85)
            t.check(cam_before:distance_to(device().cam_pos)>.05,tag.." orbit responds to mouse callback")
            shot(tag.."-side")
            log("%s repeated idle hips=%s",tag,xyz(to_local(o,db.actor:bone_position("bip01_pelvis"))))
            t.check(trio_pose.kind()=="furniture" and not trio_pose.ground_idle(),tag.." idle repeats")
            if kind=="chair" then
                if not walk then
                    local voice = trio_voice_wheel
                    local key = DIK_keys.DIK_C
                    t.main(function() level.press_action(key) end)
                    t.main(function() level.release_action(key) end)
                    local w = voice.GUI
                    if not w then t.fail(tag.." C voice wheel unavailable while seated") end
                    t.main(function() w:OnKeyboardCallback(DIK_keys.MOUSE_2,ui_events.WINDOW_KEY_PRESSED) end)
                    t.check(not voice.GUI and trio_pose.phase()=="idle" and pose_matches(o),
                        tag.." C voice wheel cancel preserves furniture")
                    -- Five natural returns; guitar is interrupted by explicit exit.
                    for _, action in ipairs({"vodka","sausage","bread","energy","beer","mineral"}) do
                        chair_action(o,action,tag,true)
                    end
                    chair_action(o,"guitar",tag,false)
                else
                    -- A rotated chair also covers movement during an action.
                    chair_action(o,"vodka",tag,false)
                end
            end
            if kind=="bed" then
                local elapsed = game.get_game_time():diffSec(when)
                local expected = (time_global()-real)*factor/1000
                log("bed game seconds=%.2f expected=%.2f factor=%.2f hp=%.3f",elapsed,expected,factor,db.actor.health)
                t.check(sleep_calls==0 and not Check_UI("UISleep") and not has_alife_info("actor_is_sleeping"),
                    "lie down never called sleep or opened sleep UI")
                t.check(level.get_time_factor()==factor and math.abs(elapsed-expected)<factor*1.5,
                    "normal time rate and no skip",elapsed)
                t.check(db.actor.health==hp, "health unchanged while lying down")
            end
            if walk then
                local key = bind_to_dik(key_bindings.kBACK)
                t.main(function() level.press_action(key) end)
                local end_at = time_global()+650
                repeat t.main(function() level.hold_action(key) end) until time_global() > end_at
                t.main(function() level.release_action(key) end)
            else
                exit_end(o, tag.." explicit End exit")
            end
            t.wait(kind=="bed" and 5.2 or 2.7)
            settle()
            t.check(not trio_pose.is_posed() and not trio_furniture_motion.occupied(o),tag.." free after exit")
            t.check(level.get_active_cam()==0 and get_console():get_integer("show_actor_body")==body
                and t.flat_distance(db.actor:position(),device().cam_pos)<.5,tag.." first person restored",level.get_active_cam())
            local standing = db.actor:bone_position("bip01_pelvis").y - db.actor:position().y
            log("%s exit standing hip=%.2f at %s",tag,standing,xyz(db.actor:position()))
            t.check(standing>.8,tag.." standing body after exit",standing)
            local dist = t.flat_distance(before, db.actor:position())
            t.check((walk and dist>.08) or (not walk and dist<.16),tag..(walk and " walked away" or " returned to approach"),dist)
            if tag~="chair-turn" then shot(tag.."-exit") end
            if kind=="bed" and not trio_pose.is_posed() then wound(o) end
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
