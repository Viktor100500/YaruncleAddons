-- The panel art has R. Hand / R. Leg on screen left; the right limbs' bars must sit there.
local moved={}
local xml={query=function(_,p) return {p} end,setElementAttr=function(_,n,a) moved[n]=a end,
    setText=function() end,insertElement=function() return "new" end,getElementAttr=function() return {} end}
local patch
axr_main={config={r_value=function() return false end}}
function getFS() return {exist=function() return true end} end
function device() return {width=1920,height=1080} end
function RegisterScriptCallback(_,f) patch=f end
dofile("gamedata/scripts/modxml_trio_status.script")
on_xml_read()
patch([[ui\ui_custom_msgs.xml]],xml)
for _,limb in ipairs({"arm","leg"}) do
    for _,layer in ipairs({"_bar","_bar_bg","_bar_green"}) do
        local r,l=moved["bhs_health_right"..limb..layer],moved["bhs_health_left"..limb..layer]
        assert(r and l and r.x<l.x and r.y==l.y,limb..layer)
    end
end
print("HUD limb sides match the labels")
