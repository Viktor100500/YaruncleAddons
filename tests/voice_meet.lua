local now,talk,voice,visible,enemy=0,false,false,true,false
local events,checks={},0
local function eq(a,b,msg)checks=checks+1;assert(a==b,(msg or '')..': '..tostring(a)..' ~= '..tostring(b))end
function time_global()return now end
local function who(id)return {id=function()return id end,alive=function()return true end,is_talking=function()return talk end}end
local actor,peer=who(0),who(11)
local npc={id=function()return 5 end,alive=function()return true end,see=function()return visible end,is_talking=function()return talk end,best_enemy=function()return enemy and actor or nil end}
db={actor=actor,storage={}}
level={object_by_id=function(id)return id==11 and peer or actor end}
state_mgr={is_npc_in_combat=function()return enemy end}
trio_voice={is_speaking=function()return voice end}
local callbacks={};function RegisterScriptCallback(n,f)callbacks[n]=f end
sound_theme={theme={}}
for _,s in ipairs({'meet_hello','meet_stop','meet_wait','meet_hide_weapon','quest'})do sound_theme.theme[s]={section=s,delay_sound=s=='meet_wait' and 15000 or 0,npc={[5]={max=5}}}end
local busy,fail_sound=false,false
xr_sound={sound_table={}}
xr_sound.set_sound_play=function(id,theme)
 if fail_sound then error('sound failure')end
 if busy then return nil end
 events[#events+1]={theme=theme,delay=sound_theme.theme[theme].delay_sound}
 xr_sound.sound_table[id]=sound_theme.theme[theme]
 return nil -- real NPC API has no snd_obj
end
local condition_count=0
xr_logic={pick_section_from_condlist=function(who,npc,cond)condition_count=condition_count+1;return cond[1],nil,'tail'end}
local hello_theme='meet_stop';local fail_update=false;local far_theme='meet_wait'
local m={npc=npc,a={close_snd_hello={'meet_stop'}},current_distance=nil,hello_passed=false}
db.storage[5]={meet={meet_manager=m}}
xr_meet={Cmeet_manager={update=function(mm)
 if mm.__stimer and now<mm.__stimer then return 'throttled' end
 mm.__stimer=now+500
 if fail_update then error('update failure')end
 if mm.current_distance=='close' and not mm.hello_passed then
  mm.hello_passed=true
  local snd,none,tail=xr_logic.pick_section_from_condlist(actor,npc,mm.a.close_snd_hello)
  eq(none,nil,'picker nil preserved');eq(tail,'tail','picker tail preserved');xr_sound.set_sound_play(5,snd)
 end
 return 'updated'
end,update_state=function(mm)if far_theme then return xr_sound.set_sound_play(5,far_theme)end end}}
local mod={};setmetatable(mod,{__index=_G});local f=assert(loadfile('gamedata/scripts/trio_voice_meet.script'));setfenv(f,mod);f();mod.on_game_start();callbacks.actor_on_first_update()
local function tick(dt)now=now+(dt or 500);xr_sound.sound_table[5]=nil;xr_meet.Cmeet_manager.update(m);xr_meet.Cmeet_manager.update_state(m)end
local function advance(seconds)for i=1,seconds*2 do tick()end end
local function count(theme)local n=0;for _,e in ipairs(events)do if e.theme==theme then n=n+1 end end;return n end
-- Far contact does not accrue silence. Normal close greeting becomes hello exactly once.
m.current_distance='far';advance(30);eq(count('meet_wait'),0,'far silence')
m.current_distance='close';tick();eq(count('meet_hello'),1,'normal hello');eq(count('meet_stop'),0,'instant stop removed');eq(condition_count,1,'one condlist eval')
advance(14);eq(count('meet_stop'),0,'14 seconds');talk=true;advance(10);talk=false;callbacks.actor_on_leave_dialog();advance(14);eq(count('meet_stop'),0,'14 after dialog');advance(2);eq(count('meet_stop'),1,'delayed stop');advance(20);eq(count('meet_stop'),1,'no repeat');eq(count('meet_wait'),0,'one reminder channel')
-- Full O story duration resets silence, not just its opening.
voice=true;advance(45);voice=false;advance(14);eq(count('meet_stop'),1,'story reset');advance(2);eq(count('meet_stop'),2,'after story')
-- Occupied NPC does not consume reminder or greeting.
talk=true;tick();talk=false;busy=true;advance(16);eq(count('meet_stop'),2,'busy refusal');busy=false;tick();eq(count('meet_stop'),3,'retry accepted nil return')
m.hello_passed=false;busy=true;tick();local n=count('meet_hello');busy=false;tick();eq(count('meet_hello'),n+1,'busy hello retried');advance(14);eq(count('meet_stop'),3,'hello restarted pause')
-- Leaving, focus change, unload and combat all reset. Greeting flags are not rewritten.
visible=false;advance(20);visible=true;tick();advance(14);eq(count('meet_stop'),3,'leave reset');advance(2);eq(count('meet_stop'),3,'old stop discarded');eq(count('meet_wait'),1,'new ordinary contact')
XrrHosting=true;XrrPeerCount=1;m.xrr_focus_id=11;tick();advance(14);eq(count('meet_wait'),1,'peer reset');advance(2);eq(count('meet_wait'),2,'peer ordinary wait');eq(events[#events].delay,0,'no second native delay');eq(sound_theme.theme.meet_wait.delay_sound,15000,'native delay restored')
tick(90000);eq(count('meet_wait'),2,'no unloaded credit');advance(15);eq(count('meet_wait'),3,'new pause after gap')
enemy=true;advance(20);enemy=false;tick();advance(14);eq(count('meet_wait'),3,'combat reset');advance(2);eq(count('meet_wait'),4,'post combat')
-- Sound errors restore theme delay and context. Retrying is possible after failure.
callbacks.actor_on_leave_dialog();advance(14);fail_sound=true;eq(pcall(function()tick(1000)end),false,'sound error');eq(sound_theme.theme.meet_wait.delay_sound,15000,'delay error restored');fail_sound=false;tick();eq(count('meet_wait'),5,'retry after error')
-- Explicit profiles are untouched even at far range; no repeated effect evaluation.
m.a.meet_section='custom';db.storage[5].ini={r_string_ex=function(_,_,key)return key=='close_snd_hello' and 'quest' or nil end};m.current_distance='far';tick();eq(count('meet_wait'),6,'explicit far preserved')
db.storage[5].ini=nil;m.a.meet_section=nil
local picker=xr_logic.pick_section_from_condlist;fail_update=true;eq(pcall(function()tick()end),false,'update error');eq(xr_logic.pick_section_from_condlist,picker,'picker restored on error');fail_update=false
local old=xr_meet.Cmeet_manager.update;mod.on_game_start();mod.install();eq(xr_meet.Cmeet_manager.update,old,'idempotent');eq(m.hello_passed,true,'native seed preserved')
-- A manager update without a real far_snd request must never manufacture a line.
mod.reset();m.current_distance='close';far_theme=nil;local total=#events;advance(40);eq(#events,total,'nil far_snd no autonomous request')
far_theme='quest';advance(20);eq(count('meet_wait'),6,'other topic not replaced')
far_theme='meet_hide_weapon';local waits=count('meet_wait');advance(20);eq(count('meet_wait'),waits,'weapon request not ordinary wait');eq(events[#events].theme,'meet_hide_weapon','weapon theme preserved')
-- An outgoing xrr client must remain entirely native, with no local NPC timer.
XrrSessionActive=true;XrrHosting=false;far_theme='meet_wait';tick();eq(count('meet_wait'),waits+1,'outgoing peer untouched')
XrrSessionActive=false;XrrHosting=true
-- Luabind game objects can expose distinct wrappers for the same numeric ID.
-- Their equality operator is not exported: none of the affected paths may call it.
mod.reset();XrrSessionActive=false;XrrHosting=false;far_theme='meet_wait'
local eq_calls=0
local throws={__eq=function()eq_calls=eq_calls+1;error('game_object __eq must not be called')end}
local function wrapper(obj)local copy={};for k,v in pairs(obj)do copy[k]=v end;return setmetatable(copy,throws)end
npc=wrapper(npc);m.npc=wrapper(npc);m.current_distance='close';m.hello_passed=false
local hello_before=count('meet_hello');tick();eq(count('meet_hello'),hello_before+1,'different wrappers same NPC id greet')
local theme_meta={__eq=throws.__eq}
for _,t in pairs(sound_theme.theme)do setmetatable(t,theme_meta)end
callbacks.actor_on_leave_dialog();advance(16);eq(eq_calls,0,'no userdata equality dispatch')
xr_sound.sound_table[5]=sound_theme.theme.meet_stop
eq(pcall(function()xr_sound.set_sound_play(5,'meet_hello')end),true,'distinct theme wrappers use raw identity')
local saved_picker_npc=npc;npc=nil;m.hello_passed=false;eq(pcall(tick),true,'nil picker NPC guarded');npc=saved_picker_npc
eq(eq_calls,0,'nil and distinct wrappers never invoke eq')
print('voice_meet PASS checks='..checks)
