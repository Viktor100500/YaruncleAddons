-- LuaJIT, run from the repository root. Catalogue contract, no game/network.
local env = setmetatable({}, {__index=_G})
setfenv(assert(loadfile("gamedata/scripts/trio_pose_catalog.script")), env)()
local count = 0
local function check(value, message) assert(value, message); count=count+1 end
local seen, grouped = {}, 0
for _, category in ipairs(env.categories()) do
    check(type(category.label)=="string", "category translation key")
    local items=env.list(category.id)
    check(#items>0 and #items<=5, "category fits pose wheel")
    grouped=grouped+#items
    for _, pose in ipairs(items) do
        check(not seen[pose.id], "unique pose id"); seen[pose.id]=true
        check(pose.idle==pose.id and pose.pose_id==pose.id, "exact clip id")
        check(pose.label=="trio_pose_name_"..pose.id, "translation key")
        check(pose.api=="anim" and pose.focus_height>=.2 and pose.focus_height<=1.1, "camera contract")
        for _, phase in ipairs({"enter_before","enter","idle","exit","exit_after"}) do
            if pose[phase] then check(pose[phase.."_sec"]>0, "phase duration") end
        end
        if pose.category=="standing" and pose.id~="drunk_idle_0" then
            check(#pose.actions==1 and pose.actions[1]=="smoke" and pose.action_variants.smoke=="standing", "standing action whitelist")
        elseif pose.category=="sit_knee" then
            check(#pose.actions==2 and pose.actions[1]=="bread" and pose.actions[2]=="guitar"
                and pose.action_variants.guitar=="sit_knee", "NPC sit_knee bread and phased guitar")
        elseif pose.category=="sit_ass" then
            check(#pose.actions==7, "NPC sit_ass actions")
        else check(#pose.actions==0, "unsupported posture offers no actions") end
    end
end
check(grouped==19 and #env.list()==19, "all 19 poses grouped once")
check(#env.list("unknown")==0 and env.get("unknown")==nil, "unknown ids fail closed")
local copy=env.get("sit_2_idle_0");copy.actions[1]="bad";copy.action_variants.smoke="bad";copy.idle="bad"
check(env.get("sit_2_idle_0").actions[1]=="vodka" and env.get("sit_2_idle_0").idle=="sit_2_idle_0", "deep copy pose")
local cats=env.categories();cats[1].id="bad"
check(env.categories()[1].id=="sit", "deep copy categories")
local sleep=env.get("sleep_idle_0")
check(sleep.enter_before=="idle_0_to_sit_0" and sleep.enter_before_sec==51/30
    and sleep.enter=="sit_to_sleep_0" and sleep.enter_sec==111/30, "sleep entry chain")
check(sleep.exit=="sleep_to_sit_0" and sleep.exit_sec==121/30
    and sleep.exit_after=="sit_0_to_idle_0" and sleep.exit_after_sec==21/30, "sleep exit chain")
check(env.get("sit_2_idle_0").focus_height==.5, "quick sit focus preserved")
check(env.get("idle_0_idle_1")==nil and env.get("idle_0_idle_0")==nil, "torso-only standing rejected")
check(env.get("sleep_idle_1")==nil, "duplicate sleep hidden")
check(env.get("sleep_idle_2").enter=="sit_2_to_sleep_2" and env.get("sleep_idle_3").exit_after=="sit_2_to_idle_0", "seated dozing transitions")
local knee=env.get("sit_1_idle_0"); knee.actions[1]="bad"
check(env.get("sit_1_idle_0").actions[1]=="bread", "knee action list deep copied")
local motion=setmetatable({axr_main={callback_add=function() end}}, {__index=_G})
setfenv(assert(loadfile("gamedata/scripts/trio_actions_motion.script")),motion)()
local bread=assert(motion.choose("bread"))
check(bread.clip=="item_2_attack_0" and bread.item=="bread", "native knee bread clip and prop")
local sway=env.get("drunk_idle_0")
check(sway and sway.category=="standing" and sway.idle_sec==91/30
    and sway.omf=="actors\\stalker_animation.omf", "native stationary sway duration and source")
check(#sway.actions==0 and not next(sway.action_variants) and not sway.enter and not sway.exit
    and not sway.item, "sway has no actions, attachment or invented transitions")
check(env.get("chest_0_idle_3")==nil and env.get("stoya_flyachka_idle")==nil, "duplicate and unverified prop poses remain hidden")
check(#env.excluded()>0, "excluded groups documented")
print("PASS "..count.." catalogue contract checks (no game/network)")
