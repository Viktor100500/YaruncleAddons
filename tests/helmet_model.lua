-- Model safety contracts only: no rendering, engine or network claim.
local model=setmetatable({},{__index=_G})
setfenv(assert(loadfile('gamedata/scripts/trio_helmet_model.script')),model)()
local VISUAL='actors\\stalker_neutral\\stalker_neutral_1'
local NAME='trio_helmet_world'
local current,ctx,objects
local eq_calls,stale_calls=0,0
local game_mt={__eq=function()
    eq_calls=eq_calls+1;error('No such operator [__eq] defined in class [game_object]')
end}
local n=0
local function check(value,message) assert(value,message);n=n+1 end
local trap_ok=pcall(function() return setmetatable({},game_mt)==setmetatable({},game_mt) end)
check(not trap_ok and eq_calls==1,'shared native equality trap is active')
eq_calls=0
db={actor=setmetatable({n=0},game_mt)};level={object_by_id=function(id) return objects and objects[id] end}
local function fixture()
    model.clear()
    ctx={reads=0,adds=0,removes=0,lines={},exists=true,
        body=VISUAL,helmet='dynamics\\outfit\\helm_hardhat'}
    local o={n=2,atts={},shaders={{texture='act\\act_stalker_neutral_1'},{texture='act\\act_face_mask_03'}}}
    setmetatable(o,game_mt)
    current=o;objects={[2]=o}
    function o:id() return self.n end
    function o:alive() return true end
    function o:get_visual_name() return VISUAL end
    function o:bone_id() return 15 end
    function o:get_default_shaders() return self.shaders end
    function o:get_attachment(name)
        local at=self.atts[name]
        if not at or not ctx.rewrap then return at end
        -- Distinct Lua wrapper, same native property storage on every lookup.
        return setmetatable({},{__index=at,__newindex=at})
    end
    function o:remove_attachment(name) ctx.removes=ctx.removes+1;self.atts[name]=nil end
    function o:add_attachment(name)
        ctx.adds=ctx.adds+1
        if ctx.fail=='add' then error('add failed') end
        local at={}
        if ctx.fail=='marker' then setmetatable(at,{__newindex=function(_,k,v)
            if k=='userdata' then error('marker write failed') end
            rawset(at,k,v)
        end}) end
        if ctx.fail=='marker_read' or ctx.fail=='marker_mismatch' then
            setmetatable(at,{__newindex=function(_,k,v)
                if k~='userdata' then rawset(at,k,v) end
            end,__index=function(_,k)
                if k=='userdata' and ctx.fail=='marker_read' then error('marker read failed') end
                return nil
            end})
        end
        for _,method in ipairs({'set_type' ,'set_parent_bone','set_position','set_rotation','set_scale'}) do
            at[method]=function(_,x,y,z)
                if ctx.fail==method then error('setter failed') end
                if method=='set_rotation' then ctx.rotation={x,y,z} end
            end
        end
        self.atts[name]=at
        if ctx.fail=='add_nil' then return nil end
        if ctx.fail=='add_after_create' then error('add failed after creation') end
        return at
    end
    system_ini=function() return {
        line_exist=function(_,section,key) return not ctx.lines[section..'/'..key] end,
        r_string=function(_,section,key)
            check(not ctx.lines[section..'/'..key],'missing native key must not be read')
            ctx.reads=ctx.reads+1
            return key=='actor_visual' and ctx.body or ctx.helmet
        end} end
    getFS=function() return {exist=function() return ctx.exists end} end
    return o
end
local o=fixture();check(model.apply(o,'a'),'valid resource attaches')
check(ctx.adds==1 and ctx.reads==2,'read allowlisted keys once')
check(model.inspect(o).attached and model.inspect(o).key=='a','own attachment inspect')
check(model.apply(o,'a') and ctx.adds==1,'stable attachment is reused')
-- Where the engine's setHPB sends the helmet's own up axis, in head bone space.
local h,p,b=math.rad(ctx.rotation[1]),math.rad(ctx.rotation[2]),math.rad(ctx.rotation[3])
local up_x=math.sin(p)*math.sin(h)*math.cos(b)+math.cos(h)*math.sin(b)
local up_z=math.sin(h)*math.sin(b)-math.sin(p)*math.cos(h)*math.cos(b)
check(up_x>0.99 and up_z>0 and up_z<0.2,'helmet stands on head bone +X, brim tipped forward')
model.clear();check(not o.atts[NAME] and ctx.removes==1,'own attachment cleaned')
for _,missing in ipairs({'novice_outfit/actor_visual','helm_hardhat/visual'}) do
    o=fixture();ctx.lines[missing]=true
    check(not model.apply(o,'a') and ctx.reads==0 and ctx.adds==0,'missing INI key fails before native read/add')
end
o=fixture();ctx.exists=false
check(not model.apply(o,'a') and ctx.reads==0 and ctx.adds==0,'missing mesh fails before read/add')
o=fixture();getFS=nil
check(not model.apply(o,'a') and ctx.reads==0 and ctx.adds==0,'missing VFS fails closed')
o=fixture();system_ini=function() return nil end
check(not model.apply(o,'a') and ctx.adds==0,'missing INI fails closed')
o=fixture();ctx.body='actors\\other'
check(not model.apply(o,'a') and ctx.adds==0,'wrong outfit mapping rejected')
o=fixture();ctx.helmet='dynamics\\other'
check(not model.apply(o,'a') and ctx.adds==0,'wrong helmet mapping rejected')
for _,shaders in ipairs({{},{{texture='act\\other'}},{{texture='act\\act_stalker_neutral_1'}},
    {{texture='act\\act_stalker_neutral_1'},{texture='act\\act_face_mask_03'},{texture='act\\other'}},
    {{texture='act\\act_stalker_neutral_1'},{texture='act\\act_face_mask_03'},{texture='act\\act_face_mask_03'}},
    {{texture='act\\act_stalker_neutral_1'},{texture={}}},{false}}) do
    o=fixture();o.shaders=shaders
    check(not model.apply(o,'a') and ctx.adds==0 and ctx.reads==0,'unreviewed materials fail before native read/add')
end
o=fixture();o.shaders=false
check(not model.apply(o,'a') and ctx.adds==0,'invalid shader result refused')
o=fixture();local foreign={};o.atts[NAME]=foreign
local applied,reason=model.apply(o,'a')
check(not applied and reason=='attachment_name_busy' and o.atts[NAME]==foreign and ctx.adds==0,'preexisting same-name prop preserved with reason')
model.clear();check(o.atts[NAME]==foreign and ctx.removes==0,'unowned prop never cleaned')
o=fixture();check(model.apply(o,'a'),'prepare replacement test');o.atts[NAME]=foreign
check(not model.inspect(o).attached and model.inspect(o).key=='0','external replacement is not owned')
model.clear();check(o.atts[NAME]==foreign and ctx.removes==0,'external replacement survives clear')
check(not model.apply(o,'a') and o.atts[NAME]==foreign,'external replacement survives apply')
for _,failure in ipairs({'add','add_nil','add_after_create','marker','marker_read','marker_mismatch','set_type','set_parent_bone','set_position','set_rotation','set_scale'}) do
    o=fixture();ctx.fail=failure;o.atts.foreign=foreign
    local applied,reason=model.apply(o,'a')
    check(not applied and reason:match('^attachment_setup_failed:'),'partial failure has stable diagnostic reason')
    check(not o.atts[NAME] and o.atts.foreign==foreign and not model.inspect(o).attached,'partial failure clears only its own prop')
    ctx.fail=nil;check(model.apply(o,'a'),'retry after partial failure succeeds')
end
o=fixture();ctx.rewrap=true
check(model.apply(o,'a'),'native marker survives fresh wrapper at construction')
check(o:get_attachment(NAME)~=o:get_attachment(NAME),'fixture creates distinct wrappers')
check(model.apply(o,'a') and ctx.adds==1 and model.inspect(o).attached,'fresh wrappers reuse marker-owned attachment')
model.clear();check(not o.atts[NAME] and ctx.removes==1,'fresh wrapper removal succeeds by native marker')
model.clear()
-- All game objects share one throwing __eq, including actor, avatars and NPCs.
local function clone(source,id)
    local o={}
    for k,v in pairs(source) do o[k]=v end
    o.n=id;o.atts={foreign=foreign};setmetatable(o,game_mt);objects[id]=o
    return o
end
local function destroy(o)
    objects[o.n]=nil
    for k,v in pairs(o) do
        if type(v)=='function' then o[k]=function()
            stale_calls=stale_calls+1;error('destroyed userdata method: '..k)
        end end
    end
end
o=fixture();local actor=clone(o,0);db.actor=actor
local avatar=clone(o,3);local npc=clone(o,4)
check(model.apply(actor,'a') and model.apply(o,'a') and model.apply(avatar,'a'),'multiple live game objects apply without native equality')
check(not model.inspect(npc).attached and model.inspect(npc).key=='0','foreign object inspect has no inherited state')
model.clear(npc)
check(model.inspect(actor).attached and model.inspect(o).attached and model.inspect(avatar).attached,'clearing foreign object preserves all owned props')
model.clear(avatar)
check(not avatar.atts[NAME] and model.inspect(actor).attached and model.inspect(o).attached,'target clear keeps other objects intact')
check(actor.atts.foreign==foreign and o.atts.foreign==nil and avatar.atts.foreign==foreign,'foreign props preserved')
-- Replace object under the same numeric ID. No method may touch the old ref.
local old=o;destroy(old);o=clone(avatar,2)
check(not model.inspect(old).attached and model.inspect(old).key=='0','stale inspect inert before replacement poll')
check(not model.inspect(o).attached,'recycled ID is not an owned identity')
model.clear(old)
check(model.apply(o,'a') and model.inspect(o).attached,'new object under recycled ID gets its own prop')
check(not model.inspect(old).attached,'old ref stays unowned after recycled apply')
-- Also exercise apply replacement before any explicit clear of the stale ref.
old=o;destroy(old);o=clone(avatar,2)
check(model.apply(o,'a') and model.inspect(o).attached,'apply discards stale ID record without reading it')
model.clear(old)
check(model.inspect(o).attached and o.atts.foreign==foreign,'late stale clear preserves new and foreign props')
-- A different live lookup wrapper with the same ID is insufficient proof.
local alternate=clone(avatar,2)
check(not model.inspect(o).attached,'same ID with distinct raw reference fails closed')
model.clear(o)
check(not alternate.atts[NAME] and alternate.atts.foreign==foreign,'stale wrapper clear cannot mutate current ID owner')
objects[2]=o;model.clear();db.actor=nil
check(not actor.atts[NAME] and actor.atts.foreign==foreign,'global cleanup preserves actor foreign props')
check(eq_calls==0,'no native equality including swallowed pcall paths')
check(stale_calls==0,'no methods on destroyed game object references')
print('helmet_model '..n..' checks PASS')
