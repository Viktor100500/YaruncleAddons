-- Run from repo root: luajit tests/search_ui.lua [repository root]
local root = arg[1] or "."
ui_events = { WINDOW_KEY_PRESSED=1, WINDOW_KEY_RELEASED=2,
    EDIT_TEXT_COMMIT=4, BUTTON_CLICKED=6 }
DIK_keys = { MOUSE_1=100, MOUSE_2=101, MOUSE_3=102, DIK_RETURN=28,
    DIK_ESCAPE=1, DIK_TAB=15, DIK_O=24, DIK_Z=44, DIK_LSHIFT=42, DIK_1=2 }
local scan = { Q=16,W=17,E=18,R=19,T=20,Y=21,U=22,I=23,O=24,P=25,LBRACKET=26,RBRACKET=27,
 A=30,S=31,D=32,F=33,G=34,H=35,J=36,K=37,L=38,SEMICOLON=39,APOSTROPHE=40,
 GRAVE=41,Z=44,X=45,C=46,V=47,B=48,N=49,M=50,COMMA=51,PERIOD=52,
 RSHIFT=54,LCONTROL=29,RCONTROL=157,LMENU=56,RMENU=184 }
for name,code in pairs(scan) do DIK_keys["DIK_"..name]=code end
local physical = {}
key_state = function(dik) return physical[dik] and 1 or 0 end
GetARGB = function(a,r,g,b) return {a,r,g,b} end
game = { translate_string=function(s) return s end }
local native_calls = 0
CUIScriptWnd = { OnKeyboard=function(inv,dik,action)
    native_calls = native_calls + 1
    if dik == DIK_keys.DIK_RETURN and action == 1 then
        inv._trio_search_ui.focus = nil -- native commit releases keyboard capture
    end
    return true
end }
local ui = setmetatable({}, {__index=_G})
local fn = assert(loadfile(root .. "/gamedata/scripts/trio_search_ui.script"))
setfenv(fn, ui); fn()
local function control()
    return { value="", over=false, shown=true, pos={x=0,y=0}, w=346, h=24,
        TextControl=function(self) return self end,
        GetWndPos=function(self) return self.pos end,
        GetWidth=function(self) return self.w end, GetHeight=function(self) return self.h end,
        SetWndPos=function(self,v) self.pos={x=v.x,y=v.y} end,
        SetWndSize=function(self,v) self.w=v.x;self.h=v.y end, GetText=function(self) return self.value end,
        SetText=function(self,v) self.value=v end,
        SetTextColor=function(self,c) self.color=c end,
        Show=function(self,v) self.shown=v end,
        IsCursorOverWindow=function(self) return self.over end,
        CaptureFocus=function(self,v) self.capture=v end }
end
local inv = {holding_shift=true, holding_ctrl=true}
local calls, last = 0
local s = {enabled=true, blocked={}, keys={}, sort=1, search=control(), min=control(), max=control(),
    min_label=control(), max_label=control(), error=control(), panel=control(),
    empty_actor=control(), empty_npc=control(), sort_button=control(), on_change=function(_,q,lo,hi,sort)
        calls=calls+1; last={q,lo,hi,sort}; return lo ~= "bad", lo=="bad", false
    end }
inv._trio_search_ui = s
local function key(dik,action)
    local blocked = ui.block_key(inv,dik,action)
    local consumed = ui.keyboard(inv,dik,action)
    return blocked,consumed
end
s.search.over=true
assert(key(DIK_keys.MOUSE_1,1))
assert(ui.focused(inv) and not inv.holding_shift and not inv.holding_ctrl)
for _,dik in ipairs({DIK_keys.DIK_O,DIK_keys.DIK_Z,DIK_keys.DIK_LSHIFT,DIK_keys.DIK_1}) do
    local b,c=key(dik,1); assert(b and c)
    b,c=key(dik,2); assert(b and c)
end
key(DIK_keys.DIK_TAB,1); assert(s.focus=="min")
key(DIK_keys.DIK_TAB,2)
key(DIK_keys.DIK_TAB,1); assert(s.focus=="max")
key(DIK_keys.DIK_TAB,2)
key(DIK_keys.DIK_TAB,1); assert(s.focus=="search")
key(DIK_keys.DIK_TAB,2)
s.search.value="ABC" .. string.char(168,184,192,224) .. "%.[]"
ui.update(inv); assert(calls==1 and last[1]==s.search.value and last[4]=="native")
ui.update(inv); assert(calls==1, "unchanged frames must not rebuild lists")
s.min.value="bad"; ui.update(inv)
assert(calls==2 and s.error.shown and s.min_label.color[2]==235)
local b,c=key(DIK_keys.DIK_ESCAPE,1)
assert(b and c and not ui.focused(inv) and s.search.value:sub(1,3)=="ABC")
b,c=key(DIK_keys.DIK_ESCAPE,2); assert(b and c, "Esc release must stay swallowed")
b,c=key(DIK_keys.DIK_ESCAPE,1); assert(not b and not c, "second Esc must reach native inventory")
s.search.over=false; s.min.over=true; key(DIK_keys.MOUSE_1,1)
assert(s.focus=="min")
b,c=key(DIK_keys.DIK_RETURN,1); assert(b and c and not ui.focused(inv))
b,c=key(DIK_keys.DIK_RETURN,2); assert(b and c)
key(DIK_keys.MOUSE_1,1); assert(ui.focused(inv))
s.min.over=false; key(DIK_keys.MOUSE_1,1); assert(not ui.focused(inv), "outside click blurs")
s.search.over=true; key(DIK_keys.MOUSE_1,1)
ui.close(inv); assert(not ui.focused(inv) and not s.panel.shown and next(s.blocked)==nil)
assert(native_calls>0)
print("PASS actual trio_search_ui: focus, O/Z/Shift, Esc/Enter release, outside click, unchanged update, byte preservation")

-- Exercise actual init/reset/button callbacks with the engine's narrow control API.
vector2 = function() return {set=function(_,x,y) return {x=x,y=y} end} end
CScriptXmlInit = function() return {
    ParseFile=function(_,path) assert(path=="ui_trio_search.xml") end,
    InitStatic=function() return control() end, InitTextWnd=function() return control() end,
    InitEditBox=function() return control() end, Init3tButton=function() return control() end
} end
local prof=control(); prof.pos={x=14,y=119}; prof.h=610
local down=control(); down.pos={x=0,y=560}
local pad=control(); pad.w=5;pad.h=610
local cc={prof=prof,drag_down=down,pad=pad, AdjustWnd=function(self,x,y,w,h)
    self.prof.pos={x=x,y=y};self.prof.w=w;self.prof.h=h
end}
local callbacks={}
local inv2={CC={actor_bag=cc,npc_bag={prof=control()}},mode="loot",
    Register=function() end, AddCallback=function(_,id,event,fn) callbacks[id..event]=fn end}
local lifecycle_calls=0
local reject=false
ui.init(inv2,function() lifecycle_calls=lifecycle_calls+1; return not reject,true,true end)
local t=inv2._trio_search_ui
assert(not t.enabled and prof.pos.y==119 and prof.h==610)
ui.reset(inv2,true)
assert(t.enabled and prof.pos.y==177 and prof.h==552 and down.pos.y==502 and pad.h==552)
assert(lifecycle_calls==0, "reset must not reapply old query")
t.search.value="query";ui.update(inv2);assert(lifecycle_calls==1)
callbacks.trio_search_sort6();assert(t.sort==2 and t.mode=="unit_asc")
callbacks.trio_search_sort6();assert(t.sort==3 and t.mode=="unit_desc")
callbacks.trio_search_sort6();assert(t.sort==4 and t.mode=="stack_asc")
callbacks.trio_search_sort6();assert(t.sort==5 and t.mode=="stack_desc")
callbacks.trio_search_sort6();assert(t.sort==1 and t.mode=="native")
reject=true
callbacks.trio_search_sort6();assert(t.sort==1 and t.mode=="native", "rejected sort must keep valid mode and caption")
assert(t.sort_button.value=="trio_search_native")
reject=false
t.min.value="1,2";t.max.value="2.5";ui.update(inv2)
callbacks.trio_search_clear6()
assert(t.search.value=="" and t.min.value=="" and t.max.value=="" and t.mode=="native")
ui.counts(inv2,0,3,true,true);assert(t.empty_actor.shown and not t.empty_npc.shown and t.scope.shown)
ui.counts(inv2,3,0,true,true);assert(not t.empty_actor.shown and t.empty_npc.shown)
ui.counts(inv2,0,0,false,false);assert(not t.empty_actor.shown and not t.scope.shown)
ui.close(inv2)
assert(prof.pos.y==119 and prof.h==610 and down.pos.y==560 and pad.h==610)
ui.reset(inv2,false);assert(not t.panel.shown and prof.pos.y==119)
ui.reset(inv2,true);ui.reset(inv2,true)
assert(prof.pos.y==177 and prof.h==552, "repeat reset must not accumulate offset")
print("PASS actual trio_search_ui: init/reset/close, five sort modes, clear, both empty hints, scope, exact geometry restoration")

-- Native edit approximation only: the tested mapper and callbacks are real.
-- No duplicate implementation of the remap itself: explicit expected CP1251 bytes.
local native_letters = {}
for _, pair in ipairs({{"Q","q"},{"W","w"},{"E","e"},{"R","r"},{"T","t"},{"Y","y"},{"U","u"},{"I","i"},{"O","o"},{"P","p"},
 {"LBRACKET","[","{"},{"RBRACKET","]","}"},{"A","a"},{"S","s"},{"D","d"},{"F","f"},{"G","g"},{"H","h"},{"J","j"},{"K","k"},{"L","l"},
 {"SEMICOLON",";",":"},{"APOSTROPHE","'",'"'},{"Z","z"},{"X","x"},{"C","c"},{"V","v"},{"B","b"},{"N","n"},{"M","m"},{"COMMA",",","<"},{"PERIOD",".",">"}}) do
 native_letters[DIK_keys["DIK_"..pair[1]]]=pair
end
local native_russian=false
CUIScriptWnd.OnKeyboard=function(window,dik,action)
 if action~=1 then return true end
 local st=window._trio_search_ui
 if dik==DIK_keys.DIK_RETURN then st.focus=nil;return true end
 local ctrl=st[st.focus]
 if not ctrl then return true end
 if physical[DIK_keys.DIK_LCONTROL] and dik==DIK_keys.DIK_V then ctrl.value=ctrl.value.."PASTE"..string.char(184);return true end
 if dik==14 then ctrl.value=ctrl.value:sub(1,-2);return true end
 local v=native_letters[dik]
 if v then
  local ch=physical[DIK_keys.DIK_LSHIFT] and (v[3] or v[2]:upper()) or v[2]
  if native_russian and dik==DIK_keys.DIK_Q then ch=string.char(physical[DIK_keys.DIK_LSHIFT] and 201 or 233) end
  ctrl.value=ctrl.value..ch
 end
 return true
end
local function type_key(dik)
 ui.keyboard(inv2,dik,1);ui.keyboard(inv2,dik,2)
end
ui.reset(inv2,true);t.focus="search"
assert(t.layout==1 and t.layout_button, "default native and accessible button")
type_key(DIK_keys.DIK_Q);assert(t.search.value=="q", "native default stays literal")
callbacks.trio_search_layout6();assert(t.layout==2 and t.search.value=="q", "switch does not rewrite text")
t.focus="search";t.search.value=""
type_key(DIK_keys.DIK_COMMA)
physical[DIK_keys.DIK_LSHIFT]=true;type_key(DIK_keys.DIK_B)
physical[DIK_keys.DIK_LSHIFT]=nil;type_key(DIK_keys.DIK_Y)
assert(t.search.value==string.char(225,200,237), "physical comma, Shift+B, Y must enter lower be, upper i, lower en")
t.search.value="";type_key(DIK_keys.DIK_GRAVE);assert(t.search.value==string.char(184))
physical[DIK_keys.DIK_LSHIFT]=true;type_key(DIK_keys.DIK_GRAVE);assert(t.search.value==string.char(184,168))
physical[DIK_keys.DIK_LSHIFT]=nil
local expected={Q=233,W=246,E=243,R=234,T=229,Y=237,U=227,I=248,O=249,P=231,LBRACKET=245,RBRACKET=250,
 A=244,S=251,D=226,F=224,G=239,H=240,J=238,K=235,L=228,SEMICOLON=230,APOSTROPHE=253,
 Z=255,X=247,C=241,V=236,B=232,N=242,M=252,COMMA=225,PERIOD=254,GRAVE=184}
for name,byte in pairs(expected) do
 t.search.value="";type_key(DIK_keys["DIK_"..name]);assert(t.search.value==string.char(byte),name)
 physical[DIK_keys.DIK_LSHIFT]=true;t.search.value="";type_key(DIK_keys["DIK_"..name])
 assert(t.search.value==string.char(byte==184 and 168 or byte-32),"Shift+"..name)
 physical[DIK_keys.DIK_LSHIFT]=nil
end
t.focus="min";t.min.value="";type_key(DIK_keys.DIK_Q);assert(t.min.value=="q", "weights stay native")
t.focus="search";t.search.value="old"
physical[DIK_keys.DIK_LCONTROL]=true;type_key(DIK_keys.DIK_V);physical[DIK_keys.DIK_LCONTROL]=nil
assert(t.search.value=="oldPASTE"..string.char(184), "paste remains untouched")
ui.keyboard(inv2,14,1);assert(t.search.value=="oldPASTE", "Backspace remains native")
callbacks.trio_search_layout6();assert(t.layout==3)
t.focus="search";t.search.value="";native_russian=true;type_key(DIK_keys.DIK_Q);assert(t.search.value=="q", "explicit Latin over Russian native")
-- Modifier held before focus must never acquire a captured latch on hold.
t.blocked[DIK_keys.DIK_LSHIFT]=nil
assert(ui.block_key(inv2,DIK_keys.DIK_LSHIFT,"hold"))
assert(t.blocked[DIK_keys.DIK_LSHIFT]==nil)
assert(ui.block_key(inv2,DIK_keys.DIK_LSHIFT,2))
assert(t.blocked[DIK_keys.DIK_LSHIFT]==nil)
print("PASS actual layout UI: native default, 33 Russian letters and Shift, Yo surrogate, explicit Latin over native Russian, literal paste/weights/Backspace, pre-held modifier release")

-- Identical native neighbours cannot identify the real caret: preserve old bytes.
ui.reset(inv2,true);callbacks.trio_search_layout6();t.focus="search";native_russian=false
local previous_native=CUIScriptWnd.OnKeyboard
CUIScriptWnd.OnKeyboard=function(window,dik,action)
 if dik==DIK_keys.DIK_Q and action==1 then
  local c=window._trio_search_ui.search;c.value="q"..c.value;return true
 end
 return previous_native(window,dik,action)
end
t.search.value="qqq";type_key(DIK_keys.DIK_Q)
assert(t.search.value=="qqq"..string.char(233), "ambiguous insertion must preserve all previous bytes")
print("PASS explicit-layout ambiguous-caret fallback preserves existing text")
