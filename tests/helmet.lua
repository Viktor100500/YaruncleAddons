-- Functional contract, not a game/network/geometry simulation claim.
local t,cam,session=10000,2,true
local callbacks,handlers,sent,objects,cleanup={},{},{},{},nil
local owners={[2]="7"};local aids={}
local ids={"7"};local visible=true;local outfit="novice_outfit"
function time_global() return t end
local errors,destroyed_calls={},0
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
    function a:get_default_shaders(hud)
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
    a.atts.foreign={keep=true};objects[id]=a;return a
end
local a=obj(0);local remote=obj(2)
db={actor=a};local camera={x=0,y=1.7,z=-2}
function device() return {cam_pos=camera} end
level={get_active_cam=function() return cam end,object_by_id=function(id) return objects[id] end}
function system_ini()
 return {r_string=function(_,s,k)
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
 assert(n=="trio:helmet");sent[#sent+1]={target=target,payload=payload};return true end}
local function module(n)
 local e=setmetatable({},{__index=_G});setfenv(assert(loadfile("gamedata/scripts/"..n..".script")),e)();_G[n]=e;return e
end
module("trio_helmet_model");local h=module("trio_helmet");h.on_game_start()
local n=0
local function check(x,msg) assert(x,msg);n=n+1 end
local function tick(ms) t=t+(ms or 150);callbacks.actor_on_update() end
local function receive(s,sender) handlers['trio:helmet'](s,sender or 'host') end
local function att(o) return o.atts.trio_helmet_world end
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
-- Local A/B/off, unchanged body/foreign props, idempotence and real slot reads.
tick();check(att(a).model=='dynamics\\outfit\\helm_hardhat' and att(a).scale==1.25,'A')
local added=a.added;tick();check(a.added==added,'stable update does not reattach')
check(att(a).rot[1]==0 and att(a).rot[2]==-5 and att(a).rot[3]==-90,'head-local XYZ rotation')
check(math.abs(att(a).pos[1]-.004431102143)<1e-10,'head-local translation')
a.gear[12]='helm_battle';tick();check(att(a).model=='dynamics\\outfit\\helm_battle' and att(a).scale==1.32,'B')
a.gear[12]=nil;tick();check(not att(a) and a.atts.foreign.keep,'unequip only own prop')
a.gear[12]='helm_hardhat';cam=0;camera={x=0,y=1.73,z=.07};tick();check(not att(a),'real first person')
-- Pose uses cam0 but an external camera; no coupling to pose/camera mutations.
camera={x=0,y=.9,z=-1.85};tick();check(att(a),'external pose camera with cam0')
camera={x=0,y=1.73,z=.07};tick();check(not att(a),'return to first person')
cam=2;tick();a.v='actors\\stalker_neutral\\other';tick();check(not att(a),'visual swap clears')
a.v='actors\\stalker_neutral\\stalker_neutral_1';tick();check(att(a),'supported visual restore')
a.gear[7]='novice_outfit_camo';tick();check(not att(a),'same visual wrong outfit refused');a.gear[7]='novice_outfit'
-- Remote state before visibility, canonical host sender and late appearance.
visible=false;receive('1|s|10|a');tick();check(not att(remote),'snapshot before visibility retained')
visible=true;tick();check(att(remote).model=='dynamics\\outfit\\helm_hardhat','late visibility')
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
tick();check(not att(remote),'same peer replacement waits for fresh snapshot')
check(trio_helmet_model.inspect(remote).key=='0','new object cannot inherit cached inspect key')
receive('1|s|13|b');tick();check(att(remote),'same peer replacement accepts fresh state')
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
callbacks.on_before_level_changing();check(not att(a) and not att(remote),'level cleanup');tick();check(not att(a),'suspended until loaded')
callbacks.on_game_load();tick();check(att(a),'load resumes local state')
receive('1|s|2|b');tick();session=false;cleanup();check(not att(remote),'disconnect cleanup');tick();check(att(a),'solo local gear retained')
a.live=false;tick();check(not att(a),'local death');check(a.atts.foreign.keep and remote.atts.foreign.keep,'foreign attachments preserved')
-- The runtime only reads equipment and visuals; all mutation stubs are attachment-local.
check(a.v=='actors\\stalker_neutral\\stalker_neutral_1' and a.gear[7]=='novice_outfit','body and gear unchanged')
check(#errors==0,'no swallowed runtime errors');check(destroyed_calls==0,'no destroyed userdata calls including cleanup')
print('helmets '..n..' checks PASS')
