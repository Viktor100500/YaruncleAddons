-- PDA news must end above the ammo and fire mode labels without losing height.
local nodes={sp_log_list={x="10",y="300",width="300",height="400"},mp_log_list={x="10",y="50",width="300",height="200"}}
local xml={query=function(_,p) return {nodes[p]} end,getElementAttr=function(_,n) return n end,
    setElementAttr=function(_,n,a) for k,v in pairs(a) do n[k]=v end end}
local patch
axr_main={config={r_value=function() return false end}}
function getFS() return {exist=function() return true end} end
function RegisterScriptCallback(_,f) patch=f end
dofile("gamedata/scripts/modxml_trio_status.script")
for _,size in ipairs({{1920,1080},{1728,1117},{2560,1080}}) do
    function device() return {width=size[1],height=size[2]} end
    nodes.sp_log_list.y,nodes.sp_log_list.height="300","400"
    on_xml_read()
    patch([[ui\messages_window_16.xml]],xml)
    local a,b=nodes.sp_log_list,nodes.mp_log_list
    local ammo_top=768-(193+36)*768/1117
    assert(a.y+a.height<=ammo_top and a.height==400,"long list lifted, height kept")
    assert(b.y=="50" and b.height=="200","a list already clear is left alone")
end
print("PDA news stay above the weapon labels")
