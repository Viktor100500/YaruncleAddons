-- Pass the GAMMA mods directory as the first argument, including its trailing slash.
-- Lua 5.1, run from repository root. Use installed scripts, no game or audio device.
local root = (...) or "./GAMMA/mods/"
local radio = root.."5- Anomaly Radio Extended - DesmanMetzger/gamedata/"
local events = root.."xrRazom Co-op/gamedata/scripts/xrr_script_event.script"
local patch = "gamedata/scripts/zzzz_trio_base_radio.script"
local theme = "mar_smart_terrain_base_radio"
local other = "esc_sidorovich_radio"
local function run(path, env)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)()
end
local sections = {}
local section
for line in io.lines(radio.."configs/plugins/xr_sound.ltx") do
    local name, parent = line:match("^%[([%w_]+)%]:?([%w_]*)")
    if name then
        section = sections[parent] or {}
        sections[name] = section
    elseif line:match("^anomaly_radio_addon") then
        table.insert(section, line:match("^%S+"))
    end
end
assert(#sections[theme] == 49 and #sections[other] == 33)
local now, calls = 10000, 0
local function machine(host, skew, missing, offline)
    local m = setmetatable({out={}, callbacks={}, sounds={}, opts=true, gain="0.65",
        XrrHosting=host, XrrSessionActive=true, db={actor={}}, axr_main={config=true},
        level={name=function() return "k00_marsh" end}, logs={}, skew=skew}, {__index=_G})
    m._G = m
    m.missing=missing
    if offline then m.XrrSessionActive=false end
    m.sound_theme={theme={},load_sound=function()
        for _,k in ipairs({"mil_freebase_mlr","jup_night_sound_mlr","mil_freebase_mlr_propaganda","ds_killer_base_st","escape_sr_rupor_mlr_alarm"}) do
            m.sound_theme.theme[k]={section=k,class_id="object_sound",sound={"old"}}
        end
    end,object_sound={play=function(t)
        t.snd_obj=m.sound_object(t.sound[1])
        return true
    end}}
    m.time_global = function() return now+skew end
    m.device = function() return {time_global=m.time_global} end
    m.printf = function(...) table.insert(m.logs,string.format(...)) end
    m.class = function(name) m.ph_sound[name] = {} end
    m.ph_sound = setmetatable({},{__index=m})
    m.xr_logic = {
        try_switch_to_another_section=function() return false end,
        pick_section_from_condlist=function() return m.gain end
    }
    m.ui_options = {get=function(k) assert(k=="sound/radio/zone") return m.opts end}
    m.RegisterScriptCallback = function(k,fn) m.callbacks[k] = fn end
    m.xrr_register_cleanup = function(fn) m.cleanup=fn end
    m.ini_file = function(file) assert(file==[[plugins\xr_sound.ltx]]) return sections end
    m.utils_data = {collect_section=function(ini,t)
        local paths = {}
        for i, p in ipairs(ini[t]) do
            paths[host and i or #ini[t]+1-i] = p
        end
        return paths
    end}
    m.getFS = function() return {exist=function(_,base,path)
        assert(base=="$game_sounds$")
        return not m.missing or m.missing..".ogg"~=path
    end} end
    m.sound_object = setmetatable({s3d=0},{__call=function(_,path)
        local s = {path=path}
        function s:length() return 30000 end
        function s:playing() return self.start and not self.stopped and now < self.start+self:length() or false end
        function s:stop() self.stopped=true end
        function s:set_position(pos) self.pos=pos end
        function s:play_at_pos(obj,pos,delay,flags)
            assert(not self.start and (flags==nil or flags==0))
            for _,prev in ipairs(m.sounds) do
                assert(prev.obj~=obj or not prev:playing(),"two voices on one object")
            end
            self.obj, self.pos, self.start = obj, pos, now+(delay or 0)*1000
            table.insert(m.sounds,self)
        end
        return s
    end})
    m.xr_sound = {get_sound_object=function(t)
        calls=calls+1
        local path=sections[t] and sections[t][1] or "native"
        local s=m.sound_object(path)
        m.xr_sound.ph_snd_themes={[t]={path}}
        m.xr_sound.sound_object_by_theme={[t]={last_id=1,s}}
        return s
    end}
    m.XrrPlayers = function() return {SendScriptEvent=function(_,target,event,data)
        assert(#data<=320 and not data:find("\\",1,true))
        table.insert(m.out,{target=target,event=event,data=data})
        return true
    end} end
    run(radio.."scripts/ph_sound.script",m.ph_sound)
    m.xrr_script_event=setmetatable({},{__index=m})
    if not offline then run(events,m.xrr_script_event) else m.xrr_script_event=nil; m.xrr_register_cleanup=nil end
    local env=setmetatable({},{__index=m})
    run(patch,env)
    env.on_game_start()
    env.on_game_start()
    function m:bind(name,t)
        local cls = self.ph_sound.snd_source
        local a = setmetatable({},{__index=cls})
        local obj = {name=function() return name end, position=function() return self.pos or 12 end}
        a:__init(obj,{theme=t or theme,random=true,pause_min=300,pause_max=500,volume="cond"})
        a:reset_scheme(false)
        return a
    end
    return m
end
local function deliver(src,dst,sender)
    local p=assert(table.remove(src.out,1),"missing packet")
    assert(p.event=="trio:base_radio")
    assert(p.target=="" or p.target==(src.XrrHosting and "77" or "host"))
    dst.OnScriptEvent(p.event,p.data,sender or (src.XrrHosting and "host" or "77"))
    return p
end
local function ask(h,p,up,down)
    now=now+up
    deliver(p,h)
    now=now+down
    return deliver(h,p)
end

local h,p=machine(true,90000),machine(false,-7000)
local a,b=h:bind(theme),p:bind(theme)
a:update()
local first = a.played_sound
assert(first and first.start==now+350)
h.out={} -- peer had not joined
now=first.start+12000
b:update()
assert(not b.played_sound)
local old=ask(h,p,40,40)
b:update()
local joined=b.played_sound
assert(first:playing() and joined.path==first.path and joined.start==now)
assert(joined.start-first.start==12080)
p.OnScriptEvent(old.event,old.data,"host")
p.OnScriptEvent(old.event,old.data:gsub("|1|","|99|"),"55")
p.OnScriptEvent(old.event,"S|garbage","host")
b:update()
assert(b.played_sound==joined and #p.sounds==1)
p.gain,p.pos="0",23
now=now+100
b:update()
assert(joined.volume==0 and joined.pos==23 and first.volume==0.65*1.5*1.15)
p.gain="0.3"
now=now+100
b:update()
assert(joined.volume==0.3*1.5*1.15 and b.played_sound==joined)
h.opts=false
now=now+15100
a:update()
b:update()
assert(first.volume==0 and joined.volume==0.3*1.5*1.15)
ask(h,p,40,40)
b:update()
assert(b.played_sound==joined and #h.sounds==1)
now=first.start+first:length()
a:update()
local second=a.played_sound
assert(second.path~=first.path and second.start>=now+300 and second.start<=now+500)
now=now+40
local new=deliver(h,p)
b:update()
assert(joined.stopped and second.path==b.played_sound.path)
local delta=b.played_sound.start-second.start
assert(delta==0 and #p.sounds==2)
p.OnScriptEvent(old.event,old.data,"host")
p.OnScriptEvent(new.event,new.data,"host")
b:update()
assert(#p.sounds==2 and calls==0)
print("late=12080 ms, next="..delta.." ms (simulated RTT 80 ms, clock skew 97000 ms)")

-- Reconnect with different latency, only a matching live source accepts state.
p.cleanup()
assert(not b.played_sound)
p.OnScriptEvent(new.event,new.data,"host")
now=second.start+1700
b:update()
ask(h,p,20,60)
b:update()
assert(b.played_sound.start==now and #p.sounds==3 and #h.sounds==2)
now=second.start+second:length()
a:update()
now=now+60
deliver(h,p)
b:update()
local asym=b.played_sound.start-a.played_sound.start
assert(asym==20)
print("next="..asym.." ms (simulated upstream 20 ms, downstream 60 ms)")
local keep=b.played_sound
local a2,b2=h:bind("another"),p:bind("another")
a2:update()
deliver(h,p) -- a2 event before b2 exists
b2:update()
-- b has a pending periodic query as well
while #p.out>0 do ask(h,p,30,30) end
b:update()
b2:update()
assert(keep==b.played_sound and b2.played_sound and a2.played_sound.path==b2.played_sound.path)
a2:deactivate()
deliver(h,p)
b2:update()
assert(not b2.played_sound and b.played_sound==keep)
b2:net_destroy()
p.callbacks.on_before_level_changing()
h.callbacks.actor_on_net_destroy()
assert(keep.stopped and not a.played_sound and not b.played_sound)
p.level.name=function() return "l01_escape" end
local c=p:bind(theme)
c:update()
p.OnScriptEvent(new.event,new.data,"host")
c:update()
assert(not c.played_sound)
print("duplicate, stale, foreign, mute, reapproach, reconnect, two sources, stop, level: ok")

-- Custom playlist rotates even on a previously single-track receiver. Missing files stay local.
local single="pri_monolith_radio"
local hm=machine(true,0)
local x=hm:bind("single",single)
x:update()
local pm=machine(false,0,x.played_sound.path)
local y=pm:bind("single",single)
y:update()
deliver(hm,pm)
y:update()
assert(not y.played_sound and #pm.sounds==0)
local clean=machine(false,0)
local z=clean:bind("single",single)
z:update()
ask(hm,clean,15,15)
z:update()
local before=z.played_sound
now=x.played_sound.start+30000
x:update()
deliver(hm,clean)
z:update()
assert(z.played_sound.path~=before.path and before.stopped and #clean.sounds==2)
x:hit_callback()
x:update()
assert(not x.played_sound)
print("missing asset, new track, destruction: ok")

local solo=machine(false,0)
solo.XrrSessionActive=false
local sp=solo:bind("bunker",other)
sp:update()
local native=sp.played_sound
assert(calls==0 and #solo.out==0)
solo.XrrSessionActive,solo.XrrHosting=true,true
sp:update()
assert(native==sp.played_sound and #solo.sounds==1)
local ambient=solo:bind("other","non_radio")
ambient:update()
assert(calls==1 and ambient.played_sound.path=="native")
solo.cleanup()
assert(native.stopped and ambient.played_sound:playing())
print("offline, live host adoption, non-radio passthrough: ok")

-- First broadcast before the clock response: one scheduled start, no resubmit.
local h0,p0=machine(true,11200),machine(false,3200)
local a0,b0=h0:bind(theme),p0:bind(theme)
a0:update()
b0:update()
now=now+40
deliver(h0,p0)
b0:update()
assert(not b0.played_sound)
deliver(p0,h0)
now=now+40
deliver(h0,p0)
b0:update()
assert(a0.played_sound.start==b0.played_sound.start and #p0.sounds==1)

-- Lost broadcast: the next snapshot recovers the clip once, not every tick.
now=a0.played_sound.start+a0.played_sound:length()
a0:update()
h0.out={}
b0:update()
ask(h0,p0,40,40)
b0:update()
assert(a0.played_sound.start==b0.played_sound.start and #p0.sounds==2)
print("broadcast before clock, dropped transition recovered by snapshot: ok")

-- All seven named devices from the winning spawn. Reuse of the Cordon
-- playlist at Dead City must not alias the bunker, even on a shared clock.
local sites={
    {"mar_smart_terrain_base_radio",theme},
    {"esc_sidorovich_radio",other},
    {"dead_city_killers_radio_obj",other},
    {"red_forester_radio","red_forester_radio"},
    {"bar_visitors_radio","bar_visitors_radio"},
    {"val_smart_terrain_7_3_radio","val_smart_terrain_7_3_radio"},
    {"zaton_a2_ph_rupor","zat_a2_ph_rupor"}
}
local hs,ps=machine(true,7000),machine(false,4500)
local devices={}
for i,site in ipairs(sites) do
    local source=hs:bind(unpack(site))
    local sink=ps:bind(unpack(site))
    source:update()
    sink:update()
    deliver(hs,ps)
    ask(hs,ps,10,10)
    sink:update()
    assert(source.played_sound and sink.played_sound and source.played_sound.path==sink.played_sound.path)
    assert(source.played_sound.start==sink.played_sound.start)
    devices[i]={source,sink}
end
devices[2][1]:net_destroy()
deliver(hs,ps)
devices[2][2]:update()
assert(not devices[2][2].played_sound and devices[3][2].played_sound:playing())
hs.cleanup()
ps.cleanup()
for _,v in ipairs(devices) do assert(not v[1].played_sound and not v[2].played_sound) end
print("seven spawn bindings, two sources sharing one playlist, independent removal: ok")

local offline=machine(false,0,nil,true)
local src=offline:bind("offline")
local prev
for round=1,4 do
    local found={}
    for ix=1,23 do
        src:update()
        local s=src.played_sound
        assert(s and s.path:match("^ya_radio\\tracks\\mix%d%d$") and not found[s.path] and prev~=s.path)
        assert(s.min_distance==1.02 and s.max_distance==105)
        found[s.path]=true
        prev=s.path
        now=s.start+s:length()
    end
end
assert(#offline.out==0)
offline.sound_theme.load_sound()
for key,t in pairs(offline.sound_theme.theme) do
    if key=="escape_sr_rupor_mlr_alarm" then assert(t.sound[1]=="old")
    else
        assert(#t.sound==23 and t.sound[23]=="ya_radio\\tracks\\mix23")
        local old=t.sound
        t.sound={old[17]}
        assert(offline.sound_theme.object_sound.play(t))
        assert(t.snd_obj.path==old[17] and t.snd_obj.max_distance==(key=="ds_killer_base_st" and 135 or 270))
    end
end
for k,far in pairs({esc_sidorovich_radio=117.33,bar_visitors_radio=22,red_forester_radio=30,zat_a2_ph_rupor=50,yan_bunker_radio=35,gar_smart_terrain_3_5_radio=200,val_smart_terrain_7_3_radio=100}) do
    local obj=offline:bind(k,k)
    obj:update()
    assert(obj.played_sound.max_distance==far*1.5)
end
print("offline without xrRazom, shuffle 4x23, range, MLR replay, alarm unchanged: ok")
