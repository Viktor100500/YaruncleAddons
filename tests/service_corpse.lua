-- "Service" is not offered for a dead stalker's things.
-- Run from the repository root: luajit tests/service_corpse.lua
local function noop() end
local alive={}
local function owner(id,stalker,dead) return {id=function() return id end,stalker=stalker,alive=function() return not dead end} end
local actor,corpse,friend,box=owner(0,true),owner(1,true,true),owner(2,true),owner(3,false)
db={actor=actor}
function IsStalker(o) return o.stalker end
local function item(id,p) return {id=function() return id end,parent=function() return p end,section=function() return 'vest' end} end
local items={item(10,actor),item(11,corpse),item(12,friend),item(13,box)}
trio_service_logic={supports=function() return true end,scan=function() return {items={[10]=true,[11]=true,[12]=true,[13]=true}} end}
level={object_by_id=function(id) return items[id-9] end}
ui_inventory={UIInventory={InitProperties=noop}}
ui_workshop={UIWorkshop={InitCallBacks=noop,Close=noop}}
CUIScriptWnd={Update=noop,OnKeyboard=noop}
function xrr_register_cleanup() end
local e=setmetatable({},{__index=_G}); setfenv(assert(loadfile('gamedata/scripts/zzzzzzzz_trio_service.script')),e)()
e.on_game_start()
local inv=ui_inventory.UIInventory
assert(inv:TrioServiceAvailable(items[1]),'own item')
assert(not inv:TrioServiceAvailable(items[2]),'corpse item')
assert(inv:TrioServiceAvailable(items[3]),'living companion unchanged')
assert(inv:TrioServiceAvailable(items[4]),'box unchanged')
assert(e.open_target(inv,11)==nil)
print('PASS service on corpse')
-- The menu itself: npc_bag stays for boxes and companions, not for a corpse.
local partner
local menu={properties={},GetPartner=function() return partner end}
for _,case in ipairs({{corpse,nil},{friend,true},{box,true}}) do
 partner=case[1]
 inv.InitProperties(menu,items[1],'npc_bag')
 assert(menu.properties.trio_service.cont.npc_bag==case[2])
end
inv.InitProperties(menu,items[1],'actor_bag')
assert(menu.properties.trio_service.cont.actor_bag,'own side keeps it while searching')
print('PASS service menu bags')
