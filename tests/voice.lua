-- Проверка trio_voice на заглушках. Запуск из корня рабочей копии: luajit tests/voice.lua
-- Читает актуальный trio_voice_manifest.script; старый LTX запрещён. Игры и сети не требует.
local root = (arg and arg[0] or "tests/voice.lua"):gsub("tests[/\\][^/\\]*$", "")
if root == "" then root = "./" end

local failures, total = 0, 0
local function check(name, ok, extra)
    total = total + 1
    if not ok then failures = failures + 1 end
    print(("%s %s%s"):format(ok and "PASS" or "FAIL", name, (not ok and extra) and (" :: " .. tostring(extra)) or ""))
end

-- ---------------------------------------------------------------- заглушки
local clock = 1000
local E = setmetatable({}, { __index = _G })
E._G = E
E.printf = function() end
E.time_global = function() return clock end
E.math = math

-- The legacy broad LTX pool is deliberately poisoned: runtime must use only the manifest.
local legacy_reads = 0
E.ini_file = function() legacy_reads=legacy_reads+1; error("legacy combat fallback forbidden") end
E.trio_voice_manifest = {}
local manifest_chunk = assert(loadfile(root .. "gamedata/scripts/trio_voice_manifest.script"))
setfenv(manifest_chunk, E.trio_voice_manifest); manifest_chunk()

local missing = {}              -- key -> true: файла нет
E.getFS = function()
    return { exist = function(_, alias, name)
        assert(alias == "$game_sounds$")
        local key = name:gsub("%.ogg$", "")
        if missing[key] or (missing.__fight and key:find("\\fight\\", 1, true)) or (missing.__ru and key:find("\\trio_voice_ru\\",1,true)) then return nil end
        return {}
    end }
end

local sounds = {}               -- все созданные объекты
local starts = {}               -- запуски: {key, kind=2d|3d, obj}
local lengths = {}              -- key -> мс
E.sound_object = setmetatable({ s2d = 1, s3d = 2 }, { __call = function(_, key)
    local s = { key = key, is_playing = false, gain = 0, min_distance = 2, max_distance = 30 }
    function s:play(obj) self.is_playing = true; self.kind = "2d"; self.obj = obj; starts[#starts + 1] = self end
    function s:play_at_pos(obj, pos) self.is_playing = true; self.kind = "3d"; self.obj = obj; self.pos = pos; starts[#starts + 1] = self end
    function s:set_position(pos) self.pos = pos end
    function s:stop() self.is_playing = false; self.stopped = true end
    function s:playing() return self.is_playing end
    function s:length() return lengths[key] or 5000 end
    if E.attenuation_fault then s.min_distance=nil end
    setmetatable(s,{
        __index=function(o,key)
            if key == "volume" then
                if E.gain_read_fault then error("unsupported gain getter") end
                return rawget(o,"gain")
            end
            if key == "min_distance" and E.attenuation_fault then error("unsupported attenuation API") end
        end,
        __newindex=function(o,key,value)
            if key == "volume" then
                if E.gain_fault and value > 1 then error("unsupported extra gain") end
                rawset(o,"gain",value)
            else rawset(o,key,value) end
        end,
    })
    sounds[#sounds + 1] = s
    return s
end })

E.db = { actor = { id = function() return 0 end, alive = function() return E.db.actor._alive ~= false end, _alive = true,
    character_community = function() return "actor_" .. (E.community or "stalker") end } }
E.get_actor_true_community = function() return E.community or "stalker" end

local avatars = {}              -- id -> объект
local avatar_of = {}            -- netid -> id
E.level = { object_by_id = function(id) return avatars[id] end }
E.XrrPlayers = function()
    return {
        GetPeerCount = function() return 2 end,
        IsPeerHostAt = function(_, i) return i == 1 end,
        GetPeerNetidAt = function(_, i) return i == 1 and "777" or "12345" end,
        PeerAvatarId = function(_, netid) return avatar_of[netid] or -1 end,
    }
end
local spawn_seq = 0
local function add_avatar(netid, id)
    spawn_seq = spawn_seq + 1
    local name = "avatar_" .. id .. "_" .. spawn_seq
    avatar_of[netid] = id
    avatars[id] = { alive = function(o) return o._alive ~= false end, _alive = true,
        name = function() return name end, id = function() return id end, position = function() return { x = id } end }
    return avatars[id]
end

E.XrrSessionActive = true
local sent, stops = {}, {}
local handlers = {}
E.xrr_script_event = {
    register = function(name, fn) handlers[name] = fn end,
    send = function(name, target, args)
        local out = args:match("^2|stop|") and stops or sent
        out[#out + 1] = { name = name, target = target, args = args }
        return true
    end,
}
local callbacks = {}
E.RegisterScriptCallback = function(name, fn) callbacks[name] = fn end
E.xrr_register_cleanup = function(fn) callbacks.session_cleanup = fn end

local chunk = assert(loadfile(root .. "gamedata/scripts/trio_voice.script"))
setfenv(chunk, E)
chunk()
local V = E -- функции скрипта лежат в окружении

local function reset_world()
    V.reset_all()
    for k in pairs(missing) do missing[k] = nil end
    starts, sent, stops = {}, {}, {}
    sounds = {}
    E.XrrSessionActive = true
    E.db.actor._alive = true
    E.community = "stalker"
    V.reload_catalog()
end
local function finish_all()      -- звук закончился сам, время прошло
    for _, s in ipairs(sounds) do s.is_playing = false end
    clock = clock + 10000
    V.tick()
end

-- Gain checks also run in the normal suite. The flag only ends execution here
-- for a narrow follow-up without repeating the existing unrelated checks.
do
    reset_world();V.on_game_start();add_avatar("12345",50)
    local key="characters_voice\\human\\bandit_1\\fight\\attack\\attack_1"
    V.handle_event("1|bandit_1|fight|"..key,"12345")
    check("remote source получает gain1.25 после штатного 3D старта",#starts==1 and starts[1].is_playing and starts[1].kind=="3d" and starts[1].volume==1.25)
    check("gain не дублирует звук/сеть и сохраняет x2 distance",#sounds==1 and #sent==0 and starts[1].min_distance==4 and starts[1].max_distance==60)
    V.play("fight","stalker_1")
    check("локальная реплика сохраняет gain1 и прежнюю дальность",#starts==2 and starts[2].kind=="2d" and starts[2].volume==1 and starts[2].min_distance==2 and starts[2].max_distance==30)
    reset_world();E.gain_fault=true
    V.handle_event("1|bandit_1|fight|"..key,"12345");E.gain_fault=false
    check("отказ extra gain setter оставляет штатный звук с gain1",#starts==1 and #sounds==1 and starts[1].is_playing and not starts[1].stopped and starts[1].volume==1)
    check("отказ gain setter не отменяет x2 attenuation",starts[1].min_distance==4 and starts[1].max_distance==60)
    reset_world();E.gain_read_fault=true
    V.handle_event("1|bandit_1|fight|"..key,"12345");E.gain_read_fault=false
    check("отказ readback не останавливает и не перезапускает звук",#starts==1 and #sounds==1 and starts[1].is_playing and starts[1].volume==1.25)
    reset_world();E.attenuation_fault=true
    V.handle_event("1|bandit_1|fight|"..key,"12345");E.attenuation_fault=false
    check("отказ attenuation не отменяет gain1.25 или штатный 3D звук",#starts==1 and starts[1].is_playing and starts[1].volume==1.25)
    print(("%d целевых проверок gain, провалено %d"):format(total,failures))
    if os.getenv("TRIO_VOICE_GAIN_ONLY") == "1" then os.exit(failures==0 and 0 or 1) end
    reset_world() -- no playing source or state leaks into the existing checks
end

-- Native head-only lifecycle: same short line, helmet/no helmet, seated,
-- sender cancellation, replacement and unavailable native animation.
do
    local key = "characters_voice\\human\\bandit_1\\fight\\attack\\attack_1"
    local function wire(token) return "2|bandit_1|fight|" .. key .. "|" .. token end
    local function speaker(netid, id, helmet, seated)
        local obj = add_avatar(netid, id)
        obj.helmet, obj.pose, obj.cycles = helmet, seated and "sit" or "stand", {}
        function obj:play_cycle(name, mix)
            assert(name == "head_talk_0" or name == "head_idle_0", "body animation forbidden")
            assert(mix == true)
            self.cycles[#self.cycles+1] = name
        end
        return obj
    end
    for _, helmet in ipairs({false, true}) do
        reset_world(); V.on_game_start()
        local obj = speaker("12345", 50, helmet, true)
        V.handle_event(wire("100.1"), "12345")
        check("native talk starts once seated; helmet="..tostring(helmet),
            #starts==1 and starts[1].is_playing and #obj.cycles==1 and obj.cycles[1]=="head_talk_0" and obj.pose=="sit" and #sent==0)
        V.tick(); clock=clock+5000; starts[1].is_playing=false; V.tick()
        check("natural end resets only head; helmet="..tostring(helmet),
            #obj.cycles==2 and obj.cycles[2]=="head_idle_0" and obj.pose=="sit" and not V.is_speaking(50))
    end
    reset_world();V.on_game_start()
    local a=speaker("12345",50,false,false)
    local b=speaker("777",51,true,true)
    V.play("fight","bandit_1")
    local outgoing=sent[1].args
    V.handle_event(outgoing,"12345");V.handle_event(wire("200.2"),"host")
    local peer_sound, other_sound=starts[2],starts[3]
    callbacks.actor_on_before_death()
    local cancellation=stops[1] and stops[1].args
    check("real sender death emits cancellation token",cancellation and outgoing:sub(-#cancellation:sub(8))==cancellation:sub(8) and starts[1].stopped)
    V.handle_event(cancellation,"unknown")
    V.handle_event("2|stop|0.0","12345")
    check("wrong sender/token cannot cancel speech",peer_sound.is_playing and other_sound.is_playing)
    V.handle_event(cancellation,"12345")
    check("sender cancellation stops exact remote head and sound only",peer_sound.stopped and a.cycles[2]=="head_idle_0" and other_sound.is_playing and #b.cycles==1)
    V.handle_event(wire("300.3"),"12345")
    V.handle_event(cancellation,"12345")
    check("late stop cannot cancel next same recording",starts[4].is_playing and #a.cycles==3)
    callbacks.session_cleanup()
    check("cleanup restores head and stops all remote audio",a.cycles[4]=="head_idle_0" and b.cycles[2]=="head_idle_0" and starts[4].stopped and other_sound.stopped)
    reset_world();V.on_game_start();a=speaker("12345",50,false,true)
    V.handle_event(wire("400.4"),"12345")
    avatar_of["12345"]=52;local replacement=speaker("12345",52,true,true)
    V.tick()
    check("avatar mapping replacement stops old head without animating new object",starts[1].stopped and a.cycles[2]=="head_idle_0" and #replacement.cycles==0)
    reset_world();V.on_game_start();a=speaker("12345",50,false,true)
    V.handle_event(wire("500.5"),"12345")
    replacement=speaker("12345",50,true,true);V.tick()
    check("reused object ID is never treated as old speaker",starts[1].stopped and #replacement.cycles==0)
    reset_world();V.on_game_start();a=speaker("12345",50,false,true)
    local real_lookup=E.level.object_by_id
    E.level.object_by_id=function(id)
        local target=real_lookup(id)
        if not target then return nil end
        return setmetatable({}, {__index=target,__eq=function()error("game_object has no __eq")end})
    end
    V.handle_event(wire("550.5"),"12345");V.tick();clock=clock+500;V.tick()
    check("distinct wrappers of same engine spawn keep audio and head alive",starts[1].is_playing and not starts[1].stopped and #a.cycles==1)
    starts[1].is_playing=false;clock=clock+5000;V.tick()
    check("fresh live wrapper restores idle without game_object equality",a.cycles[2]=="head_idle_0" and not V.is_speaking(50))
    E.level.object_by_id=real_lookup
    reset_world();V.on_game_start();a=speaker("12345",50,false,true)
    V.handle_event(wire("560.5"),"12345");a._alive=false;V.tick()
    check("dead avatar is not called for idle",starts[1].stopped and #a.cycles==1)
    reset_world();V.on_game_start();a=speaker("12345",50,true,true)
    a.play_cycle=function()error("unsupported motion")end
    V.handle_event(wire("600.6"),"12345")
    check("failed native motion preserves one 3D source",#starts==1 and #sounds==1 and starts[1].is_playing and a.pose=="sit")
    callbacks.session_cleanup()
    check("failed idle is safe during cleanup",starts[1].stopped and not V.is_speaking(50))
    reset_world();V.on_game_start();a=speaker("12345",50,false,true)
    V.handle_event(wire("700.7"),"12345");V.tick()
    starts[1].is_playing=false;clock=clock+500;V.tick()
    check("early audio stop resets head",a.cycles[2]=="head_idle_0" and not V.is_speaking(50))
    reset_world();V.on_game_start();a=speaker("12345",50,false,true)
    V.handle_event(wire("800.8"),"12345");clock=clock+8000;V.tick()
    check("audio safety timeout resets head",a.cycles[2]=="head_idle_0" and starts[1].stopped)
    reset_world()
    print(("%d head/gain checks, failed %d"):format(total, failures))
    if os.getenv("TRIO_VOICE_HEAD_ONLY")=="1" then os.exit(failures==0 and 0 or 1) end
end

-- ---------------------------------------------------------------- каталог
local saved_actor = E.db.actor
E.db.actor = nil
local voices = V.list_voices()
E.db.actor = saved_actor
check("list_voices без db.actor", #voices >= 2)
local ids, shape_ok, auto_found = {}, true, false
for _, v in ipairs(voices) do
    ids[v.id] = v
    shape_ok = shape_ok and type(v.id) == "string" and type(v.community) == "string" and type(v.index) == "number"
        and type(v.categories) == "table" and v.categories.fight ~= nil and v.categories.joke ~= nil and v.categories.story ~= nil
    if v.id == "auto" then auto_found = true end
end
check("list_voices: форма записей, без auto", shape_ok and not auto_found)
local full = 0
for _, v in ipairs(voices) do
    if v.categories.fight and v.categories.joke and v.categories.story then full = full + 1 end
end
check("минимум два голоса со всеми тремя категориями", full >= 2, full)
check("CATEGORIES:11 approved entries", table.concat(V.CATEGORIES,",")=="fight,post_combat,hello,conversation,music_positive,music_negative,joke_positive,joke_negative,thanks,joke,story")

check("resolve_voice: известный id", V.resolve_voice("bandit_2") == "bandit_2")
check("resolve_voice: explicit unknown never substitutes another voice", V.resolve_voice("nope") == nil)
check("resolve_voice: nil -> авто", V.resolve_voice(nil) == "stalker_1")
E.community = "bandit"; check("авто: bandit", ids[V.resolve_voice("auto")].community == "bandit")
E.community = "army"; check("авто: army -> military", ids[V.resolve_voice("auto")].community == "military")
E.community = "dolg"; check("авто: dolg", ids[V.resolve_voice("auto")].community == "dolg")
E.community = "strange"; check("авто: неизвестное сообщество -> запасной", V.resolve_voice("auto") == "stalker_1")
E.community = "stalker"
check("has_category", V.has_category("auto", "joke") and V.has_category("killer_7", "story") and not V.has_category("auto", "bogus"))

-- ---------------------------------------------------------------- play
reset_world()
local ok, why = V.play("joke", "stalker_2")
check("play(joke): true", ok == true, why)
check("свой уровень и дальность прежние", starts[1].volume == 1 and starts[1].min_distance == 2 and starts[1].max_distance == 30)
check("play: ровно один старт", #starts == 1 and starts[1].kind == "2d" and starts[1].obj == E.db.actor, #starts)
local key = starts[1] and starts[1].key
check("ключ из каталога голоса", key and key:find("^characters_voice\\human\\stalker_2\\talk\\jokes\\joke_%d+$") ~= nil, key)
check("в сеть ровно одно событие с тем же ключом", #sent == 1 and sent[1].name == "trio:voice" and sent[1].target == nil
    and sent[1].args:match("^(2|stalker_2|joke|.-)|[%d%.]+$") == table.concat({ "2", "stalker_2", "joke", key }, "|"), sent[1] and sent[1].args)
check("is_busy во время фразы", V.is_busy() == true)
local ok2, why2 = V.play("fight", "stalker_2")
check("повторный play -> false,busy", ok2 == false and why2 == "busy" and #starts == 1 and #sent == 1, why2)
clock = clock + 100; V.tick()
check("через 100 мс всё ещё занято", V.is_busy() == true)
for _, s in ipairs(sounds) do s.is_playing = false end
clock = clock + 100; V.tick()
check("playing()=false до GRACE не освобождает", V.is_busy() == true)
clock = clock + 1000; V.tick()
check("после конца фразы свободно", V.is_busy() == false)
check("play после конца разрешён", V.play("fight", "stalker_2") == true and #starts == 2 and #sent == 2)
finish_all()

-- зависший playing(): length()+TAIL снимает блокировку
reset_world()
V.play("joke", "stalker_1")
clock = clock + 5000 + 2500; V.tick()
check("зависший playing() не держит вечно", V.is_busy() == false)

-- без повторов подряд
reset_world()
local prev, repeats = nil, 0
for _ = 1, 40 do
    V.play("fight", "stalker_1")
    local k = starts[#starts].key
    if k == prev then repeats = repeats + 1 end
    prev = k
    finish_all()
end
check("нет повторов подряд (40 нажатий)", repeats == 0, repeats)

-- без сессии: локально, в сеть ничего
reset_world(); E.XrrSessionActive = false
check("без сессии play работает локально", V.play("joke", "auto") == true and #starts == 1 and #sent == 0)
finish_all()
reset_world()

-- история: цепочка целиком, одна отправка
lengths["characters_voice\\human\\story\\story3_part_0"] = 8000
lengths["characters_voice\\human\\story\\story3_part_1"] = 17000
-- выбор конкретной истории не задан API; ищем нажатие, давшее story_3, остальные завершаем
local story_id, parts_seen
for _ = 1, 200 do
    reset_world()
    V.play("story", "auto")
    local a = sent[1] and sent[1].args
    if a and a:match("|story_3|[%d%.]+$") then story_id = "story_3"; break end
end
check("story: найдена история из двух частей", story_id == "story_3")
if story_id then
    check("story: стартовала первая часть, отправка одна", #starts == 1 and #sent == 1
        and starts[1].key == "characters_voice\\human\\story\\story3_part_0", starts[1] and starts[1].key)
    clock = clock + 7000; V.tick()
    check("story: часть 1 звучит -> занято", V.is_busy() and #starts == 1)
    starts[1].is_playing = false
    clock = clock + 1200; V.tick()
    check("story: между частями блокировка не снимается, стартует часть 2", V.is_busy() and #starts == 2
        and starts[2].key == "characters_voice\\human\\story\\story3_part_1", #starts)
    check("story: повторный play во время цепочки -> busy", select(2, V.play("joke", "auto")) == "busy" and #starts == 2)
    clock = clock + 5000; V.tick()
    check("story: часть 2 ещё звучит", V.is_busy())
    starts[2].is_playing = false
    clock = clock + 1200; V.tick()
    check("story: после последней части свободно, новых стартов нет", not V.is_busy() and #starts == 2 and #sent == 1)
end

-- смерть
reset_world()
V.play("joke", "auto")
E.db.actor._alive = false
check("смерть: is_busy сбрасывает блокировку и звук", V.is_busy() == false and sounds[1].stopped == true)
local okd, whyd = V.play("fight", "auto")
check("смерть: play -> false,dead", okd == false and whyd == "dead")
E.db.actor._alive = true

-- сброс сессии / смена уровня / загрузка
reset_world(); V.on_game_start()
V.play("joke", "auto")
callbacks.actor_on_net_destroy()
check("actor_on_net_destroy останавливает и освобождает", sounds[1].stopped and V.is_busy() == false)
V.play("joke", "auto"); callbacks.on_before_level_changing()
check("on_before_level_changing", sounds[2].stopped and V.is_busy() == false)
V.play("joke", "auto"); callbacks.on_game_load()
check("on_game_load", sounds[3].stopped and V.is_busy() == false)
V.play("joke", "auto"); E.db.actor._alive = false; callbacks.actor_on_update()
check("actor_on_update обнаруживает смерть", V.is_busy() == false)
E.db.actor._alive = true

-- категория без записей
reset_world(); missing.__fight = true; V.reload_catalog()
local okn, whyn = V.play("fight", "stalker_1")
check("нет файлов категории -> false,no_line", okn == false and whyn == "no_line" and #starts == 0 and #sent == 0, whyn)
check("плохая категория -> bad_arg", select(2, V.play("dance", "auto")) == "bad_arg")

-- ---------------------------------------------------------------- приём
reset_world()
V.on_game_start()
check("on_game_start регистрирует событие и колбэки", handlers["trio:voice"] ~= nil and callbacks.actor_on_update ~= nil)
local h = handlers["trio:voice"]
add_avatar("12345", 50)
local good = "characters_voice\\human\\bandit_1\\fight\\attack\\attack_1"
h("1|bandit_1|fight|" .. good, "12345")
check("приём известного ключа: один старт 3D у аватара", #starts == 1 and starts[1].kind == "3d"
    and starts[1].obj == avatars[50] and starts[1].key == good and #sent == 0, #starts)
check("приём не занимает собственную блокировку", V.is_busy() == false)
h("1|bandit_1|fight|" .. good, "12345")
check("дубликат во время фразы не прерывает её", #starts == 1 and not sounds[1].stopped and sounds[1].is_playing)
check("только удалённая кривая затухания расширена", starts[1].min_distance == 4 and starts[1].max_distance == 60
    and starts[1].volume == 1.25)
check("read-only is_speaking видит аватар", V.is_speaking(50) and not V.is_speaking(999))
starts[1].is_playing = false; clock = clock + 1200
h("1|bandit_1|fight|" .. good, "12345")
check("новая допустимая фраза после реального конца принимается без update", #starts == 2 and starts[2].is_playing)
local n0 = #starts
h("1|bandit_1|fight|characters_voice\\human\\bandit_1\\fight\\attack\\attack_999", "12345")
h("1|bandit_1|fight|..\\..\\evil", "12345")
h("1|bandit_1|joke|" .. good, "12345")                       -- ключ не из этой категории
h("1|stalker_1|fight|" .. good, "12345")                     -- ключ чужого голоса
h("1|nobody|fight|" .. good, "12345")
h("2|bandit_1|fight|" .. good, "12345")
h("мусор", "12345")
h("1|bandit_1|story|story_999", "12345")
check("неизвестное/чужое/плохая версия: ноль стартов", #starts == n0, #starts - n0)
h("1|bandit_1|fight|" .. good, "99999")
check("нет аватара говорящего: ноль стартов", #starts == n0)
add_avatar("777", 51)
h("1|stalker_1|joke|characters_voice\\human\\stalker_1\\talk\\jokes\\joke_1", "host")
check("говорящий host у пира: аватар через IsPeerHostAt", #starts == n0 + 1 and starts[#starts].obj == avatars[51])
check("приём ничего не отправляет (нет эха)", #sent == 0)

-- слушатель: цепочка истории у приёмника
reset_world(); V.on_game_start(); h = handlers["trio:voice"]; add_avatar("12345", 50)
h("1|stalker_1|story|story_3", "12345")
check("приём истории: стартует первая часть", #starts == 1 and starts[1].key:find("story3_part_0") ~= nil)
starts[1].is_playing = false; clock = clock + 1200; V.tick()
check("приём истории: вторая часть без нового сообщения", #starts == 2 and starts[2].key:find("story3_part_1") ~= nil)
-- говорящий погиб/ушёл: звук слушателя гаснет
avatars[50]._alive = false; clock = clock + 100; V.tick()
check("аватар говорящего исчез: звук остановлен", starts[2].stopped == true)

-- свой звук и чужой независимы
reset_world(); V.on_game_start(); h = handlers["trio:voice"]; add_avatar("12345", 50)
V.play("joke", "auto"); local own = #starts
h("1|bandit_1|fight|" .. good, "12345")
check("чужая фраза при моей: обе звучат", #starts == own + 1 and V.is_busy())
finish_all()
check("после конца всех: свободно", V.is_busy() == false)

-- При разрыве сессии xrRazom вызывает очистку ещё до выгрузки мира.
reset_world()
V.play("story", "auto")
h("1|bandit_1|fight|" .. good, "12345")
check("xrRazom: есть обработчик сброса сессии", type(callbacks.session_cleanup) == "function")
if callbacks.session_cleanup then callbacks.session_cleanup() end
check("сброс останавливает оба звука при живом акторе", #starts == 2 and starts[1].stopped
    and starts[2].stopped and not V.is_busy() and E.db.actor:alive())
clock = clock + 20000
V.tick()
check("после сброса нет продолжения истории, новая реплика разрешена", #starts == 2 and V.play("fight", "auto"))
finish_all()

-- Natural-end notification must describe a fully observed recording, never a
-- failed start, early stop, cancellation or length safety deadline.
local reactions=0
E.trio_voice_reactions={voice_finished=function() reactions=reactions+1 end}
reset_world();V.play("joke","auto");V.tick();clock=clock+5000;starts[1].is_playing=false;V.tick()
check("полностью сыгранная шутка вызывает одну реакцию",reactions==1)
V.tick();check("повтор update не повторяет реакцию",reactions==1)
reset_world();V.play("joke","auto");starts[1].is_playing=false;clock=clock+5000;V.tick()
check("никогда не заигравшая шутка не вызывает реакцию",reactions==1)
reset_world();V.play("joke","auto");V.tick();clock=clock+500;starts[1].is_playing=false;V.tick()
check("ранняя остановка не вызывает реакцию",reactions==1)
reset_world();V.play("joke","auto");V.tick();clock=clock+8000;V.tick()
check("таймаут зависшего звука не вызывает реакцию",reactions==1)
reset_world();V.play("joke","auto");V.tick();V.reset_all();clock=clock+5000;V.tick()
check("отмена не вызывает реакцию",reactions==1)
reset_world();E.attenuation_fault=true;V.handle_event("1|bandit_1|fight|"..good,"12345");E.attenuation_fault=false
check("отказ attenuation API сохраняет штатное 3D воспроизведение",#starts==1 and starts[1].is_playing and starts[1].kind=="3d")

-- Approved combat paths only, never grenades, pain, requests or arbitrary LTX keys.
local allowed={attack=true,backup=true,threat=true,fire=true,enemy=true,detour=true,enemy_hit=true,cover_fire=true}
local manifest=E.trio_voice_manifest
local combat_ok,combat_count=true,0
for _, v in ipairs(manifest.VOICES) do
 for _, entry in ipairs((manifest.ENTRIES[v.id] or {}).fight or {}) do
  for _, part in ipairs(entry.parts) do
   local dir=part:match("\\fight\\([^\\]+)\\")
   combat_ok=combat_ok and allowed[dir]==true;combat_count=combat_count+1
  end
 end
end
check("fight manifest is exactly the eight-directory whitelist",combat_ok and combat_count>0,combat_count)
check("old wide LTX catalog was never read",legacy_reads==0)
reset_world();missing.__fight=true;V.reload_catalog()
check("all combat missing never falls back to joke or legacy grenades",not V.play("fight","stalker_1") and #starts==0)
check("availability diagnoses missing files",select(2,V.category_status("stalker_1","fight"))=="missing_files")
reset_world()
check("unknown explicit voice does not fall back at play",not V.play("fight","nope") and #starts==0)
check("Russian originals are separately listed",ids.killer_1_original_ru and ids.killer_3_original_ru)
reset_world();missing.__ru=true;V.reload_catalog()
check("missing Russian archive has no English fallback",not V.has_category("killer_1_original_ru","fight") and not V.play("fight","killer_1_original_ru") and #starts==0)
check("the kept English voice works without Russian install",V.has_category("killer_7","fight"))
for n=1,8 do check("English killer_"..n..(n==7 and " kept" or " removed"),(ids["killer_"..n]~=nil)==(n==7)) end
for _,category in ipairs(V.CATEGORIES) do check("killer_7 has "..category,V.has_category("killer_7",category)) end
reset_world();V.play("fight","killer_1_original_ru")
local russian_wire=sent[1] and sent[1].args
local russian_key=starts[1] and starts[1].key
check("Russian sender uses only private original namespace",russian_key and russian_key:find("characters_voice\\trio_voice_ru\\killer_1\\",1,true)==1)
reset_world();missing[russian_key]=true;V.reload_catalog();V.handle_event(russian_wire,"12345")
check("receiver missing chosen Russian record stays silent instead of replacement",#starts==0 and #sent==0)
reset_world()
local random_calls=0
E.math=setmetatable({random=function(n)random_calls=random_calls+1;return math.random(n)end},{__index=math})
V.play("fight","stalker_1");local exact_wire=sent[1].args;local exact_key=starts[1].key;local picked=random_calls
V.reset_all();starts={};V.handle_event(exact_wire,"12345")
check("receiver uses sender exact recording with no second random",#starts==1 and starts[1].key==exact_key and random_calls==picked and #sent==1)
E.math=math
reset_world();local originalFS=E.getFS;E.getFS=function()error("FS unavailable")end;V.reload_catalog()
check("unavailable filesystem does not claim a playable category",not V.has_category("stalker_1","fight"))
E.getFS=originalFS;V.reload_catalog()

-- PT2-30: the persisted ID is untouched; resolution follows equipment per utterance.
local helmet,enabled=false,nil
E.ui_mcm={get=function(k) assert(k=="trio_pose/voice_helmet");return enabled end}
E.db.actor.item_in_slot=function(_,slot) assert(slot==12);if helmet then return {} end end
local function verify_pair(id,expected)
    reset_world()
    local played=V.play("fight",id)
    check("helmet selection "..id.." -> "..expected,played and sent[1].args:find("|"..expected.."|",1,true))
end
verify_pair("stalker_3","stalker_3")
verify_pair("stalker_1","stalker_1")
helmet=true
verify_pair("stalker_1","stalker_3")
verify_pair("auto","stalker_3")
verify_pair("killer_7","killer_7")
verify_pair("killer_1_original_ru","killer_3_original_ru")
enabled=false
verify_pair("killer_3_original_ru","killer_3_original_ru")
verify_pair("killer_1_original_ru","killer_1_original_ru")
enabled=true
reset_world()
for _,entry in ipairs(E.trio_voice_manifest.ENTRIES.stalker_3.fight) do missing[entry.parts[1]]=true end
V.reload_catalog()
check("hand-picked mask without a recording uses the same person",V.has_category("stalker_3","fight"))
check("missing masked category uses same ordinary voice",V.has_category("stalker_1","fight") and V.play("fight","stalker_1") and sent[1].args:find("|stalker_1|",1,true))
helmet=false
verify_pair("bandit_4","bandit_4")

print(("%d проверок, провалено %d"):format(total, failures))
os.exit(failures == 0 and 0 or 1)
