-- Лёгкая проверка интерфейса круга реплик на заглушках. Запуск из корня копии: luajit tests/pose_wheel.lua
local base = (arg and arg[0] or "tests/pose_wheel.lua"):gsub("tests/pose_wheel%.lua$", "")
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
G.DIK_keys = { DIK_END = 207, DIK_O = 24, DIK_P = 25, DIK_I = 23, DIK_Z = 44, DIK_ESCAPE = 1, MOUSE_1 = 100, MOUSE_2 = 101 }
G.ui_events = { WINDOW_KEY_PRESSED = 1 }
G.device = function() return { width = 1024, height = 768, frame = math.floor(now / 16) } end
G.GetARGB = function() return 0 end
G.vector2 = function() local v = { x = 0, y = 0 }; function v:set(x, y) self.x, self.y = x, y; return self end; return v end
G.game = { translate_string = function(id) return id end }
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
local layout_file=assert(io.open(base.."gamedata/configs/ui/trio_pose_wheel.xml","rb"))
local layout_xml=layout_file:read('*a');layout_file:close()
local function attributes(path)
    local tag=assert(layout_xml:match('<'..path..'%s+([^>]+)>'),path)
    local values={}
    for k,v in tag:gmatch('([%w_]+)="([^"]*)"') do values[k]=tonumber(v) or v end
    return values
end
local function xml_element(path,parent)
    local e=element();local a=attributes(path)
    e.w,e.h=a.width,a.height;e.pos={x=a.x,y=a.y};e.path=path;e.parent=parent;e.children={}
    if parent then parent.children=parent.children or {};parent.children[#parent.children+1]=e end
    return e
end
local xmlobj = {
    ReadAttribute = function(_,path,_,key) return tostring(attributes(path)[key]) end,
    InitStatic = function(_,path,parent) return xml_element(path,parent) end,
    InitTextWnd = function(_,path,parent) return xml_element(path,parent) end,
}

-- Haru: haru_arm + штатный обработчик Z
local States = { ENABLED = 1, DISABLED = 2, HIGHLIGHTED = 3, TOUCHED = 4 }
local WheelOption = newclass("WheelOption")
function WheelOption:__init(xml, parent) self.xml, self.parent, self.state, self.idx = xml, parent, States.ENABLED, 0; self.x, self.y = 0, -160; self.angle = 0 end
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
function Menu:__init(xml)
    self.xml=xmlobj;self.options={};self.hovered_idx=0;self.shown=false;self.children={}
    -- The real Haru base creates bg before cursor, with X aspect correction.
    self.bg=xmlobj:InitStatic('bg',self)
    local ratio=(G.device().height/G.device().width)/.75
    self.bg:SetWndSize(G.vector2():set(self.bg:GetWidth()*ratio,self.bg:GetHeight()))
    self.bg:SetWndPos(G.vector2():set(512-self.bg:GetWidth()/2,384-self.bg:GetHeight()/2))
    self.cursor=xmlobj:InitStatic('cursor',self)
end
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


function Menu:Reset() self.options={}; self.hovered_idx=0 end
G.XrrIsHosted=function() return actor.session~=false end
G.XrrPlayers=function() return {IsLocalWounded=function() return actor.wounded end} end
local C=setmetatable({}, {__index=G})
setfenv(assert(loadfile(base.."gamedata/scripts/trio_pose_catalog.script")),C)()
G.trio_pose_catalog=C
local active_kind,active_phase=nil,nil
local active_id=nil
local exits=0
local selected={}
G.trio_pose={is_posed=function() return active_kind~=nil end,
    ground_idle=function() return active_kind=="ground" and active_phase=="idle" end,
    phase=function() return active_phase end,
    stop=function(reason)
        assert(not next(G._GUIs),"exit must follow dialog unregister")
        assert(reason=="command")
        exits=exits+1;active_kind,active_phase=nil,nil;return true
    end,
    current_pose_id=function() return active_id end,
    select_pose=function(id)
        assert(not next(G._GUIs),"exercise must follow dialog unregister")
        selected[#selected+1]=id; return true
    end,
    select_mode=function(id)
    assert(not next(G._GUIs), "selection must follow dialog unregister")
    selected[#selected+1]=id
    return actor.reject~=true
end}
local W=setmetatable({}, {__index=G})
setfenv(assert(loadfile(base.."gamedata/scripts/trio_pose_wheel.script")),W)()
W.on_game_start()
if arg and arg[1]=="--shade" then
    local texture=assert(layout_xml:match('<ring_shade[^>]*>%s*<texture>(.-)</texture>'))
    check('stock ring texture reused',texture=='ui_qaw_wheel_bg')
    for _,size in ipairs({{1280,800},{1920,1080}}) do
        G.device=function() return {width=size[1],height=size[2]} end
        check('shade open '..size[1],W.open_wheel())
        local w=W.GUI;local shade=w.ring_shade;local bg=w.bg
        check('shade belongs to bg '..size[1],shade.parent==bg and #bg.children==1)
        check('shade local origin '..size[1],shade:GetWndPos().x==0 and shade:GetWndPos().y==0)
        check('shade uses already scaled bg size '..size[1],shade:GetWidth()==bg:GetWidth() and shade:GetHeight()==bg:GetHeight())
        check('root order keeps cursor and text above shade '..size[1],w.children[1]==bg and w.children[2]==w.cursor and w.children[3]==w.title)
        w:SetPage()
        check('refresh retains one shade '..size[1],w.ring_shade==shade and #bg.children==1)
        w:Close()
        check('shade closes with owning wheel '..size[1],not W.GUI and not w:IsShown())
        check('fresh wheel opens '..size[1],W.open_wheel())
        check('fresh wheel owns one shade '..size[1],W.GUI.ring_shade~=shade and #W.GUI.bg.children==1)
        W.close_wheel()
    end
    print(string.format('%s: %d/%d targeted ring shade checks (mock matches Haru bg/cursor ownership; no game)',fails==0 and 'PASS' or 'FAIL',total-fails,total))
    os.exit(fails==0 and 0 or 1)
end
if arg and arg[1]=="--layout" then
    local title,label,hover,bg=attributes('title'),attributes('label'),attributes('hover_bg'),attributes('bg')
    local function overlaps(a,b)
        return a.x<b.x+b.w and a.x+a.w>b.x and a.y<b.y+b.h and a.y+a.h>b.y
    end
    for _,size in ipairs({{1280,800},{1920,1080}}) do
        G.device=function() return {width=size[1],height=size[2]} end
        local ratio=(size[2]/size[1])/.75
        check('layout opens '..size[1],W.open_wheel())
        local w=W.GUI;local pages={false,"exercise"}
        for _,page in ipairs(pages) do
            w:SetPage(page or nil)
            local pos=w.title:GetWndPos()
            local box={x=pos.x,y=pos.y,w=w.title:GetWidth(),h=w.title:GetHeight()}
            check('XML title position '..tostring(page)..' '..size[1],box.y==title.y and box.y==312 and box.h==60 and math.abs(box.w-160*ratio)<1e-8)
            check('title centered above cursor '..tostring(page)..' '..size[1],math.abs(box.x+box.w/2-512)<1e-8 and box.y+box.h<=372 and box.y+box.h/2==342)
            for _,x in ipairs({box.x,box.x+box.w}) do for _,y in ipairs({box.y,box.y+box.h}) do
                check('title inside wheel',((x-512)/(bg.width*ratio/2))^2+((y-384)/(bg.height/2))^2<1)
            end end
            for i=1,#w.options do
                local angle=2*math.pi*(i-1)/#w.options
                local cx=512+160*math.sin(angle)*ratio;local cy=384-160*math.cos(angle)
                for _,a in ipairs({label,hover}) do
                    check('title clear of sector '..i..' '..tostring(page)..' '..size[1],not overlaps(box,{x=cx-a.width*ratio/2,y=cy-a.height/2,w=a.width*ratio,h=a.height}))
                end
            end
        end
        W.close_wheel()
    end
    print(string.format('%s: %d/%d targeted title geometry checks (actual XML, logical cursor point; no game)',fails==0 and 'PASS' or 'FAIL',total-fails,total))
    os.exit(fails==0 and 0 or 1)
end
-- Exercises are an explicit choice, never a random draw of a sitting/standing mode.
local function kinds(w)
    local out={}
    for _,o in ipairs(w.options) do out[#out+1]=o.sector.kind end
    return table.concat(out,",")
end
local function click(kind)
    for _,o in ipairs(W.GUI.options) do if o.sector.kind==kind then return o:OnClick() end end
    error("missing sector "..kind)
end
check("no global key listener",not callbacks.on_key_press and not callbacks.on_key_release)
for _,size in ipairs({{1280,800},{1920,1080}}) do
    G.device=function() return {width=size[1],height=size[2]} end
    check("open modes "..size[1],W.open_wheel())
    check("three modes plus cancel",kinds(W.GUI)=="sit,stand,exercise,cancel")
    click("exercise")
    check("three exercises and back",kinds(W.GUI)=="pose,pose,pose,back")
    click("back");check("back does not select an exercise",kinds(W.GUI)=="sit,stand,exercise,cancel")
    check("title",W.GUI.title.text=="trio_pose_wheel_title")
    W.GUI.options[1]:OnState(1,4)
    check("hover highlight",W.GUI.options[1].hover_bg.shown)
    click("sit")
    check("sit dispatch after unregister",not W.GUI and selected[#selected]=="sit")
    W.open_wheel();click("stand")
    check("stand dispatch after unregister",not W.GUI and selected[#selected]=="stand")
end
for i,id in ipairs({"prisyad","otzhim","otzimani_2_idle"}) do
    W.open_wheel();click("exercise")
    check("exercise label "..id,W.GUI.options[i].sector.label=="trio_pose_name_"..id)
    W.GUI.options[i]:OnClick()
    check("exercise dispatch "..id,not W.GUI and selected[#selected]==id)
end
local before=#selected
for _,id in ipairs({"sit_0_idle_0","sit_1_idle_2","sit_2_idle_3","sleep_idle_0","drink_idle_9","idle_0_idle_2"}) do
    active_kind,active_phase,active_id="ground","idle",id
    local standing=C.get(id).category=="standing"
    local regular=C.get(id).seat~=nil
    local expected=standing and "sit,exit,exercise,cancel" or regular and "exit,stand,cancel" or "exit,cancel"
    for _,key in ipairs({G.DIK_keys.DIK_ESCAPE,G.DIK_keys.MOUSE_2}) do
        W.open_wheel()
        check("active mode replaced by exit "..id,kinds(W.GUI)==expected)
        W.GUI:OnKeyboard(key,1)
        check("keyboard cancel preserves pose",not W.GUI and active_id==id and exits==0)
    end
    W.open_wheel();click("cancel")
    check("sector cancel preserves pose",not W.GUI and active_id==id and exits==0)
    W.open_wheel()
    if standing or regular then
        click(standing and "sit" or "stand")
        check("direct mode switches after close",not W.GUI and selected[#selected]==(standing and "sit" or "stand"))
    else
        check("no indirect stand from rest",not W.select_mode("stand"))
    end
end
before=#selected
for _,state in ipairs({{"furniture","idle"},{"furniture","action"},{"ground","action"},{"ground","enter"}}) do
    active_kind,active_phase,active_id=state[1],state[2],"sit_2_idle_0"
    W.open_wheel()
    check("busy has exit and cancel",kinds(W.GUI)=="exit,cancel")
    check("busy selection refused",not W.select_mode("stand") and #selected==before)
    W.open_wheel();click("cancel")
    check("busy cancel preserves pose",not W.GUI and active_kind==state[1] and exits==0)
end
active_kind,active_phase,active_id="ground","idle","sit_2_idle_0"
W.open_wheel();local stale=W.GUI.options[2]
active_id="idle_0_idle_2"
check("same-phase pose change refuses stale switch",stale:OnClick()==false and not W.GUI and #selected==before)
W.open_wheel();stale=W.GUI.options[2]
active_phase="exit"
check("stale exit refuses repeat",stale:OnClick()==false and exits==0)
W.open_wheel()
check("exit phase has cancel only",kinds(W.GUI)=="cancel")
W.close_wheel()
active_kind,active_phase,active_id="ground","idle","sit_2_idle_0"
W.open_wheel();active_phase="action";W.GUI:Update()
check("phase refresh removes modes",kinds(W.GUI)=="exit,cancel")
click("exit")
check("explicit exit after unregister",not W.GUI and active_kind==nil and exits==1)
active_kind,active_phase,active_id=nil,nil,nil
for _,field in ipairs({"wounded","session","talking","alive_v"}) do
    W.open_wheel();local w=W.GUI
    if field=="session" or field=="alive_v" then actor[field]=false else actor[field]=true end
    w:Update()
    check(field.." closes",not W.GUI)
    if field=="session" then
        check("local wheel offers only sit and cancel", W.open_wheel() and kinds(W.GUI)=="sit,cancel")
        click("cancel")
        active_kind,active_phase,active_id="ground","idle","sit_2_idle_0"
        check("offline seated wheel offers exit", W.open_wheel() and kinds(W.GUI)=="exit,cancel")
        click("cancel")
        active_kind,active_phase,active_id=nil,nil,nil
    else
        check(field.." blocks opening",not W.open_wheel())
    end
    actor[field]=(field=="session" or field=="alive_v") and true or false
end
W.open_wheel();actor.wounded=true
check("invalid actor click refused",not W.select_mode("sit") and #selected==before)
actor.wounded=false
for _,event in ipairs({"actor_on_net_destroy","actor_on_before_death"}) do
    W.open_wheel();fire(event);check(event.." closes",not W.GUI)
end
W.open_wheel();end_session();check("session cleanup closes",not W.GUI)
W.open_wheel();G.Register_UI("VoiceO")
check("voice O closes pose UI",not W.GUI)
check("foreign UI blocks opening",not W.open_wheel())
G.Unregister_UI("VoiceO")
W.open_wheel();G._GUIs.MCM=true
check("foreign UI before click blocks mode",click("sit")==false and #selected==before and not W.GUI)
G._GUIs.MCM=nil
actor.reject=true
check("mode failure returned",W.select_mode("sit")==false)
actor.reject=false
before=#selected
check("invalid mode fails closed",W.select_mode("rest")==false and #selected==before)
local claims=0
G.trio_actions_hud={claim_pose_click=function() claims=claims+1 end}
actor.session=false
check("offline picker opens on foot",W.open_wheel())
W.GUI.hovered_idx=1
W.GUI:OnKeyboard(G.DIK_keys.MOUSE_1,G.ui_events.WINDOW_KEY_PRESSED)
check("offline sit click claimed",not W.GUI and claims==1 and selected[#selected]=="sit")
active_kind,active_phase,active_id="ground","idle","sit_1_idle_0"
check("offline picker opens when seated",W.open_wheel())
W.GUI.hovered_idx=1
W.GUI:OnKeyboard(G.DIK_keys.MOUSE_1,G.ui_events.WINDOW_KEY_PRESSED)
check("offline exit click claimed",not W.GUI and claims==2 and exits==2)
print(string.format("%s: %d/%d pose and exercise wheel checks (stub UI; no game/network)",fails==0 and "PASS" or "FAIL",total-fails,total))
os.exit(fails==0 and 0 or 1)
