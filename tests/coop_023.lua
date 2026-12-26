-- luajit tests/coop_023.lua. Two separate Lua module environments with a
-- queued transport. The engine's game_object and network facades are stubs.
local now,checks=10000,0
local function ok(value,message)
    checks=checks+1
    assert(value,message)
end
local function pos(x)
    return {x=x,distance_to_sqr=function(a,b) return (a.x-b.x)^2 end}
end
local function entity(id,x,kind)
    local a={x=x,kind=kind,vars={},health=.7,bleeding=0}
    function a:id() return id end
    function a:name() return self.kind.."_"..id end
    function a:section() return self.kind end
    function a:clsid() return self.kind end
    function a:alive() return not self.dead end
    function a:position() return pos(self.x) end
    function a:is_talking() return self.talking end
    function a:stop_talk() self.talking=false end
    function a:has_info() return false end
    function a:get_attached_vehicle() return self.vehicle end
    function a:active_item() return self.weapon end
    function a:object(k) return self[k] end
    function a:character_name() return self.nick or "NPC" end
    function a:relation(other) return self.enemy and 2 or 0 end
    function a:set_start_dialog(name) self.dialog=name end
    function a:restore_default_start_dialog() self.dialog=nil end
    function a:enable_talk() self.can_talk=true end
    function a:disable_talk() self.can_talk=false end
    function a:is_talk_enabled() return self.can_talk end
    function a:get_attachment(k) return self[k] end
    function a:remove_attachment(k) self[k]=nil end
    function a:add_attachment(k,path)
        self[k]={path=path,set_parent_bone=function(self,b) self.bone=b end,
           set_rotation=function(self,h) self.h=h end,
           set_position=function(self,x,y,z) self.z=z end}
        return self[k]
    end
    return a
end
local function module(w,name)
    local m=setmetatable({}, {__index=w})
    w[name]=m
    setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),m)()
    m.on_game_start()
    return m
end
local TASK="mar_base_owl_stalker_trader_task_3"
local SQUAD="ecolog_companion_task_1"
local queue={}
local function step()
    local m=assert(table.remove(queue,1),"empty network")
    m.fn(unpack(m.args))
    return m
end
local function drain()
    local n=0
    while #queue>0 do step();n=n+1;assert(n<=30,"network loop") end
end
local function machine(host)
    local w=setmetatable({},{__index=_G})
    w._G=w
    w.net=host and "host" or "202"
    w.me=entity(host and 10 or 20,host and 0 or 1,"avatar")
    w.me.nick=host and "Host" or "Wing"
    w.db={actor=w.me,storage={}}
    w.callbacks={};w.events={};w.intents={};w.tips={};w.clips={}
    w.RegisterScriptCallback=function(k,f)
        w.callbacks[k]=w.callbacks[k] or {};table.insert(w.callbacks[k],f)
    end
    function w:emit(k,...) for _,f in ipairs(self.callbacks[k] or {}) do f(...) end end
    w.time_global=function() return now end
    w.XrrSessionActive=true;w.XrrPeerCount=1;w.XrrHosting=host
    w.XrrIsHosted=function() return host end
    w.XrrIsHost=w.XrrIsHosted
    w.XrrIsConnected=function() return not host end
    w.xrr_script_event={
        register=function(k,f) w.events[k]=f end,
        send=function(k,to,payload)
            assert(to==nil or to==w.peer.net,"wrong recipient "..tostring(to))
            if w.drop then return false end
            queue[#queue+1]={fn=assert(w.peer.events[k],k),args={payload,w.net}}
            return true
        end}
    w.xrr_use_intent={
        register=function(k,f) w.intents[k]=f end,
        requester_avatar=function(sender) if w.peer.net==sender then return w.peer.me end end,
        request=function(req)
            assert(not host)
            queue[#queue+1]={fn=assert(w.peer.intents[req.verb],req.verb),args={req.obj_id,req.state,req.args or "",w.net}}
        end}
    w.players={
        GetPeerCount=function()return 1 end,IsPeerHostAt=function()return not host end,
        GetPeerNetidAt=function()return host and "202" or "101" end,
        GetPeerLocalIdAt=function()return w.peer.me:id() end,
        GetPeerNicknameAt=function()return w.peer.me.nick end,
        IsPeerWoundedAt=function()return w.peer.down end,
        IsLocalWounded=function()return w.down end,
        SendPeerAnim=function(_,clip,secs,sound)
            assert(sound=="");w.clips[#w.clips+1]={clip,secs}
        end}
    w.XrrPlayers=function()return w.players end
    w.DIK_keys={DIK_H=35,DIK_LSHIFT=42,DIK_RSHIFT=54,DIK_O=24,DIK_Z=44,DIK_END=207,DIK_ESCAPE=1}
    w.key_bindings={kUSE=40};w.key_state=function(k)return k==w.shift and 1 or 0 end
    w.level={name=function()return "k00_marsh" end,get_target_obj=function()return w.target end,
        get_target_dist=function()return w.target and math.abs(w.me.x-w.target.x) or 100 end,
        is_input_captured=function()return false end,actor_moving_state=function()return w.move or 0 end,
        object_by_id=function(id)return w.objects[id] end}
    w.getFS=function()return {exist=function()return true end}end
    w.game={translate_string=function(k)
        if k=="st_trio_gift" then return "%s sent you %s" end
        if k=="inv_ammo" then return "FMJ" end
        if k=="inv_bandage" then return "Bandage" end
        return k
    end}
    w.news_manager={send_tip=function(_,text) table.insert(w.tips,text) end}
    w.actor_menu={set_msg=function(_,text)w.prompt=text end}
    w.utils_item={discharge=function(item,n)
        assert(item==w.me.bandage and n==1 and not item.used)
        item.used=true;w.me.bandage=nil;w.stock=w.stock-1
    end}
    w.clsid={stalker="stalker",script_stalker="script_stalker",xrr_avatar="avatar"}
    w.IsStalker=function(o)return o.kind=="stalker"end
    w.IsWounded=function(o)return o.wounded end
    w.character_community=function(o)return o.faction or "bandit"end
    w.game_object={enemy=2}
    w.load_var=function(o,k,d) if o.vars[k]==nil then return d end;return o.vars[k] end
    w.save_var=function(o,k,v) o.vars[k]=v end
    w.IsItem=function(t,sec)return t=="ammo" and sec=="ammo" end
    w.ini_sys={
        section_exist=function(_,s)return s=="bandage" or s=="ammo" or s=="wpn_ak74" end,
        line_exist=function()return true end,
        r_string=function()return "ak.ogf" end,
        r_string_ex=function(_,s,k)return k=="position" and "-0.03, -0.1, 0" or "inv_"..s end}
    w.xrr_net_client={}
    w.OnPeerGiftReceived=function(nick)w.tips[#w.tips+1]="generic "..nick end
    w.ui_inventory={UIInventory={InitProperties=function()return 33 end,
        xrr_Action_SendTo=function(_,id,bag,fn,i)
            w.sent=id;return not w.gift_denied
        end}}
    w.trio_pose={is_posed=function()return w.seated end}
    w.IsWeapon=function(o)return o.kind=="wpn_ak74" end
    w.weapon_state={fire=1,fire2=2,reload=3}
    w.dialogs={who_is_npc=function(a,b)return a==w.me and b or a end,
        surrender_victim_answers_1=function()return "native" end,npc_is_surrendered=function()return false end}
    w.xr_meet={process_npc_usability=function(npc)npc:disable_talk()end}
    w.xr_effects={force_talk=function(_,npc)w.spoke=npc end,
        setup_task_target_anomaly=function()w.me.vars.task_target_anomaly="field" end,
        reset_task_target_anomaly=function()w.me.vars.task_target_anomaly=nil end}
    w.xr_conditions={has_task_target_anomaly=function()return w.me.vars.task_target_anomaly~=nil end,
        check_nearest_smart_dist_le=function()return w.me.x<=40 end}
    w.tm={task_info={[TASK]={current_target=77}},set_task_completed=function(self,k)
        w.completed=(w.completed or 0)+1;self.task_info[k].forced_status="complete"
    end}
    w.task_manager={get_task_manager=function()return w.tm end}
    w.get_story_squad=function(k)if k==SQUAD then return {id=900} end end
    w.get_object_squad=function(npc)return {id=npc.squad}end
    w.SIMBOARD={smarts_by_names={mar_smart_terrain_base={position=pos(0),id=88}}}
    w.dialogs_marsh={ecolog_companion_task_1_complete=function()
        return not w.xr_conditions.has_task_target_anomaly() and w.me.x<=40
    end,ecolog_companion_task_1_complete_task=function()w.tm:set_task_completed(TASK)end}
    w.xrr_pending_npc_lock_host_id=function()return w.lock or 99 end
    w.OnForcedTaskState=function(netid,id,state)w.forced={id,state}end
    w.math=setmetatable({random=function(a,b)return w.roll or 1 end},{__index=math})
    w.game_achievements={has_achievement=function()return w.bonus end}
    w.treasure_manager={get_random_stash=function(_,title)if not w.empty then return 713,title end end,
        set_random_stash=function(_,title,_,id)
            assert(host and id==713);w.caches=(w.caches or 0)+1;return id
        end}
    w.objects={[w.me:id()]=w.me}
    w.stock=0
    function w:supply()
        local item=entity(38,0,"bandage")
        function item:parent()return w.me end
        w.objects[38]=item;w.me.bandage=item;w.stock=1
        return item
    end
    function w:last()return w.tips[#w.tips] end
    return w
end
local function pair(...)
    assert(#queue==0)
    local a,b=machine(true),machine(false)
    a.peer=b;b.peer=a
    for _,w in ipairs({a,b}) do
        w.objects[w.peer.me:id()]=w.peer.me
        for _,n in ipairs({...})do module(w,n) end
        w:emit("actor_on_first_update")
    end
    return a,b
end

-- Two-way treatment, including critical bleeding. Only the helper pays.
do
    local a,b=pair("trio_bandage","trio_health")
    for _,w in ipairs({a,b})do
        local v=w.peer
        w.shift=42;w.target=v.me;w:supply()
        v.down=true;v.me.bleeding=.014;v.me.health=.10
        now=now+350;w:emit("on_key_press",35)
        ok(#queue==1 and not w.trio_health.GUI,"Shift+H chooses the player")
        step();local ready=step()
        ok(w.stock==1 and #queue==1,"reserve until the patient confirms")
        ready.fn(unpack(ready.args))
        local apply=step()
        local done=step()
        ok(w.stock==0,"one charge for the confirmed dressing")
        done.fn(unpack(done.args))
        ok(w.stock==0 and #queue==0,"duplicate receipt does not charge twice")
        ok(w:last()=="st_trio_aid_done" and v:last()=="st_trio_bandaged","both get receipts")
        ok(v.me.bleeding==1 and v.me.health==.10 and v.down,"only the bleeding setter changes")
        v.me.bleeding=.04
        apply.fn(unpack(apply.args))
        ok(v.me.bleeding==.04 and #queue==0,"replaying a grant has no effect")
        v.down=false;v.me.bleeding=0;w:supply()
        w.trio_bandage.interact();drain()
        ok(w:last()=="st_trio_no_bleed" and w.stock==1,"dry wound preserves stock")
        v.me.bleeding=.1;w.trio_bandage.interact();step()
        w.objects[38]=nil
        drain()
        ok(w:last()=="st_trio_aid_cancelled" and v.me.bleeding==.1,"missing item cancels grant")
        w:supply()
        w.shift=54;w.trio_bandage.interact();drain()
        ok(v.me.bleeding==1 and w.stock==0 and not v.down,"right shift, ordinary bleeding")
        w.me.x=10
        ok(not w.trio_bandage.interact(),"out of range")
        w.me.x=0;w.target=entity(41,1,"stalker");w.target.wounded=true
        ok(not w.trio_bandage.interact() and #queue==0,"never bind an NPC")
        w.target=v.me;w.shift=nil
        ok(not w.trio_bandage.interact(),"unmodified health key stays available")
        w.shift=42
        w.trio_bandage.interact()
        ok(w:last()=="st_trio_need_bandage","no free treatment")
    end
    a:supply();a.target=b.me;a.shift=42;b.me.x=1;b.me.bleeding=.05
    a.trio_bandage.interact();step();step()
    b.me.bleeding=0
    drain()
    ok(a.stock==1 and a:last()=="st_trio_no_bleed","bleeding stopped in transit")
    b.me.bleeding=.01
    a.trio_bandage.interact();step();step()
    b.me.x=4;drain()
    ok(a.stock==1 and b.me.bleeding==.01 and a:last()=="st_trio_aid_cancelled","walked out before application")
    b.me.x=1
    a.trio_bandage.interact();step();step();step()
    b.me.x=4;drain()
    ok(a.stock==0 and b.me.bleeding==1 and a:last()=="st_trio_aid_done","walked off after aid")
    b.me.x=1;b.me.bleeding=.05
    a:supply();a.trio_bandage.interact();step();step()
    local late=table.remove(queue,1)
    now=now+4600
    a:emit("actor_on_update");b:emit("actor_on_update")
    late.fn(unpack(late.args))
    ok(a.stock==1 and #queue==0 and b.me.bleeding==.05,"expired treatment keeps the dressing")
    a:supply();a.drop=true;a.trio_bandage.interact()
    ok(a:last()=="st_trio_aid_cancelled" and a.stock==1,"refused transport")
end

-- The client lacks task_target_anomaly even while the scientists have
-- done nothing. Neither an old forced status nor a fresh intent can win.
do
    local a,b=pair("zzzz_trio_escort")
    local scientist=entity(99,2,"stalker");scientist.squad=900
    a.objects[99]=scientist
    a.xr_effects.setup_task_target_anomaly()
    ok(a.me.vars.trio_mar_measurement=="pending","remember pending measurement")
    ok(not b.dialogs_marsh.ecolog_companion_task_1_complete(),"client cannot bypass absent target")
    b.dialogs_marsh.ecolog_companion_task_1_complete_task(b.me,scientist)
    a.OnForcedTaskState("202",TASK,2)
    a.intents["trio:escort"](99,1,"","202")
    ok(not a.forced and not a.completed and not b.completed and #queue==0,"no premature reward")
    a.OnForcedTaskState("202",TASK,1)
    ok(a.forced and a.forced[2]==1,"failure still reaches engine")
    a.OnForcedTaskState("202","another_task",2)
    ok(a.forced[1]=="another_task","unrelated tasks untouched")
    a.xr_effects.reset_task_target_anomaly(a.me,entity(81,0,"stalker"))
    a.tm.task_info[TASK].current_target=88
    ok(not a.dialogs_marsh.ecolog_companion_task_1_complete(),"different squad cannot prove measurements")
    a.xr_effects.setup_task_target_anomaly()
    a.xr_effects.reset_task_target_anomaly(a.me,scientist)
    a:emit("actor_on_update");drain()
    ok(b.dialogs_marsh.ecolog_companion_task_1_complete(),"measured and back at base")
    b.me.x=33
    b.dialogs_marsh.ecolog_companion_task_1_complete_task(b.me,scientist);drain()
    ok(not a.completed,"host checks the distance to the scientist")
    b.me.x=2;scientist.squad=100
    b.dialogs_marsh.ecolog_companion_task_1_complete_task(b.me,scientist);drain()
    ok(not a.completed,"cannot hand in with other squad")
    scientist.squad=900;scientist.x=44;b.me.x=41
    a.intents["trio:escort"](99,1,"","202")
    ok(not a.completed,"no hand-in outside base")
    scientist.x=3;b.me.x=2
    b.dialogs_marsh.ecolog_companion_task_1_complete_task(b.me,scientist)
    local msg=step()
    msg.fn(unpack(msg.args))
    ok(a.completed==1 and not b.completed,"one completion on host only")
    now=now+5100
    ok(not b.dialogs_marsh.ecolog_companion_task_1_complete(),"no stale readiness after timeout")
    a.tm.task_info[TASK].forced_status=nil
    a.me.vars.trio_mar_measurement=nil
    ok(a.dialogs_marsh.ecolog_companion_task_1_complete(),"older save with return marker")
    a.tm.task_info[TASK].current_target=77
    ok(not a.dialogs_marsh.ecolog_companion_task_1_complete(),"older save en route")
end

-- The host's actual dialog stays intact. A peer never enters the
-- engine's enemy dialog lock path, and the host selects the stash.
do
    local a,b=pair("zzzz_trio_interrogation")
    local npc=entity(91,1,"stalker");npc.enemy=true;npc.wounded=true
    a.objects[91]=npc;b.objects[91]=npc
    a.target=npc;a:emit("actor_on_update")
    ok(npc.dialog=="dm_surrender_dialog" and npc.can_talk,"enemy surrender dialog on F")
    a.xr_meet.process_npc_usability(npc)
    ok(npc.can_talk and a.dialogs.npc_is_surrendered(a.me,npc),"GAMMA meet tick")
    a.target=b.me;a:emit("actor_on_update")
    ok(not npc.dialog and not npc.can_talk and not b.me.dialog,"restore talk, exclude players")
    npc.faction="monolith";a.target=npc;a:emit("actor_on_update")
    ok(not npc.dialog,"no surrender for Monolith")
    npc.faction=nil;npc.enemy=false;a:emit("npc_on_update",npc)
    ok(#queue==0 and not npc.dialog,"no interrogation for a friendly NPC")
    npc.enemy=true;b.target=npc
    local function attempt()
        now=now+1750
        a:emit("npc_on_update",npc);drain();b:emit("actor_on_update")
        local flags={ret_value=true}
        b:emit("on_before_key_press",33,40,false,flags)
        ok(flags.ret_value==false and b.prompt=="st_trio_interrogate","Use on wounded enemy")
        b:emit("on_before_key_release",33,40,false,flags)
        b.xr_effects.force_talk(b.me,npc,{true})
        ok(not b.spoke,"no simultaneous enemy dialog lock")
        drain()
    end
    attempt()
    ok(a.caches==1 and not b.caches and b:last()=="st_trio_coords","one host-assigned cache")
    a.intents["trio:interrogate"](91,1,"","202");drain()
    ok(a.caches==1 and b:last()=="st_trio_already_asked","no second roll")
    npc.vars={};a.roll=5
    now=now+1750
    a:emit("npc_on_update",npc);drain()
    b:emit("npc_on_net_destroy",npc)
    local stale={ret_value=true}
    b:emit("on_before_key_press",33,40,false,stale)
    ok(stale.ret_value and #queue==0,"discard offers on NPC despawn")
    now=now+1750
    a:emit("npc_on_update",npc);drain()
    b:emit("on_before_key_press",33,40,false,stale)
    ok(not stale.ret_value and #queue==1,"fresh offer after despawn")
    -- Simulate losing the release when another window takes over.
    drain()
    npc.vars={};attempt()
    ok(a.caches==1 and b:last()=="st_trio_silent" and npc.vars.victim_surrender,"failed roll also final")
    npc.vars={};a.roll=1;a.empty=true;attempt()
    ok(a.caches==1 and b:last()=="st_trio_silent","no false coordinates if no caches")
    npc.vars={};a.empty=false;npc.wounded=false
    a.intents["trio:interrogate"](91,1,"","202");drain()
    ok(a.caches==1 and b:last()=="st_trio_invalid","no healthy target")
    npc.wounded=true;npc.x=8
    a.intents["trio:interrogate"](91,1,"","202");drain()
    ok(a.caches==1 and not npc.vars.victim_surrender,"host rechecks range")
    b.target=a.me
    local flags={ret_value=true};b:emit("on_before_key_press",33,40,false,flags)
    ok(flags.ret_value and #queue==0,"no interrogation of a player")
end

-- Native callback with section, old one-argument callback and ammo counts.
do
    local a,b=pair("zzzz_trio_gift")
    for _,w in ipairs({a,b})do
        local ui=w.ui_inventory.UIInventory
        local v=w.peer
        local ammo=entity(123,0,"ammo")
        function ammo:ammo_get_count()return 17 end
        w.objects[123]=ammo
        ok(ui:InitProperties(ammo,"actor_bag")==33,"inventory init result")
        ok(ui:xrr_Action_SendTo(123,"actor_bag","send",1) and w.sent==123,"normal give")
        local count=#v.tips
        drain();ok(#v.tips==count,"details cannot fake a receipt")
        v.OnPeerGiftReceived(w.me.nick,"ammo")
        ok(v:last()==w.me.nick.." sent you FMJ x17","name + count with native callback")
        v.OnPeerGiftReceived(w.me.nick)
        ui:xrr_Action_SendTo(123,"actor_bag","send",1);drain()
        ok(v:last()==w.me.nick.." sent you FMJ x17" and #v.tips==count+2,"old callback first")
        v.OnPeerGiftReceived("","ammo");ok(#v.tips==count+2,"ignore engine grants")
        v.events["trio:gift"]("ammo|1",w.net)
        v.OnPeerGiftReceived(w.me.nick,"bandage")
        ok(v:last()==w.me.nick.." sent you Bandage","native section wins over stale details")
        now=now+3600;v:emit("actor_on_update")
        v.OnPeerGiftReceived(w.me.nick);now=now+1810;v:emit("actor_on_update")
        ok(v:last()=="generic "..w.me.nick,"old unpatched sender falls back")
        w.gift_denied=true;ui:xrr_Action_SendTo(123,"actor_bag","send",1)
        ok(#queue==0,"refused gift sends no details")
    end
end

-- Only the observer receives motion packets. Changing direction, dropping
-- a weapon, standing up, switching to a pose and losing a peer all clean up.
do
    local a,b=pair("trio_crawl")
    local function tick(move,ms)
        now=now+(ms or 16);a.move=move;a:emit("actor_on_update")
        drain();b:emit("actor_on_update")
        return a.clips[#a.clips] or {}
    end
    tick(16);tick(32);tick(0x30+128)
    ok(#a.clips==0,"ordinary crouch, walk and air unaffected")
    ok(tick(48)[1]=="loophole_9_idle_0","prone rest")
    tick(48);ok(#a.clips==1,"no per-frame sends")
    local rifle=entity(41,0,"wpn_ak74")
    function rifle:get_state()return self.state or 0 end
    a.me.weapon=rifle
    ok(tick(48)[1]=="loophole_9_attack_idle_0","rifle prone")
    local prop=a.me.trio_prone_weapon
    ok(prop and prop.bone=="bip01_r_finger1" and prop.h==-90 and prop.z==.03,"weapon world visual")
    for mask,name in pairs({[1]="fwd",[2]="back",[4]="left",[8]="right"}) do
        ok(tick(48+mask)[1]=="trio_crawl_"..name,"crawl "..name)
    end
    local n=#a.clips
    tick(56,360)
    ok(#a.clips==n+1 and #b.clips==0 and a.me.trio_prone_weapon==prop,"refresh without prop churn")
    a:emit("actor_on_weapon_fired")
    ok(tick(48)[1]=="loophole_9_attack_shoot_0","single shot")
    rifle.state=3
    ok(tick(48)[1]=="loophole_9_reload_0","reload")
    ok(tick(16)[2]==0 and not a.me.trio_prone_weapon,"stand without stuck weapon")
    tick(48);n=#a.clips;a.down=true;tick(48)
    ok(#a.clips==n and not a.me.trio_prone_weapon,"critical wound takes priority")
    a.down=false;a.seated=true;tick(48)
    ok(#a.clips==n,"pose takes priority")
    a.seated=false;tick(48);b:emit("actor_on_net_destroy")
    ok(not a.me.trio_prone_weapon,"teardown removes prop")
end
print("PASS "..checks.." co-op assertions (two Lua environments, no engine)")
