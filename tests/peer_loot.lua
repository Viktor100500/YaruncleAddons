-- Run after loading Modded Exes hspairs and spairs plus the addon.
local remote, visible, count = true, true, 0
local gui = {mode="loot", npc_id=21488, IsShown=function() return visible end}
ui_inventory = {GUI=gui}
XrrIsConnected = function() return remote end
printf = function(fmt, ...)
    local msg = string.format(fmt, ...)
    assert(msg:find("container=21488", 1, true))
    count = count + 1
end
local function compare(t,a,b) return t[a] < t[b] end
local function draw(t)
    local out = {}
    for k in spairs(t,compare) do out[#out+1]=k end
    return table.concat(out,",")
end
local ok, err = pcall(draw,nil)
assert(not ok and err:find("pairs"))
on_game_start()
local first=hspairs
on_game_start()
assert(first==hspairs)
assert(draw(nil)=="" and count==1)
assert(draw({b=18,a=20})=="b,a")
assert(draw({})=="")
assert(not pcall(draw,false))
remote=false
assert(not pcall(draw,nil))
remote=true
visible=false
assert(not pcall(draw,nil))
visible=true
gui.mode="trade"
assert(not pcall(draw,nil))
gui.mode="loot"
for i=1,10 do assert(draw(nil)=="") end
assert(count==3)
