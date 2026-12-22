-- luajit tests/bulk.lua <gamedata/scripts>. Actual native bulk loops and
-- SortingPlus policy, with separate predicted, host and live ownership.
local dir=assert(arg[1],"provide the installed scripts directory")
local function read(name)
    local f=assert(io.open(dir.."/"..name..".script"))
    local s=f:read("*a"):gsub("\r","");f:close();return s
end
local function fn(s,name)
    return assert(s:match("function "..name.."%b().-\nend%f[%W]"),name)
end
local function module(name)
    local m=setmetatable({},{__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),m)()
    _G[name]=m
    return m
end
local function noop()end
local n=0
local function check(ok,msg) n=n+1;assert(ok,msg) end
local dev={frame=1}
local side,now="peer",10
local function peer() return side=="peer" end
device=function()return dev end
time_continual=function()return now end
XrrIsConnected=peer
XrrIsHosted=function()return side=="host" end
local events,cleanup={},{}
function RegisterScriptCallback(name,f) events[name]=f end
function xrr_register_cleanup(f) cleanup[#cleanup+1]=f end
function printf()end
local function obj(id,sec,owner)
    return {id=function()return id end,section=function()return sec end,
        parent=function(s)return s.owner end,owner=owner,weight=function()return id end}
end
local actor,box=obj(0,"actor"),obj(9,"stash")
actor.alive=function()return true end
db={actor=actor}
local items,cse,waiting,requests={},{},{},{}
level={name=function()return "test" end,object_by_id=function(id)return items[id]end}
function alife_object(id)return cse[id]end
function IsStalker()return false end
local sent,handler,answer
local players={PeerNickByNetid=function(_,id) if id=="1" then return "tester" end end,
    GetPeerVar=function()return answer end,
    SetPeerVarOf=function(_,nick,key,value)assert(nick=="tester");answer=value end}
function XrrPlayers()return players end
function XrrWorld()return {IsItemIntentPending=function(_,id)return waiting[id]end}end
xrr_use_intent={register=function(_,f)handler=f end,request=function(opts)sent=opts end}
local function reply()
    side="host"
    handler(sent.obj_id,sent.state,sent.args,"1")
    dev.frame=dev.frame+1;events.actor_on_update()
    side="peer"
end
local function widget()
    return {Show=function(s,v)s.shown=v end,SetWndPos=function(s,p)s.x=p.x end,
        SetText=function(s,v)s.text=v end,GetWidth=function()return 100 end}
end
game={translate_string=function(s)return s end}
vector2=function()return {set=function(s,x,y)s.x,s.y=x,y;return s end}end
Frect=vector2
CScriptXmlInit=function()return {ParseFile=noop,InitStatic=widget,InitTextWnd=widget}end
local dialog
CUIScriptWnd={Update=noop,SetWndRect=noop,Enable=noop,Show=widget().Show,
    ShowDialog=function(s)dialog=s;assert(not s.shown);s.shown=true end,
    HideDialog=function(s)assert(s.shown);s.shown=false end}
super=noop
function class(name)
    return function(base)
        local cls={}
        _G[name]=setmetatable(cls,{__index=base,__call=function()
            local s=setmetatable({},{__index=cls});s:__init();return s
        end})
    end
end
UIInventory={Print=noop,On_Item_Update=function(s)s.redraw=true end,
    InitCallbacks=function(s)s.take,s.put=s.LMode_TakeAll,s.LMode_PutAll end,
    IsShown=function(s)return s.shown end,Enable=function(s,v)s.enabled=v end,
    IsEnabled=function(s)return s.enabled end,GetPartner=function()return box end}
ui_inventory={UIInventory=UIInventory}
local stock=read("ui_inventory")
assert(loadstring(fn(stock,"UIInventory:LMode_TakeAll").."\n"..fn(stock,"UIInventory:LMode_PutAll")))()
UIInventory.LMode_PutAllBase=UIInventory.LMode_PutAll
local sp=read("zzz_rax_sortingplus_mcm")
local policy={ui_inventory=ui_inventory,BLOCKPUTALLFAVS=true}
setfenv(assert(loadstring("local favorite_itms={protected='favorites'};local PUTALL=false\n"..
    fn(sp,"ui_inventory.UIInventory:LMode_PutAll").."\n"..fn(sp,"ActorMenu_on_item_before_move"))),policy)()
local function bag()return {indx_id={},GetCell_ID=function(b,id)return b.indx_id[id]end}end
local inv=setmetatable({CC={actor_bag=bag(),npc_bag=bag()},npc_id=9,mode="loot",
    shown=true,enabled=true},{__index=UIInventory})
function UIInventory:Cond_Move(item)
    local f={ret_value=true}
    policy.ActorMenu_on_item_before_move(f,self.npc_id,item,self.mode)
    return f.ret_value and not item.deny and not waiting[item:id()]
end
function UIInventory:Action_Move(item,origin)
    local id=item:id()
    requests[id]=(requests[id] or 0)+1
    check(requests[id]==1,"single dispatch per ID")
    if peer() and origin=="npc_bag" then waiting[id]=true
    else item.owner=origin=="npc_bag" and actor or box end
end
local transfer=module("trio_bulk_transfer")
local ui=module("trio_bulk_ui")
transfer.on_game_start();ui.on_game_start()
inv:InitCallbacks()
local function fresh(count,put)
    items,cse,waiting,requests={},{},{},{}
    inv.CC.actor_bag,inv.CC.npc_bag=bag(),bag()
    inv.redraw=false;sent,answer=nil,nil
    for i=1,count do
        local id=i+10
        items[id]=obj(id,"part",put and actor or box)
        inv.CC[put and "actor_bag" or "npc_bag"].indx_id[id]=true
    end
end
local function frame(ms)
    now,dev.frame=now+(ms or 17),dev.frame+1
    dialog:Update()
    if dialog.shown then dialog:Update() end -- engine can update the top window twice
end
local function locked()
    check(ui.busy(inv) and dialog.shown and not inv.enabled and dialog:OnKeyboard(),"modal owns input")
end
local function unlocked()
    check(not ui.busy(inv) and not dialog.shown and inv.enabled and inv.redraw,"released and refreshed")
end
fresh(2)
inv:take();local ticket=inv._trio_bulk
inv:take();inv:put();frame();locked()
check(not next(requests),"render the loader before heavy work")
frame();locked();check(waiting[11] and waiting[12],"requested both")
inv:take();inv:put();inv:Action_Move(items[11],"npc_bag")
items[11].owner=actor;waiting[11]=nil;frame(3000);locked()
waiting[12]=nil;cse[12]={parent_id=0};frame();locked()
items[12].owner=actor;frame();unlocked()
check(ticket.confirmed==2 and not ticket.failed,"wait for actual owner after intent cleared")
fresh(1);inv:take();frame();frame();waiting[11]=nil;frame();frame();unlocked()
check(items[11].owner==box,"refused take did not award anything")
fresh(3,true)
items[12].section=function()return "protected" end
items[13].deny=true
inv:put();frame();frame();locked()
check(items[11].owner==box and items[12].owner==actor and not requests[12] and not requests[13],"SortingPlus/veto")
answer="1-1:1";frame(4000);locked()
reply();frame();unlocked()
check(requests[11]==1,"receipt is not a second transfer")
fresh(1,true);inv:put();local denied=inv._trio_bulk;frame();frame()
items[11].owner=actor;reply();frame();unlocked()
check(denied.refused and denied.confirmed==0,"negative host reply")
fresh(1,true);inv:put();local lost=inv._trio_bulk;frame();frame();frame(12001);unlocked()
check(lost.failed and lost.confirmed==0,"missing reply is failure, not success")
side="host";fresh(51)
inv:take();frame();frame();locked()
check(#inv._trio_bulk.waiting==24,"bounded native batch")
for id,o in pairs(items) do if not requests[id] then o.owner=obj(8,"other");break end end
frame();locked();frame();locked();frame();unlocked()
local total=0;for _,v in pairs(requests)do total=total+v end
check(total==50,"skip changed owner in later batches")
fresh(1);items[11].deny=true;inv:take();frame();frame();unlocked()
check(not next(requests),"empty/fully vetoed list")
fresh(1);inv:put();side="solo";frame();frame();unlocked()
check(not next(requests),"disconnect cancels untouched batch")
fresh(1);inv:take();check(items[11].owner==actor and not ui.busy(),"solo remains synchronous")
side="peer";fresh(1)
local nearby=false
trio_nearby_transfer={busy=function()return nearby end}
inv._trio_nearby={}
local take=UIInventory.LMode_TakeAll
UIInventory.LMode_TakeAll=function()check(not nearby,"one nearby request");nearby=true end
inv:take();inv:take();frame();frame();locked();nearby=false;frame();unlocked()
check(not next(requests),"nearby owns its transfers")
UIInventory.LMode_TakeAll=take
local a=ui.begin(inv,false);ui.finish(inv,a)
local b=ui.begin(inv,true);ui.finish(inv,a);locked();ui.finish(inv,b);unlocked()
inv._trio_nearby=nil
fresh(1);inv:put();events.GUI_on_hide("UIInventory");unlocked()
fresh(1);inv:take();for _,fn in ipairs(cleanup) do fn() end;unlocked()
fresh(1);UIInventory.LMode_TakeAll=function()error("native refusal")end
inv:take();frame();frame();unlocked()
check(not next(requests),"exception releases modal")
fresh(1);UIInventory.LMode_TakeAll=function(s)
    take(s)
    events.GUI_on_hide("UIInventory")
end
inv:take();frame();frame();unlocked()
check(not next(requests),"do not dispatch after the source closes during collection")
XrrPeerWorldOrphaned=true;inv:put()
check(not ui.busy() and not next(requests),"disconnected world is not solo")
print("PASS bulk "..n.." checks")
