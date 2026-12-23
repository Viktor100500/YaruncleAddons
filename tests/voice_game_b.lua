-- Круг реплик в игре, часть 2: после загрузки trio06_saved выбранный в MCM голос сохранился.
-- Штатное действие F12 в тестовом профиле записывает PNG в appdata/screenshots.
local function shot(t, tag)
    t.wait(0.8)
    t.log("SHOT " .. tag)
    t.main(function() level.press_action(DIK_keys.DIK_F12) end)
    t.wait(0.12)
    t.main(function() level.release_action(DIK_keys.DIK_F12) end)
    t.wait(1)
end

return {
    timeout = 300,
    host = function(t)
        t.wait(6)
        local keys = {}
        local function sound_started(name)
            if type(name) == "string" and name:find("characters_voice", 1, true) then
                keys[#keys + 1] = name:lower()
                t.log("SOUND requested key=" .. name)
            end
        end
        t.main(function() RegisterScriptCallback("on_before_play_script_sound", sound_started) end)
        t.defer(function() UnregisterScriptCallback("on_before_play_script_sound", sound_started) end)

        if not (db.actor and db.actor:alive()) then t.fail("после загрузки актор не жив; нужна безопасная фикстура") end
        if not (trio_voice and trio_voice_mcm and trio_voice_wheel and ui_mcm) then t.fail("модули голоса не загружены") end
        if not (db.actor.health and db.actor.health > 0.5) then t.fail("после загрузки здоровье <=0.5; нужна безопасная фикстура") end
        for name in pairs(_GUIs or {}) do t.fail("перед B открыто постороннее окно: " .. tostring(name)) end
        local O = trio_voice_wheel.get_comments_key()
        if not O then t.fail("действующий бинд комментариев отсутствует") end
        t.check(axr_main.config:r_value("mcm", "trio_voice/voice", 0) == "bandit_1", "MCM после загрузки: bandit_1", axr_main.config:r_value("mcm", "trio_voice/voice", 0))
        t.check(trio_voice_mcm.get_voice() == "bandit_1", "круг берёт bandit_1")
        t.main(function() SendScriptCallback("on_key_press", O) end)
        t.wait(0.5)
        local w = trio_voice_wheel.GUI
        if not (w and _GUIs and _GUIs["UITrioVoiceWheel"] ~= nil and w:IsShown()) then
            t.fail("действующий бинд не открыл круг после загрузки; alive=" .. tostring(db.actor:alive()) .. " busy=" .. tostring(trio_voice.is_busy()))
        end
        t.check(true, "действующий бинд открывает круг после загрузки")
        t.main(function() SetCursorPosition(vector2():set(512, 224)) end)
        shot(t, "01_wheel_open")
        local clicked = t.main(function()
            if trio_voice_wheel.GUI ~= w or not w:IsShown() then return false end
            w:OnButtonClick(1)
            return true
        end)
        if not clicked then t.fail("круг B закрылся до выбора; клик отменён") end
        t.wait(0.5)
        t.check(#keys == 1 and keys[1]:find("\\bandit_1\\fight\\", 1, true) ~= nil, "Бой звучит голосом bandit_1", keys[1])
        t.wait_until(function() return not trio_voice.is_busy() end, 60, "конец фразы")

        -- Снимок страницы MCM: окно MCM открывается прямо в игре на общей странице YaruncleAddons (id trio_pose).
        local content = trio_voice_mcm.get_content()
        local bandit_index
        for i, row in ipairs(content) do if row[1] == "bandit_1" then bandit_index = i end end
        t.check(bandit_index ~= nil, "bandit_1 доступен в списке MCM")
        local dlg, voice_ctrl
        t.defer(function() if dlg and dlg:IsShown() then dlg:HideDialog() end end)
        local found = t.main(function()
            local d = ui_mcm.UI_MCM()
            dlg = d
            local register = d.Register
            d.Register = function(self, ctrl, id)
                if type(id) == "string" and id:find("trio_pose/voice/", 1, true) == 1 then voice_ctrl = ctrl end
                return register(self, ctrl, id)
            end
            d.owner = { ShowDialog = function() end, Show = function() end, SetMsg = function() end }
            d:ShowDialog(true)
            for i, g in ipairs(ui_mcm.options) do
                if g.id == "trio_pose" then
                    d:Callback_Tree(1, g.id, g, d.bl[1][""], i)
                    return true
                end
            end
            return false
        end)
        t.check(found, "общая страница MCM YaruncleAddons найдена")
        -- Register_List uses SetText on load. CurrentID only changes on a user selection.
        local selected = t.main(function() return voice_ctrl and voice_ctrl:GetText() end)
        t.check(bandit_index and selected == content[bandit_index][2],
            "список MCM показывает выбранный bandit_1", selected)
        shot(t, "04_mcm_voice")
        t.main(function() if dlg then dlg:HideDialog() end end)

        -- Необязательный кадр Haru, только если он потерян в A. Основная проверка уже закончена.
        if command_line():find("-trio06_z_shot", 1, true) then
            t.log("INPUT Z")
            local ok, err = pcall(function()
                t.wait(1.5)
                if _GUIs and _GUIs.UIHaruQAW then shot(t, "02_haru_z_wheel") end
            end)
            t.log("INPUT Z_UP")
            if not ok then t.log("Z FAIL: " .. tostring(err)) end
            t.wait(0.5)
        end
    end,
}
