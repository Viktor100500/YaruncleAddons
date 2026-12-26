-- Run from the repository root with Lua 5.1 or LuaJIT.
dofile("gamedata/scripts/ao_cooking_ui.script")
on_game_start() -- no GAMMA UI
local meal = {sec = "soup", fuel_tier = 2, {sec = "meat"}, {sec = "water"}}
local class = {Update = function() error("original update") end,
               GetSelectedMeal = function() return meal end}
item_cooking = {UICook = class}
on_game_start()
local update = class.Update
on_game_start()
assert(class.Update == update)

local function icon()
    return {shown = false, IsShown = function(self) return self.shown end,
            IsCursorOverWindow = function(self)
                assert(self.shown, "queried a hidden icon")
                return true
            end}
end
local tooltip, list, ticks = nil, true, 0
CUIScriptWnd = {Update = function() ticks = ticks + 1 end}
function time_global() return 42 end
local dialog = setmetatable({
    ci_cook = icon(), ingre_ico = {icon(), icon(), icon()},
    msg_wnd_timer = 41, msg_wnd = {Show = function(_, show) assert(not show) end},
    item_info = {Update = function(_, _, section) tooltip = section end},
    CC = {Update = function() tooltip = "recipe list"; return list end}
}, {__index = class})
dialog:Update()
assert(ticks == 1 and dialog.msg_wnd_timer == nil and tooltip == "recipe list")
for i, expected in ipairs({"soup", "tch_fuel_2_ico", "meat", "water"}) do
    local widget = i == 1 and dialog.ci_cook or dialog.ingre_ico[i - 1]
    widget.shown = true
    dialog:Update()
    assert(tooltip == expected)
    widget.shown = false
    dialog:Update()
    assert(tooltip == "recipe list")
end
list = false
dialog:Update()
assert(tooltip == nil)
print("cooking_ui OK")
