-- Resource-compatible furniture must explicitly declare its actions. Until
-- shifted NPC actions exist, never inherit the ground item_* animation set.
local function module(name)
    local e=setmetatable({}, {__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),e)()
    return e
end
local furniture=module("trio_furniture_motion")
for _,kind in ipairs({"chair","bed"}) do
    local c=furniture.clips(kind)
    assert(type(c.actions)=="table" and #c.actions==0, kind.." cannot inherit ground actions")
    assert(type(c.action_variants)=="table" and next(c.action_variants)==nil)
    c.actions[1]="sausage";c.action_variants.sausage="chair"
    local fresh=furniture.clips(kind)
    assert(#fresh.actions==0 and next(fresh.action_variants)==nil, "callers cannot mutate the shared whitelist")
end
axr_main={callback_add=function() end}
local actions=module("trio_actions_motion")
for _,id in ipairs(actions.list()) do
    assert(not actions.choose(id,nil,"chair"), "unverified chair variant must fail closed: "..id)
end
print("furniture_actions PASS: explicit empty compatibility, isolated snapshots, seven unverified chair variants refused")
