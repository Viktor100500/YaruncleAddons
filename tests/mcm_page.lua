-- The settings page against a small copy of the stock MCM page builder.
local function load(name)
    local env=setmetatable({}, {__index=_G})
    local f=assert(loadfile('gamedata/scripts/'..name..'.script'))
    setfenv(f,env);f();return env
end
local function read(path) local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s end
local strings={}
for _,name in ipairs({'voice','mcm','pose','health'}) do
    for id,text in read('gamedata/configs/text/eng/ui_st_trio_'..name..'.xml'):gmatch('<string id="([^"]+)">%s*<text>([^<]*)') do strings[id]=text end
end
game={translate_string=function(id) return strings[id] or id end}
DIK_keys={DIK_C=46,DIK_END=207,DIK_H=35}
ui_events={BUTTON_CLICKED=17}
function GetARGB(a,r,g,b) return table.concat({a,r,g,b},',') end
local function vec() return {set=function(s,x,y,z,w) s.x,s.y,s.z,s.w=x,y,z,w;return s end} end
vector2,Frect=vec,vec
local W,H=1728,1080
function device() return {width=W,height=H} end
getFS=function() return {exist=function() return true end} end

local dead=0
local function control(kind,parent)
    local c={kind=kind,parent=parent,kids={},x=0,y=0,w=563,h=50,shown=true}
    local m={}
    function m:SetWndPos(v) self.x,self.y=v.x,v.y end
    function m:SetWndSize(v) self.w,self.h=v.x,v.y end
    function m:GetHeight() return self.h end
    function m:Show(v) self.shown=v end
    function m:SetText(t) self.text=t end
    function m:SetTextColor(v) self.color=v end
    function m:SetTextureColor(v) self.tint=v end
    function m:InitTexture(t) self.texture=t end
    function m:SetTextureRect() end
    function m:SetStretchTexture() end
    setmetatable(c,{__index=function(_,k)
        if rawget(c,'dead') then dead=dead+1 end
        return m[k]
    end})
    if parent then parent.kids[#parent.kids+1]=c end
    return c
end
local page_xml=read('gamedata/configs/ui/trio_mcm.xml')
local function init(_,key,parent) assert(page_xml:find('<'..key..' ',1,true),key);return control(key,parent) end
function CScriptXmlInit() return {ParseFile=function(_,n) assert(n=='trio_mcm.xml') end,InitStatic=init,InitTextWnd=init,Init3tButton=init} end

local store={}
axr_main={config={r_value=function(_,_,k,_,d) local v=store[k];if v==nil then return d end;return v end}}
local MCM={}
ui_mcm={UI_MCM=MCM,get=function(k) return store[k] end,set=function(k,v) store[k]=v end}
local pending={}
local function exec(t,...) return t[1](...) end
function MCM:Register(c,id) assert(not self.ids[id],'id reused '..id);self.ids[id]=c end
function MCM:AddCallback(id,_,fn) self.ids[id].click=fn end
function MCM:GetCurrentValue(path,opt,v)
    if pending[opt]~=nil then return pending[opt] end
    if v.curr then return v.curr[1]() end
    return store[path..'/'..opt]
end
function MCM:CacheValue(path,opt,value,v)
    pending[opt]=value
    if v.on_selection_functor then exec(v.on_selection_functor,path,opt,value,v) end
end
local function kill(c) rawset(c,'dead',true);for _,k in ipairs(c.kids) do kill(k) end end
function MCM:Reset_opt(tree,path,flags)
    for _,row in ipairs(self.rows or {}) do kill(row) end
    self.rows={}
    for _,v in ipairs(tree.gr) do
        local row=control('row');row.id=v.id
        self.rows[#self.rows+1]=row;self.rows[v.id]=row
        if v.type=='list' then
            if flags and flags.def then self:CacheValue(path,v.id,v.def,v) end
            local box,combo=control('box',row),control('combo',row)
            row.combo=combo
            if v.ui_hook_functor then exec(v.ui_hook_functor,box,{ctrl=combo,cap=control('cap',row)},v,flags or {}) end
        elseif v.type=='image' then
            local pic=control('pic',row);row.pic=pic
            exec(v.ui_hook_functor,control('box',row),{pic=pic},v,{})
            row.h=pic.h
        end
    end
end

trio_voice_manifest=load('trio_voice_manifest')
script_name=function() return 'trio_voice' end
local heard={}
printf=function() end
sound_object=setmetatable({s2d=1},{__call=function(_,key) return {length=function() return key:find('fight') and 1500 or 9000 end,
    play=function(self,obj,delay,flags) assert(flags==1 and delay==0);heard[#heard+1]=key;self.on=true end,
    playing=function(self) return self.on end,stop=function(self) self.on=false;heard.stopped=(heard.stopped or 0)+1 end} end})
trio_voice=load('trio_voice');trio_voice_mcm=load('trio_voice_mcm')
trio_head_data=load('trio_head_data');trio_head=load('trio_head')
trio_mcm_ui=load('trio_mcm_ui')
local mcm=load('trio_pose_mcm')
local tree=mcm.on_mcm_load();tree=mcm.on_mcm_load() -- MCM collects pages more than once
local gui=setmetatable({ids={}},{__index=MCM})
local function open(flags) gui:Reset_opt(tree,'trio_pose',flags) end
open()

local order={}
for _,row in ipairs(gui.rows) do order[#order+1]=row.id end
assert(table.concat(order,' ')=='voice voice_table voice_helmet voice_key face_gap face face_table other_gap other_title keybind health_key',table.concat(order,' '))
assert(not gui.rows.voice.combo.shown and not gui.rows.face.combo.shown)

-- Table text, row by row, exactly as a person reads it.
local function lines()
    local by,ys={},{}
    for _,c in ipairs(gui.rows.voice_table.pic.kids) do
        if c.text then
            local y=c.kind=='left' and c.y or c.y-1
            if not by[y] then by[y]={};ys[#ys+1]=y end
            table.insert(by[y],c.text)
            assert(c.x>=0 and c.x+c.w<=544,c.text)
        end
    end
    table.sort(ys)
    local out={}
    for _,y in ipairs(ys) do out[#out+1]=table.concat(by[y],' | ') end
    return out
end
local text=lines()
for _,l in ipairs(text) do print(l) end
assert(text[1]=='Loner | Voice 1 | Voice 1 in helmet | Voice 2 | Voice 2 in helmet')
assert(text[6]=='Mercenary | Voice 1 | Voice 1 in helmet | English')
local count=0
local content=trio_voice_mcm.get_content()
for _,v in ipairs(trio_voice_manifest.VOICES) do
    local n=0
    for _,item in ipairs(content) do if item[1]==v.id then n=n+1 end end
    assert(n==1,v.id);count=count+1
end
assert(#content==count+1 and count==30)

-- One selected mark per section, always the pending value.
local function marks(row)
    local n=0
    local function walk(c) if c.kind=='fill' and c.tint and c.tint:find('207,208,58',1,true) and not c.tint:find('^200,') and c.shown then n=n+1 end;for _,k in ipairs(c.kids) do walk(k) end end
    walk(gui.rows[row]);walk(gui.rows[row..'_table']);return n
end
local function click(row,text)
    local kids=gui.rows[row].kids
    if row:find('_table') then kids=gui.rows[row].pic.kids else kids=kids[1].kids end
    for i,c in ipairs(kids) do if c.text==text then
        for j=i,1,-1 do if kids[j].kind:find('^chip') then return kids[j].click() end end
    end end
    error(text)
end
assert(marks('voice')==1 and marks('face')==1)
click('voice_table','Voice 1 in helmet')
assert(pending.voice=='stalker_3' and marks('voice')==1)
assert(#heard==1 and heard[1]:find('human\\stalker_3\\',1,true),heard[1])
click('voice_table','Voice 1 in helmet')
assert(#heard==2 and heard[2]~=heard[1] and heard.stopped==1,'a second click replaces the line')
for _,v in ipairs(trio_voice_manifest.VOICES) do
    local n=#heard
    assert(trio_voice.preview(v.id) and #heard==n+1,'silent voice '..v.id)
    assert(not heard[#heard]:find('story',1,true),heard[#heard])
end
local said=#heard
assert(not trio_voice.preview('auto') and #heard==said) -- main menu: no faction yet
db={actor={character_community=function() return 'actor_bandit' end}}
assert(trio_voice.preview('auto') and heard[#heard]:find('bandit_1',1,true))
db=nil;said=#heard
local portrait,tiles
local function face_parts()
    portrait,tiles=nil,{}
    for _,c in ipairs(gui.rows.face_table.pic.kids) do
        if c.kind=='img' then if not portrait then portrait=c else tiles[#tiles+1]=c end end
        assert(c.x>=-0.01 and c.x+c.w<=546.01 and c.y+c.h<=gui.rows.face_table.pic.h+2.01,table.concat({c.kind,c.x,c.y,c.w,c.h,gui.rows.face_table.pic.h},' '))
    end
end
face_parts()
assert(#tiles==21 and portrait.texture=='ui\\trio_faces\\auto')
for _,c in ipairs(gui.rows.face_table.pic.kids) do if c.kind=='hit' then c.click();break end end
assert(pending.face=='f01' and portrait.texture=='ui\\trio_faces\\f01' and marks('face')==1)
-- Restore defaults rebuilds the page; nothing may touch a destroyed control.
open({def=true});face_parts()
assert(#heard==said,'only a click on a voice speaks')
assert(pending.voice=='auto' and pending.face=='auto' and marks('voice')==1 and marks('face')==1)
assert(portrait.texture=='ui\\trio_faces\\auto')
click('voice_table','English');open();assert(marks('voice')==1 and pending.voice=='killer_7')
pending={};store['trio_voice/voice']='killer_2';store['trio_pose/face']='no_such_face';open()
face_parts();assert(portrait.texture=='ui\\trio_faces\\auto')
for _,size in ipairs({{1024,768},{1920,1080},{3440,1440}}) do W,H=size[1],size[2];open();face_parts() end
assert(dead==0,'touched a destroyed control')
print('PASS MCM page: order, voice table, gallery, marks, defaults, migration, screen shapes')
