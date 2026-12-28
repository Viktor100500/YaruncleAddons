local pos={x=-147,y=.55,z=-290}
function pos:distance_to(b) return math.sqrt((self.x-b.x)^2+(self.y-b.y)^2+(self.z-b.z)^2) end
local bed={x=-148,y=.85,z=-291}
local map,section="k00_marsh","placeable_bed_2"
db={actor={position=function() return pos end}}
level={name=function() return map end,object_by_id=function(id)
 if id==9 then return {section=function() return section end,position=function()return bed end} end
end}
local function nearby(_,want_id) if want_id then return 21 end return false end
item_tent={get_nearby_tent=nearby}
local storm=false
surge_manager={is_started=function()return storm end}
local cls={}
function cls:TestAndShow(force)
 if self.error then error("fixture") end
 assert(item_tent.get_nearby_tent(1.5,true)==21)
 assert(not item_tent.get_nearby_tent(3.5))
 if self.tired<5000 then return "awake" end
 if self.bleeding or self.radiation then return "sick" end
 return force or item_tent.get_nearby_tent(1.5)
end
ui_sleep_dialog={UISleep=cls}
dofile("gamedata/scripts/zzzz_trio_sleep.script")
on_game_start();on_game_start()
local u={ph_sleepbag_id=9,tired=6500}
local function check(expected)
 assert(cls.TestAndShow(u)==expected)
 assert(item_tent.get_nearby_tent==nearby)
end
check(true)
u.tired=3000;check("awake");u.tired=6500
u.bleeding=true;check("sick");u.bleeding=false
u.radiation=true;check("sick");u.radiation=false
storm=true;check(false);storm=false
map="l01_escape";check(false);map="k00_marsh"
section="ph_sleepbag";check(false);section="placeable_bed_1"
u.ph_sleepbag_id=nil;check(false);u.ph_sleepbag_id=9
pos.x=-144;check(false)
pos.x=-125;bed.x=-126;check(false)
pos.x=-157;pos.z=-311;bed.x=-158;bed.z=-311;check(true)
u.error=true;assert(not pcall(cls.TestAndShow,u));assert(item_tent.get_nearby_tent==nearby)
print("PASS courtyard beds, native health/tiredness gates, other areas, weather and teardown")
