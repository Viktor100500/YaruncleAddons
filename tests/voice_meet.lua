local now,talk,voice,visible,enemy=0,false,false,true,false
local distance,wounded,greet_far=1.6,false,false
local events,checks={},0
local function eq(a,b,msg)checks=checks+1;assert(a==b,(msg or '')..': '..tostring(a)..' ~= '..tostring(b))end
function time_global()return now end
local function who(id)return {id=function()return id end,alive=function()return true end,is_talking=function()return talk end}end
local actor,peer=who(0),who(11)
function actor:position()return {}end
function peer:position()return {}end
local npc={id=function()return 5 end,alive=function()return true end,see=function()return visible end,is_talking=function()return talk end,best_enemy=function()return enemy and actor or nil end}
function npc:position()return {distance_to=function()return distance end}end
xr_wounded={is_wounded=function()return wounded end}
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
local nested_foreign=false;local foreign_cond={'quest'};local foreign_result
local m={npc=npc,a={close_snd_hello={'meet_stop'},close_snd_distance={'3'}},current_distance=nil,hello_passed=false}
db.storage[5]={meet={meet_manager=m}}
xr_meet={Cmeet_manager={update=function(mm)
 if mm.__stimer and now<mm.__stimer then return 'throttled' end
 mm.__stimer=now+500
 if fail_update then error('update failure')end
 if nested_foreign then
  local cond=nested_foreign==true and foreign_cond or mm.a.close_snd_hello
  local who=nested_foreign=='missing' and {} or {id=0}
  foreign_result={xr_logic.pick_section_from_condlist(who,{id=5},cond)}
 end
 local sender=greet_far and XrrHosting and XrrPeerCount and XrrPeerCount>0 and mm.xrr_focus_id==11 and peer or actor
 if greet_far then xr_logic.pick_section_from_condlist(sender,npc,mm.a.close_snd_distance)end
 if (mm.current_distance=='close' or greet_far and mm.current_distance=='far') and not mm.hello_passed then
  mm.hello_passed=true
  local snd,none,tail=xr_logic.pick_section_from_condlist(sender,npc,mm.a.close_snd_hello)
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
-- A real 1.16 s hello must finish before the 15 s silence window starts.
-- This also covers acceptance before contacts exist and a refused/retried hello.
mod.reset();XrrSessionActive=false;XrrHosting=false;visible=true;enemy=false;talk=false;voice=false
m.current_distance='close';m.hello_passed=false;m.__stimer=nil;busy=false;fail_sound=false
xr_sound.sound_table[5]=nil
local hello_ends,reminder_ends
local hello=sound_theme.theme.meet_hello
function hello:is_playing()return hello_ends and now<hello_ends end
local dispatch=xr_sound.set_sound_play
xr_sound.set_sound_play=function(id,theme,...)
 local before=xr_sound.sound_table[id];local result=dispatch(id,theme,...)
 local after=xr_sound.sound_table[id]
 if not rawequal(before,after) and rawequal(after,sound_theme.theme[theme])then
  if theme=='meet_hello'then hello_ends=now+1160 end
  if theme=='meet_stop' or theme=='meet_wait'then reminder_ends=now+3000 end
 end
 return result
end
local function sound_tick(t)
 now=t;local current=xr_sound.sound_table[5]
 local playing=rawequal(current,hello) and hello_ends and now<hello_ends
 if not playing and reminder_ends and now<reminder_ends then playing=true end
 if not playing then xr_sound.sound_table[5]=nil end
 xr_meet.Cmeet_manager.update(m);xr_meet.Cmeet_manager.update_state(m)
end
local stops_before=count('meet_stop')
sound_tick(0);eq(count('meet_stop'),stops_before,'accepted hello before first contact observation')
for t=500,15000,500 do sound_tick(t)end
eq(count('meet_stop'),stops_before,'long hello leaves 14 real seconds for O')
voice=true;sound_tick(15160);sound_tick(15500);sound_tick(16000)
voice=false;sound_tick(16760)
for t=17000,31000,500 do sound_tick(t)end
sound_tick(31759);eq(count('meet_stop'),stops_before,'14999 ms after actual O end')
sound_tick(31760);eq(count('meet_stop'),stops_before+1,'15 seconds after actual O end')
for t=32260,92260,500 do sound_tick(t)end
eq(count('meet_stop'),stops_before+1,'own complaint never re-arms itself')
-- No greeting_hint is active during the retry; its accepted theme still needs a token.
mod.reset();m.hello_passed=false;m.__stimer=nil;xr_sound.sound_table[5]=nil;reminder_ends=nil
busy=true;sound_tick(100000);busy=false;sound_tick(100500)
local retry_before=count('meet_stop')
for t=101000,115500,500 do sound_tick(t)end
eq(count('meet_stop'),retry_before,'retry also measures silence after the long hello ends')
-- A still-playing greeting cannot leak a reminder through update_state before observe.
mod.reset();m.hello_passed=false;m.__stimer=nil;xr_sound.sound_table[5]=nil
sound_tick(200000);hello_ends=220000
for t=200500,215000,500 do sound_tick(t)end
eq(count('meet_stop'),retry_before,'active hello blocks original state request')

-- A nested stock call may carry an ALife server object's numeric id.
-- A foreign condlist must preserve every result and never be inspected as this greeting.
local saved_condition_count=condition_count;nested_foreign=true
local foreign_ok,foreign_error=pcall(function()tick()end)
if not foreign_ok then print('FOREIGN_CONDLIST counterexample '..tostring(foreign_error))end
eq(foreign_ok,true,'foreign server numeric id in active scoped picker')
eq(foreign_result[1],'quest','foreign result preserved')
eq(foreign_result[2],nil,'foreign nil preserved')
eq(foreign_result[3],'tail','foreign tail preserved')
eq(condition_count,saved_condition_count+1,'foreign condlist evaluated once')
nested_foreign='same';local numeric_ok=pcall(function()tick()end)
eq(numeric_ok,true,'matching condlist accepts numeric who/npc ids')
eq(foreign_result[1],'meet_hello','matching server representation uses client greeting availability')
eq(foreign_result[2],nil,'numeric-id nil preserved');eq(foreign_result[3],'tail','numeric-id tail preserved')
nested_foreign='missing';local missing_ok=pcall(function()tick()end)
eq(missing_ok,true,'missing caller id safely ignored')
eq(foreign_result[1],'meet_stop','missing caller retains stock result')
nested_foreign=false;eq(eq_calls,0,'foreign numeric-id object avoids userdata eq')

-- A native unarmed greeting is selected within the sound radius while still far.
-- Its accepted token or busy retry must cross only the same continuous approach.
local function begin_far(initial_busy,stock_choice)
 mod.reset();XrrSessionActive=false;XrrHosting=false;XrrPeerCount=0;m.xrr_focus_id=nil
 visible=true;enemy=false;wounded=false;talk=false;voice=false;greet_far=true;distance=2.5
 busy=initial_busy;hello_ends=nil;reminder_ends=nil;xr_sound.sound_table[5]=nil
 m.a={close_snd_hello={stock_choice or 'meet_hello'},close_snd_distance={'3'}}
 m.current_distance='far';m.hello_passed=false;m.__stimer=nil
end
begin_far(false)
local far_hellos,far_waits=count('meet_hello'),count('meet_wait')
local ordinary_stops=count('meet_stop')
sound_tick(0);eq(count('meet_stop'),ordinary_stops,'unarmed far hello never immediate stop');m.current_distance='close';distance=1.6
for t=500,16000,500 do sound_tick(t)end
eq(count('meet_hello'),far_hellos+1,'far accepted hello survives close without duplicate')
eq(count('meet_wait'),far_waits,'far hello ends before the close silence window')
sound_tick(16500);eq(count('meet_wait'),far_waits+1,'full silence after far selected hello')
for t=17000,40000,500 do sound_tick(t)end
eq(count('meet_wait'),far_waits+1,'far selected hello does not re-arm complaint')
begin_far(true);far_hellos=count('meet_hello');far_waits=count('meet_wait')
sound_tick(0);m.current_distance='close';distance=1.6;sound_tick(500)
busy=false;sound_tick(1000);eq(count('meet_stop'),ordinary_stops,'unarmed busy retry never immediate stop')
for t=1500,17000,500 do sound_tick(t)end
eq(count('meet_hello'),far_hellos+1,'busy native far hello retried once after close')
eq(count('meet_wait'),far_waits,'busy far hello retry owns its full silence window')
sound_tick(17500);eq(count('meet_wait'),far_waits+1,'one complaint after busy far hello ends')
-- A proxy owns its own captured radius and greeting; it uses the same end clock.
for _,initial_busy in ipairs({false,true})do
 begin_far(initial_busy);XrrHosting=true;XrrPeerCount=1;m.xrr_focus_id=11
 far_hellos=count('meet_hello');far_waits=count('meet_wait')
 sound_tick(0);m.current_distance='close';distance=1.6;sound_tick(500)
 busy=false
 for t=1000,17000,500 do sound_tick(t)end
 eq(count('meet_hello'),far_hellos+1,'proxy far greeting exactly once busy='..tostring(initial_busy))
 if initial_busy then eq(count('meet_wait'),far_waits,'proxy busy greeting holds its full pause')end
 sound_tick(17500);eq(count('meet_wait'),far_waits+1,'proxy reminder after actual hello end')
end
-- A selected stop guard remains separate: far time is never credited.
begin_far(false,'meet_stop');local far_stops=count('meet_stop')
for t=0,20000,500 do sound_tick(t)end
eq(count('meet_stop'),far_stops,'no silence credit or complaint while far')
m.current_distance='close';distance=1.6
for t=20500,35000,500 do sound_tick(t)end
eq(count('meet_stop'),far_stops,'far elapsed time cannot shorten close pause')
sound_tick(35500);eq(count('meet_stop'),far_stops+1,'fresh pause from entering close')
-- Every loss invalidates the busy greeting, deferred stop and old contact clock.
for _,reason in ipairs({'visibility','radius','focus','profile','combat','wounded','gap','leave'})do
 begin_far(true,'meet_stop');local hs,ss,ws=count('meet_hello'),count('meet_stop'),count('meet_wait')
 sound_tick(0)
 if reason=='visibility'then visible=false
 elseif reason=='radius'then distance=3.5
 elseif reason=='focus'then XrrHosting=true;XrrPeerCount=1;m.xrr_focus_id=11
 elseif reason=='profile'then m.a={close_snd_hello={'meet_stop'},close_snd_distance={'3'}}
 elseif reason=='combat'then enemy=true
 elseif reason=='wounded'then wounded=true
 elseif reason=='leave'then m.current_distance=nil end
 local broken_at=reason=='gap' and 2000 or 500;sound_tick(broken_at)
 visible=true;distance=1.6;enemy=false;wounded=false;busy=false;m.current_distance='close'
 sound_tick(broken_at+500)
 for t=broken_at+1000,broken_at+16500,500 do sound_tick(t)end
 eq(count('meet_hello'),hs,'interrupted far retry discarded '..reason)
 eq(count('meet_stop'),ss,'interrupted deferred stop discarded '..reason)
 eq(count('meet_wait'),ws+1,'fresh native close request only '..reason)
end
greet_far=false

print('voice_meet PASS checks='..checks)
