time_global=function() return 0 end
assert(loadfile(arg[1] or 'gamedata/scripts/trio_furniture_motion.script'))()
local obj={id=function() return 17 end}
local t=assert(acquire(obj)); assert(occupied(obj)); assert(not acquire(obj))
assert(is_held(t)); assert(release(t)); assert(not occupied(obj)); assert(not release(t))
local t2=assert(acquire(obj)); assert(not release(t)); assert(is_held(t2)); release(t2)
assert(clips('chair').idle=='loophole_animpoint_sit_normal_visual'); assert(clips('bed').idle=='sleep_idle_0')
assert(clips('chair').enter=='lead_0_sit_down_0' and clips('chair').exit=='lead_0_stand_up_0')
assert(clips('bed').enter_before=='idle_0_to_sit_0' and clips('bed').enter_before_sec==51/30)
assert(clips('bed').enter=='sit_to_sleep_0' and clips('bed').exit=='sleep_to_sit_0')
assert(clips('bed').exit_sec==121/30 and clips('bed').exit_after=='sit_0_to_idle_0' and clips('bed').exit_after_sec==21/30)
local c=clips('chair'); c.idle='bad'; assert(clips('chair').idle~='bad')
print('furniture_motion PASS: ownership, cancellation release, stale token, clips')
local now=0; local vars={}; local handlers={}; local callbacks={}
time_global=function() return now end
XrrIsHosted=function() return true end; XrrIsClient=function() return false end; XrrIsHost=function() return true end
local pos={distance_to=function() return 1 end}
-- Only beds still require an exclusive host grant. Chair cases use furniture_pt3.lua.
obj.section=function() return "placeable_bed_1" end
obj.position=function() return pos end
local actor={id=function() return 1 end,alive=function() return true end,position=function() return pos end}
db={actor=actor}; level={object_by_id=function() return obj end}
se_load_var=function(id,_,key) return vars[id] end
xrr_use_intent={host_bridge=function(id,key,value) vars[id]=value end,register=function(k,v) handlers[k]=v end,requester_avatar=function() return actor end}
RegisterScriptCallback=function(k,v) callbacks[k]=v end
local health=1
XrrPlayers=function() return {GetPeerCount=function() return 2 end,
 GetPeerNetidAt=function(_,i) return i==1 and 'peer' or 'other' end,
 GetPeerHealthAt=function() return health end} end
on_game_start()
local a=assert(acquire(obj)); assert(is_held(a)==true); assert(occupied(obj)); assert(release(a)); assert(vars[17]=='')
handlers['trio:furniture'](17,0,'late','peer')
handlers['trio:furniture'](17,1,'late','peer'); assert(vars[17]=='')
handlers['trio:furniture'](17,1,'first','peer'); assert(vars[17]=='peer:first|1')
handlers['trio:furniture'](17,1,'second','other'); assert(vars[17]=='peer:first|1')
handlers['trio:furniture'](17,0,'first','other'); assert(vars[17]=='peer:first|1')
handlers['trio:furniture'](17,0,'first','peer')
handlers['trio:furniture'](17,1,'new','peer'); assert(vars[17]=='peer:new|1')
handlers['trio:furniture'](17,0,'first','peer'); assert(vars[17]=='peer:new|1')
health=0; callbacks.actor_on_update(); assert(vars[17]=='')
print('furniture_motion host PASS: serialized ownership, pending cancel tombstone, foreign release, death cleanup')

health=1; actor.alive=function() return true end
XrrIsHosted=function() return false end
XrrIsConnected=function() return true end
XrrIsClient=function() return true end
XrrNet=function() return {GetMySNETID=function() return 'client' end} end
local sent={}
xrr_use_intent.request=function(t) sent[#sent+1]=t end
vars[17]='stale-save:old|5'
assert(not occupied(obj), 'saved bridge must not disable the menu')
vars[17]='peer:live|6'
assert(occupied(obj), 'changed revision proves a live remote lease')
now=now+7001
assert(not occupied(obj), 'expired bridge must not keep pickup disabled')
local pending=assert(acquire(obj)); assert(is_held(pending)==nil)
assert(sent[#sent].state==1); assert(release(pending)); assert(sent[#sent].state==0)
local fresh=assert(acquire(obj)); assert(fresh.nonce~=pending.nonce)
vars[17]='client:'..pending.nonce; assert(is_held(fresh)==nil)
assert(not release(pending)); assert(is_held(fresh)==nil)
vars[17]='client:'..fresh.nonce; assert(is_held(fresh)==true)
vars[17]=''; assert(is_held(fresh)==false); release(fresh)
print('furniture_motion client PASS: connected non-host, saved bridge, delayed grant/release, revocation')

XrrIsClient=function() return false end
handlers['trio:furniture'](17,1,'disconnect','peer'); assert(vars[17]=='peer:disconnect|1')
health=0; callbacks.actor_on_update(); assert(vars[17]=='')
health=1; handlers['trio:furniture'](17,1,'gone','peer')
level.object_by_id=function() return nil end
callbacks.actor_on_update(); assert(vars[17]=='')
level.object_by_id=function() return obj end
handlers['trio:furniture'](17,1,'timeout','peer'); now=now+8000
callbacks.actor_on_update(); assert(vars[17]=='')
handlers['trio:furniture'](17,1,'zero',0); assert(vars[17]=='')
print('furniture_motion cleanup PASS: disconnected/dead peer, missing object, expired start, zero sender')

-- Session loss and a same-actor reload clear reservations and observations.
XrrIsHosted=function() return false end
XrrIsConnected=function() return false end
XrrIsClient=function() return false end
callbacks.actor_on_update()
assert(not occupied(obj))
XrrIsHosted=function() return true end
local before_load=assert(acquire(obj)); assert(is_held(before_load))
callbacks.actor_on_first_update()
assert(not occupied(obj) and not is_held(before_load) and vars[17]=='')
XrrIsClient=function() return true end
XrrIsHosted=function() return false end
vars[17]='peer:old|9'; assert(not occupied(obj))
vars[17]='peer:old|10'; assert(occupied(obj))
XrrIsClient=function() return false end
XrrIsConnected=function() return false end
assert(not occupied(obj))
print('furniture_motion recovery PASS: live revision, stale load, expiry and offline protection')
