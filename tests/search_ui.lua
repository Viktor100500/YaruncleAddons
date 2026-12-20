-- luajit tests/search_ui.lua [repository root]
local root = arg[1] or "."
ui_events = {WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=2,EDIT_TEXT_COMMIT=4,BUTTON_CLICKED=6}
DIK_keys = {MOUSE_1=100,MOUSE_2=101,MOUSE_3=102,DIK_RETURN=28,DIK_ESCAPE=1,
    DIK_TAB=15,DIK_6=7,DIK_O=24,DIK_Z=44,DIK_LSHIFT=42,DIK_LCONTROL=29,DIK_GRAVE=41,DIK_Q=16,DIK_W=17,DIK_E=18,
    DIK_RSHIFT=54,DIK_RCONTROL=157,DIK_LMENU=56,DIK_RMENU=184}
GetARGB = function(a,r,g,b) return {a,r,g,b} end
vector2 = function() return {set=function(_,x,y) return {x=x,y=y} end} end
local controls = {}
local function control()
    local c = {value="",shown=true,over=false,pos={x=0,y=0},w=346,h=24,enabled=true}
    function c:GetText() return self.value end
    function c:SetText(v) self.value=v end
    function c:TextControl() return self end
    function c:Show(v) self.shown=v end
    function c:Enable(v) self.enabled=v end
    function c:IsCursorOverWindow() return self.over end
    function c:CaptureFocus(v) self.captured=v end
    function c:GetWndPos() return self.pos end
    function c:GetWidth() return self.w end
    function c:GetHeight() return self.h end
    function c:SetWndPos(v) self.pos={x=v.x,y=v.y} end
    function c:SetWndSize(v) self.w=v.x;self.h=v.y end
    function c:SetTextureColor(v) self.color=v;self.paints=(self.paints or 0)+1 end
    function c:SetLineTo(...) self.endpoints={...} end
    controls[#controls+1]=c
    return c
end
CScriptXmlInit=function() return {
    ParseFile=function(_,path) assert(path=="ui_trio_search.xml") end,
    InitStatic=function(_,path,parent) local c=control();c.parent=parent;c.path=path;return c end,
    InitTextWnd=function(_,path,parent) local c=control();c.parent=parent;c.path=path;return c end,
    InitEditBox=function(_,path,parent) local c=control();c.parent=parent;c.path=path;return c end,
    Init3tButton=function(_,path,parent) local c=control();c.parent=parent;c.path=path;return c end
} end
local native_calls={}
CUIScriptWnd={OnKeyboard=function(inv,dik,action)
    native_calls[#native_calls+1]={dik,action}
    local s=inv._trio_search_ui
    if dik==DIK_keys.DIK_RETURN and action==1 and s.focus then
        inv.callbacks["trio_search_"..s.focus..4]() -- native commit message
    end
    return true
end}
local ui=setmetatable({}, {__index=_G})
local fn=assert(loadfile(root.."/gamedata/scripts/trio_search_ui.script"));setfenv(fn,ui);fn()
local function cc(height)
    local p,d,pad=control(),control(),control()
    p.pos={x=14,y=119};p.h=height;d.pos={x=0,y=height-50};pad.w=5;pad.h=height
    return {prof=p,drag_down=d,pad=pad,AdjustWnd=function(self,x,y,w,h)
        self.prof.pos={x=x,y=y};self.prof.w=w;self.prof.h=h
    end}
end
local inv={mode="loot",CC={actor_bag=cc(610),npc_bag=cc(575)},callbacks={}}
function inv:Register(c,id) c.id=id end
function inv:AddCallback(id,event,fn) self.callbacks[id..event]=fn end
local changed={}
ui.init(inv,function(_,bag,query,weighted) changed[#changed+1]={bag,query,weighted} end)
local s=inv._trio_search_ui
local a,n=s.actor_bag,s.npc_bag
ui.reset(inv,true)
assert(s.enabled and a.visible and n.visible and not a.weighted and not n.weighted)
assert(inv.CC.actor_bag.prof.pos.y==147 and inv.CC.actor_bag.prof.h==582)
assert(inv.CC.npc_bag.prof.pos.y==147 and inv.CC.npc_bag.prof.h==547)
assert(#changed==0, "reset must not reapply previous predicates")
for _,b in ipairs({a,n}) do
    assert(b.cross[1].parent==b.clear_button and b.arrow[1].parent==b.sort_button)
    assert(not b.cross[1].enabled and not b.arrow[1].enabled)
    assert(b.cross[1].endpoints[1]==8 and b.arrow[1].endpoints[1]==57)
end
-- CP1251 query fixtures stand in for native editor output, not keyboard proof.
a.search.value=string.char(225,200,237,184).."%.[]OZ"
ui.update(inv);assert(#changed==1 and changed[1][1]=="actor_bag" and changed[1][2]==a.search.value)
assert(changed[1][3]==false)
local paint_count=a.arrow[1].paints+a.cross[1].paints
ui.update(inv);assert(#changed==1, "unchanged frames must not rebuild")
assert(a.arrow[1].paints+a.cross[1].paints==paint_count, "unchanged frames must not repaint line colors")
n.search.value="other";ui.update(inv);assert(#changed==2 and changed[2][1]=="npc_bag")
inv.callbacks.trio_weight_actor_bag6()
assert(a.weighted and not n.weighted and a.active.shown and changed[3][3]==true)
inv.callbacks.trio_clear_actor_bag6()
assert(a.search.value=="" and a.weighted and n.search.value=="other" and not n.weighted)
inv.callbacks.trio_weight_actor_bag6();assert(not a.weighted and not a.active.shown)
ui.counts(inv,0,2,true,true);assert(a.empty.shown and not n.empty.shown)
ui.counts(inv,2,0,true,true);assert(not a.empty.shown and n.empty.shown)
-- Native keyboard dispatch stays exactly the original DIK/action, no layout state.
a.search.over=true
assert(ui.block_key(inv,DIK_keys.MOUSE_1,1));assert(s.focus=="actor_bag")
for _,dik in ipairs({DIK_keys.DIK_O,DIK_keys.DIK_Z,DIK_keys.DIK_LSHIFT}) do
    assert(ui.keyboard(inv,dik,1));assert(native_calls[#native_calls][1]==dik)
    assert(ui.keyboard(inv,dik,2));assert(native_calls[#native_calls][2]==2)
end
local old=a.search.value
assert(ui.block_key(inv,DIK_keys.DIK_ESCAPE,1));assert(ui.keyboard(inv,DIK_keys.DIK_ESCAPE,1))
assert(s.focus==nil and a.search.value==old)
assert(ui.block_key(inv,DIK_keys.DIK_ESCAPE,2));assert(ui.keyboard(inv,DIK_keys.DIK_ESCAPE,2))
assert(not ui.block_key(inv,DIK_keys.DIK_ESCAPE,1));assert(not ui.keyboard(inv,DIK_keys.DIK_ESCAPE,1))
-- Pre-held modifiers are not retroactively latched by hold.
a.search.over=true;ui.block_key(inv,DIK_keys.MOUSE_1,1)
s.blocked[DIK_keys.DIK_LSHIFT]=nil
assert(ui.block_key(inv,DIK_keys.DIK_LSHIFT,"hold") and s.blocked[DIK_keys.DIK_LSHIFT]==nil)
assert(ui.block_key(inv,DIK_keys.DIK_LSHIFT,2) and s.blocked[DIK_keys.DIK_LSHIFT]==nil)
ui.keyboard(inv,DIK_keys.DIK_TAB,1);assert(s.focus=="npc_bag")
ui.keyboard(inv,DIK_keys.DIK_RETURN,1);assert(s.focus==nil)
ui.close(inv)
assert(not s.enabled and not a.visible and not n.visible)
assert(inv.CC.actor_bag.prof.pos.y==119 and inv.CC.actor_bag.prof.h==610)
assert(inv.CC.npc_bag.prof.pos.y==119 and inv.CC.npc_bag.prof.h==575)
inv.mode="inventory";ui.reset(inv,true)
assert(a.visible and not n.visible and inv.CC.npc_bag.prof.h==575)
ui.reset(inv,true);assert(inv.CC.actor_bag.prof.pos.y==147 and inv.CC.actor_bag.prof.h==582)
ui.reset(inv,false);assert(not s.enabled and inv.CC.actor_bag.prof.h==610)
print("PASS actual minimal search UI: independent bags/clear/weight, local icon geometry, native-only dispatch, focus/release, empty state, exact viewport restore")

-- Trade-only and ordinary-only callers need no dummy containers for the other mode.
local trade={mode="trade",CC={actor_trade_bag=cc(390),npc_trade_bag=cc(390)},callbacks={}}
trade.Register,trade.AddCallback=inv.Register,inv.AddCallback
for _,name in ipairs({"actor_trade_bag","npc_trade_bag"}) do trade.CC[name].prof.pos.y=337 end
ui.init(trade,function()end);ui.reset(trade,true)
local ts=trade._trio_search_ui
local ta,tn=ts.actor_trade_bag,ts.npc_trade_bag
assert(ta.visible and tn.visible and not ts.actor_bag and not ts.npc_bag)
for _,name in ipairs({"actor_trade_bag","npc_trade_bag"}) do
    local b=ts[name]
    assert(b.panel.pos.x==14 and b.panel.pos.y==337)
    assert(trade.CC[name].prof.pos.y==365 and trade.CC[name].prof.h==362)
end
ta.search.value="actor query";tn.search.value="npc query";ui.update(trade)
assert(ta.query=="actor query" and tn.query=="npc query")
ta.search.over=true
ui.block_key(trade,DIK_keys.MOUSE_1,1)
assert(ts.focus=="actor_trade_bag")
local called=#native_calls
ui.keyboard(trade,DIK_keys.DIK_6,1);ui.keyboard(trade,DIK_keys.DIK_6,2)
assert(#native_calls==called+2 and native_calls[called+1][1]==7)
ui.keyboard(trade,DIK_keys.DIK_TAB,1);assert(ts.focus=="npc_trade_bag")
trade.callbacks.trio_clear_actor_trade_bag6()
assert(ta.search.value=="" and tn.search.value=="npc query")
ui.close(trade)
assert(trade.CC.actor_trade_bag.prof.pos.y==337 and trade.CC.actor_trade_bag.prof.h==390)
print("PASS trade search UI: independent lower grids, native 6 dispatch, Tab, clear, exact restore, optional containers")

-- Native insertion fixtures exercise the actual GRAVE helper, without an editor simulator.
local physical={}
key_state=function(dik) return physical[dik] and 1 or 0 end
local ru=false
local probes={}
CUIScriptWnd.OnKeyboard=function(window,dik,action)
    native_calls[#native_calls+1]={dik,action}
    if action~=1 then return true end
    local chars = {[DIK_keys.DIK_Q]={"q",233},[DIK_keys.DIK_W]={"w",246},[DIK_keys.DIK_E]={"e",243}}
    local map=chars[dik]
    if not map then return true end
    probes[#probes+1]=dik
    local ed=window._trio_search_ui[window._trio_search_ui.focus].search
    local pos,removed=ed.at or #ed.value,ed.removed or 0
    if #ed.value-removed>=128 then return true end
    local shifted=physical[DIK_keys.DIK_LSHIFT]
    local char=ru and string.char(map[2]-(shifted and 32 or 0)) or (shifted and map[1]:upper() or map[1])
    ed.value=ed.value:sub(1,pos)..char..ed.value:sub(pos+removed+1)
end
inv.mode="loot";ui.reset(inv,true);s.focus="actor_bag"
local function check(before,pos,removed,language,shift,expected,probe)
    a.search.value=before;a.search.at=pos;a.search.removed=removed
    ru=language;physical[DIK_keys.DIK_LSHIFT]=shift;s.keys[DIK_keys.DIK_LSHIFT]=nil
    local old_other=n.search.value
    assert(ui.keyboard(inv,DIK_keys.DIK_GRAVE,1))
    assert(a.search.value==expected,"GRAVE must replace exactly the inserted byte")
    if probe then assert(probes[#probes]==probe) end
    assert(n.search.value==old_other)
    ui.keyboard(inv,DIK_keys.DIK_GRAVE,2)
end
check("",0,0,true,false,string.char(184),DIK_keys.DIK_Q)
check("",0,0,true,true,string.char(168),DIK_keys.DIK_Q)
check("abc",1,0,false,false,"a`bc",DIK_keys.DIK_Q)
check("abc",1,0,false,true,"a~bc",DIK_keys.DIK_Q)
local existing="qQ"..string.char(233,201)
check(existing,2,0,true,false,"qQ"..string.char(184,233,201),DIK_keys.DIK_W)
check("qw",1,0,true,false,"q"..string.char(184).."w",DIK_keys.DIK_E)
check("qwe",3,0,false,false,"qwe`",DIK_keys.DIK_Q)
check("prefixSELECTsuffix",6,6,true,false,"prefix"..string.char(184).."suffix",DIK_keys.DIK_Q)
check(string.rep("a",128),64,0,true,false,string.rep("a",128),DIK_keys.DIK_Q)
check(string.rep("a",128),64,2,true,true,string.rep("a",64)..string.char(168)..string.rep("a",62),DIK_keys.DIK_Q)
for _,modifier in ipairs({DIK_keys.DIK_LCONTROL,DIK_keys.DIK_LMENU}) do
    physical[modifier]=true;a.search.value="keep";local count=#probes
    ui.keyboard(inv,DIK_keys.DIK_GRAVE,1);assert(#probes==count and a.search.value=="keep")
    physical[modifier]=nil
end
print("PASS actual GRAVE helper: RU Yo/both cases, EN grave/tilde, middle/selection, Q collision fallback, native limit, Ctrl/Alt bypass")
