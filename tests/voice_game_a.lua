-- Круг реплик в игре, часть 1 (одна игра, без пиров): xrRazom runner, набор tests/voice_game.suite.
-- При -trio06_input ввод по маркерам INPUT идёт через окно игры. Остальные шаги используют callback.
local O, Z = nil, 44 -- O ниже = действующая привязка комментариев, включая переназначение
local gui_events = {}

local function check(t, cond, name, detail)
    if not cond then t.fail(name .. (detail ~= nil and (": " .. tostring(detail)) or "")) end
    t.check(true, name)
end

local function setup(t)
    local rec = { keys = {}, sounds = {} }
    local real = _G.sound_object
    _G.sound_object = setmetatable({}, {
        __index = real,
        __call = function(_, name, ...)
            local s = real(name, ...)
            if type(name) == "string" and name:find("characters_voice", 1, true) then
                rec.keys[#rec.keys + 1] = name:lower()
                rec.sounds[#rec.keys] = { snd = s, key = name:lower(), created = time_global(), seen = false }
            end
            return s
        end,
    })
    local function sample()
        for _, entry in ipairs(rec.sounds) do
            if entry.snd then
                local ok, playing = pcall(function() return entry.snd:playing() end)
                if ok and playing then
                    if not entry.seen then
                        entry.seen, entry.started = true, time_global()
                        local len_ok, length = pcall(function() return entry.snd:length() end)
                        entry.length = len_ok and length or nil
                        t.log("SOUND playing key=" .. entry.key .. " length=" .. tostring(entry.length))
                    end
                elseif entry.seen and not entry.ended then
                    entry.ended = time_global()
                    t.log("SOUND ended key=" .. entry.key .. " observed_ms=" .. (entry.ended - entry.started))
                    entry.snd = nil
                end
            end
        end
    end
    t.main(function() RegisterScriptCallback("actor_on_update", sample) end)
    t.defer(function()
        UnregisterScriptCallback("actor_on_update", sample)
        _G.sound_object = real
    end)
    function rec.confirm(n)
        sample()
        for i = n + 1, #rec.keys do
            check(t, rec.sounds[i].seen, "реальный playing(): " .. rec.keys[i], "создания sound_object недостаточно")
        end
    end
    function rec.finished(n)
        rec.confirm(n)
        for i = n + 1, #rec.keys do
            check(t, rec.sounds[i].ended ~= nil, "busy снят после реального конца: " .. rec.keys[i])
        end
    end
    function rec.since(n)
        local out = {}
        for i = n + 1, #rec.keys do out[#out + 1] = rec.keys[i] end
        return out
    end
    return rec
end

local function wheel() return trio_voice_wheel.GUI end

local function snapshot()
    local a, names = db and db.actor, {}
    for name in pairs(_GUIs or {}) do names[#names + 1] = tostring(name) end
    table.sort(names)
    local last
    for i = 1, 80 do
        local name, value = debug.getupvalue(trio_voice_wheel.on_key_press, i)
        if not name then break end
        if name == "last_press" then last = value end
    end
    return string.format("key=%s alive=%s hp=%s talking=%s busy=%s GUIs=[%s] wheel=%s shown=%s debounce_age_ms=%s GUI_events=[%s]",
        tostring(trio_voice_wheel.get_comments_key()), tostring(a and a:alive()), tostring(a and a.health),
        tostring(a and a:is_talking()), tostring(trio_voice.is_busy()), table.concat(names, ","),
        tostring(wheel() ~= nil), tostring(wheel() and wheel():IsShown()),
        tostring(last and time_global() - last), table.concat(gui_events, ";"))
end

local function require_wheel(t, why)
    local w = wheel()
    if not (w and _GUIs and _GUIs.UITrioVoiceWheel and w:IsShown()) then
        t.fail(why .. ": круг отсутствует; " .. snapshot())
    end
    return w
end

local function await_input(t, predicate, what)
    local until_ms = time_global() + 8000
    while not predicate() do
        if time_global() > until_ms then t.fail(what .. ": timeout; " .. snapshot()) end
        t.wait(0.1)
    end
end

local function press(t, key, expect_open)
    local before, immediate = t.main(function()
        local before = snapshot()
        SendScriptCallback("on_key_press", key)
        return before, snapshot()
    end)
    t.wait(0.5) -- больше debounce 250 мс, без изменения его состояния
    if expect_open and not (wheel() and _GUIs and _GUIs.UITrioVoiceWheel and wheel():IsShown()) then
        t.fail("открытие: before {" .. before .. "}; after_dispatch {" .. immediate ..
            "}; after_500ms {" .. snapshot() .. "}")
    end
end

local function shot(t, tag)
    t.wait(0.8)
    t.log("SHOT " .. tag)
    t.main(function() level.press_action(DIK_keys.DIK_F12) end)
    t.wait(0.12)
    t.main(function() level.release_action(DIK_keys.DIK_F12) end)
    t.wait(1)
end

local function click(t, idx)
    local busy = t.main(function()
        require_wheel(t, "выбор сектора " .. idx):OnButtonClick(idx)
        return trio_voice.is_busy()
    end)
    t.wait(0.5)
    return busy
end

-- Реестр on_key_press из axr_main (локальная таблица intercepts) ищется по замыканиям.
-- Положительный контроль: в той же таблице должен найтись наш trio_voice_wheel.on_key_press.
local function key_registry()
    local seen = {}
    local function scan(f, depth)
        if type(f) ~= "function" or seen[f] or depth > 4 then return nil end
        seen[f] = true
        for i = 1, 80 do
            local n, v = debug.getupvalue(f, i)
            if not n then break end
            if type(v) == "table" and type(v.on_key_press) == "table" and v.on_key_press[trio_voice_wheel.on_key_press] ~= nil then
                return v.on_key_press
            end
            if type(v) == "function" then
                local r = scan(v, depth + 1)
                if r then return r end
            end
        end
    end
    return scan(axr_main.callback_set, 0) or scan(_G.RegisterScriptCallback, 0) or scan(_G.SendScriptCallback, 0)
end

local function wait_free(t, sec, what, rec)
    t.wait_until(function() return not trio_voice.is_busy() end, sec, what)
    if rec then rec.finished(rec.last) end
end

local function has(list, pat)
    for _, k in ipairs(list) do if k:find(pat, 1, true) then return true end end
    return false
end

local function speak(t, rec, idx, cat_pat, voice, tag)
    press(t, O, true)
    check(t, wheel() ~= nil, tag .. ": O открывает круг")
    local n = #rec.keys
    rec.last = n
    local busy_at_start = click(t, idx)
    local got = rec.since(n)
    check(t, wheel() == nil, tag .. ": круг закрыт после выбора")
    check(t, #got == 1 and got[1]:find(cat_pat, 1, true) ~= nil, tag .. ": ровно одна запись категории", table.concat(got, ";"))
    if voice then
        check(t, got[1] and got[1]:find("\\" .. voice .. "\\", 1, true) ~= nil, tag .. ": голос " .. voice, got[1])
    end
    check(t, busy_at_start, tag .. ": блокировка при старте фразы")
    rec.confirm(n)
    t.log(tag .. " key " .. tostring(got[1]))
    return got[1]
end

-- Только наблюдение: опасная сцена — ошибка фикстуры, смерть не подавляем.
local function observe_scene(t)
    local deaths, hits = 0, 0
    local function death() deaths = deaths + 1; t.log("SCENE before_death #" .. deaths) end
    local function hit() hits = hits + 1; t.log("SCENE before_hit #" .. hits) end
    local function gui(name)
        local event = tostring(time_global()) .. ":" .. tostring(name)
        gui_events[#gui_events + 1] = event
        if #gui_events > 12 then table.remove(gui_events, 1) end
        t.log("SCENE GUI_on_show " .. event)
    end
    t.main(function()
        RegisterScriptCallback("actor_on_before_death", death)
        RegisterScriptCallback("actor_on_before_hit", hit)
        RegisterScriptCallback("GUI_on_show", gui)
    end)
    t.defer(function()
        UnregisterScriptCallback("actor_on_before_death", death)
        UnregisterScriptCallback("actor_on_before_hit", hit)
        UnregisterScriptCallback("GUI_on_show", gui)
        trio_voice_wheel.close_wheel()
    end)
    return function() return deaths == 0 and hits == 0 end
end

return {
    timeout = 360,
    host = function(t)
        local rec = setup(t)
        check(t, db.actor and db.actor:alive(), "актор жив")
        check(t, trio_voice and trio_voice_wheel and trio_voice_mcm, "модули trio_voice загружены")
        local god_ok, god = pcall(function() return get_console():get_bool("g_god") end)
        t.log("SCENE hp=" .. tostring(db.actor.health) .. " god=" .. (god_ok and tostring(god) or "unknown"))
        check(t, db.actor.health >= 0.5, "исходное здоровье >= 0.5", db.actor.health)
        check(t, XrrPlayers():GetPeerCount() == 0, "локальный прогон без пиров")
        local peaceful = observe_scene(t)
        t.wait(6) -- intro game_loaded в 602 начинался лишь через 5 с после READY
        O = trio_voice_wheel.get_comments_key()
        check(t, type(O) == "number" and O > 0, "действующая клавиша комментариев", O)
        local physical = command_line():find("-trio06_input", 1, true) ~= nil
        t.log("INPUT mode=" .. (physical and "ввод через окно (O/Esc/Z), далее callback" or "callback") .. "; " .. snapshot())
        check(t, peaceful() and db.actor:alive() and db.actor.health >= 0.5 and not db.actor:is_talking() and not trio_voice.is_busy(),
            "спокойная живая сцена без попаданий/смерти/диалога/busy", snapshot())
        check(t, next(_GUIs or {}) == nil and wheel() == nil, "нет чужих окон перед вводом", snapshot())
        local reg = key_registry()
        check(t, reg ~= nil, "реестр on_key_press найден, наш обработчик в нём")
        check(t, reg and reg[agdd_voiced_actor.interactive_comments_on_button] == nil, "старый обработчик комментариев снят с on_key_press")
        check(t, reg and agdd_voiced_actor.random_shouts and reg[agdd_voiced_actor.random_shouts] ~= nil, "P (random_shouts) остался")
        local initial = axr_main.config:r_value("mcm", "trio_voice/voice", 0, "auto")
        t.log("MCM initial raw=" .. tostring(initial) .. " effective=" .. tostring(trio_voice_mcm.get_voice()))
        check(t, initial == "auto", "исходное значение MCM: auto", initial)
        check(t, trio_voice_mcm.get_voice() == "auto", "круг читает исходное значение auto")
        check(t, #trio_voice.list_voices() == 19, "каталог загружен, 19 голосов")

        -- 1. Открыть круг, отменить (Esc, «Отмена», повторное O), проверить Z.
        local n0 = #rec.keys
        if physical then
            check(t, O == DIK_keys.DIK_O, "фикстура ввода через окно использует O", O)
            t.log("INPUT O")
            await_input(t, function() return wheel() ~= nil end, "O через окно")
            require_wheel(t, "O через окно")
        else
            press(t, O, true)
        end
        local w = wheel()
        check(t, w ~= nil and _GUIs["UITrioVoiceWheel"] ~= nil, "круг открыт и зарегистрирован")
        check(t, w and #w.options == 4, "три сектора + отмена", w and #w.options)
        for i, cat in ipairs({ "fight", "joke", "story" }) do
            check(t, w and w.options[i].category == cat, "сектор " .. i .. " = " .. cat)
        end
        local labels = {}
        for i = 1, (w and #w.options or 0) do labels[i] = w.options[i].label and w.options[i].label:GetText() or "?" end
        t.log("labels " .. table.concat(labels, " | "))
        shot(t, "01_wheel_open")
        if physical then
            t.log("INPUT ESC")
            await_input(t, function() return wheel() == nil end, "Esc через окно")
        else
            t.main(function() require_wheel(t, "Esc"):OnKeyboard(DIK_keys.DIK_ESCAPE, ui_events.WINDOW_KEY_PRESSED) end)
            t.wait(0.5)
        end
        check(t, wheel() == nil and _GUIs["UITrioVoiceWheel"] == nil, "Esc закрывает круг")
        press(t, O, true); click(t, 4)
        check(t, wheel() == nil, "сектор «Отмена» закрывает круг")
        press(t, O, true)
        if physical then
            t.log("INPUT O_AGAIN")
            await_input(t, function() return not wheel() end, "повторное O через окно")
        else
            t.main(function() require_wheel(t, "повторная клавиша"):OnKeyboard(O, ui_events.WINDOW_KEY_PRESSED) end)
            t.wait(0.5)
        end
        check(t, wheel() == nil, "повторное O закрывает круг")
        check(t, #rec.keys == n0 and not trio_voice.is_busy(), "отмена ничего не проигрывает", #rec.keys - n0)
        check(t, not has(rec.keys, "buttoncomments"), "старые комментарии на O не звучали")

        -- Результат Z записываем отдельно, чтобы не прерывать проверку голоса и сохранения.
        local haru, held
        local function z_check(fn)
            local ok, err = pcall(fn)
            if not ok then t.log("Z FAIL: " .. tostring(err)) end
        end
        local function z_shown()
            return haru and haru.GUI and haru.GUI:IsShown() and _GUIs and _GUIs.UIHaruQAW
        end
        z_check(function()
            haru = haru_quick_action_wheel_mcm
            if not (haru and haru.MCM_SETTINGS and haru.MCM_SETTINGS.keybind == Z) then
                return t.log("Z SKIP: в этом профиле у Haru другая привязка")
            end
            held = true
            if physical then t.log("INPUT Z")
            else t.main(function() SendScriptCallback("on_key_press", Z) end) end
            local limit = time_global() + 5000
            while not z_shown() and time_global() < limit do
                if not physical then
                    t.main(function()
                        SendScriptCallback("on_key_hold", Z)
                        -- При callback нет реального удержания, окно нужно сохранить для снимка.
                        if haru.GUI and haru.GUI:IsShown() then haru.GUI.stay_open = true end
                    end)
                end
                t.wait(0.05)
            end
            if not z_shown() or wheel() then return t.log("Z FAIL: Haru не открылся отдельно") end
            t.log("Z PASS: открыт Haru без круга реплик")
            shot(t, "02_haru_z_wheel")
        end)
        if held then
            z_check(function()
                if physical then t.log("INPUT Z_UP")
                else t.main(function() SendScriptCallback("on_key_release", Z) end) end
                t.wait(0.5)
            end)
            -- Даже после ошибки снимка или отпускания вернуть управление персонажу.
            z_check(function()
                if haru.GUI and haru.GUI:IsShown() then
                    if physical then t.log("Z FAIL: Haru остался открыт после отпускания") end
                    t.main(function() haru.GUI:Close() end)
                end
            end)
            z_check(function() if wheel() then t.main(trio_voice_wheel.close_wheel) end end)
        end

        -- 2. Три категории, блокировка во время фразы, разрешение после конца.
        local auto = trio_voice.resolve_voice("auto")
        t.log("actor community " .. tostring(get_actor_true_community()) .. " -> auto " .. tostring(auto))
        speak(t, rec, 1, "\\fight\\", auto, "Бой/авто")
        wait_free(t, 60, "конец боевой фразы", rec)
        check(t, true, "Бой: блокировка снята после конца")

        speak(t, rec, 2, "\\jokes\\", auto, "Анекдот/авто")
        local n1 = #rec.keys
        press(t, O)
        check(t, wheel() == nil and #rec.keys == n1, "O во время анекдота: круг не открыт, 0 запусков")
        shot(t, "03_busy_hint")
        wait_free(t, 120, "конец анекдота", rec)
        check(t, #rec.keys == n1, "анекдот: 0 повторных запусков")

        local first = speak(t, rec, 3, "\\story\\", nil, "История")
        local sid = first and first:match("story(%d+)_part_")
        local parts_s = sid and ini_file("plugins\\trio_voice.ltx"):r_string("story_" .. sid, "parts") or ""
        check(t, sid and parts_s ~= "", "история найдена в каталоге", first)
        local expected = {}
        for key in parts_s:gmatch("[^,]+") do expected[#expected + 1] = key:match("^%s*(.-)%s*$"):lower() end
        local n2, tries = #rec.keys - 1, 0
        local story_deadline = time_global() + 125000
        -- Проверяем busy и dispatch в одном main-вызове: конец истории не может
        -- вклиниться между условием цикла и нажатием после семисекундного ожидания.
        while true do
            local attempted, unchanged = t.main(function()
                if not trio_voice.is_busy() then return false end
                local n = #rec.keys
                SendScriptCallback("on_key_press", O)
                return true, wheel() == nil and #rec.keys == n
            end)
            if not attempted then break end
            tries = tries + 1
            check(t, unchanged, "клавиша во время истории #" .. tries .. ": нет круга и нового запуска")
            if time_global() > story_deadline then t.fail("история не закончилась за 125 секунд") end
            t.wait(7)
        end
        check(t, tries > 0, "история достаточно длинная для повторного ввода")
        local story, ordered = rec.since(n2), true
        for i, key in ipairs(story) do if key ~= expected[i] then ordered = false end end
        check(t, #story == #expected and ordered, "история " .. sid .. ": все части по порядку, без чужих запусков", table.concat(story, ";"))
        rec.finished(n2)
        if physical then
            t.log("INPUT O_AFTER")
            await_input(t, function() return wheel() ~= nil end, "O через окно после истории")
            require_wheel(t, "после конца истории")
        else
            press(t, O, true)
        end
        check(t, wheel() ~= nil, "после конца истории O снова открывает круг")
        click(t, 4)

        -- 3. Голос из MCM: два ручных голоса, затем выбор сохраняется через загрузку.
        t.main(function() ui_mcm.set("trio_voice/voice", "stalker_1") end)
        speak(t, rec, 1, "\\fight\\", "stalker_1", "Бой/stalker_1")
        wait_free(t, 60, "конец фразы stalker_1", rec)
        -- Применяем выбор со страницы MCM тем же путём, что и Callback_List.
        local applied = t.main(function()
            local d = ui_mcm.UI_MCM()
            d.owner = { ShowDialog = function() end, Show = function() end, SetMsg = function() end }
            for _, group in ipairs(ui_mcm.options) do
                if group.id == "trio_pose" then
                    d:ShowDialog(true)
                    d:Reset_opt(group, group.id)
                    for _, opt in ipairs(group.gr) do
                        if opt.id == "voice" then
                            for _, row in ipairs(d:GetContent(group.id, opt.id, opt)) do
                                if row[1] == "bandit_1" then
                                    d:CacheValue(group.id, opt.id, row[1], opt)
                                    d:On_Accept()
                                    return true
                                end
                            end
                        end
                    end
                    d:HideDialog()
                end
            end
            return false
        end)
        check(t, applied, "bandit_1 применён на странице MCM")
        check(t, trio_voice_mcm.get_voice() == "bandit_1", "MCM: выбран bandit_1")
        speak(t, rec, 1, "\\fight\\", "bandit_1", "Бой/bandit_1")
        wait_free(t, 60, "конец фразы bandit_1", rec)
        check(t, peaceful() and db.actor:alive() and db.actor.health >= 0.5, "сцена оставалась безопасной до сохранения", db.actor.health)
        t.cmd("save trio06_saved")
        t.wait(5)
        t.log("saved trio06_saved")
    end,
}
