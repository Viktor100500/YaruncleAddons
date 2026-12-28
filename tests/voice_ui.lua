trio_head={available=function() return false end}
-- Лёгкая проверка интерфейса круга реплик на заглушках. Запуск из корня копии: luajit tests/voice_ui.lua
local base = (arg and arg[0] or "tests/voice_ui.lua"):gsub("tests/voice_ui%.lua$", "")
if base == "" then base = "./" end

local fails, total = 0, 0
local function check(name, cond)
    total = total + 1
    if cond then print("PASS " .. name) else fails = fails + 1; print("FAIL " .. name) end
end

-- ---------------------------------------------------------------- заглушки движка
local G = setmetatable({}, { __index = _G })
G._G = G
local now = 1000
G.time_global = function() return now end
G.DIK_keys = { DIK_C = 46, DIK_END = 207, DIK_O = 24, DIK_P = 25, DIK_I = 23, DIK_Z = 44, DIK_ESCAPE = 1, MOUSE_1 = 100, MOUSE_2 = 101 }
G.ui_events = { WINDOW_KEY_PRESSED = 1 }
G.device = function() return { width = 1024, height = 768, frame = math.floor(now / 16) } end
G.GetARGB = function() return 0 end
G.vector2 = function() local v = { x = 0, y = 0 }; function v:set(x, y) self.x, self.y = x, y; return self end; return v end
G.game = { translate_string = function(id) return id == "special" and "Aslan" or id end }
G.script_name = function() return "trio_voice_wheel" end

local callbacks = {}
G.RegisterScriptCallback = function(n, f) callbacks[n] = callbacks[n] or {}; callbacks[n][f] = true end
G.UnregisterScriptCallback = function(n, f) if callbacks[n] then callbacks[n][f] = nil end end
local function fire(n, ...)
    local list = {}
    for f in pairs(callbacks[n] or {}) do list[#list + 1] = f end
    for _, f in ipairs(list) do f(...) end
end
G.SendScriptCallback = fire
local end_session
G.xrr_register_cleanup = function(fn) end_session = fn end

G._GUIs = {}
G.Register_UI = function(name) G._GUIs[name] = true; fire("GUI_on_show", name) end
G.Unregister_UI = function(name) G._GUIs[name] = nil; fire("GUI_on_hide", name) end

local actor = { alive_v = true, talking = false }
function actor:alive() return self.alive_v end
function actor:is_talking() return self.talking end
G.db = { actor = actor }
local hints = {}
G.actor_menu = { set_msg = function(_, text) hints[#hints + 1] = text end }

local mcm_vals = {}
local mcm_saves = 0
G.axr_main = { config = {
    r_value = function(_, section, path, val)
        assert(section == "mcm" and val == 0)
        assert(path == "trio_voice/voice", "voice must read its original storage key")
        return mcm_vals[path]
    end,
} }
G.ui_mcm = {
    get = function(path)
        assert(path ~= "trio_voice/voice", "hidden voice path is no longer indexed by MCM")
        return mcm_vals[path]
    end,
    set = function(path, value) mcm_vals[path] = value; mcm_saves = mcm_saves + 1 end,
}

-- luabind-подобные классы
local stack = {}
local function newclass(name, base)
    local C = { __base = base }
    C.__index = C
    setmetatable(C, { __index = base, __call = function(cls, ...)
        local o = setmetatable({}, cls)
        stack[#stack + 1] = { o = o, cls = cls }
        if cls.__init then cls.__init(o, ...) end
        stack[#stack] = nil
        return o
    end })
    return C
end
G.class = function(name)
    local env = getfenv(2)
    return function(base) local C = newclass(name, base); env[name] = C; return C end
end
G.super = function(...)
    local top = stack[#stack]
    local b = top.cls.__base
    if b and b.__init then
        stack[#stack + 1] = { o = top.o, cls = b }
        b.__init(top.o, ...)
        stack[#stack] = nil
    end
end

-- XML и окна
local function element()
    local e = { w = 50, h = 50, pos = { x = 0, y = 0 }, shown = true, text = "" }
    function e:GetWidth() return self.w end
    function e:GetHeight() return self.h end
    function e:GetWndPos() return self.pos end
    function e:SetWndSize(v) self.w, self.h = v.x, v.y end
    function e:SetWndPos(v) self.pos = { x = v.x, y = v.y } end
    function e:Show(b) self.shown = b end
    function e:SetText(t) self.text = t end
    function e:SetTextColor() end
    return e
end
local xmlobj = {
    ReadAttribute = function() return "0" end,
    InitStatic = function() return element() end,
    InitTextWnd = function() return element() end,
}

-- Haru: haru_arm + штатный обработчик Z
local States = { ENABLED = 1, DISABLED = 2, HIGHLIGHTED = 3, TOUCHED = 4 }
local WheelOption = newclass("WheelOption")
function WheelOption:__init(xml, parent) self.xml, self.parent, self.state, self.idx = xml, parent, States.ENABLED, 0; self.x, self.y = 0, -168; self.angle = 0 end
function WheelOption:Draw(x, y) self.container = self.xml:InitStatic("container", self.parent); self.w, self.h = 50, 50 end
function WheelOption:Update() end
function WheelOption:OnState() end
function WheelOption:OnClick() end
function WheelOption:Destroy() end
function WheelOption:Click() if self.state == States.DISABLED then return false end; self:OnClick(); return true end
function WheelOption:CenterElement() end
function WheelOption:SetState(s) if s ~= self.state then local p = self.state; self.state = s; self:OnState(p, s) end end
function WheelOption:IsState(s) return self.state == s end

local Menu = newclass("UIAdvancedRadialMenu")
function Menu:__init(xml) self.xml = xmlobj; self.options = {}; self.hovered_idx = 0; self.shown = false end
function Menu:AddOption(o) if not o then return false end; self.options[#self.options + 1] = o; o.idx = #self.options; return true end
function Menu:DrawOptions() for i, o in ipairs(self.options) do o:Draw(0, 0) end end
function Menu:ShowDialog() self.shown = true end
function Menu:HideDialog() self.shown = false end
function Menu:IsShown() return self.shown end
function Menu:OnButtonClick(i) if self.options[i] then self.options[i]:Click() end end
function Menu:Update() self:UpdateCallback() end
function Menu:UpdateCallback() end
function Menu:OnKeyboardCallback() return false end
function Menu:OnKeyboard(dik, action)
    if self:OnKeyboardCallback(dik, action) then return true end
    if action == 1 then
        if dik == G.DIK_keys.DIK_ESCAPE then self:Close() elseif dik == G.DIK_keys.MOUSE_1 then self:OnButtonClick(self.hovered_idx) end
    end
    return true
end
function Menu:Close() self:HideDialog(); G.Unregister_UI("UIAdvancedRadialMenu") end
G.haru_arm = { WheelOption = WheelOption, UIAdvancedRadialMenu = Menu, States = States }

local haru_z_opens = 0
local function haru_on_key_press(key) if key == G.DIK_keys.DIK_Z then haru_z_opens = haru_z_opens + 1 end end

-- Voiced Actor: старый обработчик и P
local old_calls, p_calls = 0, 0
local function interactive_comments_on_button(key) if key == 24 then old_calls = old_calls + 1 end end
local function random_shouts(key) if key == 25 then p_calls = p_calls + 1 end end
G.agdd_voiced_actor = { interactive_comments_on_button = interactive_comments_on_button, random_shouts = random_shouts }

-- trio_voice (второй исполнитель): интерфейс по согласованию
local plays = {}
local tv = {
    CATEGORIES = { "fight", "post_combat", "hello", "conversation", "music_positive", "music_negative", "joke_positive", "joke_negative", "thanks", "joke", "story" },
    busy = false,
    cats = { fight = true, post_combat = true, hello = true, conversation = true, music_positive = true, music_negative = true, joke_positive = true, joke_negative = true, thanks = true, joke = false, story = true },
}
function tv.list_voices()
    return { { id = "stalker_1", community = "stalker", index = 1, categories = tv.cats },
             { id = "dolg_2", community = "dolg", index = 2, categories = tv.cats } }
end
function tv.has_category(id, c) return tv.cats[c] end
function tv.is_busy() return tv.busy end
function tv.play(c, id) plays[#plays + 1] = { c, id }; return true end
G.trio_voice = tv

-- ---------------------------------------------------------------- загрузка скриптов
local function load_script(name)
    local f = assert(loadfile(base .. "gamedata/scripts/" .. name .. ".script"))
    local env = setmetatable({}, { __index = G })
    setfenv(f, env)
    f()
    G[name] = env
    return env
end
local ok_syntax = pcall(function()
    for _, n in ipairs({ "trio_voice_wheel", "trio_voice_mcm" }) do assert(loadfile(base .. "gamedata/scripts/" .. n .. ".script")) end
end)
check("syntax: оба .script компилируются", ok_syntax)

local W = load_script("trio_voice_wheel")
local M = load_script("trio_voice_mcm")
local P = load_script("trio_pose_mcm")

-- Худший порядок: наш on_game_start раньше Voiced Actor, затем штатные регистрации
local squads,other=0,0
G.key_bindings={kCUSTOM18=18}
G.dik_to_bind=function(k) return k==102 and 18 or 1 end
G.axr_companions={start_CW=function() squads=squads+1 end,
    on_key_release=function(k) if k==102 then squads=squads+1 else other=other+1 end end}
G.RegisterScriptCallback("on_key_release",G.axr_companions.on_key_release)
W.on_game_start()
G.RegisterScriptCallback("on_key_press", interactive_comments_on_button)
G.RegisterScriptCallback("on_key_press", random_shouts)
G.RegisterScriptCallback("on_key_press", haru_on_key_press)
fire("actor_on_first_update")
fire("actor_on_first_update") -- повтор безопасен

local function press(key) now = now + 1000; fire("on_key_press", key) end
local function reset() plays = {}; hints = {}; old_calls = 0; p_calls = 0; haru_z_opens = 0; W.close_wheel(); actor.alive_v = true; actor.talking = false; tv.busy = false; mcm_vals = {}; G._GUIs = {} end

-- ---------------------------------------------------------------- проверки
local sec = W.build_sectors("auto")
check("одиннадцать утверждённых категорий в одном кольце", #sec == 11 and sec[1].category == "fight" and sec[5].category == "music_positive" and sec[8].category == "joke_negative" and sec[9].category == "thanks" and sec[10].category == "joke" and sec[11].category == "story")
check("сектор без записей помечен неактивным", sec[10].enabled == false and sec[1].enabled == true)

reset()
press(46)
check("C: одно открытие круга", W.GUI ~= nil and W.GUI:IsShown())
check("C: одно кольцо из одиннадцати реплик", W.GUI and #W.GUI.options == 11 and W.GUI.options[11].category == "story")
check("C: старый обработчик не вызван (нет двойного срабатывания)", old_calls == 0)
check("C: play не вызван при открытии", #plays == 0)
check("C: круг зарегистрирован как UI", G._GUIs["UITrioVoiceWheel"] == true)
press(46)
check("C при открытом круге не открывает второй", W.GUI ~= nil and old_calls == 0)

-- отмена
W.GUI:OnKeyboard(G.DIK_keys.DIK_ESCAPE, 1)
check("отмена закрывает круг без play", W.GUI == nil and #plays == 0 and not G._GUIs["UITrioVoiceWheel"])
press(46); W.GUI:OnKeyboard(G.DIK_keys.DIK_ESCAPE, 1)
check("Esc закрывает без play", W.GUI == nil and #plays == 0)
press(46); W.GUI:OnKeyboard(G.DIK_keys.MOUSE_2, 1)
check("правая кнопка мыши отменяет без play", W.GUI == nil and #plays == 0)
press(46); W.GUI:OnKeyboard(G.DIK_keys.DIK_C, 1)
check("тот же C доходит до нового окна в кадре открытия и не закрывает его", W.GUI and W.GUI:IsShown() and #plays == 0)
now = now + 32
if W.GUI then W.GUI:OnKeyboard(G.DIK_keys.DIK_C, 1) end
check("повторное нажатие клавиши отменяет без play", W.GUI == nil and #plays == 0)

-- выбор
press(46); W.GUI.hovered_idx = 1; W.GUI:OnKeyboard(G.DIK_keys.MOUSE_1, 1)
check("клик по Бою: play('fight','auto') один раз, круг закрыт", #plays == 1 and plays[1][1] == "fight" and plays[1][2] == "auto" and W.GUI == nil)
press(46); W.GUI:OnButtonClick(10)
check("пустой сектор Анекдот не проигрывает", #plays == 1 and W.GUI ~= nil)
W.GUI:OnButtonClick(11)
check("История: play('story','auto')", #plays == 2 and plays[2][1] == "story" and W.GUI == nil)

-- занятость
reset(); tv.busy = true
press(46)
check("is_busy: круг не открыт, play не вызван, есть подсказка", W.GUI == nil and #plays == 0 and #hints == 1)
tv.busy = false; press(46)
check("после окончания реплики круг снова открывается", W.GUI ~= nil)

-- чужие клавиши
reset()
press(44); press(25)
check("Z (Haru) не перехвачена", W.GUI == nil and haru_z_opens == 1)
check("P (random shouts) не перехвачена, обработчик цел", p_calls == 1 and W.GUI == nil)

reset()
for _,kind in ipairs({"press","hold","release"}) do
    local f={ret_value=true}
    fire("on_before_key_"..kind,24,0,false,f)
    check("O blocks detector "..kind,not f.ret_value)
end
fire("on_key_release",24)
fire("on_key_release",102)
fire("on_key_release",99)
check("O alone opens squad once, stock shortcuts retained",squads==1 and other==1 and not W.GUI)
G._GUIs.Piano=true
local pass={ret_value=true}
fire("on_before_key_press",24,0,false,pass)
fire("on_before_key_release",24,0,false,pass)
check("O passes to piano",pass.ret_value and squads==1)
-- GAMMA: kCUSTOM18 = C. Колесо Useful Idiots и выкрики Voiced Actor не должны видеть C.
reset()
local idiots,shouts,wheel,stock=0,0,0,squads+other
G.dik_to_bind=function(k) return (k==46 or k==102) and 18 or 1 end
G.idiots_ui={openUI=function() wheel=wheel+1 end}
G.idiots_keybinds={onKeyRelease=function(k) if G.dik_to_bind(k)==18 then idiots=idiots+1 end end}
G.ui_addon_companion_quick_menu={on_key_press=function(k) if G.dik_to_bind(k)==18 then shouts=shouts+1 end end}
G.RegisterScriptCallback("on_key_release",G.idiots_keybinds.onKeyRelease)
G.RegisterScriptCallback("on_key_press",G.ui_addon_companion_quick_menu.on_key_press)
fire("actor_on_first_update"); fire("actor_on_first_update")
press(46); fire("on_key_release",46)
W.GUI:OnButtonClick(1); fire("on_key_release",46)
check("C на стандартной раскладке GAMMA: ни колеса напарников, ни выкриков",idiots==0 and shouts==0)
press(102); fire("on_key_release",102)
check("другая клавиша kCUSTOM18 работает один раз",idiots==1 and shouts==1)
for _,k in ipairs({"press","release"}) do fire("on_before_key_"..k,24,0,false,{ret_value=true}) end
fire("on_key_release",24)
check("O открывает колесо Useful Idiots, штатный обработчик не вернулся",wheel==1 and squads+other==stock)
G.idiots_ui,G.idiots_keybinds,G.ui_addon_companion_quick_menu=nil,nil,nil
-- Свой C независимо от сохранённого O в VA Refined; его данные не меняются.
reset(); mcm_vals["varefined/varefined_main/comments_shouts_key"] = 24
G.varefined_mcm = { get_config = function() return 24 end }
press(24)
check("старое O VA Refined не открывает круг и не говорит", W.GUI == nil and old_calls == 0)
press(46)
check("C работает при старом O VA Refined без записи настроек", W.GUI ~= nil and mcm_vals["varefined/varefined_main/comments_shouts_key"] == 24)
G.varefined_mcm = nil
for _, ui in ipairs({"UIFurniturePiano", "UIDebugLauncher", "UIDebugWeather"}) do
    reset(); G._GUIs[ui] = true; press(46)
    check("C не перехватывает окно " .. ui, W.GUI == nil and #plays == 0)
end
-- переназначение
reset(); mcm_vals["trio_pose/voice_key"] = 23
press(46)
check("после переназначения на I старая C не открывает круг", W.GUI == nil)
press(23)
check("после переназначения I открывает круг", W.GUI ~= nil and old_calls == 0)
W.GUI:OnKeyboard(23, 1)
check("первое I не закрывает открывшийся круг", W.GUI and W.GUI:IsShown())
now = now + 32
if W.GUI then W.GUI:OnKeyboard(23, 1) end
check("повторное I отменяет выбор", W.GUI == nil and #plays == 0)

-- закрытие по событиям
reset(); press(46); actor.alive_v = false; W.GUI:Update()
check("смерть актёра закрывает круг (тик)", W.GUI == nil)
reset(); press(46); fire("actor_on_before_death")
check("actor_on_before_death закрывает круг", W.GUI == nil)
reset(); press(46); fire("actor_on_net_destroy")
check("смена уровня (net_destroy) закрывает круг", W.GUI == nil)
reset(); press(46); if end_session then end_session() end
check("окончание сессии xrRazom при живом акторе закрывает круг", W.GUI == nil and #plays == 0)
reset(); press(46); G.Register_UI("UIInventory")
check("открытие другого UI закрывает круг", W.GUI == nil)
reset(); G._GUIs["UIInventory"] = true; press(46)
check("при открытом другом UI круг не открывается", W.GUI == nil)
reset(); actor.alive_v = false; press(46)
check("мёртвый актёр: круг не открывается", W.GUI == nil)
reset(); local saved = G.trio_voice; G.trio_voice = nil; press(46)
check("нет модуля trio_voice: без ошибки и без круга", W.GUI == nil)
G.trio_voice = saved

-- MCM
reset()
check("MCM: по умолчанию auto", M.get_voice() == "auto")
mcm_vals["trio_voice/voice"] = "ghost_9"
check("MCM: неизвестный id -> auto", M.get_voice() == "auto")
mcm_vals["trio_voice/voice"] = "dolg_2"
check("MCM: существующий id сохраняется", M.get_voice() == "dolg_2")
local c = M.get_content()
check("MCM: список = Авто + голоса", #c == 3 and c[1][1] == "auto" and c[2][1] == "stalker_1" and c[3][1] == "dolg_2")
check("MCM: подпись группировка + номер", c[3][2] == "trio_voice_comm_dolg 2" or c[3][2]:match("2$") ~= nil)
local saves_before = mcm_saves
local helmet_option
local opt = P.on_mcm_load()
local voice, keybind, voice_key
for _, o in ipairs(opt.gr) do
    if o.id == "voice" then voice = o end
    if o.id == "keybind" then keybind = o end
    if o.id == "voice_key" then voice_key = o end
    if o.id == "voice_helmet" then helmet_option = o end
end
check("PT2-30 check defaults on",helmet_option and helmet_option.type=="check" and helmet_option.def==true)
check("MCM: одна страница YaruncleAddons с внутренним id trio_pose",
    opt.id == "trio_pose" and opt.text == nil and opt.sh == true and M.on_mcm_load == nil)
check("MCM: список голоса с прежними вариантами и def auto",
    voice and voice.def == "auto" and voice.no_str == true and voice.type == "list")
check("MCM: штатная клавиша End, прежний путь trio_pose/keybind",
    keybind and keybind.type == "key_bind" and keybind.def == 207 and not keybind.curr)
check("MCM: отдельная штатная key_bind C для конфликтов и сброса",
    voice_key and voice_key.type == "key_bind" and voice_key.def == 46 and voice_key.val == 2 and not voice_key.curr and not voice_key.functor)
-- Native MCM Apply stores key_bind at the page/row path; reopen reads it.
G.ui_mcm.set("trio_pose/voice_key", 23)
check("MCM: сохранённая I читается после повторной загрузки wheel", load_script("trio_voice_wheel").get_comments_key() == 23)
G.ui_mcm.set("trio_pose/voice_key", voice_key.def)
check("MCM: штатный сброс возвращает C", W.get_comments_key() == 46)
-- Only these two explicit Apply operations wrote settings.
saves_before = saves_before + 2
check("MCM: регистрация не записывает настройки", mcm_saves == saves_before)
local function exec(spec, ...)
    local params = {}
    for i = 2, #spec do params[#params + 1] = spec[i] end
    for i = 1, select("#", ...) do params[#params + 1] = select(i, ...) end
    return spec[1](unpack(params))
end
check("MCM: curr читает прежний нестандартный голос", exec(voice.curr) == "dolg_2")
exec(voice.functor, "stalker_1")
check("MCM: применение пишет старый ключ, сразу виден потребителю",
    mcm_vals["trio_voice/voice"] == "stalker_1" and M.get_voice() == "stalker_1")
-- MCM Reset_opt caches def and On_Accept passes it to functor for rows with curr.
-- A default UI alias can exist; curr must ignore it even after reopening the page.
mcm_vals["trio_pose/voice"] = "dolg_2"
exec(voice.functor, voice.def)
voice = nil
for _, o in ipairs(P.on_mcm_load().gr) do if o.id == "voice" then voice = o end end
check("MCM: сброс и повторная регистрация оставляют auto, alias не восстанавливает старый голос",
    mcm_vals["trio_voice/voice"] == "auto" and exec(voice.curr) == "auto" and M.get_voice() == "auto")
check("MCM: посторонние ключи не создаются",
    mcm_vals["varefined/voice"] == nil and mcm_vals["craft_from_stashes/range"] == nil)
mcm_vals["trio_voice/voice"] = "stalker_1"; press(46); W.GUI:OnButtonClick(1)
check("выбранный голос передаётся в play", plays[#plays] and plays[#plays][2] == "stalker_1")


check("MCM: маска у того же номера, ручная подпись", M.voice_label({community="stalker",index=1,mask=true}):find("trio_voice_label_mask",1,true) ~= nil)
check("MCM: русский оригинал явно отличим", M.voice_label({community="killer",index=1,requires_ru=true}):find("trio_voice_label_original_ru",1,true) ~= nil)
-- Никакого условия по стойке: тот же C при присевшем акторе.
reset(); actor.crouched=true; press(46)
check("C сидя открывает то же кольцо", W.GUI and #W.GUI.options == 11)
W.close_wheel(); actor.crouched=nil


local voice_ctrl = element(); voice_ctrl.w=252; voice_ctrl.h=20; voice_ctrl.pos={x=292,y=8}
M.fit_voice_list(nil,{ctrl=voice_ctrl})
check("MCM: длинные имена помещаются в расширенный список, правый край сохранён",
    math.abs(voice_ctrl.w-390.6)<0.01 and math.abs(voice_ctrl.pos.x+voice_ctrl.w-544)<0.01)
check("MCM: уникальное имя не получает номер0", M.voice_label({community="killer",index=0,label_key="special"}) == "Aslan")

print(string.format("%s: %d из %d", fails == 0 and "ИТОГО PASS" or "ИТОГО FAIL", total - fails, total))
os.exit(fails == 0 and 0 or 1)
