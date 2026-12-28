-- Pass the GAMMA mods directory as the first argument, including its trailing slash.
-- From repository root with Lua 5.1. Uses the installed CP1251 strings and font
-- advances. This models native text controls, not X-Ray rendering.
local mods=(...) or './GAMMA/mods/'
local fonts=mods..'308- Tactical Fonts for Anomaly 1k - CryoManne/gamedata/textures/ui/'
local rus=mods..'287- G.A.M.M.A. Massive Text Overhaul Project - SageDaHerb and Dr.Pr1nkos/gamedata/configs/text/rus/'
local function read(path)
    local f=assert(io.open(path,'rb'))
    local data=f:read('*a')
    f:close()
    return data
end
local function localized(file,id)
    local xml=read(rus..file..'.xml')
    return assert(xml:match('<string id="'..id..'">%s*<text>(.-)</text>'))
end
local function font(id)
    local ini=read(fonts..'ui_font_letter_'..id..'_1600.ini')
    local f={height=tonumber(ini:match('height%s*=%s*(%d+)'))}
    for code,x,right in ini:gmatch('(%d%d%d)%s*=%s*(%d+)%s*,%s*%d+%s*,%s*(%d+)') do
        f[tonumber(code)]=right-x
    end
    return f
end
local title,body=font(18),font(16)
local function pixels(text,f)
    local w=0
    for i=1,#text do w=w+assert(f[text:byte(i)]) end
    return w
end
local kit=localized('st_items_upgrades_simple','st_upgr_o_magical')..' '..localized('ui_st_inventory','st_cap_upgr_2')
local raw=localized('st_items_upgrades_simple','st_upgr_o_magical_desc'):gsub('%s+',' ')
assert(pixels(kit,title)==762,'unexpected font or localized name')
local lore=assert(raw:match('^(.-)\\n'))
local long=lore:rep(6)..'\\n%c[yellow]Power: 100%'
local texts={kit=raw,short='A short description.',long=long,other=long,token='One token.'}
local names={kit=kit,short='AK',long=kit,other='AK',token=('W'):rep(55)}
local sx,sy,cursor
local function lines(text,f,width)
    local rows={}
    for paragraph in (text:gsub('%%c%[.-%]',''):gsub('\\n','\n')..'\n'):gmatch('(.-)\n') do
        local line=''
        for word in paragraph:gmatch('%S+') do
            local nextline=line=='' and word or line..' '..word
            if line~='' and pixels(nextline,f)>width*sx then
                rows[#rows+1]=line
                line=word
            else line=nextline end
        end
        rows[#rows+1]=line
    end
    return rows
end

-- Reuse the release tests' control/keyboard mocks and run all regressions
-- against the staged script. Stock Update deliberately caches by section.
dofile('tests/tooltip.lua')
local translate=game.translate_string
game.translate_string=function(id) return texts[id] or translate(id) end
GetCursorPosition=function() return cursor end
local function textwnd(w,x,y,width,height,f,simple)
    w.x,w.y,w.w,w.h,w.complex=x,y,width,height,not simple
    function w:SetTextComplexMode(v) self.complex=v end
    function w:AdjustWidthToText()
        assert(not self.complex,'cannot measure in multiline mode')
        self.w=pixels(self.text,f)/sx
    end
    function w:AdjustHeightToText()
        self.rows=self.complex and lines(self.text,f,self.w) or {self.text}
        self.h=#self.rows*f.height/sy
    end
    return w
end
local function make()
    local c=utils_ui.UIInfoItem
    local function blank()
        local o=setmetatable({},{__index=c})
        o:__init()
        return o
    end
    local t=blank()
    local function widget(...) return textwnd(blank().desc,...) end
    t.frame.w=388
    -- The release mock gives every caption 400 units. Use our actual XML.
    local xml=read('gamedata/configs/ui/ui_trio_tooltip.xml')
    t._trio_tooltip.caption.w=assert(tonumber(xml:match('<caption[^>]-width="(%d+)"')))
    t.name=widget(12,20,363,20,title,true)
    t.weight=widget(12,40,363,20,title,true)
    t.value=widget(198,40,164,16,title)
    t.note=widget(12,60,355,20,body)
    t.note:Show(false)
    textwnd(t.desc,12,80,353,10,body)
    t.ammo=widget(12,0,350,34,body)
    t.parts=widget(12,0,350,40,body)
    t.parts_txt=widget(12,0,350,20,body)
    t.CC.part={prof=widget(0,0,350,40,body),row_end=1}
    t.CC.recipes.prof.h=40
    return t
end
local function update(t,sec)
    if t.section~=sec then t.name:SetText(names[sec]) end
    t:Update(nil,sec)
end
local checks=0
local function verify(t,sec,expanded)
    local s=t._trio_tooltip
    local n=t.name
    assert(n:GetText()==names[sec] and n.x>=12 and n.x+n.w<=t.frame.w-12)
    local rows=n.complex and n.rows or {n.text}
    assert(table.concat(rows,' ')==names[sec])
    for _,line in ipairs(rows) do assert(pixels(line,title)<=n.w*sx+0.01,'title overflow') end
    for _,line in ipairs(t.desc.rows) do assert(pixels(line,body)<=t.desc.w*sx+0.01,'description overflow') end
    assert(t.desc.x>=12 and t.desc.x+t.desc.w<=t.frame.w-12)
    assert(n.y+n.h==t.weight.y and t.weight.y==t.value.y and t.note.y==t.weight.y+20)
    assert(t.desc.y>=t.note.y+(t.note.shown and t.note.h or 20))
    local bottom=t.desc.y+t.desc.h
    for _,w in ipairs({t.stats_dialog,t.ammo,t.parts_txt,t.parts,t.recipes_txt,t.recipes,s.caption,s.parts}) do
        if w.shown then
            assert(w.y>=bottom and w.x>=0 and w.x+w.w<=t.frame.w,'overlapping or protruding block')
            bottom=w.y+w.h
        end
    end
    assert(bottom<t.frame.h and t.frame.h==s.height)
    assert(t.dialog.x>=8 and t.dialog.x+t.frame.w<=1016 and t.dialog.y>=8 and t.dialog.y+t.frame.h<=760)
    assert(s.expanded==expanded)
    if sec=='long' or sec=='other' then
        assert(s.overflow and t.desc.text:find('Power: 100%',1,true))
        assert((t.desc.text==long)==expanded)
    else assert(not s.overflow and t.desc.text==texts[sec]) end
    if names[sec]==kit then assert(#rows==2 and t.weight.y>40) end
    if names[sec]=='AK' then assert(not n.complex and t.weight.y==40) end
    checks=checks+1
end
for _,res in ipairs({1728,1920}) do
    sx,sy=res/1024,1080/768
    local t=make()
    local cell={IsShown=function()return true end,IsCursorOverWindow=function()return true end}
    local cc={owner={item_info=t},hover={idx=1},cell={cell}}
    local function pgdn(sec)
        cell.section=sec
        local key=utils_ui.UICellContainer.OnKeyboard
        local used=key(cc,209,1)
        key(cc,209,0)
        return used==true
    end
    -- A card that only overflows once the title wraps. All data must
    -- stay on the card even when the description itself has not changed.
    cursor={x=1024,y=768}
    t.ammo:Show(false)
    t.parts:Show(false)
    t.parts_txt:Show(false)
    t.recipes:Show(false)
    t.recipes_txt:Show(false)
    t.stats_dialog:Show(true)
    names.kit='AK'
    t.stats_dialog.h=747-80-#lines(raw,body,t.desc.w)*body.height/sy-20
    update(t,'kit')
    assert(not t._trio_tooltip.overflow and math.abs(t.frame.h-747)<0.001)
    names.kit=kit
    t.name:SetText(kit)
    update(t,'kit')
    assert(t._trio_tooltip.overflow and t.frame.h<=752 and t.desc.text~=raw)
    t=make()
    cc.owner.item_info=t
    for _,p in ipairs({{0,0},{1024,0},{1024,768},{0,768},{512,384}}) do
        cursor={x=p[1],y=p[2]}
        for pass,sec in ipairs({'kit','short','long','other','token','kit'}) do
            local large=sec=='long' or sec=='other'
            t.stats_dialog:Show(large)
            t.ammo:Show(large)
            t.parts:Show(large)
            t.parts_txt:Show(large)
            t.recipes:Show(large)
            t.recipes_txt:Show(large)
            t.note:Show(large)
            t.note:SetText('Trade note\\nNearby source')
            update(t,sec)
            verify(t,sec,false)
            local h=t.frame.h
            update(t,sec)
            verify(t,sec,false)
            assert(h==t.frame.h)
            if large then
                assert(pgdn(sec))
                verify(t,sec,true)
                update(t,sec)
                verify(t,sec,true)
                assert(pgdn(sec) and h==t.frame.h and t.frame.w==388)
                verify(t,sec,false)
            else
                assert(not pgdn(sec))
                verify(t,sec,false)
            end
            if sec=='kit' and cursor.x==512 and pass==1 then
                print(res,'kit',#t.name.rows,'rows',t.weight.y,'weight y',t.frame.h,'height')
            end
        end
    end
end
print('PASS R28-02 '..checks..' modeled layouts')
