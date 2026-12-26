-- Exercise the installed DXML parser and the winning GAMMA XML, without the game.
-- Run from the repo with GAMMA_MODS and ANOMALY_SCRIPTS pointing at local folders.
local mods = assert(os.getenv("GAMMA_MODS"), "Set GAMMA_MODS")
local engine = assert(os.getenv("ANOMALY_SCRIPTS"), "Set ANOMALY_SCRIPTS")
local function read(path)
    local file = assert(io.open(path, "rb"))
    local data = file:read("*a")
    file:close()
    return data
end

-- Minimal engine services required by the stock parser.
function is_empty(t) return t == nil or next(t) == nil end
function is_not_empty(t) return not is_empty(t) end
function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function one_space(s) return (s:gsub("%s+", " ")) end
function str_explode(s, sep)
    local t = {}
    for word in s:gmatch("[^"..sep.."]+") do t[#t+1] = word end
    return t
end
function str_explode_lim(s, sep, count)
    assert(count == 1)
    local i = s:find(sep,1,true)
    if not i then return {s} end
    return {s:sub(1,i-1),s:sub(i+1)}
end
function concat_attr(t)
    local a = {}
    for k,v in pairs(t) do a[#a+1] = k.."="..tostring(v) end
    return table.concat(a," ")
end
function printf_me(fmt, ...) error(fmt:format(...)) end
local function module(path, source)
    local env = setmetatable({}, {__index=_G})
    setfenv(assert(loadstring(source or read(path), "@"..path)), env)()
    return env
end
slaxml = module(engine.."/slaxml.script")
local core = read(engine.."/dxml_core.script")
-- Skip registration of unrelated game callbacks.
local parser = module("dxml_core", "local table_insert,table_remove=table.insert,table.remove\n"..
    "local string_find,string_format=string.find,string.format\n"..
    assert(core:match("(local xml_string_debug_enabled.-)%s+_G%.COnXmlRead")))
local dom = slaxml.SLAXML()
local callback, text, missing, screen
function RegisterScriptCallback(name, fn)
    assert(name == "on_xml_read")
    callback = fn
end
function device() return screen end
function getFS() return {exist=function(self, base, path) return path ~= missing end} end
axr_main = {config={r_value=function(_, group, key)
    assert(group == "mcm" and key == "body_health_system/TEXT_BASED_PATCH")
    return text
end}}
local mod = module("gamedata/scripts/modxml_trio_status.script")
missing = [[ui\trio_status_panel.dds]]
mod.on_xml_read()
assert(not callback)
missing = nil
mod.on_xml_read()
assert(callback)
local function load(name)
    local folder = name=="ui_hud" and "302- Minimalist companion UI - Kageeskl" or "G.A.M.M.A. Minimalist HUD"
    local file = name..".xml"
    local raw = read(mods.."/"..folder.."/gamedata/configs/ui/"..file)
    local xml = parser.xml_object(file,raw,dom:simple_dom(raw,{stripWhitespace=true}))
    local original = dom:simple_xml(xml.xml_table)
    text = true
    callback("ui\\"..file, xml)
    if not name:match("^zone_map") then assert(dom:simple_xml(xml.xml_table)==original) end
    text = false
    callback("ui\\"..file, xml)
    local data = dom:simple_xml(xml.xml_table)
    assert(data ~= original, file)
    return parser.xml_object(file,data,dom:simple_dom(data,{stripWhitespace=true}))
end
local function node(xml, selector)
    local t = xml:query(selector)
    assert(#t == 1,selector.." count "..#t)
    return t[1]
end
local function attrs(xml, selector)
    return xml:getElementAttr(node(xml,selector))
end
local function same(a,b) assert(math.abs(a-b)<.01,tostring(a).." vs "..tostring(b)) end
local function check(w,h,suffix,main)
    screen = {width=w,height=h}
    local c,b = load("ui_custom_msgs"),load("ui_body_health")
    local s,p,i = load("ui_sidhud_component"),load(main),load("ui_hud")
    local panel = attrs(c,"body_health_system"..suffix)
    assert(c:getText(node(c,"body_health_system"..suffix.." > texture"))==[[ui\trio_status_panel]])
    local torso = attrs(c,"bhs_health_bar"..suffix)
    local hp = attrs(b,"bhs_health"..suffix)
    same(torso.width,hp.width)
    same(torso.height,hp.height)
    for _,part in ipairs({"head","torso","leftarm","rightarm","leftleg","rightleg"}) do
        local key = "bhs_health_"..part.."_bar"
        local fill = attrs(c,key..suffix)
        for _,layer in ipairs({"_green","_bg"}) do
            local a = attrs(c,key..layer..suffix)
            for _,prop in ipairs({"x","y","width","height"}) do same(fill[prop],a[prop]) end
        end
        same(fill.width,attrs(b,"bhs_health_bodypart"..suffix).width)
        same(fill.width,attrs(b,"bhs_health_bodypart_green"..suffix).width)
        assert(fill.x+fill.width < tonumber(torso.x) or tonumber(fill.x)>torso.x+torso.width)
    end
    local psy = attrs(p,"hud_states > progress_bar_psy")
    local power = attrs(c,"bhs_stamina_bar"..suffix)
    local rad = attrs(s,"sidhud > rad_health")
    local dose = attrs(s,"sidhud > rad_health > value")
    same(psy.x,9999)
    local mode=attrs(p,"hud_states > static_fire_mode")
    local ammo=attrs(p,"hud_states > static_cur_ammo")
    same(mode.x,panel.x)
    same(mode.x+mode.width,ammo.x)
    same(mode.y,ammo.y)
    same(ammo.x+ammo.width,panel.x+panel.width)
    assert(mode.y+mode.height<tonumber(panel.y))
    for _,name in ipairs({"static_fire_mode","static_cur_ammo"}) do
        -- CUITextWnd only accepts text on 0.2.3.
        assert(#p:query("hud_states > "..name.." > texture")==0)
        assert(attrs(p,"hud_states > "..name.." > text").align=="c")
    end
    same(power.x,attrs(s,"sidhud").x+rad.x+dose.x)
    same(power.width,dose.width)
    same(power.width,attrs(b,"bhs_stamina"..suffix).width)
    same(dose.height,power.height)
    same(dose.max,35)
    same(psy.max,100)
    local psy_y=attrs(s,"sidhud").y+rad.y+dose.y-17*768/1117
    same(psy_y+power.y,2*(attrs(s,"sidhud").y+rad.y+dose.y))
    assert(psy_y>torso.y+torso.height and power.y+power.height < panel.y+panel.height)
    assert(attrs(i,"indicators").x-60 > panel.x+panel.width)
    print("PASS",w,h,main)
end
check(1728,1117,"_1610","maingame_16")
check(1280,800,"_1610","maingame_16")
check(1920,1080,"","maingame_16")
check(1024,768,"_43","maingame")

for _,case in ipairs({{"zone_map",1024,768},{"zone_map_16",1728,1117},{"zone_map_16",1280,800},
        {"zone_map_16",2560,1440},{"zone_map_21",3440,1440}}) do
    local file,w,h=unpack(case)
    screen={width=w,height=h}
    local xml=load(file)
    local clock=attrs(xml,"minimap > clock_wnd")
    local frame=attrs(xml,"minimap > level_frame")
    local bg=attrs(xml,"minimap > background")
    local x=frame.x*768+(clock.x-.5)*bg.height*1024*h/w
    local y=frame.y*768+(clock.y-.5)*bg.height*768
    assert(x-clock.width/2>=11.9 and x+clock.width/2<=1012.1)
    assert(y-clock.height/2>=11.9 and y+clock.height/2<=756.1)
    if file=="zone_map_21" then same(clock.x,.880);same(clock.y,.658) end
end
print("PASS minimap clock on real 4:3, 16:9/10 and 21:9 XML")
