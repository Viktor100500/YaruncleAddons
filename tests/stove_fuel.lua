-- luajit tests/stove_fuel.lua  (stubs, no game)
local objs, stove_box = {}, {}
local function item(id, sec, uses, where)
	objs[id] = { where = where, uses = uses, id = function() return id end,
		section = function() return sec end, get_remaining_uses = function(o) return o.uses end }
end
function stove_box:iterate_inventory_box(f)
	for _, o in pairs(objs) do if o.where == "stove" then f(nil, o) end end
end

db = { actor = { iterate_inventory = function(_, f)
	for _, o in pairs(objs) do if o.where == "actor" then f(nil, o) end end
end } }
function get_object_by_id(id) if id == 500 then return stove_box end return objs[id] end
function IsItem() return true end
function random_key_table(t) return (next(t)) end

local UICook = {}
function UICook:CheckAvailFuel(tier)
	for sec in pairs(self.cooking_fuel) do
		if self.fuel[sec] >= tier and next(self.objs[sec] or {}) then return true end
	end
	return false
end
function UICook:GetAvailFuel(tier) return "wood" end
function UICook:GetSelectedMeal() return { fuel_tier = 1 } end
function UICook:OnCook()
	local sec = self:GetAvailFuel(1, true)
	local id = sec and random_key_table(self.objs[sec] or {})
	if id then objs[id].uses = objs[id].uses - 1 end
end
item_cooking = { UICook = UICook }
ui_stove_furniture = { UICookStove = { GiveStashToActor = function() end } }
dofile("gamedata/scripts/zzzzzzzzz_trio_stove_fuel.script")
on_game_start()

-- actor_has: what the window read from the backpack and other boxes, not the stove.
local function cook(stove_fuel, other_fuel, times)
	objs = {}
	local read = {}
	for i, f in ipairs(stove_fuel) do item(i, f[1], f[2], "stove") end
	for i, f in ipairs(other_fuel) do
		item(100 + i, f[1], f[2], f[3])
		read[f[1]] = read[f[1]] or {}
		read[f[1]][100 + i] = f[2]
	end
	ui_stove_furniture.UICookStove.GiveStashToActor({ obj_id = 42 }, 500)
	local dlg = setmetatable({ obj = { id = function() return 42 end }, objs = read,
		fuel = { wood = 1, kero = 3 }, cooking_fuel = { wood = true, kero = true } }, { __index = UICook })
	for _ = 1, times or 1 do
		if dlg:CheckAvailFuel(1) then dlg:OnCook() end
	end
	local left = {}
	for _, o in pairs(objs) do left[o.where] = (left[o.where] or 0) + o.uses end
	return left
end

local left = cook({ { "kero", 3 } }, { { "wood", 3, "actor" } })
assert(left.stove == 2 and left.actor == 3, "stove fuel goes first")
left = cook({}, { { "wood", 3, "actor" }, { "wood", 3, "box" } })
assert(left.actor == 2 and left.box == 3, "backpack goes before other boxes")
left = cook({ { "wood", 1 } }, { { "wood", 3, "actor" } }, 2)
assert(left.stove == 0 and left.actor == 2, "a used-up item is not offered again")
left = cook({}, {})
assert(next(left) == nil, "no fuel, nothing to burn")
print("stove_fuel: OK")
