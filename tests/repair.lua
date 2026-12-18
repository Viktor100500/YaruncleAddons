-- Run from the installation root. Probe only two repair scripts, not UI or networking.
local function noop() end
local function blank() return "" end
local ui, bag, box = {}, {}, {}
item_repair = {UIRepair=ui}
utils_xml, ui_item = {get_color=blank}, {get_sec_name=blank}
game_statistics, utils_obj = {increment_statistic=noop}, {play_sound=noop}
function empty_table(t) for k in pairs(t) do t[k]=nil end end
function IsItem(kind, sec) return kind=="multiuse" and sec=="kit" end
db={actor={iterate_inventory=function(_,f) if bag[1] then f(nil,bag[1]) end end}}
GetStashesInRange=noop
function IterateStashesInRange(f) if box[2] then f(nil,box[2]) end end
function get_object_by_id(id) return bag[id] or box[id] end
utils_item={discharge=function(o) assert(o.n>0) o.n=o.n-1 end}
local root="GAMMA/mods/"
dofile(arg[1] or root.."143- Keep Crafting Window Opened - Demonized/gamedata/scripts/zz_item_repair_keep_crafting_window_open.script")
dofile(arg[2] or root.."471- Craft From Stashes - tetrider/gamedata/scripts/zzzzzz_item_repair_nearby_stashes.script")
on_game_start()
local function kit(id)
    return {n=1,get_remaining_uses=function(o) return o.n end,id=function() return id end,section=function() return "kit" end}
end
local function cell(o) return {GetCell_Selected=function() return o end} end
local failures=0
local function probe(name, duplicate, missing)
    local target={value=60,set_condition=function(t,v) t.value=v*100 end}
    local bonus, chosen, other={n=1},kit(2),kit(1)
    bag[1],box[2]=duplicate and other or nil,chosen
    local dialog=setmetatable({CC={cell(target),cell(bonus)},con_val={[4]=80},
        obj=chosen,section="kit",multiUseItemsObj={},cap_menu={SetText=noop}}, {__index=ui})
    dialog:CollectValidItems(chosen,"kit")
    if missing then box[2]=nil end
    dialog:OnRepair()
    local ok=target.value==(missing and 60 or 80) and other.n==1
        and chosen.n==(missing and 1 or 0) and bonus.n==(missing and 1 or 0)
    if not ok then failures=failures+1 end
    print(("%s %s target=%.0f selected=%d other=%d bonus=%d"):format(
        ok and "PASS" or "FAIL",name,target.value,chosen.n,other.n,bonus.n))
end
probe("last-charge",false,false)
probe("selected-in-box",true,false)
probe("removed-before-click",false,true)
os.exit(failures==0 and 0 or 1)
