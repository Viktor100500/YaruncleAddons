-- Functional contract, not a game/network/geometry simulation claim.
local t,cam,session=10000,2,true
local send_ok=true
local callbacks,handlers,sent,objects,cleanup={},{},{},{},nil
local owners={[2]="7"};local aids={}
local ids={"7"};local visible=true;local outfit="novice_outfit"
function time_global() return t end
local errors,destroyed_calls={},0
local eq_calls=0
-- Lua 5.1 dispatches __eq when both objects share this same metamethod.
-- Count before throwing so a production pcall cannot conceal an unsafe compare.
local game_mt={__eq=function()
    eq_calls=eq_calls+1;error("game_object __eq is unavailable")
end}
function printf(...) errors[#errors+1]={...} end
clsid={xrr_avatar=123}
function RegisterScriptCallback(n,f) callbacks[n]=f end
function xrr_register_cleanup(f) cleanup=f end
function XrrIsHosted() return session end
function XrrIsConnected() return false end
local function obj(id)
    local a={n=id,live=true,v="actors\\stalker_neutral\\stalker_neutral_1.ogf",gear={[7]="novice_outfit",[12]="helm_hardhat"},atts={},removed=0,added=0}
    a.class=clsid.xrr_avatar
    function a:clsid() return self.class end
    function a:id() return self.n end
    function a:alive() return self.live end
    function a:get_visual_name() return self.v end
    function a:bone_id(name) assert(name=="bip01_head");return 15 end
    function a:bone_position(name) assert(name=="eye_left");return {x=0,y=1.73,z=.07} end
    a.shader_reads=0
    function a:get_default_shaders(hud)
        self.shader_reads=self.shader_reads+1
        assert(hud==false)
        return {{texture="act\\act_stalker_neutral_1"},{texture="act\\act_face_mask_03"}}
    end
    function a:item_in_slot(slot)
        assert(self.n==0,"remote inventory must not be trusted")
        local s=self.gear[slot];return s and {section=function() return s end} or nil
    end
    function a:get_attachment(name) return self.atts[name] end
    function a:add_attachment(name,model)
        assert(name=="trio_helmet_world");assert(not self.atts[name]);self.added=self.added+1
        local at={model=model}
        function at:set_type(v) assert(v==1);self.type=v end
        function at:set_parent_bone(v) assert(v=="bip01_head");self.bone=v end
        function at:set_position(x,y,z) self.pos={x,y,z} end
        function at:set_rotation(x,y,z) self.rot={x,y,z} end
        function at:set_scale(s) self.scale=s end
        self.atts[name]=at;return at
    end
    function a:remove_attachment(name) assert(name=="trio_helmet_world");self.atts[name]=nil;self.removed=self.removed+1 end
    a.atts.foreign={keep=true};objects[id]=a;return setmetatable(a,game_mt)
end
local a=obj(0);local remote=obj(2)
db={actor=a};local camera={x=0,y=1.7,z=-2}
function device() return {cam_pos=camera} end
level={get_active_cam=function() return cam end,object_by_id=function(id) return objects[id] end}
function system_ini()
 return {line_exist=function(_,s,k)
  return (s=="novice_outfit" and k=="actor_visual")
      or ((s=="helm_hardhat" or s=="helm_battle") and k=="visual")
 end,r_string=function(_,s,k)
  if s=="novice_outfit" and k=="actor_visual" then return "actors\\stalker_neutral\\stalker_neutral_1.ogf" end
  if k=="visual" then return "dynamics\\outfit\\"..s end
  error("unexpected config")
 end}
end
function getFS() return {exist=function(_,root,file) return root=="$game_meshes$" and file:match("%.ogf$") end} end
local facade={GetPeerCount=function() return #ids end,GetPeerNetidAt=function(_,i) return ids[i] end,
 IsPeerHostAt=function(_,i) return ids[i]=="7" end,GetPeerOutfitAt=function() return outfit end,
 PeerAvatarId=function(_,netid) return visible and (aids[netid] or 2) or -1 end,
 IsPlayerDummy=function(_,id) return owners[id]~=nil end,
 PlayerDummyPeerNetid=function(_,id) return owners[id] end}
function XrrPlayers() return facade end
xrr_script_event={register=function(n,f) handlers[n]=f end,send=function(n,target,payload)
 assert(n=="trio:helmet");sent[#sent+1]={target=target,payload=payload};return send_ok end}
local function module(n)
 local e=setmetatable({},{__index=_G});setfenv(assert(loadfile("gamedata/scripts/"..n..".script")),e)();_G[n]=e;return e
end
module("trio_helmet_model");local h=module("trio_helmet");h.on_game_start()
local n=0
local function check(x,msg) assert(x,msg);n=n+1 end
local function tick(ms) t=t+(ms or 150);callbacks.actor_on_update() end
local function receive(s,sender) handlers['trio:helmet'](s,sender or 'host') end
local function att(o) return o.atts.trio_helmet_world end
local function count_packets(pattern,broadcast)
    local total=0
    for _,p in ipairs(sent) do
        if p.payload:match(pattern) and (not broadcast or p.target==nil) then total=total+1 end
    end
    return total
end
local function destroy(o)
    -- The detached mock table is not an engine object anymore. Every userdata
    -- method traps, even if the production code tries to hide the call in pcall.
    for k,v in pairs(o) do
        if type(v)=="function" then o[k]=function()
            destroyed_calls=destroyed_calls+1;error("destroyed userdata method: "..k)
        end end
    end
    objects[o.n]=nil
end
local eq_probe=pcall(function() return a==remote end)
check(not eq_probe and eq_calls==1,'shared __eq trap catches an actor-avatar compare inside pcall')
eq_calls=0 -- Only the deliberate trap self-check is excluded.
-- Local A/B/off, unchanged body/foreign props, idempotence and real slot reads.
tick();check(att(a).model=='dynamics\\outfit\\helm_hardhat' and att(a).scale==1.25,'A')
check(count_packets('^1|q$')==1,'first appearance has one query')
local added=a.added;tick();check(a.added==added,'stable update does not reattach')
check(att(a).rot[1]==5 and att(a).rot[2]==0 and att(a).rot[3]==90,'head-local heading, pitch, bank')
check(math.abs(att(a).pos[1]-.004431102143)<1e-10,'head-local translation')
a.gear[12]='helm_battle';tick();check(att(a).model=='dynamics\\outfit\\helm_battle' and att(a).scale==1.32,'B')
a.gear[12]=nil;local shader_reads=a.shader_reads;tick();check(a.shader_reads==shader_reads,'empty slot skips shader reads');check(not att(a) and a.atts.foreign.keep,'unequip only own prop')
a.gear[12]='helm_hardhat';cam=0;camera={x=0,y=1.73,z=.07};tick();check(not att(a),'real first person')
-- Pose uses cam0 but an external camera; no coupling to pose/camera mutations.
camera={x=0,y=.9,z=-1.85};tick();check(att(a),'external pose camera with cam0')
camera={x=0,y=1.73,z=.07};tick();check(not att(a),'return to first person')
cam=2;tick();a.v='actors\\stalker_neutral\\other';tick();check(not att(a),'visual swap clears')
a.v='actors\\stalker_neutral\\stalker_neutral_1';tick();check(att(a),'supported visual restore')
a.gear[7]='novice_outfit_camo';tick();check(not att(a),'same visual wrong outfit refused');a.gear[7]='novice_outfit'
-- Remote state before visibility, canonical host sender and late appearance.
visible=false;receive('1|s|10|a');tick();check(not att(remote),'snapshot before visibility retained')
visible=true;tick();check(not att(remote),'visibility entry waits for fresh snapshot');receive('1|s|10|a');tick();check(att(remote).model=='dynamics\\outfit\\helm_hardhat','late visibility')
receive('1|s|11|b');tick();check(att(remote).model=='dynamics\\outfit\\helm_battle','remote A to B')
receive('1|s|10|a');tick();check(att(remote).model=='dynamics\\outfit\\helm_battle','stale state refused')
receive('1|s|11|a');tick();check(att(remote).model=='dynamics\\outfit\\helm_battle','conflicting duplicate refused')
receive('1|s|12|0');check(not att(remote),'remote off immediate')
receive('1|s|13|a','999');tick();check(not att(remote),'unknown sender refused')
for _,bad in ipairs({'1|s|13|../../file','1|s|13|a|2','1|s|-1|a','1|s|99999999999999999|a','1|s|13|helm_battle'}) do receive(bad) end
tick();check(not att(remote),'strict small catalogue payload')
receive('1|s|13|b');tick();outfit='other';tick();check(not att(remote),'remote wrong outfit refused');outfit='novice_outfit';tick();check(att(remote),'outfit state catches up')
remote.live=false;tick();check(not att(remote),'remote death');remote.live=true;tick();check(att(remote),'same state live again')
visible=false;tick();check(not att(remote),'out of visibility clean');visible=true;tick();check(not att(remote),'visibility waits for fresh state');receive('1|s|13|b');tick();check(att(remote),'return to visibility reattached')
-- Replace object under a reused ID: no calls on the destroyed userdata.
local old=remote;destroy(old);remote=obj(2)
-- inspect can run between destruction and the next poll (e.g. console debug).
local stale=trio_helmet_model.inspect(old)
check(not stale.attached and stale.key=='0','destroyed inspect is inert')
check(not h.inspect().peers['7'].attached,'network inspect before poll is inert')
local queries=count_packets('^1|q$');tick();check(count_packets('^1|q$')==queries+1,'visible replacement requests exactly once');check(not att(remote),'same peer replacement waits for fresh snapshot')
check(trio_helmet_model.inspect(remote).key=='0','new object cannot inherit cached inspect key')
receive('1|s|13|b');tick();check(att(remote),'same peer replacement accepts fresh state')
-- A valid numeric mapping can temporarily resolve to no live object.
old=remote;destroy(old);tick()
check(not h.inspect().peers['7'].visible and not h.inspect().peers['7'].attached,
    'missing live object clears binding without touching destroyed userdata')
receive('1|s|13|b');tick()
check(not h.inspect().peers['7'].attached,'snapshot alone cannot recreate absent avatar')
remote=obj(2);tick();check(not att(remote),'recycled ID after absence waits for fresh state')
receive('1|s|13|b');tick();check(att(remote),'recycled avatar really attaches after fresh state')
-- Stale forward mapping must not attach to an NPC, even with a fresh snapshot.
old=remote;destroy(old);remote=obj(2);remote.class=999;owners[2]=nil
tick();receive('1|s|14|a');tick();check(not att(remote),'stale mapping to NPC rejected')
-- Nor to a genuine avatar now owned by a completely different peer.
remote.class=clsid.xrr_avatar;owners[2]='8'
receive('1|s|15|a');tick();check(not att(remote),'reverse owner mismatch rejected')
-- Old and new peer can transiently map to the same numeric ID.
ids={'7','8'};receive('1|s|1|b','8');tick();check(not att(remote),'ambiguous avatar mapping rejected')
ids={'8'};tick();check(not att(remote),'new peer waits after ambiguous mapping')
receive('1|s|1|b','8');tick();check(att(remote).model=='dynamics\\outfit\\helm_battle','new peer receives its own helmet')
receive('1|s|16|a','7');tick();check(att(remote).model=='dynamics\\outfit\\helm_battle','departed owner cannot change new peer')
ids={};tick();check(not att(remote),'new peer departure removes own attachment')
-- Back to the original peer, with no inheritance before its own fresh snapshot.
ids={'7'};owners[2]='7';tick();check(not att(remote),'reused ID has no previous peer helmet')
receive('1|s|14|b');tick();check(att(remote),'rejoined peer own snapshot')
check(destroyed_calls==0,'no method called on destroyed userdata')
ids={'0'};owners[2]='0';receive('1|s|1|a','0');tick()
check(not att(remote) and h.inspect().peers['0']==nil,'zero identity rejected')
ids={'7'};owners[2]='7';tick();receive('1|s|14|b');tick()
-- Transfer an existing live object while the former owner moves to another ID.
-- All old releases must finish before applying the incoming owner's state.
local other=obj(3);owners[3]='7';owners[2]='8';aids['7']=3;ids={'8','7'}
receive('1|s|1|a','8');tick()
check(att(remote) and att(remote).model=='dynamics\\outfit\\helm_hardhat','live owner transfer keeps incoming prop')
check(not att(other),'former owner replacement waits for fresh state')
receive('1|s|14|b','7');tick();check(att(other),'former owner receives own state on new object')
ids={'7'};tick();check(not att(remote) and att(other),'transfer cleanup preserves other avatar')
ids={};tick();check(not att(other),'transferred owner departure clean')
aids={};owners[2]='7';ids={'7'};tick();receive('1|s|14|b');tick()
check(att(remote),'original mapping restored by own snapshot')
for _,bad in ipairs({'', '0', 'not-a-peer'}) do
    owners[2]=bad;receive('1|s|14|b');tick();check(not att(remote),'invalid reverse owner refused')
end
owners[2]='7';tick();receive('1|s|14|b');tick()
check(att(remote),'valid reverse owner recovers with fresh state')
receive('1|s|14|b');tick();tick(7100);check(not att(remote),'lost updates expire instead of stale helmet')
receive('1|s|14|b');tick();check(att(remote),'heartbeat refresh reapplies')
ids={};tick();check(not att(remote),'peer departure cleanup');ids={'7'};tick();receive('1|s|1|a');tick();check(att(remote),'reconnect accepts new sequence')
local before=#sent;receive('1|q');receive('1|q');check(#sent==before+1,'snapshot request reply throttled')

-- A targeted reply cannot acknowledge a broadcast to unrelated observers.
tick(600)
a.gear[12]='helm_battle'
local broadcasts=count_packets('^1|s|',true)
receive('1|q');tick(1)
check(count_packets('^1|s|',true)==broadcasts+1,'targeted B reply leaves broadcast dirty')
tick(600);a.gear[12]=nil;broadcasts=count_packets('^1|s|',true)
receive('1|q');tick(1)
check(count_packets('^1|s|',true)==broadcasts+1,'targeted unequip reply leaves broadcast dirty')
a.gear[12]='helm_hardhat';tick(1)
-- A refused broadcast retries on its deadline, not every actor update.
ids={};tick(600);send_ok=false;a.gear[12]='helm_battle'
broadcasts=count_packets('^1|s|',true);tick(1)
check(count_packets('^1|s|',true)==broadcasts+1,'one refused broadcast attempt')
for i=1,20 do tick(1) end
check(count_packets('^1|s|',true)==broadcasts+1,'refused broadcast has bounded retry')
tick(500);check(count_packets('^1|s|',true)==broadcasts+2,'retry deadline reached')
send_ok=true;tick(500);broadcasts=count_packets('^1|s|',true);tick(1)
check(count_packets('^1|s|',true)==broadcasts,'successful retry is acknowledged')
ids={'7'};tick(150);receive('1|s|100|a');tick()
-- Same netid, unchanged avatar, reset sender module state: no observed departure.
tick(7101)
local pending=h.inspect().peers['7'].pending
check(pending~=nil,'expired peer gets correlated query')
receive('1|s|1|b');tick()
check(not att(remote) and h.inspect().peers['7'].seq==100,'low uncorrelated restart state refused')
-- Even another known peer cannot answer the outstanding request.
ids={'7','8'};aids['8']=3;owners[3]='8';tick()
receive('1|s|1|b|'..pending,'8')
check(h.inspect().peers['7'].pending==pending,'wrong peer reply cannot consume pending')
receive('1|s|1|b|'..pending,'999')
check(h.inspect().peers['7'].pending==pending,'unknown sender reply refused')
tick(1600);receive('1|s|1|b|'..pending)
check(h.inspect().peers['7'].seq==100,'late correlated reply refused')
tick(500)
local second=h.inspect().peers['7'].pending
check(second and second~=pending,'retry uses a distinct request id')
receive('1|s|1|b|'..pending)
check(h.inspect().peers['7'].pending==second,'previous request reply refused')
receive('1|s|101|a')
check(h.inspect().peers['7'].pending==nil,'normal snapshot cancels recovery')
receive('1|s|1|b|'..second)
check(h.inspect().peers['7'].seq==101,'cancelled reply cannot roll back normal snapshot')
tick(7101);pending=h.inspect().peers['7'].pending
receive('1|s|1|b|'..pending);tick()
check(att(remote).model=='dynamics\\outfit\\helm_battle' and h.inspect().peers['7'].generation==pending,'correlated reply recovers same netid')
receive('1|s|999|a');receive('1|s|999|a|'..second);tick()
check(att(remote).model=='dynamics\\outfit\\helm_battle' and h.inspect().peers['7'].seq==1,'old high seq cannot cross generation fence')
receive('1|s|0|a|'..pending);receive('1|s|1|a|'..pending);tick()
check(h.inspect().peers['7'].key=='b','tagged stale and conflicting duplicates refused')
receive('1|s|2|0|'..pending)
check(not att(remote),'subsequent tagged unequip accepted')
-- Pending is cancelled on object replacement, even without a nil visibility tick.
tick(7101);local obsolete=h.inspect().peers['7'].pending
old=remote;destroy(old);remote=obj(2);tick()
local replacement=h.inspect().peers['7'].pending
check(replacement and replacement~=obsolete,'replacement cancels old pending and requests new state')
receive('1|s|1|a|'..obsolete);tick()
check(not att(remote),'pre-replacement reply cannot attach')
receive('1|s|1|a|'..replacement);tick();check(att(remote),'replacement accepts own current response')
tick(7101);obsolete=h.inspect().peers['7'].pending
ids={};tick();ids={'7'};tick();receive('1|s|1|b|'..obsolete);tick()
check(not att(remote) and h.inspect().peers['7'].generation==nil,'departure invalidates old generation and pending')
receive('1|s|100|a');tick();tick(7101)
local recovery_queries=count_packets('^1|q|%d+$')
for i=1,20 do tick(1000) end
check(count_packets('^1|q|%d+$')==recovery_queries+2 and h.inspect().peers['7'].attempts==3,'silent peer gets only three recovery attempts')
tick(10000);check(count_packets('^1|q|%d+$')==recovery_queries+2,'no endless queries after exhaustion')
receive('1|s|1|b');tick()
pending=h.inspect().peers['7'].pending
check(pending~=nil,'late low-seq activity opens a new bounded recovery round')
receive('1|s|1|b|'..pending);tick();check(att(remote),'late returning peer recovers after exhaustion')
-- Leave the original lifecycle checks with an ordinary fresh peer generation.
ids={};tick();ids={'7'};tick();receive('1|s|1|a');tick()

callbacks.on_before_level_changing();check(not att(a) and not att(remote),'level cleanup');tick();check(not att(a),'suspended until loaded')
callbacks.on_game_load();tick();check(att(a),'load resumes local state')
receive('1|s|2|b');tick();session=false;cleanup();check(not att(remote),'disconnect cleanup');tick();check(att(a),'solo local gear retained')
a.live=false;tick();check(not att(a),'local death');check(a.atts.foreign.keep and remote.atts.foreign.keep,'foreign attachments preserved')
-- The runtime only reads equipment and visuals; all mutation stubs are attachment-local.
check(a.v=='actors\\stalker_neutral\\stalker_neutral_1' and a.gear[7]=='novice_outfit','body and gear unchanged')
check(#errors==0,'no swallowed runtime errors');check(destroyed_calls==0,'no destroyed userdata calls including cleanup')

-- Local actor tracking also needs raw identity across destruction/replacement.
a.live=true;tick();check(att(a),'local actor restored before replacement')
destroy(a);local replacement_actor=obj(0);db.actor=replacement_actor;tick()
check(att(replacement_actor),'new local actor with reused ID attaches safely')
db.actor=nil;tick();check(not att(replacement_actor),'local actor absence clears live former prop')
db.actor=replacement_actor;tick();check(att(replacement_actor),'local actor return recreates own prop')
check(eq_calls==0,'no game_object __eq calls even inside production pcall')
check(destroyed_calls==0,'local and remote trackers never call destroyed userdata')
-- Two isolated environments, separate tables, one Lua VM and shared test time.
-- Both mod endpoints exchange their real payloads.
-- This is still a Lua contract test, not an engine or network observation.
local function endpoint(host,remote_id)
    local w={host=host,remote_id=remote_id,callbacks={},handlers={},queue={},history={},errors={},send_ok=true}
    w.actor=obj(0);w.avatar=obj(2);w.objects={[0]=w.actor,[2]=w.avatar}
    local env=setmetatable({}, {__index=_G});env._G=env;env.db={actor=w.actor}
    env.level={get_active_cam=function() return 2 end,object_by_id=function(id) return w.objects[id] end}
    env.RegisterScriptCallback=function(name,f) w.callbacks[name]=f end
    env.xrr_register_cleanup=function(f) w.cleanup=f end
    env.XrrIsHosted=function() return host end
    env.XrrIsConnected=function() return not host end
    env.printf=function(...) w.errors[#w.errors+1]={...} end
    local p={GetPeerCount=function() return 1 end,GetPeerNetidAt=function() return remote_id end,
        IsPeerHostAt=function() return remote_id=='7' end,GetPeerOutfitAt=function() return 'novice_outfit' end,
        PeerAvatarId=function() return 2 end,IsPlayerDummy=function(_,id) return id==2 end,
        PlayerDummyPeerNetid=function(_,id) return id==2 and remote_id or '0' end}
    env.XrrPlayers=function() return p end
    env.xrr_script_event={register=function(name,f) w.handlers[name]=f end,
        send=function(name,target,payload)
            assert(name=='trio:helmet')
            local packet={target=target,payload=payload}
            w.history[#w.history+1]=packet
            if w.send_ok then w.queue[#w.queue+1]=packet end
            return w.send_ok
        end}
    local function load(name)
        local m=setmetatable({}, {__index=env})
        setfenv(assert(loadfile('gamedata/scripts/'..name..'.script')),m)()
        env[name]=m;return m
    end
    load('trio_helmet_model');w.helmet=load('trio_helmet');w.helmet.on_game_start()
    return w
end
local function pump(host,peer)
    local function deliver(from,to)
        local packets=from.queue;from.queue={}
        for _,p in ipairs(packets) do
            check(p.target==nil or p.target==from.remote_id or (p.target=='host' and to.host),
                'endpoint targets only its intended peer')
            to.handlers['trio:helmet'](p.payload,from.host and 'host' or '8')
        end
        return #packets
    end
    for i=1,8 do
        if deliver(host,peer)+deliver(peer,host)==0 then return end
    end
    error('event exchange did not settle')
end
local host,peer=endpoint(true,'8'),endpoint(false,'7')
local function step(ms)
    t=t+(ms or 150);host.callbacks.actor_on_update();peer.callbacks.actor_on_update();pump(host,peer)
    t=t+150;host.callbacks.actor_on_update();peer.callbacks.actor_on_update();pump(host,peer)
end
step()
check(att(host.avatar) and att(peer.avatar),'host and peer exchange initial A')
peer.actor.gear[12]='helm_battle';step()
check(att(host.avatar).model=='dynamics\\outfit\\helm_battle','peer source B visible to host endpoint')
host.actor.gear[12]=nil;step()
check(not att(peer.avatar),'host source unequip visible to peer endpoint')
host.actor.gear[12]='helm_battle';step()
check(att(peer.avatar).model=='dynamics\\outfit\\helm_battle','host source B visible to peer endpoint')
peer.actor.gear[12]='helm_hardhat';step();peer.actor.gear[12]='helm_battle';step()
local old_payload
for _,p in ipairs(peer.history) do if p.target==nil then old_payload=p.payload end end
local previous_seq=host.helmet.inspect().peers['8'].seq
check(previous_seq>1,'endpoint restart starts below previous sequence')
peer=endpoint(false,'7');peer.actor.gear[12]='helm_hardhat'
step(7101)
local remote_state=host.helmet.inspect().peers['8']
check(remote_state.generation and remote_state.seq==1 and att(host.avatar).model=='dynamics\\outfit\\helm_hardhat',
    'actual q and correlated s recover restarted peer endpoint')
host.handlers['trio:helmet'](old_payload,'8');step()
check(host.helmet.inspect().peers['8'].seq==1 and att(host.avatar).model=='dynamics\\outfit\\helm_hardhat',
    'late pre-restart high sequence rejected after real exchange')
peer.actor.gear[12]='helm_battle';step()
check(host.helmet.inspect().peers['8'].seq==2 and att(host.avatar).model=='dynamics\\outfit\\helm_battle',
    'sender retains request generation for later targeted updates')
-- Lose the sender's subscription a second time, with the observer still bound.
peer=endpoint(false,'7');peer.actor.gear[12]=nil;step(7101)
check(host.helmet.inspect().peers['8'].generation~=remote_state.generation and not att(host.avatar),
    'recovery works after sender loses established generation again')
-- Exercise the same recovery in the opposite direction, host source -> peer.
host.actor.gear[12]='helm_hardhat';step();host.actor.gear[12]='helm_battle';step()
check(peer.helmet.inspect().peers['7'].seq>1,'peer observer remembers high host sequence')
host=endpoint(true,'8');host.actor.gear[12]='helm_hardhat';step(7101)
check(peer.helmet.inspect().peers['7'].generation and peer.helmet.inspect().peers['7'].seq==1
    and att(peer.avatar).model=='dynamics\\outfit\\helm_hardhat','host restart recovers at peer observer')
host.actor.gear[12]='helm_battle';step()
check(att(peer.avatar).model=='dynamics\\outfit\\helm_battle','tagged host change reaches peer observer')
host.callbacks.on_before_level_changing();pump(host,peer)
check(not att(peer.avatar),'tagged lifecycle off clears subscribed observer immediately')
check(#host.errors==0 and #peer.errors==0,'both endpoint callbacks complete without swallowed errors')

check(eq_calls==0,'two endpoint exchanges never call game_object __eq')
check(destroyed_calls==0,'no destroyed userdata calls after all endpoint checks')
print('helmets '..n..' checks PASS; game_object_eq_calls='..eq_calls..'; destroyed_calls='..destroyed_calls)
