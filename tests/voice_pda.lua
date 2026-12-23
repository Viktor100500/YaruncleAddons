-- Mirrors share an engine id but not inventory state.
local now,wire,online,owned,dummy=0,{},false,true,false
local function actor()
    local a={count=0,alive_flag=true}
    function a:id() return 132 end
    function a:alive() return self.alive_flag end
    function a:section() return "stalker_sim" end
    function a:object(k) assert(k=="device_pda");return self.item end
    function a:get_attachment(k) return self[k] end
    function a:remove_attachment(k) self[k]=nil end
    function a:add_attachment(k,path)
        assert(path=="pda.ogf")
        self.count=self.count+1
        local t={}
        function t:set_parent_bone(b) assert(b=="bip01_l_hand") end
        function t:set_position(x,y,z) assert(x==0.14 and z==0.02) end
        function t:set_rotation(x,y,z) assert(math.abs(x-math.deg(-1.303))<0.001) end
        self[k]=t
        return t
    end
    return a
end
local host,client=actor(),actor()
local function machine(is_host)
    local cb={}
    local env=setmetatable({
        XrrSessionActive=true,XrrHosting=is_host,IsStalker=function()return true end,
        XrrPlayers=function()return {IsPlayerDummy=function()return dummy end}end,
        xrr_is_host_owned=function()return owned end,
        level={object_by_id=function(id) if online and id==132 then return client end end},
        time_global=function()return now end,
        RegisterScriptCallback=function(n,f)cb[n]=f end,
        xrr_register_cleanup=function(f)cb.cleanup=f end,
        xrr_script_event={register=function(_,f)cb.receive=f end,
          send=function(name,target,args)assert(name=="trio:npc_pda" and not target);wire[#wire+1]=args end},
        system_ini=function()return {r_string=function(_,s,k)
            assert(s=="device_pda")
            return ({visual="pda.ogf",attach_bone_name="bip01_l_hand",
                attach_position_offset="0.14,0.001,0.02",attach_angle_offset="-1.303,0.107,-1.702"})[k]
        end}end,
    },{__index=_G})
    env._G=env
    local f=assert(loadfile("gamedata/scripts/trio_voice_pda.script"))
    setfenv(f,env);f();env.on_game_start()
    return cb
end
local h,c=machine(true),machine(false)
local function deliver(msg,sender)
    c.receive(msg,sender or "host");c.actor_on_update()
end
local item={attachable_item_enabled=function()return true end}
host.item=item
h.npc_on_update(host)
assert(#wire==1 and wire[1]=="132|stalker_sim")
deliver(wire[1],"17");online=true;c.actor_on_update();assert(client.count==0)
online=false;deliver(wire[1]);online=true;now=300;c.actor_on_update()
assert(client.trio_pda_left and client.count==1 and not client.item)
deliver(wire[1]);assert(client.count==1)
client.item=item;now=500;c.actor_on_update();assert(not client.trio_pda_left)
client.item=nil;now=700;c.actor_on_update();assert(client.trio_pda_left)
host.item=nil;h.npc_on_update(host);assert(wire[2]=="132|")
deliver(wire[2]);assert(not client.trio_pda_left)
owned=false;deliver(wire[1]);assert(not client.trio_pda_left);owned=true
dummy=true;deliver(wire[1]);assert(not client.trio_pda_left);dummy=false
deliver("132|wrong_section");assert(not client.trio_pda_left)
deliver(wire[1]);now=4000;c.actor_on_update();assert(not client.trio_pda_left)
deliver(wire[1]);c.cleanup();assert(not client.trio_pda_left)
deliver(wire[1]);client.alive_flag=false;now=4300;c.actor_on_update();assert(not client.trio_pda_left)
print("PASS PDA 132: host attach, delayed mirror, offsets, dedup, native, detach, sender, ownership, avatar, section, expiry, cleanup, death")
