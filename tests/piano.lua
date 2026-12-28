-- Pass the GAMMA mods directory as the first argument, including its trailing slash.
-- Run from repository root with Lua 5.1. Real HF UI and xrRazom dispatch, mock engine.
-- No game sheets or audio loaded. Use dummy key actions and only count starts.
local mods = (...) or "./GAMMA/mods/"
local xrr = mods.."xrRazom Co-op/gamedata/scripts/"
local hf = mods.."245- Hideout Furniture - Aoldri/gamedata/scripts/"
local file = assert(io.open(hf.."ui_furniture_piano.script","rb"))
local src = file:read("*a")
file:close()
for name in io.lines("gamedata/configs/unlocalizers/unlocalizer_trio_piano.ltx") do
    if name:match("^%w") then
        local count
        src,count=src:gsub("\nlocal "..name.." = ","\n"..name.." = ")
        assert(count==1,name)
    end
end
local now=1000
local function vec()
    return {
        set=function(self,x,y,z) self.x,self.y,self.z=x,y,z return self end,
        distance_to=function(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
    }
end
local function noop() end
local function machine(host,clock,id)
    local m=setmetatable({XrrSessionActive=true,XrrHosting=host,game={},out={},commands={},
        vector=vec,callbacks={},sounds={},id=id,online=true,db={actor={}},ui_events={WINDOW_KEY_PRESSED=1},
        CUIScriptWnd={OnKeyboard=function() return false end},dik_to_bind=noop,Register_UI=noop,
        DIK_keys=setmetatable({},{__index=function(_,k) return k end})},{__index=_G})
    m._G=m
    m.time_global=function() return now+clock end
    local obj={id=function() return id end,section=function() return "placeable_piano" end,
        position=function() return vec():set(12.31,1,-2.25) end}
    m.level={name=function() return "test_map" end,
        object_by_id=function(k) if m.online and (k==id or k==99) then return obj end end,
        iterate_nearest=function(_,_,cb) if m.online then cb(obj) end end}
    m.XrrPlayers=function() return {PeerAvatarId=function() return 99 end,
        SendScriptEvent=function(_,target,event,data)
            assert(event=="trio:piano" and #data<=200 and not data:find("\\",1,true))
            table.insert(m.out,{event,data,host and "host" or "77"})
            return true
        end} end
    m.XrrWorld=function() return {SendUseIntent=function(_,verb,k,state,args)
        assert(k==id and not args:find("\\",1,true))
        table.insert(m.commands,{verb,17,state,args,"77"})
    end} end
    m.GetTimeEvent=noop
    m.CreateTimeEvent=function(_,name) if name=="IterateChart" then m.native=true end end
    m.RemoveTimeEvent=function(_,name) if name=="IterateChart" then m.native=false end end
    m.xrr_register_cleanup=function(fn) m.cleanup=fn end
    m.RegisterScriptCallback=function(k,fn) m.callbacks[k]=fn end
    m.getFS=function() return {exist=function() return not m.missing end} end
    m.sound_object=setmetatable({s3d=0},{__call=function(_,path)
        return {play_at_pos=function(self,source,pos,delay)
            assert(source==obj and path)
            self.start,self.path=now+delay*1000,path
            table.insert(m.sounds,self)
        end,stop=function(self) self.stopped=true end,playing=function(self) return not self.stopped end}
    end})
    m.ini_file_ex=function(path)
        local bank=path:find("instruments",1,true)
        return {get_sections=function() return bank and {"dummy"} or {} end,
            r_string_ex=function(_,_,key) return key=="name" and "mock_bank" or "mock_"..key end}
    end
    local function env() return setmetatable({},{__index=m}) end
    local ui=env()
    m.ui_furniture_piano=ui
    m.class=function(k) ui[k]={} return noop end
    setfenv(assert(loadstring(src,"@ui_furniture_piano.script")),ui)()
    ui.volume=host and 0.2 or 0.6
    local fixture={title="fixture",score="test",chart={
        {type="notes",notes={ui.notes[10],ui.notes[10]}},
        {type="wait",wait=2},{type="note",note=ui.notes[10]}}}
    ui.sheets_index=host and 1 or 2
    ui.sheets[1]={title="blank",score="",chart={}}
    ui.sheets[ui.sheets_index]=fixture
    m.xrr_script_event=env()
    m.xrr_use_intent=env()
    setfenv(assert(loadfile(xrr.."xrr_script_event.script")),m.xrr_script_event)()
    setfenv(assert(loadfile(xrr.."xrr_use_intent.script")),m.xrr_use_intent)()
    local mod=env()
    setfenv(assert(loadfile("gamedata/scripts/zzzz_trio_piano.script")),mod)()
    mod.on_game_start()
    local btn={GetCheck=function(self) return self.checked end,SetCheck=function(self,v) self.checked=v end}
    ui.GUI=setmetatable({obj_id=id,autoplay_btn=btn,ShowDialog=noop,AnimateKeyPress=noop,
        IsShown=function() return true end,tempo_value={GetText=function() return "100" end},
        transpose_value={GetText=function() return "0" end}},{__index=ui.UIFurniturePiano})
    m.dialog=ui.GUI
    return m
end
local h,p=machine(true,80000,17),machine(false,2000,35)
local function event(a,b)
    now=now+20
    local packet=assert(table.remove(a.out,1))
    b.OnScriptEvent(unpack(packet))
    return packet
end
local function command()
    now=now+20
    h.OnWorldUseIntent(unpack(assert(table.remove(p.commands,1))))
end
p.dialog:TestAndShow(p.id)
event(p,h)
event(h,p)
p.dialog:OnKeyboard("DIK_1",1)
assert(#p.sounds==0)
command()
local first=event(h,p)
assert(#p.sounds==1 and #h.sounds==1)
assert(h.sounds[1].path==p.sounds[1].path and h.sounds[1].start==p.sounds[1].start)
assert(h.sounds[1].volume==0.2 and p.sounds[1].volume==0.6)
p.OnScriptEvent(unpack(first))
p.OnScriptEvent(first[1],first[2],"99")
assert(#p.sounds==1)
h.dialog:OnKeyboard("DIK_1",1)
event(h,p)
assert(#h.sounds==2 and #p.sounds==2)
print("manual both ways, own gain, mapped objects, duplicate and sender filters: ok")

local function toggle(state)
    p.dialog.autoplay_btn:SetCheck(state)
    p.dialog:ToggleAutoplay()
    command()
end
toggle(true)
assert(not p.native)
h.callbacks.actor_on_update()
local auto=event(h,p)
assert(#h.sounds==4 and #p.sounds==4)
assert(h.sounds[4].start==p.sounds[4].start and h.sounds[4].start==h.sounds[3].start)
h.callbacks.actor_on_update()
toggle(false)
event(h,p)
now=now+600
h.callbacks.actor_on_update()
assert(#h.sounds==4)
toggle(true)
h.callbacks.actor_on_update()
event(h,p)
assert(#h.sounds==5 and #p.sounds==5)
h.callbacks.actor_on_update()
event(h,p)
assert(not p.dialog.autoplay_btn:GetCheck())
print("auto, simultaneous input, reversed menu order, pause, resume, finish: ok")
p.online=false
p.callbacks.actor_on_update()
assert(p.sounds[5].stopped)
p.online=true
p.missing=true
h.dialog:OnKeyboard("DIK_1",1)
event(h,p)
assert(#p.sounds==5)
h.cleanup()
p.callbacks.on_before_level_changing()
assert(h.sounds[6].stopped)
p.XrrSessionActive=false
p.dialog.autoplay_btn:SetCheck(true)
p.dialog:ToggleAutoplay()
assert(p.native)
p.dialog:OnKeyboard("DIK_1",1)
assert(#p.sounds==6 and #p.commands==0)
print("pickup, missing resource, cleanup, native offline input: ok")
-- A listener joins a running auto performance without any UI or past samples.
local host=machine(true,44000,17)
host.dialog.autoplay_btn:SetCheck(true)
host.dialog:ToggleAutoplay()
host.callbacks.actor_on_update()
host.out={}
now=now+20
host.callbacks.actor_on_update()
local listener=machine(false,7000,65)
listener.ui_furniture_piano.GUI=nil
now=now+290
host.callbacks.actor_on_update()
event(host,listener)
assert(#listener.sounds==1 and listener.sounds[1].path==host.sounds[3].path)
local initial=listener.sounds[1].start-host.sounds[3].start
assert(initial==20)
event(listener,host)
event(host,listener)
host.callbacks.actor_on_update()
event(host,listener)
host.dialog:OnKeyboard("DIK_1",1)
event(host,listener)
assert(listener.sounds[2].start==host.sounds[4].start)
listener.cleanup()
assert(listener.sounds[1].stopped and listener.sounds[2].stopped)
print("listener without UI joins auto at next event, first +20 ms then 0 ms (20/20 model): ok")
