-- Lua 5.1. Exercise both legacy defaults and live MCM changes.
local checks = 0
local function check(value)
    checks = checks + 1
    assert(value, "LSZ check " .. checks)
end

local function run(default, saved, missing)
    local handlers, opts = {}, saved or {}
    local counts = {roll=0, evaluate=0, execute=0}
    local function roll() counts.roll = counts.roll + 1 end
    if default then handlers.npc_on_update = roll end
    local scheme = {
        Enable=default, npc_on_update=roll,
        eva_kill_wounded={evaluate=function(self)
            counts.evaluate=counts.evaluate+1
            return self.eligible
        end},
        act_kill_wounded={execute=function(self)
            counts.execute=counts.execute+1
            return "native"
        end}
    }
    if missing then scheme.npc_on_update=nil end
    local env = setmetatable({
        ini_file=function(path)
            check(path == [[ai_tweaks\xrs_kill_wounded.ltx]])
            return {r_bool_ex=function() return default end}
        end,
        clsid={stalker=1,script_stalker=2,actor=3,xrr_avatar=4,mutant=5},
        db={storage={[7]={pstor={}}}},
        xrs_kill_wounded=scheme, printf=function() end,
        axr_main={config={r_value=function(_,section,key,typ)
            check(section=="mcm" and typ==1)
            return opts[key]
        end}},
        RegisterScriptCallback=function(k,f)
            check(handlers[k]==nil or handlers[k]==f)
            handlers[k]=f
        end,
        UnregisterScriptCallback=function(k,f)
            check(handlers[k]==f)
            handlers[k]=nil
        end
    }, {__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/zzzz_trio_lsz_ai_mcm.script")),env)()
    local page=env.on_mcm_load()
    check(page.id=="lsz_ai_tweaks" and page.sh)
    for i,key in ipairs({"surrender","finish"}) do
        local row=page.gr[i+1]
        check(row.id==key and row.def==default and row.type=="check" and row.val==1)
    end
    env.on_game_start()
    if missing then
        check(scheme.Enable==default and not handlers.on_option_change)
        check((handlers.npc_on_update==roll)==default)
        return
    end
    check(scheme.Enable==true)
    local npc={eligible=true,st={},reset=function(self) self.st.timer=nil end}
    local function entity(c)
        return {id=function() return 7 end, clsid=function() return c end,
            critically_wounded=function() return false end,
            in_smart_cover=function() return false end}
    end
    local function verify(surrender,finish)
        local state=env.db.storage[7].pstor
        state.wounded_state="wounded"
        state.wounded_fight="false"
        local function ignored(source,target)
            local flags={override=false,result=true}
            handlers.on_enemy_eval(entity(source),entity(target),flags)
            return flags.override and not flags.result
        end
        check(ignored(1,2)==not finish)
        for class=3,5 do
            check(not ignored(1,class))
            check(not ignored(class,1))
        end
        state.wounded_fight="true"
        check(not ignored(1,2))
        state.wounded_fight="false"
        state.wounded_state="nil"
        check(not ignored(1,2))
        local prev=counts.roll
        if handlers.npc_on_update then handlers.npc_on_update() end
        check(counts.roll==prev+(surrender and 1 or 0))
        prev=counts.evaluate
        npc.eligible=true
        check(scheme.eva_kill_wounded.evaluate(npc)==finish)
        npc.eligible=false
        check(not scheme.eva_kill_wounded.evaluate(npc))
        check(counts.evaluate==prev+(finish and 2 or 0))
        prev=counts.execute
        npc.st.timer,npc.st.selected_id=10,23
        check((scheme.act_kill_wounded.execute(npc)=="native")==finish)
        check(counts.execute==prev+(finish and 1 or 0))
        if not finish then check(not npc.st.timer and not npc.st.selected_id) end
    end
    if saved then verify(not default,default) else verify(default,default) end
    for _,surrender in ipairs({false,true,false}) do
        for _,finish in ipairs({true,false}) do
            opts["lsz_ai_tweaks/surrender"]=surrender
            opts["lsz_ai_tweaks/finish"]=finish
            handlers.on_option_change(true)
            handlers.on_option_change(true)
            verify(surrender,finish)
        end
    end
end
for _,default in ipairs({false,true}) do
    run(default)
    run(default,{["lsz_ai_tweaks/surrender"]=not default})
    run(default,nil,true)
end
print(checks.." LSZ checks passed")
