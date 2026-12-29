local root,release=...
release=release or "gamedata/"
local mix="ya_radio\\tracks\\"
local blob,handlers,peerRequest=nil,{}
local function build(host)
 local w
 local env=setmetatable({
    XrrHosting=host, XrrSessionActive=true,
    bind_hf_base={hf_binder_wrapper={},get_wrapper=function(id) assert(id==17); return w end},
    se_load_var=function() return blob end, printf=function(f,...) if f:sub(1,1)=="!" then error(string.format(f,...)) end end,
    bit_or=function() return 1 end, FS={}, time_global=function() return 0 end,
    ini_file=function()return {} end, game_ini=function() return {} end, game={translate_string=function(v) return v end},
    level={name=function()return "k00_marsh"end}, utils_data={collect_section=function()return {}end},
    xrr_use_intent={host_bridge=function(id,k,s) blob=s end,
        register=function(v,f) if host then handlers[v]=f end end,
        request=function(r)peerRequest=r; handlers[r.verb](r.obj_id,r.state,r.args,"77")end},
    xrr_register_cleanup=function()end,super=function()end
 },{__index=_G})
 env._G=env
 local ini,order={},{}
 for _,p in ipairs({root.."245- Hideout Furniture - Aoldri/gamedata/configs/plugins/placeable_radio/radio_base.ltx",root.."245- Hideout Furniture - Aoldri/gamedata/configs/plugins/placeable_radio/radio_extended.ltx",release.."configs/plugins/placeable_radio/radio_ya_mix.ltx"}) do
    local cur
    for line in io.lines(p) do
        local k=line:match("^%[(.-)%]")
        if k then cur={};ini[k]=cur;table.insert(order,host and #order+1 or 1,k) end
        local key,val=line:match("^(%w+)%s*=%s*(%S+)")
        if key then cur[key]=val end
    end
 end
 assert(#order==8)
 env.ini_file_ex=function() return {get_sections=function()return order end,r_string_ex=function(_,sec,k)return ini[sec][k] end}end
 env.getFS=function()return {file_list_open=function(_,_,p)
     local names={"song.ogg"}
     if p==mix then names={};for i=1,23 do names[host and i or 24-i]=string.format("mix%02d.ogg",i)end end
     if p=="ya_radio\\gap\\" then names={"pause.ogg"}end
     return {Size=function()return #names end,GetAt=function(_,i)return names[i+1]end}
 end}end
 env.sound_object=setmetatable({s3d=0},{__call=function(_,path)
    return {path=path,playing=function(s)return s.active end,play_at_pos=function(s)s.active=not path:find("interact") end,stop=function(s)s.active=false end}
 end})
 local module=setmetatable({},{__index=env})
 env.placeable_radio=module
 env.class=function(n)module[n]={net_destroy=function()end};return function()end end
 local src=assert(io.open(root.."245- Hideout Furniture - Aoldri/gamedata/scripts/placeable_radio.script")):read("*a")
 for _,var in ipairs({"path_radio_ch","path_radio_session","radio_ch_names","radio_frequencies","radio_vol","safety_lock","psi_vol"}) do
    src=src:gsub("local "..var.."(%s*=)",var.."%1",1)
 end
 setfenv(assert(loadstring(src)),module)()
 local cl=module.placeable_radio_wrapper
 local patch=setmetatable({},{__index=env})
 setfenv(assert(loadfile(root.."xrRazom Co-op/gamedata/scripts/xrr_patch_hf_radio.script")),patch)()
 patch.on_game_start()
 w=setmetatable({object={id=function()return 17 end,position=function()return 1 end,set_tip_text=function()end},init=true},{__index=cl})
 w:__init(w.object)
 for i,p in ipairs(module.path_radio_ch) do
    if p==mix then w.channel=i;assert(tonumber(module.radio_frequencies[i])==98.7) end
 end
 assert(w.channel and #w.radio_ch[w.channel]==23)
 return w
end
math.randomseed(50)
local h=build(true)
local p=build(false)
assert(p.channel~=h.channel)
p:action_radio_start()
p:action_radio_ch(p.channel)
assert(peerRequest.args:find(mix,1,true)==1)
for i=1,60 do
 h:update(10)
 p:update(10)
 assert(h.radio_selected==h.channel and p.radio_selected==p.channel)
 local function active(w)
    local ch=w.channel
    local track=w.radio_ch[ch][w.radio_now[ch]]
    return track:playing() and track or w.radio_session[ch][w.radio_session_now[ch]]
 end
 local a,b=active(h),active(p)
 assert(a.path==b.path and a:playing() and b:playing() and a.volume==b.volume)
 assert(a.path:find("ya_radio",1,true)==1)
 a:stop()
end
p:action_radio_stop()
h:update(10);p:update(10)
assert(not h.radio_state and not p.radio_state)
print("HF: 8 stations, client choice -> host, 60 synced events, reversed file and station order, off: OK")
