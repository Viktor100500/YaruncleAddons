-- Real reactions module, engine-only stubs; no game launch or networking.
local failures,total=0,0
local function check(name,ok)
 total=total+1;if not ok then failures=failures+1 end
 print((ok and "PASS " or "FAIL ")..name)
end
local clock=1000
local E=setmetatable({}, {__index=_G});E._G=E
E.time_global=function() return clock end
local logs={}
E.printf=function(fmt,...) logs[#logs+1]=string.format(fmt,...) end
E.XrrSessionActive=true;E.XrrHosting=true
local equality_calls=0
local wrapper_mt={__eq=function()
 equality_calls=equality_calls+1
 error("No such operator [__eq] defined in class [game_object]")
end}
local function object(id,x)
 local o={dead=false,enemy=false,combat=false,talking=false,sounds=0,x=x}
 function o:id() return id end
 function o:alive() return not self.dead end
 function o:best_enemy() return self.enemy and {} or nil end
 function o:is_talking() return self.talking end
 function o:active_sound_count() return self.sounds end
 function o:character_community() return "actor_stalker" end
 function o:position() return {x=self.x,distance_to_sqr=function(p,q) return (p.x-q.x)^2 end} end
 return setmetatable(o,wrapper_mt)
end
local actor=object(0,0);local peer=object(50,0);local connected=true;local npc=object(10,4);local far=object(11,30)
E.db={actor=actor,storage={[10]={object=npc},[11]={object=far}}}
E.level={object_by_id=function(id) return id==50 and peer or nil end}
E.IsStalker=function(o) return o:id()~=actor:id() and o:id()~=peer:id() end
E.IsWounded=function(o) return o.wounded end
E.state_mgr={is_npc_in_combat=function(o) return o.combat end}
E.game_object={enemy=2}
E.character_community=function() return "stalker" end
E.game_relations={is_factions_enemies=function() return false end,get_npcs_relation=function(o) return o.hostile and 2 or 0 end}
local joke={class_id="npc_sound",npc={[10]={},[11]={}}}
local music={class_id="npc_sound",npc={[10]={},[11]={}}}
-- Lua-class themes must also bypass overloaded equality, including a rejected
-- theme returned by a modded sound path rather than the requested reference.
local theme_mt={__eq=function() error("No such operator [__eq] defined in class [npc_sound]") end}
setmetatable(joke,theme_mt);setmetatable(music,theme_mt)
E.sound_theme={theme={reac_joke=joke,reac_music=music}}
local calls={}
E.xr_sound={sound_table={},set_sound_play=function(id,name)
 calls[#calls+1]={id=id,name=name};E.xr_sound.sound_table[id]=E.sound_theme.theme[name]
 -- Stock npc themes can return nil even when successfully accepted.
end}
E.XrrPlayers=function() return {IsPlayerDummy=function() return false end,PeerAvatarId=function(_,sender) return connected and sender=="123" and 50 or -1 end} end
E.getFS=function() return {exist=function(_,_,key) return key=="music\\guitar_1.ogg" and {} or nil end} end
E.sound_object=setmetatable({}, {__call=function() return {length=function() return 4000 end} end})
local handlers,cbs,sent={},{},{}
E.xrr_script_event={register=function(name,f) handlers[name]=f end,send=function(name,target,payload) sent[#sent+1]={target=target,payload=payload} end}
E.RegisterScriptCallback=function(name,f) cbs[name]=f end
E.trio_actions_sync={begin=function() end,finish=function() end}
E.guitar_anim={play_guitar=function() E.sound_object("music\\guitar_1") end,holster_guitar=function() end,restore=function() end}
local f=assert(loadfile("gamedata/scripts/trio_voice_reactions.script"));setfenv(f,E);f();E.on_game_start();cbs.actor_on_first_update()
local function reset() logs={};connected=true;E.XrrPeerWorldOrphaned=false;calls={};E.xr_sound.sound_table={};npc.enemy=false;npc.combat=false;npc.hostile=false;npc.wounded=false;npc.talking=false;npc.sounds=0;E.XrrHosting=true;cbs.on_game_load() end
local eq_ok,eq_error=pcall(function() return actor==npc end)
check("обёртки воспроизводят реальный отказ __eq",not eq_ok and tostring(eq_error):find("No such operator",1,true)~=nil)
E.voice_finished(actor)
check("штатный reac_joke только ближайшему подходящему NPC",#calls==1 and calls[1].id==10 and calls[1].name=="reac_joke")
E.voice_finished(actor)
check("занятый NPC не прерывается",#calls==1)
for _,flag in ipairs({"enemy","combat","hostile","wounded","talking"}) do
 reset();npc[flag]=true;E.voice_finished(actor);check("пропуск NPC: "..flag,#calls==0)
end
reset();E.XrrHosting=false;E.voice_finished(actor);check("peer не запускает NPC",#calls==0)
reset();local spec={id="guitar",sound="music\\guitar_1"}
E.trio_actions_sync.begin(spec);check("гитара не вызывает реакцию на старте",#calls==0)
clock=clock+4000;E.trio_actions_sync.finish(spec,false)
check("сидячая гитара: штатный reac_music после конца",#calls==1 and calls[1].name=="reac_music")
E.trio_actions_sync.finish(spec,false);check("дубликат finish не реагирует повторно",#calls==1)
reset();E.trio_actions_sync.begin(spec);clock=clock+4000;E.trio_actions_sync.finish(spec,true);check("отмена без реакции",#calls==0)
reset();E.guitar_anim.play_guitar();clock=clock+4000;E.guitar_anim.holster_guitar();check("стоячая гитара: один отклик",#calls==1)
reset();E.guitar_anim.play_guitar();E.guitar_anim.restore();clock=clock+4000;E.guitar_anim.holster_guitar();check("ранний restore отменяет реакцию",#calls==0)
reset();local h=handlers["trio:music_reaction"]
h("start|1000.1|music\\guitar_1","123");clock=clock+4000;h("end|1000.1|","123");check("peer инициатор: только host запускает штатную реакцию",#calls==1)
E.xr_sound.sound_table={};h("start|1000.1|music\\guitar_1","123");clock=clock+4000;h("end|1000.1|","123");check("повтор всей сетевой транзакции не реагирует",#calls==1)
reset();h("start|2000.1|music\\guitar_1","123");clock=clock+4000;h("cancel|2000.1|","123");h("end|2000.1|","123");check("peer cancel исключает поздний end",#calls==0)
reset();h("start|3000.1|music\\guitar_999","123");clock=clock+4000;h("end|3000.1|","123");check("несуществующий track отвергнут",#calls==0)
reset();E.XrrHosting=false;E.trio_actions_sync.begin(spec);clock=clock+4000;E.trio_actions_sync.finish(spec,false)
check("peer шлёт start/end только хосту",#sent==2 and sent[1].target=="host" and sent[2].target=="host" and #calls==0)
reset();h("start|4000.1|music\\guitar_1","123");connected=false;clock=clock+4000;cbs.actor_on_update();h("end|4000.1|","123");check("уход peer посредине не оставляет реакцию/указатель",#calls==0)
reset();h("start|5000.1|music\\guitar_1","123");clock=clock+4000;E.XrrPeerWorldOrphaned=true;cbs.actor_on_update();h("end|5000.1|","123");check("осиротевший peer world не управляет NPC",#calls==0)
reset();local oldfs=E.getFS;E.getFS=function() error("no FS") end
local ok=pcall(E.trio_actions_sync.begin,spec);local holstered=pcall(E.guitar_anim.holster_guitar)
E.getFS=oldfs
check("отказ наблюдателя не ломает begin и holster",ok and holstered and #calls==0)
reset()
E.db.storage[0]={object=object(0,0)}
E.voice_finished(object(0,0))
check("разные обёртки Actor с одним ID не становятся слушателями",#calls==1 and calls[1].id==10)
E.db.storage[0]=nil
reset();E.voice_finished(object(10,4))
check("разные обёртки источника с одним ID исключаются по ID",#calls==0)
reset();local stock_set=E.xr_sound.set_sound_play
E.xr_sound.set_sound_play=function(id)
 E.xr_sound.sound_table[id]=setmetatable({class_id="npc_sound",npc={}},theme_mt)
end
local theme_ok=pcall(E.voice_finished,actor)
check("чужая theme не вызывает __eq и не считается принятой",theme_ok and #logs==0)
E.xr_sound.set_sound_play=stock_set
check("все штатные пути обходят __eq игровых обёрток",equality_calls==1)
print(total.." проверок, провалено "..failures)
os.exit(failures==0 and 0 or 1)
