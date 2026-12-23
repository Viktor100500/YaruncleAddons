-- luajit tests/nearby_ui.lua [repository root]
local root = arg[1] or "."
local dot=string.char(183)
local now = 100
function time_global() return now end
ui_events = {LIST_ITEM_SELECT=1}
game = {translate_string=function(s) return s == 'st_kg' and 'kg' or s end}
local cursor={x=0,y=0}
function GetCursorPosition() return cursor end
function Frect() return {set=function(self) return self end} end
local function control()
    local c={shown=true,enabled=true,text='',over=false,items={}}
    function c:Show(v) self.shown=v end
    function c:IsShown() return self.shown end
    function c:Enable(v) self.enabled=v end
    function c:IsEnabled() return self.enabled end
    function c:SetText(v) self.text=v end
    function c:ClearList() self.clears=(self.clears or 0)+1;self.items={};self.current=0 end
    function c:AdjustWidthToText() self.width=#self.text*5 end
    function c:GetAbsoluteRect(r) r.x1,r.y1,r.x2,r.y2=658,736,798,760 end
    function c:GetWidth() return self.width end
    function c:GetHeight() return self.height or 20 end
    function c:SetCurrentIdx(i) self.idx=i end
    function c:AddItem(text,id) self.items[#self.items+1]={text=text,id=id} end
    function c:CurrentID() return self.current end
    function c:IsCursorOverWindow() return self.over end
    return c
end
CScriptXmlInit=function() return {
    ParseFile=function(_,p) assert(p=='trio_nearby.xml') end,
    InitComboBox=function() return control() end,
    InitTextWnd=function() return control() end
} end
local inv={CC={npc_bag={prof={}}},npc_dialog={},callbacks={},tg_hint_step=200,
    _trio_search_ui={actor_bag={query='bolt',weighted=true},npc_bag={query='kit',weighted=false}}}
for _,name in ipairs({'npc_name','npc_community','npc_rank','npc_rank_icon','npc_icon',
    'npc_money','npc_community_icon','npc_community_overlay','player_putall','npc_takeall',
    'npc_weight_cap','npc_weight','npc_weight_max'}) do inv[name]=control() end
inv.npc_community:Show(false)
function inv:Register(c,id) c.registered=id end
function inv:AddCallback(id,event,fn) self.callbacks[id]=fn end
function inv:SetHint(t) self.last_hint=t end
local seen={}
inv.item_info={Update=function(self,obj,sec,flags)
    seen[#seen+1]={obj=obj,flags=flags}
    self.id=obj and obj:id()
end,Reset=function(self) self.id=nil end}
local ui=setmetatable({},{__index=_G})
local fn=assert(loadfile(root..'/gamedata/scripts/trio_nearby_ui.script'));setfenv(fn,ui);fn()
trio_nearby_transfer={bulk_pending=function(i) return i.bulk_active end}
local selected={}
ui.init(inv,function(id) selected[#selected+1]=id or 'all' end)
local s=inv._trio_nearby_ui
local a={id=10,label='Ammo 1m #10',weight=24.5,limit=60,items={}}
local b={id=20,label='Ammo 2m #20',weight=0,items={}}
local snap={sources={a,b},by_id={[10]=a,[20]=b},owner_by_id={[101]=10,[102]=20}}
ui.open(inv,snap,nil)
assert(s.enabled and s.combo.shown and not inv.npc_name.shown)
assert(#s.combo.items==3 and s.combo.items[1].id==-1)
assert(s.combo.items[2].text=='Ammo 1m #10 '..dot..' 24.5 / 60 kg')
assert(not inv.player_putall.enabled and not inv.npc_takeall.shown)
assert(not inv.npc_weight.shown and not inv.npc_weight_max.shown)
assert(not s.message.shown)
-- Event identities are game IDs, unaffected by list order or duplicate names.
s.combo.current=20;inv.callbacks.trio_nearby_sources();assert(selected[1]==20)
s.combo.current=-1;inv.callbacks.trio_nearby_sources();assert(#selected==1)
ui.refresh(inv,snap,20,false)
s.combo.current=-1;inv.callbacks.trio_nearby_sources();assert(selected[2]=='all')
s.combo.current=999;inv.callbacks.trio_nearby_sources();assert(#selected==2)
assert(inv.player_putall.enabled and inv.npc_takeall.enabled and inv.npc_takeall.shown)
assert(inv.npc_weight.text=='0 kg' and not inv.npc_weight_max.shown)
inv.bulk_active=true;ui.pending(inv,true,false);ui.update(inv)
s.combo.current=10;inv.callbacks.trio_nearby_sources()
assert(not s.combo.enabled and #selected==2 and not inv.player_putall.enabled and not inv.npc_takeall.enabled)
inv.bulk_active=nil;ui.pending(inv,false,false);ui.update(inv)
assert(s.combo.enabled and inv.player_putall.enabled and inv.npc_takeall.enabled)
-- Full weights come from snapshot even if search hides contents.
ui.refresh(inv,snap,10,false)
assert(inv.npc_weight.text=='24.5 kg' and inv.npc_weight_max.text=='(max 60 kg)')
assert(inv._trio_search_ui.actor_bag.query=='bolt' and inv._trio_search_ui.actor_bag.weighted)
assert(inv._trio_search_ui.npc_bag.query=='kit' and not inv._trio_search_ui.npc_bag.weighted)
-- Tooltip receives the actual owner of hovered ID, with prior flags retained.
local flags={value_str='cost',note_str='native note',other=42}
local obj={id=function() return 102 end}
inv.item_info:Update(obj,nil,flags)
assert(seen[#seen].flags.note_str=='native note\nAmmo 2m #20 '..dot..' 0 kg')
assert(seen[#seen].flags.other==42 and flags.note_str=='native note')
assert(ui.source_hint(inv,101)=='Ammo 1m #10 '..dot..' 24.5 / 60 kg')
assert(ui.source_hint(inv,999)==nil)
local clears=s.combo.clears
ui.refresh(inv,snap,10,true,'full')
assert(s.combo.clears==clears,'reason-only refresh must retain native dropdown capture')
assert(not inv.player_putall.enabled and not inv.npc_takeall.enabled)
assert(s.message.text=='trio_nearby_full')
now=now+4600;ui.update(inv);assert(s.message.text=='trio_nearby_pending')
ui.refresh(inv,snap,999,false)
assert(s.selected==nil and s.message.text=='trio_nearby_unavailable')
cursor.x,cursor.y=681,742;ui.update(inv);assert(inv.last_hint=='trio_nearby_choose')
-- Same container and label order have no implicit effect on queries.
ui.refresh(inv,{sources={b,a},by_id=snap.by_id,owner_by_id=snap.owner_by_id},10,false)
assert(not s.message.shown,'source switch clears previous refusal')
assert(s.selected==10 and s.combo.text=='Ammo 1m #10 '..dot..' 24.5 / 60 kg')
ui.refresh(inv,{sources={},by_id={},owner_by_id={}},nil,false)
assert(s.empty.shown and #s.combo.items==1)
ui.close(inv)
assert(not s.enabled and not s.combo.shown and not s.message.shown and not s.empty.shown)
assert(inv.npc_name.shown and not inv.npc_community.shown and inv.player_putall.enabled)
inv.item_info:Update(obj,nil,flags);assert(seen[#seen].flags==flags)
ui.open(inv,snap,nil);assert(s.selected==nil and s.combo.text=='trio_nearby_all')
local long=ui.source_label({id=30,label=string.rep('W',120)..' 3m #30',weight=12,limit=60})
assert(#long<=39 and long:find('3m #30',1,true) and long:find('12 / 60 kg',1,true))
local eng_translate=game.translate_string
game.translate_string=function(key) return key=='st_kg' and string.char(234,227) or eng_translate(key) end
local rus=ui.source_label(a)
assert(rus:find('24,5 / 60',1,true) and not rus:find('60,0',1,true))
local med=string.char(204,229,228,232,246,232,237,224)
local ammo=string.char(207,224,242,240,238,237,251)
local six={sources={},by_id={},owner_by_id={}}
for id=41,46 do
    local src={id=id,weight=169.8,limit=170,label="Storage #"..id}
    if id==42 or id==46 then src.named=true;src.label=id==42 and med or ammo end
    six.by_id[id]=src
    six.owner_by_id[1000+id]=id
    table.insert(six.sources,1,src)
end
ui.refresh(inv,six,42,false)
assert(s.combo.idx==5 and s.combo.text==med.." "..dot.." 169,8 / 170 "..string.char(234,227))
assert(s.combo.items[2].id==46 and s.combo.items[2].text:find(ammo,1,true)==1)
s.combo.current=s.combo.items[2].id;inv.callbacks.trio_nearby_sources()
assert(selected[#selected]==46)
table.sort(six.sources,function(x,y) return x.id<y.id end)
ui.refresh(inv,six,46,false)
assert(s.combo.idx==6 and s.combo.text==ui.source_hint(inv,1046))
six.by_id[46].label=ammo..string.rep(string.char(216),50).." 12"
function s.measure:AdjustWidthToText() self.width=#self.text*7 end
ui.refresh(inv,six,46,false)
assert(#s.combo.text*7<=205 and s.combo.text:find("...",1,true) and s.combo.text:find("12 "..dot.." 169,8 / 170",1,true))
assert(not s.combo.text:find("#",1,true) and s.selected==46)
local qualifier=" "..dot.." 3.0 m "..dot.." #11188"
local fallback=ui.source_label({label=string.rep("W",35)..qualifier,qualifier=qualifier,weight=5.4,limit=170})
assert(fallback:find(qualifier.." "..dot.." 5,4 / 170",1,true))
print('nearby_ui PASS: native selection IDs, state, hints, refusal expiry, snapshots, 04 preservation')
