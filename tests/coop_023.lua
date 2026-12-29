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
    function a:character_name() return self.nick or self.kind end
    function a:section() return self.kind end
    function a:alive() return not self.dead end
    function a:position() return pos(self.x) end
    function a:is_talking() return self.talking end
    function a:stop_talk() self.talking=false end
    function a:has_info() return false end
    function a:get_attached_vehicle() return self.vehicle end
    function a:active_item() return self.weapon end
    function a:object(k) return self[k] end
    function a:bone_visible(k,hud)
        assert(hud==false)
        return self.visible and self.visible[k] or false
    end
    function a:get_attachment(k) return self[k] end
    function a:remove_attachment(k) self[k]=nil end
    function a:add_attachment(k,path)
        self[k]={path=path,hidden={},
           set_bone_visible=function(self,b,on,recursive) assert(recursive);self.hidden[b]=not on end,
           set_parent_bone=function(self,b) self.bone=b end,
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
    local function loot(_,item)return true,item end
    w.xr_corpse_detection={evaluator_corpse={evaluate=loot}}
    w.xr_gather_items={eva_gather_itm={evaluate=loot}}
    w.XrrOwnsWorld=host
    w.AC_ID=w.me:id()
    w.db.anomaly_by_name={field={object=entity(555,0,"anomaly")}}
    w.heli_alife={distance_2d_sqr=function(a,b)return a:distance_to_sqr(b)end}
    w.xr_wounded={is_wounded=function(npc)return npc.wounded end}
    w.axr_beh={action_beh={set_desired_target=function(_,arg)return true,arg end}}
    w.state_mgr={get_state=function(npc)return npc.state end,
        set_state=function(npc,state,cb,timeout,target,extra)
            assert(not cb and not timeout and state=="scaner_crouch" and extra.fast_set==false)
            assert(target.look_object==w.db.anomaly_by_name.field.object)
            npc.state=state
            npc.starts=(npc.starts or 0)+1
        end}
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
    w.key_state=function(k)return k==w.shift and 1 or 0 end
    w.level={name=function()return "k00_marsh" end,get_target_obj=function()return w.target end,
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
    w.utils_item={discharge=function(item,n)
        assert(item==w.me.bandage and n==1 and not item.used)
        item.used=true;w.me.bandage=nil;w.stock=w.stock-1
    end}
    w.load_var=function(o,k,d) if o.vars[k]==nil then return d end;return o.vars[k] end
    w.save_var=function(o,k,v) o.vars[k]=v end
    w.IsItem=function(t,sec)return t=="ammo" and sec=="ammo" end
    w.ini_sys={
        section_exist=function(_,s)return s=="bandage" or s=="ammo" or s=="wpn_ak74" or s=="wpn_pm" end,
        line_exist=function()return true end,
        r_string=function(_,s)return s=="wpn_pm" and "pm.ogf" or "ak.ogf" end,
        r_string_ex=function(_,s,k)
            if k=="kind" then return s=="wpn_pm" and "w_pistol" or "w_rifle" end
            return k=="position" and "-0.03, -0.1, 0" or "inv_"..s
        end}
    w.xrr_net_client={}
    w.OnPeerGiftReceived=function(nick)w.tips[#w.tips+1]="generic "..nick end
    w.ui_inventory={UIInventory={InitProperties=function()return 33 end,
        xrr_Action_SendTo=function(_,id,bag,fn,i)
            w.sent=id;return not w.gift_denied
        end}}
    w.trio_pose={is_posed=function()return w.seated end}
    w.IsWeapon=function(o)return o.kind=="wpn_ak74" or o.kind=="wpn_pm" end
    w.weapon_state={fire=1,fire2=2,reload=3}
    w.dialogs={who_is_npc=function(a,b)return a==w.me and b or a end}
    w.xr_effects={setup_task_target_anomaly=function()w.me.vars.task_target_anomaly="field" end,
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
    function scientist:best_enemy()return self.enemy end
    local st={active_scheme="beh",active_section="beh@task_target_anomaly_1"}
    a.db.storage[99]=st
    local action={object=scientist,st={wait_animation="scaner_crouch"}}
    local function route(w)
        local result,token=w.axr_beh.action_beh.set_desired_target(action,42)
        if result then assert(token==42,"lost upstream return value") end
        return result
    end
    scientist.x=16
    ok(route(a),"follower still approaching the field")
    scientist.x=15
    a.db.actor=b.me
    ok(not route(a) and scientist.starts==1,"host's real field even while following a client")
    a.db.actor=a.me
    st.active_section="beh@task_target_anomaly_2"
    for i=1,20 do
        now=now+8001
        ok(not route(a) and scientist.starts==1,"no cover or repeated draw during the timer")
    end
    ok(a.me.vars.task_target_anomaly=="field" and not a.completed,"only the quest owns the timer")
    local function loots(w)
        local corpse,token=w.xr_corpse_detection.evaluator_corpse.evaluate(action,"mutant")
        local gather,other=w.xr_gather_items.eva_gather_itm.evaluate(action,"item")
        assert(corpse==gather and (not corpse or (token=="mutant" and other=="item")))
        return corpse
    end
    ok(not loots(a),"no field dressing or gathering in the timed phase")
    scientist.x=19
    ok(route(a) and not loots(a),"return to site after a disruption")
    scientist.x=15
    local replica=entity(99,15,"stalker")
    b.objects[99]=replica
    b.IsStalker=function(npc)return npc==replica end
    b.xrr_is_host_owned=function(id)return id==99 end
    b.players.IsPlayerDummy=function()return false end
    b.system_ini=function()return {r_string=function(_,sec,key)
        assert(sec=="anomaly_scaner")
        return ({visual="scanner.ogf",attach_bone_name="bip01_l_hand",
            attach_angle_offset="-1.571,-1.308,-1.458",attach_position_offset="0.105,-0.004,0.003"})[key]
    end}end
    local prop="trio_measure_scanner"
    scientist.anomaly_scaner={attachable_item_enabled=function()return true end}
    b.events["trio:scanner"]("99|stalker","202");b:emit("actor_on_update")
    ok(not replica[prop],"ignore non-host scanner messages")
    local function sync(ms)
        now=now+ms;a:emit("actor_on_update");drain();b:emit("actor_on_update")
    end
    sync(150)
    ok(replica[prop] and replica[prop].path=="scanner.ogf" and replica[prop].bone=="bip01_l_hand","host shows scanner")
    replica.anomaly_scaner=scientist.anomaly_scaner;sync(150)
    ok(not replica[prop],"no duplicate when the native prop is visible")
    replica.anomaly_scaner=nil;sync(150)
    ok(replica[prop] and not b.completed,"visual only")
    scientist.anomaly_scaner=nil;sync(150)
    ok(not replica[prop],"detach on host hide")
    scientist.anomaly_scaner={attachable_item_enabled=function()return true end}
    sync(150);ok(replica[prop],"attach on resume")
    now=now+2600;b:emit("actor_on_update")
    ok(not replica[prop],"expiry after missed stop")
    scientist.anomaly_scaner=nil;sync(150)
    b.objects[99]=nil
    scientist.enemy=true;scientist.state="combat"
    ok(route(a),"enemy pre-empts scan")
    scientist.enemy=nil;scientist.wounded=true
    ok(route(a),"wounds pre-empt scan")
    scientist.wounded=nil
    ok(not route(a) and scientist.starts==2,"resume after danger")
    a.XrrPeerWorldOrphaned=true
    ok(route(a),"no AI on an orphaned world")
    a.XrrPeerWorldOrphaned=false
    b.db.storage[99]=st;b.me.vars.task_target_anomaly="field"
    ok(route(b) and loots(b),"client never drives the scientist")
    b.me.vars.task_target_anomaly=nil
    scientist.squad=901
    ok(route(a) and loots(a),"other squad")
    scientist.squad=900;action.st.wait_animation="guard"
    ok(route(a),"other wait action")
    action.st.wait_animation="scaner_crouch";st.active_section="beh@task_target_anomaly_3"
    ok(route(a) and loots(a),"return to escort")
    st.active_section="beh@task_target_anomaly_2";a.tm.task_info[TASK].forced_status="fail"
    ok(route(a),"failed task")
    a.tm.task_info[TASK].forced_status=nil;scientist.x=2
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
    ok(route(a) and loots(a),"cleared target releases scan even before the section switches")
    ok(not b.dialogs_marsh.ecolog_companion_task_1_complete(),"wait for host readiness after reset")
    sync(500) -- existing host readiness poll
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
    ok(tick(48)[1]=="trio_crawl_free_idle","prone rest")
    tick(48);ok(#a.clips==1,"no per-frame sends")
    ok(tick(49)[1]=="trio_crawl_free_fwd" and not a.me.trio_prone_weapon,"free hands")
    local pm=entity(42,0,"wpn_pm")
    function pm:get_state()return self.state or 0 end
    a.me.weapon=pm
    ok(tick(48)[1]=="trio_crawl_pistol_idle","one-handed aim")
    ok(tick(52)[1]=="trio_crawl_pistol_left","crawl with sidearm")
    pm.state=1
    ok(tick(48)[1]=="trio_crawl_pistol_shoot","sidearm recoil")
    local rifle=entity(41,0,"wpn_ak74")
    function rifle:get_state()return self.state or 0 end
    a.me.weapon=rifle
    ok(tick(48)[1]=="loophole_9_attack_idle_0","rifle prone")
    local prop=a.me.trio_prone_weapon
    ok(prop and prop.bone=="bip01_r_finger1" and prop.h==-90 and prop.z==.03,"weapon world visual")
    ok(prop.hidden.wpn_scope and prop.hidden.wpn_silencer and prop.hidden.wpn_launcher,"no phantom addons")
    rifle.visible={wpn_silencer=true,wpn_scope=true}
    tick(48,360)
    prop=a.me.trio_prone_weapon
    ok(not prop.hidden.wpn_scope and not prop.hidden.wpn_silencer and prop.hidden.wpn_launcher,"reflect actual world attachments")
    rifle.visible={wpn_launcher=true}
    tick(48,360)
    prop=a.me.trio_prone_weapon
    ok(prop.hidden.wpn_scope and prop.hidden.wpn_silencer and not prop.hidden.wpn_launcher,"only launcher")
    b.events["trio:prone"]("wpn_ak74|9","host")
    ok(a.me.trio_prone_weapon==prop,"ignore unknown mask")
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

-- Optional integration with the installed scripts. The engine and transport
-- are simulated, while requests, inventory rows and dispatchers run unchanged.
local xrr=os.getenv("XRR_SCRIPTS")
if not xrr or xrr=="" then return end
assert(#queue==0)
checks=0
local h,x,y=machine(true),machine(false),machine(false)
local all={h,x,y}
h.number="101"
x.number="202"
y.number="303";y.net="303"
y.me=entity(30,2,"avatar");y.me.nick="Echo";y.db.actor=y.me
local actors={["101"]=h,["202"]=x,["303"]=y,host=h}
local function add(w,k)
    local m=setmetatable({}, {__index=w})
    w[k]=m
    setfenv(assert(loadfile(xrr.."/"..k..".script")),m)()
    if m.on_game_start then m.on_game_start() end
end
for wi,world in ipairs(all) do
    local w=world;w.XrrPeerCount=2
    w.objects={[w.me:id()]=w.me}
    w.mirrors={}
    local roster={}
    w.peer=nil
    -- Every observer has a different local instance and id for that peer.
    for vi,v in ipairs(all) do
        if v~=w then
            local avatar=entity(400+wi*10+vi,v.me.x,"avatar")
            avatar.nick=v.me.nick
            w.mirrors[v]=avatar
            w.objects[avatar:id()]=avatar
            table.insert(roster,v)
        end
    end
    local function unicast(v,name,args)
        assert(v~=w,"self event")
        queue[#queue+1]={fn=v.OnScriptEvent,args={name,args,w.net}}
    end
    local r=w.players
    r.GetPeerCount=function() return #roster end
    r.GetPeerLocalIdAt=function(_,i)return w.mirrors[roster[i]]:id()end
    r.GetPeerNetidAt=function(_,i)return roster[i].number end
    r.GetPeerNicknameAt=function(_,i)return roster[i].me.nick end
    r.IsPeerHostAt=function(_,i)return roster[i]==h end
    r.IsPeerWoundedAt=function(_,i)return roster[i].down or false end
    r.PeerAvatarId=function(_,n)local a=w.mirrors[actors[n]];return a and a:id() or -1 end
    r.SendScriptEvent=function(_,to,name,args)
        if to=="" then
            for _,v in ipairs(roster)do unicast(v,name,args) end
        else unicast(assert(actors[to]),name,args) end
        return true
    end
    r.SendGiveItem=function(_,netid,id)
        local v=assert(actors[netid])
        w.last_recipient=v
        local item=assert(w.objects[id])
        queue[#queue+1]={fn=v.OnPeerGiftReceived,args={w.me.nick,w.legacy and "" or item:section()}}
    end
    w.XrrWorld=function()return{SendUseIntent=function(_,verb,id,state,args)
        assert(w~=h)
        queue[#queue+1]={fn=h.OnWorldUseIntent,args={verb,id,state,args,w.number}}
    end}end
    w.printe=function(message) error(message) end;w.printf=w.printe
    w.ui_inventory.UIInventory.properties={}
    add(w,"xrr_script_event")
    add(w,"xrr_use_intent")
    add(w,"xrr_patch_inventory")
    for _,k in ipairs({"trio_bandage","trio_health","trio_crawl","zzzz_trio_gift","zzzz_trio_escort"}) do module(w,k) end
    w:emit("actor_on_first_update")
end

-- Race two rescuers to the same downed player. Then treat peer to peer.
x.down=true;x.me.bleeding=.13
for _,v in ipairs({h,y}) do
    v:supply();v.target=v.mirrors[x];v.shift=42
    v:emit("on_key_press",35)
end
drain()
ok(h.stock==0 and y.stock==1 and x.down and x.me.bleeding==1,"only winning rescuer pays")
ok(y:last()=="st_trio_aid_cancelled" and h:last()=="st_trio_aid_done","separate responses")
x.me.bleeding=.001;now=now+550
y:emit("on_key_press",35);drain()
ok(y.stock==0 and x.down and x.me.bleeding==1,"peer to peer critical treatment")
x.down=false
h.me.bleeding=.002;x:supply();x.target=x.mirrors[h];x.shift=54
x:emit("on_key_press",35);drain()
ok(x.stock==0 and h.me.bleeding==1,"client heals host")
-- Real inventory properties and send handler with two eligible players.
for _,world in ipairs(all) do
    local w=world;local ui=w.ui_inventory.UIInventory
    local ammo=entity(53,0,"ammo")
    function ammo:ammo_get_count()return 26 end
    w.objects[53]=ammo
    ui:InitProperties(ammo,"actor_bag")
    for i=1,2 do
        w.legacy=i==2
        local action=ui.properties["xrr_send_to_"..i].action
        local name=ui:xrr_Name_SendTo(53,"actor_bag",nil,i)
        ui[action[1]](ui,53,"actor_bag",nil,action[2])
        local dest=w.last_recipient
        ok(dest and dest~=w and name:find(dest.me.nick,1,true),"same recipient as real inventory")
        drain()
        ok(dest:last()==w.me.nick.." sent you FMJ x26","inventory gift, old/new callback")
    end
end
local sci=entity(99,1,"stalker");sci.squad=900
h.objects[99]=sci;h.xr_effects.setup_task_target_anomaly()
for _,w in ipairs({x,y}) do w.dialogs_marsh.ecolog_companion_task_1_complete_task(w.me,sci) end
drain()
ok(not h.completed and not x.completed and not y.completed,"neither client can skip the escort")
h.xr_effects.reset_task_target_anomaly(h.me,sci);h:emit("actor_on_update");drain()
for _,w in ipairs({x,y}) do w.dialogs_marsh.ecolog_companion_task_1_complete_task(w.me,sci) end
drain()
ok(h.completed==1 and not x.completed and not y.completed,"race ends in one host completion")
-- A low crouch sends the held visual and clears on exit on both observers.
local gun=entity(87,1,"wpn_ak74")
function gun:get_state()return 0 end
x.me.weapon=gun;x.move=49
x:emit("actor_on_update")
ok(#queue==2 and x.clips[#x.clips][1]=="trio_crawl_fwd","both observers receive prone weapon")
drain()
ok(not x.me.trio_prone_weapon,"first-person weapon unchanged")
for _,v in ipairs({h,y}) do
    local prop=v.mirrors[x].trio_prone_weapon
    ok(prop and prop.bone=="bip01_r_finger1" and prop.hidden.wpn_silencer,"independent prone weapon")
end
-- Refresh an attachment without any local section or stance change.
gun.visible={wpn_silencer=true}
now=now+380;x:emit("actor_on_update");drain()
for _,v in ipairs({h,y}) do
    local prop=v.mirrors[x].trio_prone_weapon
    ok(not prop.hidden.wpn_silencer and prop.hidden.wpn_launcher,"observers agree on fitted parts")
end
-- Hold low crouch while holstering the PM, drawing the AK and returning
-- to the PM. The empty slot is a prone pose too. No short cancel may
-- break the full-body override while the actual weapon changes.
local pistol=entity(88,1,"wpn_pm")
function pistol:get_state() return 0 end
local function switch(item,expected,asset,elapsed)
    local before=#x.clips
    now=now+elapsed
    x.me.weapon=item
    x.move=48
    x:emit("actor_on_update")
    drain()
    local edge=x.clips[#x.clips]
    ok(#x.clips==before+1 and edge[1]==expected and edge[2]>.35,"one sustained clip "..expected)
    for _,v in ipairs({h,y}) do
        v:emit("actor_on_update")
        local prop=v.mirrors[x].trio_prone_weapon
        ok((not asset and not prop) or (prop and prop.path==asset),"current observer prop "..expected)
    end
end
switch(pistol,"trio_crawl_pistol_idle","pm.ogf",20)
switch(pistol,"trio_crawl_pistol_idle","pm.ogf",360)
switch(nil,"trio_crawl_free_idle",nil,17)
switch(gun,"loophole_9_attack_idle_0","ak.ogf",15)
switch(pistol,"trio_crawl_pistol_idle","pm.ogf",12)
-- Missing an end packet still releases both attachments after the timeout.
now=now+751
for _,v in ipairs({h,y}) do
    v:emit("actor_on_update")
    ok(not v.mirrors[x].trio_prone_weapon,"silent sender cleaned up")
end
switch(pistol,"trio_crawl_pistol_idle","pm.ogf",17)
x.move=16;x:emit("actor_on_update")
ok(#queue==2,"standing clears both observers")
drain()
ok(not h.mirrors[x].trio_prone_weapon and not y.mirrors[x].trio_prone_weapon,"no stale hand prop")
x.target=entity(71,1,"stalker");x.target.wounded=true;x.shift=42
ok(not x.trio_bandage.interact(),"no bandage command on an enemy")
print("PASS "..checks.." three-player assertions using xrRazom inventory, script events and use intents")
