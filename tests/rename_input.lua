-- While the storage name window is open, keys go to it and never to the game.
-- Run from the repository root: luajit tests/rename_input.lua
local work='gamedata/scripts/'
local function noop() end
local keys={'DIK_ESCAPE','DIK_BACK','DIK_DELETE','DIK_LEFT','DIK_RIGHT','DIK_RETURN','DIK_H','DIK_W','DIK_F8','DIK_LSHIFT','MOUSE_1','MOUSE_2','MOUSE_3'}
DIK_keys={}; for i,k in ipairs(keys) do DIK_keys[k]=i end
ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=2,BUTTON_CLICKED=3}
game={translate_string=function(s) return s end}
local typed,engine,shown,events={}, {},false,{}
CUIScriptWnd={OnKeyboard=function(_,dik,action) typed[#typed+1]=action..':'..dik; return true end,Update=noop}
function class(name) return function(base)
 local c={}; c.__index=c
 setmetatable(c,{__call=function() local o=setmetatable({},c); c.__init(o); return o end,__index=base})
 getfenv(2)[name]=c
end end
local function widget() return setmetatable({},{__index=function() return noop end}) end
function super() end
function Frect() return {set=noop} end
function CScriptXmlInit() return {ParseFile=noop,InitStatic=widget,InitTextWnd=widget,InitEditBox=widget,Init3tButton=widget} end
for _,m in ipairs({'SetWndRect','SetAutoDelete','Register','AddCallback'}) do CUIScriptWnd[m]=noop end
function CUIScriptWnd:ShowDialog() shown=true end
function CUIScriptWnd:HideDialog() shown=false end
function CUIScriptWnd:IsShown() return shown end
function Register_UI() end
function Unregister_UI() end
function Check_UI() return false end
function CreateTimeEvent(_,_,_,f) events[#events+1]=f end
local registered={}
arm={UIRadialMenu=function() local m={option_data={},center={x=0,y=0}}
  m.title={GetWndPos=function() return {x=0,y=0} end,GetWidth=function() return 120 end,GetHeight=function() return 20 end,SetWndSize=noop,SetWndPos=noop}
  function m:AddOption(o) self.option_data[#self.option_data+1]=o end
  function m:RegisterCallback(id,f) registered[id]=f end
  m.DrawOptions,m.OnButtonHover,m.ShowDialog=noop,noop,noop
  function m:GetOption() end
  return m end,
 OptionData=function() return {SetColour=noop,SetText=noop} end,get_stateful_texture=noop,get_stateful_colour=noop}
function vector2() return {set=function(s,x,y) return s end} end
_GUIs_keyfree={}
trio_nearby_names={current=function() return true end,capture=function() return {anchor=1,label='Box'} end}
level_input={}
for _,name in ipairs({'on_key_press','on_key_release','on_key_hold'}) do
 level_input[name]=function(dik) engine[#engine+1]=name..':'..dik; return false end
end
placeable_furniture={RadialGUI=arm.UIRadialMenu(),update_radial_gui=noop}
local e=setmetatable({},{__index=_G}); setfenv(assert(loadfile(work..'trio_nearby_rename.script')),e)()
e.install()
local function reset() typed,engine={},{} end
local P,R=ui_events.WINDOW_KEY_PRESSED,ui_events.WINDOW_KEY_RELEASED
-- Closed window: everything passes. A key held from before keeps its release.
level_input.on_key_press(DIK_keys.DIK_W,0,false); assert(#engine==1 and #typed==0)
-- Open it through the furniture wheel.
placeable_furniture.update_radial_gui({object={id=function() return 1 end}})
registered.trio_storage_rename(); events[1](); assert(shown)
reset()
assert(level_input.on_key_release(DIK_keys.DIK_W,0,false)==false and #engine==1,'a key held before opening must still be released in game')
reset()
for _,k in ipairs({'DIK_H','DIK_F8','DIK_W','DIK_LSHIFT','DIK_RETURN','DIK_BACK'}) do
 assert(level_input.on_key_press(DIK_keys[k],0,false)==true,k)
 assert(level_input.on_key_release(DIK_keys[k],0,false)==true,k)
end
assert(#engine==0 and #typed==12,'every key belongs to the window')
assert(level_input.on_key_hold(DIK_keys.DIK_H,0,false)==true,'a held letter is not a bind')
assert(level_input.on_key_hold(DIK_keys.DIK_BACK,0,false)==false,'the edit box repeats Backspace')
assert(#engine==0)
level_input.on_key_press(DIK_keys.MOUSE_1,0,false); level_input.on_key_release(DIK_keys.MOUSE_1,0,false)
assert(#engine==2,'mouse buttons take the usual path')
-- Esc cancels at once, and its release does not reach the game.
reset()
assert(level_input.on_key_press(DIK_keys.DIK_ESCAPE,0,false)==true and not shown and #typed==0)
assert(level_input.on_key_release(DIK_keys.DIK_ESCAPE,0,false)==true and #engine==0)
level_input.on_key_press(DIK_keys.DIK_H,0,false); level_input.on_key_release(DIK_keys.DIK_H,0,false)
level_input.on_key_hold(DIK_keys.DIK_H,0,false)
assert(#engine==3,'control is back after closing')
-- A window hidden by something else frees the keyboard too.
shown=true; level_input.on_key_press(DIK_keys.DIK_H,0,false); shown=false
reset(); assert(level_input.on_key_release(DIK_keys.DIK_H,0,false)==true and #typed==0)
level_input.on_key_press(DIK_keys.DIK_H,0,false); assert(#engine==1)
print('PASS rename input')
