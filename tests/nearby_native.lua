local path='gamedata/scripts/trio_nearby_equipped.script'
local clock,objects,stock,ready=0,{},{},false
function time_continual()return clock end
local function item(id,owner,sec)
 local o={owner=owner,sec=sec or 'rifle',cond=.5}
 function o:id()return id end;function o:section()return self.sec end
 function o:condition()return self.cond end;function o:parent()return objects[self.owner] end
 function o:transfer_item(obj,to)obj.owner=to:id() end
 objects[id]=o;return o
end
local a=item(1);function a:alive()return true end
function a:item_in_slot(i)if i==2 then return objects[2]end end
function a:iterate_belt()end
db={actor=a};local box=item(10);local worn=item(2,1);local spare=item(3,10)
level={object_by_id=function(id)return objects[id]end,name=function()return 'lab'end}
ini_sys={r_string_ex=function(_,sec,key)if key=='upgrades' or key=='con_parts_list'then return 'yes'end end}
itms_manager={ini_parts=ini_sys};trio_nearby_storage={scan=function()return{items={spare}}end,check_item=function()return true end}
trio_service_logic={ownership_ready=function()return ready end}
function XrrIsConnected()return false end;function XrrIsHost()return false end
function IsItem()return false end
local calls=0
local function cls()
 local c={InitCallBacks=function()end,Reset=function(p)p.selected=nil end,Update=function()end,Close=function()end,IsShown=function()return true end}
 c.Repair=function()calls=calls+1 end;c.Upgrade=c.Repair
 c.LoadInventory=function(p)p.CC:Reinit({worn})end
 c.ListInventory=function(p)p.CC.inventory:Reinit({worn})end
 return c
end
ui_workshop={UIWorkshop=cls(),UIWorkshopRepair=cls(),UIWorkshopUpgrade=cls()}
local e=setmetatable({},{__index=_G});local f=assert(loadfile(path));setfenv(f,e);f();e.install()
local w={stashId=10};local cc={Reinit=function(c,rows)c.rows=rows end,GetCell_Selected=function(c)return c.selected end}
local p=setmetatable({owner=w,CC=cc,upgr_tools_pick={}},{__index=ui_workshop.UIWorkshopUpgrade})
p:LoadInventory();assert(#cc.rows==2,'native upgrades source absent')
e.set(w,true);p:LoadInventory();assert(#cc.rows==1 and cc.rows[1]==worn,'equipped did not hide source')
e.set(w,false);p:LoadInventory();cc.selected=spare
spare.owner=11;p:Upgrade();assert(calls==0 and not p._trio_native_tx,'foreign owner changed')
spare.owner=10;p:LoadInventory();cc.selected=spare;p:Upgrade();assert(p._trio_native_tx and calls==0)
p:Update();assert(spare.owner==1 and calls==0,'TAKE not awaited')
p:Update();assert(calls==0,'missing authority committed')
ready=true;p:Update();assert(calls==1,'confirmed native operation not delegated once')
p:Update();assert(calls==1,'duplicate commit')
spare.owner=10;p:LoadInventory();cc.selected=spare;p:Upgrade();p:Close();ready=true;p:Update();assert(calls==1,'late closed operation')
spare.owner=1;p:LoadInventory();cc.selected=spare;p:Upgrade();assert(calls==2 and not p._trio_native_tx,'actor-only was deferred')
spare.owner=10;p:LoadInventory();cc.selected=spare;p:Upgrade();p.inst_upgr={'changed'};p:Update();assert(calls==2 and not p._trio_native_tx,'changed native plan committed')
print('PASS native source/equipped/stale-owner/TAKE/authority/once/close')
