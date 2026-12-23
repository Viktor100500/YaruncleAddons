-- Сквозная проверка круга реплик: настоящие trio_voice_wheel + trio_voice_mcm + trio_voice
-- на двух «машинах» (говорящий и слушатель) с заглушками только движка и xrRazom.
-- Запуск из корня копии: luajit tests/voice_flow.lua
local base = (arg and arg[0] or "tests/voice_flow.lua"):gsub("tests[/\\][^/\\]*$", "")
if base == "" then base = "./" end

local fails, total = 0, 0
local function check(name, cond, extra)
    total = total + 1
    if not cond then fails = fails + 1 end
    print(("%s %s%s"):format(cond and "PASS" or "FAIL", name, (not cond and extra) and (" :: " .. tostring(extra)) or ""))
end

-- Каталог ltx: тот же разбор, что в tests/voice.lua.
local sections = {}
do
    local cur
    for line in io.lines(base .. "gamedata/configs/plugins/trio_voice.ltx") do
        line = line:gsub(";.*$", ""):match("^%s*(.-)%s*$")
        local sec = line:match("^%[(.-)%]$")
        if sec then cur = { names = {}, vals = {} }; sections[sec] = cur
        elseif cur and line ~= "" then
            local k, v = line:match("^([^=]-)%s*=%s*(.*)$")
            if k then cur.names[#cur.names + 1] = k; cur.vals[#cur.vals + 1] = v end
        end
    end
end

local clock = 1000
local wire = {}      -- события в сети: {name, args, from}

local function machine(netid, is_host)
    local G = setmetatable({}, { __index = _G })
    G._G = G
    local m = { G = G, starts = {}, hints = {}, mcm = {} }
    G.printf = function() end
    G.time_global = function() return clock end
    G.DIK_keys = { DIK_C = 46, DIK_O = 24, DIK_P = 25, DIK_Z = 44, DIK_ESCAPE = 1, MOUSE_1 = 100, MOUSE_2 = 101 }
    G.ui_events = { WINDOW_KEY_PRESSED = 1, WINDOW_KEY_RELEASED = 2 }
    G.device = function() return { width = 1280, height = 800 } end
    G.GetARGB = function() return 0 end
    G.vector2 = function() local v = { x = 0, y = 0 }; function v:set(x, y) self.x, self.y = x, y; return self end; return v end
    G.game = { translate_string = function(id) return id end }
    G.script_name = function() return "trio_voice_wheel" end

    local cbs = {}
    G.RegisterScriptCallback = function(n, f) cbs[n] = cbs[n] or {}; cbs[n][f] = true end
    G.UnregisterScriptCallback = function(n, f) if cbs[n] then cbs[n][f] = nil end end
    function m.fire(n, ...)
        local list = {}
        for f in pairs(cbs[n] or {}) do list[#list + 1] = f end
        for _, f in ipairs(list) do f(...) end
    end
    G._GUIs = {}
    G.Register_UI = function(name) G._GUIs[name] = true; m.fire("GUI_on_show", name) end
    G.Unregister_UI = function(name) G._GUIs[name] = nil end

    local actor = { alive_v = true }
    function actor:alive() return self.alive_v end
    function actor:is_talking() return false end
    function actor:character_community() return "actor_bandit" end
    G.db = { actor = actor }
    m.actor = actor
    G.get_actor_true_community = function() return m.community or "bandit" end
    G.actor_menu = { set_msg = function(_, t) m.hints[#m.hints + 1] = t end }
    G.ui_mcm = { get = function(p) return m.mcm[p] end }
    G.axr_main = { config = { r_value = function(_, section, path, val)
        assert(section == "mcm" and val == 0)
        return m.mcm[path]
    end } }
    G.varefined_mcm = { get_config = function(k) return k == "comments_shouts_key" and 24 or nil end }

    G.ini_file = function(path)
        assert(path == "plugins\\trio_voice.ltx", path)
        local o = {}
        function o:section_exist(s) return sections[s] ~= nil end
        function o:line_count(s) return #sections[s].names end
        function o:r_line(s, i) return true, sections[s].names[i + 1], sections[s].vals[i + 1] end
        return o
    end
    G.getFS = function() return { exist = function() return {} end } end
    G.sound_object = setmetatable({ s2d = 1, s3d = 2 }, { __call = function(_, key)
        local s = { key = key, on = false }
        function s:play() self.on = true; self.kind = "2d"; m.starts[#m.starts + 1] = self end
        function s:play_at_pos(obj) self.on = true; self.kind = "3d"; self.obj = obj; m.starts[#m.starts + 1] = self end
        function s:set_position() end
        function s:stop() self.on = false end
        function s:playing() return self.on end
        function s:length() return 4000 end
        return s
    end })

    -- Аватары пиров: у каждой машины свой мир.
    m.avatars = {}
    G.level = { object_by_id = function(id) return m.avatars[id] end }
    function m.add_avatar(peer_netid, id)
        m.avatars[id] = { netid = peer_netid, alive = function() return true end,
            id = function() return id end, position = function() return {} end }
        m.avatar_of = m.avatar_of or {}
        m.avatar_of[peer_netid] = id
    end
    G.XrrSessionActive = true
    G.XrrPlayers = function()
        return {
            GetPeerCount = function() return 1 end,
            IsPeerHostAt = function() return not is_host end,
            GetPeerNetidAt = function() return is_host and "200" or "100" end,
            PeerAvatarId = function(_, nid) return (m.avatar_of or {})[nid] or -1 end,
        }
    end
    local handlers = {}
    G.xrr_script_event = {
        register = function(name, h) handlers[name] = h end,
        send = function(name, target, args) wire[#wire + 1] = { name = name, args = args, from = netid, is_host = is_host }; return true end,
    }
    function m.deliver(ev)
        local h = handlers[ev.name]
        if h then h(ev.args, ev.is_host and "host" or ev.from) end
    end

    -- Haru (минимум) и Voiced Actor со старым обработчиком.
    local States = { ENABLED = 1, DISABLED = 2, HIGHLIGHTED = 3, TOUCHED = 4 }
    local stack = {}
    local function newclass(b)
        local C = { __base = b }; C.__index = C
        return setmetatable(C, { __index = b, __call = function(cls, ...)
            local o = setmetatable({}, cls)
            stack[#stack + 1] = { o = o, cls = cls }
            if cls.__init then cls.__init(o, ...) end
            stack[#stack] = nil
            return o
        end })
    end
    G.class = function(name) local env = getfenv(2); return function(b) local C = newclass(b); env[name] = C; return C end end
    G.super = function(...)
        local top = stack[#stack]; local b = top.cls.__base
        if b and b.__init then stack[#stack + 1] = { o = top.o, cls = b }; b.__init(top.o, ...); stack[#stack] = nil end
    end
    local function el()
        local e = { w = 50, h = 50, pos = { x = 0, y = 0 } }
        function e:GetWidth() return self.w end
        function e:GetHeight() return self.h end
        function e:GetWndPos() return self.pos end
        function e:SetWndSize(v) self.w, self.h = v.x, v.y end
        function e:SetWndPos(v) self.pos = v end
        function e:Show() end
        function e:SetText(t) self.text = t end
        function e:SetTextColor() end
        return e
    end
    local xml = { InitStatic = function() return el() end, InitTextWnd = function() return el() end }
    local WO = newclass(nil)
    function WO:__init(x, p) self.xml, self.parent, self.state = x, p, States.ENABLED end
    function WO:Draw() self.container = el() end
    function WO:CenterElement() end
    function WO:OnClick() end
    function WO:Click() if self.state == States.DISABLED then return false end; self:OnClick(); return true end
    local Menu = newclass(nil)
    function Menu:__init() self.xml = xml; self.options = {} end
    function Menu:AddOption(o) self.options[#self.options + 1] = o end
    function Menu:DrawOptions() for _, o in ipairs(self.options) do o:Draw() end end
    function Menu:ShowDialog() self.shown = true end
    function Menu:HideDialog() self.shown = false end
    function Menu:OnButtonClick(i) self.options[i]:Click() end
    function Menu:OnKeyboard(dik, a)
        if self:OnKeyboardCallback(dik, a) then return true end
        if a == 1 and dik == 1 then self:Close() end
        return true
    end
    G.haru_arm = { WheelOption = WO, UIAdvancedRadialMenu = Menu, States = States }
    m.old_calls = 0
    local function old_handler(key) if key == 24 then m.old_calls = m.old_calls + 1 end end
    G.agdd_voiced_actor = { interactive_comments_on_button = old_handler }

    local function load(name)
        local f = assert(loadfile(base .. "gamedata/scripts/" .. name .. ".script"))
        local env = setmetatable({}, { __index = G })
        setfenv(f, env); f()
        G[name] = env
        return env
    end
    load("trio_voice_manifest"); m.V = load("trio_voice"); m.M = load("trio_voice_mcm"); m.W = load("trio_voice_wheel")
    G.RegisterScriptCallback("on_key_press", old_handler)   -- Voiced Actor
    m.V.on_game_start(); m.W.on_game_start()
    m.fire("actor_on_first_update")
    function m.press(key) clock = clock + 300; m.fire("on_key_press", key) end
    function m.tick() m.fire("actor_on_update") end
    return m
end

local host = machine("100", true)
local client = machine("200", false)
host.add_avatar("200", 5001)     -- аватар клиента в мире хоста
client.add_avatar("100", 7001)   -- аватар хоста в мире клиента
local function flush()
    local evs = wire; wire = {}
    for _, ev in ipairs(evs) do
        -- хост ретранслирует остальным, кроме отправителя; отправитель своё не получает
        if ev.from == "100" then client.deliver(ev) else host.deliver(ev) end
    end
    return #evs
end

-- The gameplay input path can run before or after the dialog.
for _,seated in ipairs({false,true}) do
    local sim = machine("400", true)
    sim.actor.seated = seated
    sim.mcm["trio_voice/voice"] = "stalker_2"
    sim.press(46)
    local w,ammo=sim.W.GUI,10
    w.hovered_idx=1
    local function mouse(kind)
        local flags={ret_value=true}
        sim.fire("on_before_key_"..kind,100,0,false,flags)
        if flags.ret_value then ammo=ammo-1 end
    end
    if seated then mouse("press") end
    check("wheel consumes LMB",w:OnKeyboard(100,1))
    if not seated then mouse("press") end
    mouse("hold");mouse("release")
    check("one line, no rounds spent through release",ammo==10 and #sim.starts==1 and not sim.W.GUI)
    mouse("press")
    check("independent shot works",ammo==9)
    wire={}
end

-- 1. Открыть и отменить круг, затем Z.
host.press(46)
check("C открывает круг: 11 категорий", host.W.GUI and #host.W.GUI.options == 11)
check("старые комментарии не сработали", host.old_calls == 0)
host.W.GUI:OnKeyboard(1, 1)
check("Esc закрыл круг без звука и сети", host.W.GUI == nil and #host.starts == 0 and #wire == 0)
host.press(44)
check("Z не открывает наш круг", host.W.GUI == nil and #host.starts == 0)

-- 2. MCM: ручной голос, «Бой» → один ключ у говорящего и слушателя.
host.mcm["trio_voice/voice"] = "stalker_2"
host.press(46); host.W.GUI:OnButtonClick(1)
local k = host.starts[1] and host.starts[1].key
check("говорящий: один старт голосом stalker_2", #host.starts == 1 and k and k:find("human\\stalker_2\\fight\\", 1, true), k)
check("одна отправка в сеть", #wire == 1)
flush()
check("слушатель: один 3D-старт того же ключа у аватара", #client.starts == 1 and client.starts[1].key == k
    and client.starts[1].kind == "3d" and client.starts[1].obj and client.starts[1].obj.netid == "100")
check("нет эха: слушатель ничего не отправил", #wire == 0 and #host.starts == 1)

-- 3. Длинная история: C во время неё ничего не запускает, после конца — можно.
host.starts[1].on = false; clock = clock + 5000; host.tick()
host.press(46); host.W.GUI:OnButtonClick(11)
local story_first = #host.starts
check("история стартовала", story_first == 2 and host.V.is_busy())
flush()
host.press(46)
check("C во время истории: круг не открыт, 0 новых стартов", host.W.GUI == nil and #host.starts == story_first)
local guard = 0
while host.V.is_busy() and guard < 1000 do
    host.starts[#host.starts].on = false; clock = clock + 5000; host.tick(); guard = guard + 1
end
local parts = #host.starts - 1
check("история доиграла цепочку целиком и освободила блокировку", not host.V.is_busy() and parts >= 1, parts)
check("в сеть ушло одно событие на всю историю", flush() == 0)
host.press(46)
check("после конца C снова открывает круг", host.W.GUI ~= nil)
host.W.GUI:OnKeyboard(1, 1)

-- 4. Выбор голоса: неизвестный id → авто по группировке (бандит).
host.mcm["trio_voice/voice"] = "ghost_9"
host.press(46); host.W.GUI:OnButtonClick(10)
local jk = host.starts[#host.starts].key
check("неизвестный id → авто по группировке bandit", jk:find("human\\bandit_", 1, true) and jk:find("\\jokes\\", 1, true), jk)

-- 5. Смерть во время фразы снимает блокировку и закрывает круг.
host.actor.alive_v = false; host.fire("actor_on_before_death")
check("смерть: блокировка снята", not host.V.is_busy())

print(("ИТОГО PASS: %d из %d"):format(total - fails, total))
os.exit(fails == 0 and 0 or 1)
