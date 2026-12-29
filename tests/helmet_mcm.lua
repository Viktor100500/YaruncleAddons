DIK_keys={DIK_C=46,DIK_END=207,DIK_H=35,DIK_F8=66}
local function load(name)
 local env=setmetatable({}, {__index=_G})
 local f=assert(loadfile('gamedata/scripts/'..name..'.script'))
 setfenv(f,env);f();return env
end
trio_mcm_ui=load('trio_mcm_ui')
trio_voice_mcm={get_option=function() return {id='voice'} end}
trio_head=load('trio_head')
for _,catalog in ipairs({false,{bare_only=true,suits={a={}}},{heads={{id='f00',front=1}},helmets={},suits={a={}}}}) do
 trio_head_data=catalog or nil
 local page=load('trio_pose_mcm').on_mcm_load()
 local found={}
 for _,option in ipairs(page.gr) do assert(not found[option.id]);found[option.id]=option end
 for _,id in ipairs({'voice','voice_key','keybind','health_key'}) do assert(found[id],id) end
 assert(found.voice_key.def==46 and found.keybind.def==207 and found.health_key.def==35)
 if catalog and not catalog.bare_only then assert(found.face.content[1][1]=='auto')
 else assert(not found.face and not found.face_table) end
end
local values={}
ui_mcm={get=function(key) return values[key] end}
local wheel=load('trio_voice_wheel')
trio_voice_wheel=wheel
assert(wheel.get_comments_key()==46)
values['trio_pose/voice_key']=47
assert(wheel.get_comments_key()==47)
local health=load('trio_health')
assert(health.key()==35)
values['trio_pose/health_key']=47
assert(health.key_conflict(47))
print('PASS MCM controls for full, bare and absent catalogs; C/H defaults, rebind and shared conflict')
