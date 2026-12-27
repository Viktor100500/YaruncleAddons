-- Regression tests of shipped planner + its one Craft hook + active GAMMA Craft.
-- Run from the repository root: luajit tests/bench_craft.lua <scripts-dir>
-- scripts-dir contains the deployed native scripts; shipped scripts load from this checkout.
local scripts=assert(arg[1], 'Usage: luajit tests/bench_craft.lua <scripts-dir>')..'/'
local work='gamedata/scripts/'
local function noop() end
local function env(path)
 local e=setmetatable({},{__index=_G}); setfenv(assert(loadfile(path)),e)(); return e
end
local world,outputs,debits,clock={},{},{},0
local info={meat={kind='i_arty'},twist={kind='i_arty'},junk={kind='i_arty_junk'},
 drug={uses=5},rag={},rounds={box=10},ammo_out={box=15}}
ini_sys={r_string_ex=function(_,s,k) return info[s] and info[s][k] end,
 r_float_ex=function(_,s,k) return info[s] and info[s][k] end}
function SYS_GetParam(_,s,k) return info[s] and info[s][k] end
function IsItem(k,s,o)
 local d=info[s or o:section()] or {}
 if k=='ammo' then return d.box elseif k=='multiuse' then return d.uses end
end
local actor={id=function() return 0 end,alive=function() return true end}
function actor:iterate_inventory(f) for _,o in pairs(world) do if o.sec and o.owner==0 and not o.hidden then f(self,o) end end end
function actor:iterate_belt(f) for _,o in pairs(world) do if o.belt then f(self,o) end end end
world[0]=actor; db={actor=actor}
local function box(id)
 world[id]={id=function() return id end,iterate_inventory_box=function(_,f)
  for _,o in pairs(world) do if o.sec and o.owner==id then f(nil,o) end end
 end}
end
local function object(id,sec,c,owner,uses,rounds)
 local o={sec=sec,c=c or 1,owner=owner or 0,uses=uses,rounds=rounds}
 function o:id() return id end
 function o:section() return self.sec end
 function o:parent() return world[self.owner] end
 function o:condition() return self.c end
 function o:get_remaining_uses() return self.uses end
 function o:ammo_get_count() return self.rounds end
 function o:ammo_box_size() return info[self.sec].box end
 function o:ammo_set_count(n) self.rounds=n end
 function o:set_remaining_uses(n) self.uses=n end
 world[id]=o; return o
end
function get_object_by_id(id) return world[id] end
level={object_by_id=get_object_by_id,name=function() return 'test' end}
function alife_object(id) local o=world[id]; return o and not o.no_se and {parent_id=o.server_owner or o.owner} end
trio_nearby_storage={scan=function(stash)
 local s={items={},by_id={}}
 for _,id in ipairs({90,91}) do
  s.by_id[id]={id=id,access_id=id,label='Box '..id}
 end
 for _,o in pairs(world) do if o.sec and s.by_id[o.owner] then s.items[#s.items+1]=o end end
 return s
end}
utils_item={is_degradable=function(o,s) return (info[s or o:section()] or {}).kind~=nil end}
function alife_release_id(id) debits[#debits+1]=id; world[id]=nil; return true end
function utils_item.discharge(o)
 debits[#debits+1]=o:id()
 if o.uses and o.uses>1 then o.uses=o.uses-1 else world[o:id()]=nil end
end
function alife_create_item(sec,owner,data) outputs[#outputs+1]={sec=sec,owner=owner:id(),data=data}; return {id=100+#outputs} end
game={translate_string=function(s) return s end}
zz_item_artefact={arti_min_eff=20,arti_max_eff=90}
ui_mcm={get=function() return true end}
ui_workshop={UIWorkshop={InitCallBacks=noop,Update=function(self) self.native_updates=(self.native_updates or 0)+1 end,OnKeyboard=function(self) self.native_keys=(self.native_keys or 0)+1 end,Close=function(self) self.closed=true end,
 OnButton_state=function(self) self.native_tab='state' end,OnButton_craft=function(self) self.native_tab='craft' end},workshop_toolkits={'itm_basickit','itm_advancedkit','itm_expertkit','itm_drugkit','itm_ammokit','itm_artefactskit'},UIWorkshopCraft={InitControls=noop,On_CC_Mouse1=noop,Reset=noop,ListItems=noop,Update=noop,OnKeyboard=noop,Close=noop},UIWorkshopRepair={},UIWorkshopUpgrade={}}
CreateTimeEvent=noop; random_number=function() return 1 end
game_statistics={increment_statistic=noop}; game_achievements={has_achievement=function() return false end}
actor_effects={play_item_fx=noop}; news_manager={send_tip=noop}
XrrSessionActive=false
function XrrIsConnected() return false end
function XrrIsHosted() return false end
function XrrIsHost() return false end
function time_continual() return clock end
function printf() end
trio_service_logic=env(work..'trio_service_logic.script')
trio_bench_craft_logic=env(work..'trio_bench_craft_logic.script')
trio_disassembly_model=env(work..'trio_disassembly_model.script')
trio_bench_craft_ui={paint=noop,close=noop,reset=noop,hide_background=noop}
local gar=env(scripts..'zz_ui_workshop_keep_crafting_window_open.script')
craft_use_low_cond=env(scripts..'craft_use_low_cond.script')
craft_use_low_cond.on_game_start()
-- Use the actual native selection function to cover its locked-recipe early return.
local src=assert(io.open(scripts..'ui_workshop.script')):read('*a')
local selection=assert(src:match('(function UIWorkshopCraft:On_CC_Mouse1.-)function UIWorkshopCraft:UpdateItem'))
local native_env={UIWorkshopCraft=ui_workshop.UIWorkshopCraft,SetTip=noop}
setmetatable(native_env,{__index=_G}); setfenv(assert(loadstring(selection)),native_env)()
local af=assert(io.open(scripts..'item_weapon.script'))
local atext=af:read('*a');af:close()
local agg_env=setmetatable({},{__index=_G})
setfenv(assert(loadstring(assert(atext:match('(function ammo_aggregation.-)function ammo_aggregation_full')))),agg_env)()
local real_aggregation=agg_env.ammo_aggregation
item_weapon={ammo_aggregation=real_aggregation}
function IsInvbox(o) return o and (o:id()==90 or o:id()==91) end
function actor:drop_item() end
zzzzzzzz_trio_service={open=function(w) w.service_opened=true end}
local hook=env(work..'zzzzzzzzzz_trio_bench_craft.script'); hook.on_game_start()
local logic=trio_bench_craft_logic
local function reset()
 world={[0]=actor}; outputs={}; debits={}; clock=0; box(90); box(91)
end
local function recipe(sec,a,b) return {sec=sec,tool=1,[1]=a,[2]=b} end
local function craft(p)
 local w=setmetatable({CC={list={scroll_pos=0,Scroll_SetPos=noop}},_bench_plan=p,_bench_recipe=p.recipe,_bench_ui={open=false},_bench_pins={},
  owner={stashId=90,Close=noop},recipes={[1]={[1]=p.recipe}},last_type=1,selected_index=1,toolkits_workshop={[1]=true},craft_allow_r=true,craft_item_r={p.recipe.sec,info[p.recipe.sec].box or 1},
  _stash_arty_total_cond=999,_stash_arty_counter=999,_stash_arty_randomize=1,
  btn_craft={Enable=noop},IsShown=function() return true end},{__index=ui_workshop.UIWorkshopCraft})
 w:Craft(); return w
end
local function pass(name,f) reset(); f(); print('PASS '..name) end
local function near(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
pass('native GAR consumes selected 67% instance and preview equals actual',function()
 object(1,'meat',.94); object(2,'meat',.67); object(3,'meat',.35)
 local inv=logic.scan(90); local p=assert(logic.plan(inv,recipe('twist',{'meat',1}),{[1]={inv.items[2]}}))
 near(logic.preview(p,'twist').condition,.67)
 craft(p); assert(world[1] and not world[2] and world[3]); assert(#debits==1 and debits[1]==2)
 near(outputs[1].data.cond,.67)
end)
pass('GAMMA high/low priority applies only when no explicit pin overrides it',function()
 object(1,'meat',.35); object(2,'meat',.94)
 local inv=logic.scan(90); local p=assert(logic.plan(inv,recipe('twist',{'meat',1})))
 assert(p.cost[1].item.id==2)
 ui_mcm.get=function() return false end
 p=assert(logic.plan(inv,recipe('twist',{'meat',1}))); assert(p.cost[1].item.id==1)
 ui_mcm.get=function() return true end
end)
pass('disappeared selected ID never falls back and debits nothing',function()
 object(1,'meat',.94); object(2,'meat',.67)
 local inv=logic.scan(90); local pins={[1]={inv.items[2]}}
 local p=assert(logic.plan(inv,recipe('twist',{'meat',1}),pins)); world[2]=nil
 assert(not logic.plan(logic.scan(90),p.recipe,pins))
 craft(p); assert(#debits==0 and #outputs==0 and world[1])
end)
pass('changed source, condition or pending item rejects complete batch',function()
 object(1,'meat',.67); object(2,'rag',1)
 local inv=logic.scan(90); local p=assert(logic.plan(inv,recipe('twist',{'meat',1},{'rag',1})))
 world[1].owner=91
 craft(p); assert(#debits==0 and #outputs==0 and world[2])
 world[1].owner=0; world[1].c=.66
 assert(not logic.validate(logic.scan(90),p))
 world[1].c=.67; XrrSessionActive=true
 XrrWorld=function() return {IsItemIntentPending=function(_,id) return id==1 end} end
 assert(not logic.validate(logic.scan(90),p)); XrrSessionActive=false
end)
pass('same ingredient in two rows cannot spend one object twice',function()
 object(1,'rag'); local p=assert(logic.plan(logic.scan(90),recipe('twist',{'rag',1},{'rag',1})))
 assert(p.missing and #p.cost==1)
 craft(p); assert(#debits==0 and world[1])
 object(2,'rag'); p=assert(logic.plan(logic.scan(90),p.recipe)); assert(not p.missing and #p.cost==2)
end)
pass('multi-use remainder preserves native count across duplicate rows',function()
 object(1,'drug',1,0,5)
 local p=assert(logic.plan(logic.scan(90),recipe('rag',{'drug',1},{'drug',2})))
 craft(p); assert(world[1].uses==2 and #outputs==1)
end)
pass('GAR threshold preserves .9895 but maps .99 to .989; junk is random',function()
 object(1,'meat',.9895); local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 near(logic.preview(p,'twist').condition,.9895); craft(p); near(outputs[1].data.cond,.9895)
 object(2,'meat',.99); p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 near(logic.preview(p,'twist').condition,.989)
 object(3,'junk',.35); p=assert(logic.plan(logic.scan(90),recipe('twist',{'junk',1})))
 assert(logic.preview(p,'twist').mode=='random')
end)
pass('ammo charges exact recipe rounds and retains partial box ID',function()
 object(1,'rounds',1,0,nil,7); object(2,'rounds',1,0,nil,8)
 local p=assert(logic.plan(logic.scan(90),recipe('ammo_out',{'rounds',1})))
 craft(p); assert(not world[1] and world[2].rounds==5)
 assert(#debits==1 and debits[1]==1 and outputs[1].data.ammo==15)
end)
pass('confirmed stash TAKE pins original ID and delays any debit',function()
 local b=world[90]; function b:transfer_item(o,to) self.request={o=o,to=to} end
 object(1,'meat',.67,90); object(2,'meat',.94)
 local inv=logic.scan(90); local p=assert(logic.plan(inv,recipe('twist',{'meat',1}),{[1]={inv.items[1]}}))
 local w=craft(p); assert(b.request.o:id()==1 and #debits==0)
 world[1].owner=0; clock=100; w:Update()
 assert(not world[1] and world[2] and #debits==1); near(outputs[1].data.cond,.67)
end)
pass('peer chain restores previous state even when native creation errors',function()
 object(1,'meat',.67)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local net={open=false,PeerChainWindow=function(s) return s.open end,SetPeerChainWindow=function(s,v) s.open=v end}
 XrrIsConnected=function() return true end; XrrNet=function() return net end
 XrrWorld=function() return {IsItemIntentPending=function() return false end} end
 local save=alife_create_item; alife_create_item=function() error('test failure') end
 craft(p); assert(not net.open)
 alife_create_item=save; XrrIsConnected=function() return false end
end)
pass('explicit selection in a later duplicate row reserves its own ID',function()
 object(1,'rag'); object(2,'rag')
 local inv=logic.scan(90)
 local p=assert(logic.plan(inv,recipe('twist',{'rag',1},{'rag',1}),{[2]={inv.items[1]}}))
 assert(p.rows[1].ids[1]==2 and p.rows[2].ids[1]==1)
 local impossible=logic.plan(inv,p.recipe,{[1]={inv.items[1]},[2]={inv.items[1]}})
 assert(not impossible)
end)
pass('native ammo_maker disassembles only selected box and applies real tool wear',function()
 info.swiss_knife={}; object(1,'rounds',1,0,nil,10); object(2,'rounds',1,0,nil,10); object(3,'swiss_knife',1)
 ui_inventory={UIInventory={}}
 ui_item={get_sec_name=function(s) return s end}
 local lookup={section_exist=function(_,s) return s=='rounds' end,
  r_float_ex=function() return 1 end,
  r_value=function(_,s,key) return key=='degrade' and '.001' or 'powder,1,bullet,1' end}
 function ini_file_ex() return lookup end
 function ini_file() return {section_for_each=noop} end
 function str_explode(s) local t={} for x in s:gmatch('[^,]+') do t[#t+1]=x end return t end
 function GetItemList() return {swiss_knife=.001} end
 function IsWeapon() return false end
 function IsOutfit() return false end
 function IsHeadgear() return false end
 item_parts={is_suitable_dtool=function(_,o) return o and o:section()=='swiss_knife' end,
  disassembly_item=noop}
 function utils_item.degrade(o,n) o.c=o.c-n end
 function IsAmmo(o) return o.rounds~=nil end
 local played=0
 local function play() played=played+1 end
 local function enabled() return true end
 actor_effects.play_item_fx=play; actor_effects.is_animations_on=enabled
 actor_menu={set_item_news=noop}
 function create_ammo(sec,pos,lv,gv,owner,n) outputs[#outputs+1]={sec=sec,n=n} end
 function actor:position() return {} end
 function actor:level_vertex_id() return 1 end
 function actor:game_vertex_id() return 1 end
 function is_empty(t) return next(t)==nil end
 ui_options={get=function() return false end}
 -- Engine sound boundary; execute native animation-off calls without audio playback.
 itms_manager={
  timeout_snd_on_take=function(ms) assert(type(ms)=='number' and ms>=0) end,
  play_item_sound=function(o) assert(o and o:section()=='rounds') end}
 function CreateTimeEvent(_,_,_,f,...) return f(...) end
 ammo_maker=env(scripts..'ammo_maker.script'); ammo_maker.on_game_start()
 local dit=env(scripts..'zzz_dit.script')
 local inv=logic.scan(90)
 -- Refuse automatic source selection: only explicitly pressed disassemble runs.
 local w=setmetatable({_bench_ui={open=true,breakdown={Enable=noop}},owner={stashId=90,Close=noop},
  btn_craft={Enable=noop},IsShown=function() return true end},{__index=ui_workshop.UIWorkshopCraft})
 assert(world[1] and world[2] and world[3].c==1)
 hook.disassemble(w,{item=inv.items[1],tool=inv.items[3]})
 assert(not world[1] and world[2] and world[2].rounds==10)
 assert(played==0 and actor_effects.play_item_fx==play and actor_effects.is_animations_on==enabled)
 actor_effects.play_item_fx('disassemble_metal_fast');assert(played==1 and actor_effects.is_animations_on())
 near(world[3].c,.999); assert(#outputs==2 and outputs[1].n==10 and outputs[2].n==10)
end)
pass('TAKE waits for server object, inventory and host authority together',function()
 XrrIsConnected=function() return true end; XrrIsHost=function() return true end
 local b=world[90]; function b:transfer_item(o,to) end
 object(1,'meat',.67,90)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local w=craft(p); local o=world[1]; o.owner=0; o.no_se=true; clock=100; w:Update()
 assert(w._bench_tx and #outputs==0 and #debits==0)
 o.no_se=false; o.server_owner=90; clock=200; w:Update(); assert(w._bench_tx and #outputs==0)
 o.server_owner=0; o.hidden=true; clock=300; w:Update(); assert(w._bench_tx and #outputs==0)
 o.hidden=false; XrrIsConnected=function() return true end; xrr_is_host_owned=function() return true end
 clock=400; w:Update(); assert(w._bench_tx and #outputs==0)
 xrr_is_host_owned=function() return false end; clock=500; w:Update()
 assert(not w._bench_tx and not world[1] and #outputs==1)
 XrrIsConnected=function() return false end; XrrIsHost=function() return false end; xrr_is_host_owned=nil
end)
pass('lost workshop toolkit rejects before any debit after TAKE',function()
 local b=world[90]; function b:transfer_item(o,to) end
 object(1,'meat',.67,90); object(8,'kit')
 ui_workshop.workshop_toolkits={'kit'}
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local w=craft(p); w.toolkits_workshop={}; world[1].owner=0; world[8]=nil
 clock=100; w:Update(); assert(not w._bench_tx and #debits==0 and #outputs==0 and w._bench_reason=='workshop_tool')
end)
pass('changed recipe cancels pending batch without substitution',function()
 local b=world[90]; function b:transfer_item(o,to) end
 object(1,'meat',.67,90)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local w=craft(p); w.recipes[1][1]=recipe('rag',{'meat',1}); world[1].owner=0
 clock=100; w:Update(); assert(not w._bench_tx and #outputs==0 and #debits==0)
end)
pass('Reset and recipe list change clear a pending transaction',function()
 local b=world[90]; function b:transfer_item(o,to) end
 object(1,'meat',.67,90)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local w=craft(p); assert(w._bench_tx); w:Reset(); assert(not w._bench_tx)
 w=craft(p); w:ListItems(); assert(not w._bench_tx and not w._bench_plan and #outputs==0)
end)
pass('ammo release refusal never creates a free result',function()
 object(1,'rounds',1,0,nil,10)
 local p=assert(logic.plan(logic.scan(90),recipe('ammo_out',{'rounds',1})))
 local save=alife_release_id; alife_release_id=function() return false end
 local w=craft(p); alife_release_id=save
 assert(#outputs==0 and #debits==0 and world[1].rounds==10 and w._bench_reason=='error')
end)
pass('competing owner of selected stash item causes no debit',function()
 local b=world[90]; function b:transfer_item(o,to) end
 object(1,'meat',.67,90); object(2,'meat',.94)
 local inv=logic.scan(90); local p=assert(logic.plan(inv,recipe('twist',{'meat',1}),{[1]={inv.items[1]}}))
 local w=craft(p); world[1].owner=91; clock=100; w:Update()
 assert(not w._bench_tx and #outputs==0 and #debits==0 and world[2])
end)
pass('non-ammo release refusal cannot create free artefact',function()
 object(1,'meat',.67)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local save=alife_release_id; alife_release_id=function() return false end
 local w=craft(p); alife_release_id=save
 assert(world[1] and #outputs==0 and #debits==0 and w._bench_reason=='error')
end)
pass('later release refusal restores reversible counts and creates no output',function()
 object(1,'rounds',1,0,nil,15); object(2,'drug',1,0,5); object(3,'rag'); object(4,'rag')
 local r=recipe('ammo_out',{'rounds',1},{'drug',2}); r[3]={'rag',2}
 local p=assert(logic.plan(logic.scan(90),r))
 local save=alife_release_id
 alife_release_id=function(id) if id==4 then return false end return save(id) end
 local w=craft(p); alife_release_id=save
 assert(world[1].rounds==15 and world[2].uses==5 and not world[3] and world[4])
 assert(#outputs==0 and #debits==1 and w._bench_reason=='partial_error')
end)
pass('successful craft cannot debit again before asynchronous refresh',function()
 object(1,'drug',1,0,5)
 local p=assert(logic.plan(logic.scan(90),recipe('rag',{'drug',1})))
 local w=craft(p); w:Craft()
 assert(world[1].uses==4 and #outputs==1 and w._bench_settle and w._bench_reason=='pending')
end)
pass('locked recipe native early return clears previous live result and pins plan',function()
 object(1,'meat',.67)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local w=craft(p)
 w.CC={list={cell={[2]={flags={info=2}}}}}; w.recipes[1][2]={sec='rag',rsp='locked'}; w.recipes_items={}
 w.ShowComponents=noop
 w:On_CC_Mouse1('list',2)
 assert(not w._bench_plan and not w._bench_recipe and not w.craft_item_r and not w.craft_allow_r and not w.selected_index)
 local n=#outputs; w:Craft(); assert(#outputs==n)
end)
pass('peer partial pack uses native rebox with one exact remainder and result',function()
 object(1,'rounds',1,0,nil,15)
 local p=assert(logic.plan(logic.scan(90),recipe('ammo_out',{'rounds',1})))
 local net={PeerChainWindow=function() return false end,SetPeerChainWindow=noop}
 XrrIsConnected=function() return true end; XrrNet=function() return net end
 XrrWorld=function() return {IsItemIntentPending=function() return false end} end
 local w=craft(p); XrrIsConnected=function() return false end
 assert(not world[1] and #outputs==2 and outputs[1].sec=='rounds' and outputs[1].data.ammo==5)
 assert(outputs[2].sec=='ammo_out' and outputs[2].data.ammo==15)
end)
pass('nil release return is refused and creates no result',function()
 object(1,'meat',.67)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1})))
 local save=alife_release_id; alife_release_id=function() end
 local w=craft(p); alife_release_id=save
 assert(world[1] and #outputs==0 and w._bench_reason=='error')
end)
pass('native GAR junk result remains in its configured random range',function()
 object(1,'junk',.1)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'junk',1})))
 craft(p); local c=outputs[1].data.cond
 assert(c>=.2 and c<=.9 and logic.preview(p,'twist').mode=='random')
end)
pass('native GAR container result retains average and returns empty lead boxes',function()
 info.meat_lead_box={kind='i_arty'}; info.twist_lead_box={kind='i_arty_cont'}
 object(1,'meat_lead_box',.2); object(2,'meat_lead_box',.8)
 local p=assert(logic.plan(logic.scan(90),recipe('twist_lead_box',{'meat_lead_box',2})))
 craft(p); near(outputs[1].data.cond,.5)
 assert(#outputs==2 and outputs[2].sec=='lead_box' and #debits==2)
end)
pass('preview names result and remains visible with another missing material',function()
 object(1,'meat',.67)
 local p=assert(logic.plan(logic.scan(90),recipe('twist',{'meat',1},{'rag',1})))
 local text
 local ui=env(work..'trio_bench_craft_ui.script')
 ui.paint({_bench_plan=p,_bench_recipe=p.recipe,_bench_reason='missing',
  _bench_ui={hit={},preview={SetText=function(_,s) text=s end}}})
 assert(text:find('twist',1,true) and text:find('67%',1,true) and text:find('missing',1,true))
end)
pass('tool prediction observes active DIT outfit knife restriction',function()
 object(1,'outfit'); object(2,'grooming'); object(3,'swiss_knife')
 local old_suitable=item_parts.is_suitable_dtool; local old_outfit=IsOutfit; local old_costs=GetItemList
 item_parts.is_suitable_dtool=function(_,o) return o and (o:section()=='grooming' or o:section()=='swiss_knife') end
 IsOutfit=function(o) return o:section()=='outfit' end
 GetItemList=function() return {grooming=.0001,swiss_knife=.001} end
 dit_mcm={get_config=function() return true end}
 assert(logic.tool(logic.scan(90),world[1]).id==3)
 dit_mcm.get_config=function() return false end
 assert(logic.tool(logic.scan(90),world[1]).id==2)
 item_parts.is_suitable_dtool=old_suitable; IsOutfit=old_outfit; GetItemList=old_costs; dit_mcm=nil
end)
pass('recipe left/right clicks separate instance choice, disassembly and shared favorites',function()
 local function widget()
  local o={enabled=true}
  for _,k in ipairs({'SetWndPos','SetWndSize','SetWndRect','Clear','ScrollToBegin','ShowSelectedItem','RemoveAll','AddExistingItem','SetTextColor','SetTextComplexMode','SetEllipsis'}) do o[k]=noop end
  function o:Show(v) self.shown=v;self.enabled=v end;function o:SetText(v) self.text=v end
  function o:IsCursorOverWindow() return self.hover or false end
  function o:Enable(v) self.enabled=v end; function o:IsEnabled() return self.enabled end
  function o:GetWndPos() return {x=0,y=0} end
  function o:GetWidth() return 100 end; function o:GetHeight() return 78 end
  function o:IsShown() return self.shown~=false end; function o:TextControl() return self end
  return o
 end
 local xml={ParseFile=noop,InitWindow=noop}
 for _,k in ipairs({'InitTextWnd','Init3tButton','InitStatic','InitListBox','InitScrollView'}) do xml[k]=widget end
 utils_xml={set_icon=noop,get_color_con=function() return 1 end}
 CScriptXmlInit=function() return xml end; CUIScriptWnd=widget
 function vector2() return {set=function() return {} end} end
 Frect=vector2;GetARGB=function() return 1 end
 ui_workshop.list_element=function() local e=widget();e.text=widget();return e end
 ui_events={BUTTON_CLICKED=1,LIST_ITEM_CLICKED=2}
 local callbacks={}; local material
 local save=logic.salvage; logic.salvage=function(_,sec) material=sec; return {} end
 local ui=env(work..'trio_bench_craft_ui.script')
 local w={owner={stashId=90,Close=noop},itm_b={},btn_craft=widget(),list_menu=widget(),CC={},
  _bench_recipe=recipe('rag',{'rag',1}),_bench_plan={cost={},rows={{paid=0,need=1}}},
  AttachChild=noop,Register=noop,AddCallback=function(_,id,_,fn) callbacks[id]=fn end}
 w.owner.btn_tab_craft=widget();w.owner.trio_button=widget();w.owner.trio_button:Enable(false)
 w.owner.trio_disassembly_nav=widget()
 for n=1,4 do w.itm_b[n]=widget() end
 local hides=0
 w.owner.item_info={Update=function() hides=hides+1 end,Show=function(_,v) assert(v==false) end}
 ui.init(w); assert(callbacks.bench_component_1==w._bench_ui.component[1])
 object(1,'rag');object(2,'rag')
 -- A food/material may have a numeric 100% condition without supporting wear.
 local old_weapon=IsWeapon
 IsWeapon=function(o) return o.sec=='rifle' end
 local function display(sec,amount,id)
  w._bench_recipe=recipe('rag',{sec,amount})
  w._bench_plan={rows={{ids={id}}},by_id={[id]={item={sec=sec,id=id,cond=world[id].c}}},cost={}}
  ui.paint(w)
  return w._bench_ui.conditions[1]
 end
 assert(not display('rag',1,1).shown)
 callbacks.bench_component_1()
 assert(not w._bench_ui.open and hides==0 and w._bench_ui.hit[1]:IsEnabled())
 object(3,'meat',1);object(4,'meat',.67,90);object(5,'meat',.94)
 local label=display('meat',1,3)
 assert(label.shown and label.text=='100%' and not label:IsEnabled())
 callbacks.bench_component_1()
 local st=w._bench_ui
 assert(st.open and not st.disassemble and st.row==1 and #st.rows==3 and material==nil)
 assert(not w.list_menu:IsEnabled() and not w.owner.btn_tab_craft:IsEnabled())
 local chooser=st.panel
 assert(chooser.shown and st.grid and callbacks.bench_instance_2)
 assert(not st.choose and not st.detail and not st.breakdown and w.owner.trio_button:IsShown())
 assert(w.owner.trio_disassembly_nav:IsShown() and not w.owner.trio_disassembly_nav:IsEnabled())
 assert(not st.menu_back and callbacks.bench_menu_back==nil)
 ui.close(w)
 assert(w.list_menu:IsEnabled() and w.owner.btn_tab_craft:IsEnabled() and not w.owner.trio_button:IsEnabled())
 assert(w.owner.trio_disassembly_nav:IsEnabled())
 assert(not display('meat',2,3).shown)
 callbacks.bench_component_1();assert(not st.open)
 object(6,'rounds',1,90,nil,10)
 assert(not display('rounds',1,6).shown)
 object(7,'rifle',.72)
 assert(display('rifle',1,7).text=='72%')
 IsWeapon=old_weapon
 assert(not display('rag',1,1).shown)
 st.hit[1]:Show(true);st.hit[1].hover=true
 local old_ui,old_keys,old_press,old_release=trio_bench_craft_ui,DIK_keys,ui_events.WINDOW_KEY_PRESSED,ui_events.WINDOW_KEY_RELEASED
 trio_bench_craft_ui=ui;DIK_keys={MOUSE_2=101,MOUSE_1=100,DIK_ESCAPE=1};ui_events.WINDOW_KEY_PRESSED=3;ui_events.WINDOW_KEY_RELEASED=4
 assert(ui_workshop.UIWorkshopCraft.OnKeyboard(w,101,3)==true and st.open and st.context_open and not st.favorite:IsEnabled())
 assert(w.owner.trio_button:IsShown() and w.owner.trio_disassembly_nav:IsShown())
 assert(not w.owner.trio_button:IsEnabled() and not w.owner.trio_disassembly_nav:IsEnabled())
 -- Dismiss outside: consume both edges, restore controls only at release.
 assert(ui_workshop.UIWorkshopCraft.OnKeyboard(w,100,3)==true)
 assert(not st.open and st.dismiss_key==100 and not w.list_menu:IsEnabled())
 assert(ui_workshop.UIWorkshopCraft.OnKeyboard(w,100,4)==true)
 assert(st.dismiss_key==nil and w.list_menu:IsEnabled() and w.owner.trio_button:IsShown())
 assert(not w.owner.trio_button:IsEnabled() and w.owner.trio_disassembly_nav:IsEnabled())
 ui.ingredient_menu(w,1)
 assert(ui_workshop.UIWorkshopCraft.OnKeyboard(w,1,3)==true and not st.open)
 ui.ingredient_menu(w,1)
 trio_bench_craft_ui,DIK_keys,ui_events.WINDOW_KEY_PRESSED,ui_events.WINDOW_KEY_RELEASED=old_ui,old_keys,old_press,old_release
 assert(st.favorite.text:find('favorite_unavailable',1,true) and hides>=4)
 w.owner.dialog=widget();w.owner.cap_tab=widget();w.owner.Register=noop;w.owner.AddCallback=noop
 w.owner.dlg_craft=w;w.IsShown=function() return true end;w.Show=noop
 local old_view,old_hook=trio_bench_disassembly,zzzzzzzzzz_trio_bench_craft
 trio_bench_disassembly={create=function() return {panel=widget(),open=function(_,rows,context) assert(context.filter=='rag' and context.components[1].need==1) end,close=noop} end}
 zzzzzzzzzz_trio_bench_craft={refresh=noop}
 callbacks.bench_menu_breakdown()
 assert(st.open and st.disassemble and st.row==1 and material==nil) -- the page filters by itself
 assert(st.disassembly_open and not chooser.shown and not st.menu.shown and st.disassembly.panel)
 ui.close(w)
 trio_bench_disassembly,zzzzzzzzzz_trio_bench_craft=old_view,old_hook
 local marked=false;local toggles=0
 trio_favorites={has=function(sec) assert(sec=='rag');return marked end,toggle=function(sec) assert(sec=='rag');marked=not marked;toggles=toggles+1;return marked end}
 ui.ingredient_menu(w,1);assert(st.favorite:IsEnabled() and st.favorite.text:find('favorite_add',1,true))
 callbacks.bench_favorite();assert(marked and toggles==1 and not st.open)
 ui.ingredient_menu(w,1);assert(st.favorite.text:find('favorite_remove',1,true))
 callbacks.bench_favorite();assert(not marked and toggles==2)
 trio_favorites=nil
 logic.salvage=save
end)
pass('ammo choice depends on required rounds, not number of available boxes',function()
 local ui=env(work..'trio_bench_craft_ui.script')
 local w={_bench_recipe=recipe('rag',{'rounds',1})}
 object(1,'rounds',1,0,nil,10); object(2,'rounds',1,0,nil,10)
 assert(not ui.can_choose(w,1)) -- ten rounds in a box
 local original=info.rounds.box
 info.rounds.box=1
 assert(not ui.can_choose(w,1)) -- one round still has no meaningful condition
 info.rounds.kind='degradable' -- independently verify the unit gate
 assert(ui.can_choose(w,1))
 w._bench_recipe[1][2]=2
 assert(not ui.can_choose(w,1))
 info.rounds.box=original;info.rounds.kind=nil
end)
local real_sections={'itm_basickit','itm_advancedkit','itm_expertkit','itm_drugkit','itm_ammokit','itm_artefactskit'}
local file=assert(io.open(scripts..'zzzzzz_ui_workshop_nearby_stashes.script'))
local source=file:read('*a');file:close()
local update=assert(source:match('(function ui_workshop.UIWorkshopCraft:UpdateItem.-)%-%- Monkey patch UIWorkshopUpgrade'))
local warning
local gate_env=setmetatable({ui_workshop={UIWorkshopCraft={}},SetTip=function(intro,key,_,_,_,info) warning=key;if info then info:SetText(key or intro or "") end end},{__index=_G})
setfenv(assert(loadstring(update)),gate_env)()
local function native_window(custom)
 ui_workshop.workshop_toolkits=real_sections;native_env.workshop_toolkits=real_sections
 utils_obj={play_sound=noop};utils_xml={set_icon=noop,get_color_con=function(value,code) assert(value>=0 and value<=100 and code);return 1 end};GetARGB=function() return 0 end
 local function widget()
  return {color=42,Show=noop,SetText=function(s,v) s.text=v end,GetText=function(s) return s.text end,
   SetTextColor=function(s,v) s.color=v end,GetTextColor=function(s) return s.color end,Enable=function(s,v) s.enabled=v end}
 end
 local r=custom or {sec='ammo_out',tool=5,rsp='ammo_recipe'};r.rsp=r.rsp or 'ammo_recipe'
 local w=setmetatable({owner={stashId=90,toolkits_state={[5]=false}},toolkits_workshop={},toolkits_state={[5]=false},
  recipes={[1]={[1]=r}},recipes_items={[r.rsp]=true},last_type=1,last_idx=1,_bench_ui={open=false},_bench_pins={},
  CC={list={cell={{flags={info=1}}},scroll_pos=17,Scroll_SetPos=function(s,p) s.scroll_pos=p end}},
  UpdateItem=gate_env.ui_workshop.UIWorkshopCraft.UpdateItem,btn_craft=widget(),info_text=widget(),IsShown=function() return true end}, {__index=ui_workshop.UIWorkshopCraft})
 for _,k in ipairs({'itm_line','itm_b','itm_name','itm_num','itm_ico','itm_ico_temp','itm_line_c'}) do w[k]={} for n=1,4 do w[k][n]=widget() end end
 for _,k in ipairs({'cap_components','itm_line_r1','itm_line_r3','itm_b_r','itm_name_r','itm_num_r','itm_ico_r','itm_ico_temp_r','cap_r','itm_name_t','itm_b_t','itm_ico_t','itm_ico_temp_t'}) do w[k]=widget() end
 return w
end
pass('native GAMMA craft admits newly accessible stash toolkit and revokes it without losing scroll',function()
 local w=native_window();w:On_CC_Mouse1('list',1)
 assert(not w.craft_allow_r and w._bench_reason=='workshop_tool' and warning=='craft_warning_3')
 object(40,'itm_ammokit',1,91);hook.refresh(w)
 assert(w.craft_allow_r and not w._bench_reason and w.btn_craft.enabled and w.CC.list.scroll_pos==17)
 assert(w.owner.toolkits_state[5]==false and world[40].owner==91)
 world[40]=nil;w:Craft();assert(#outputs==0 and #debits==0 and w._bench_reason=='workshop_tool')
 hook.refresh(w)
 assert(not w.craft_allow_r and w._bench_reason=='workshop_tool' and not w.btn_craft.enabled and warning=='craft_warning_3')
end)
pass('inaccessible pending or depleted stash toolkit never satisfies native gate',function()
 local w=native_window();object(40,'itm_ammokit',1,91)
 local scan=trio_nearby_storage.scan
 trio_nearby_storage.scan=function() return {items={},by_id={}} end
 w:On_CC_Mouse1('list',1);assert(not w.craft_allow_r)
 trio_nearby_storage.scan=scan
 XrrSessionActive=true;XrrWorld=function() return {IsItemIntentPending=function(_,id) return id==40 end} end
 hook.refresh(w);assert(not w.craft_allow_r);XrrSessionActive=false
 info.itm_ammokit={uses=5};world[40].uses=0
 hook.refresh(w);assert(not w.craft_allow_r)
 info.itm_ammokit=nil;world[40].uses=nil;hook.refresh(w);assert(w.craft_allow_r)
end)
pass('technician workshop provisions and native higher-tier boundaries remain intact',function()
 local w=native_window();w.toolkits_workshop[5]=true;w:On_CC_Mouse1('list',1);assert(w.craft_allow_r)
 w.toolkits_workshop={};object(40,'itm_expertkit',1,91);hook.refresh(w);assert(not w.craft_allow_r)
 local inv=logic.scan(90);local state=logic.toolkits(inv,{})
 assert(state[1] and state[2] and state[3] and not state[4] and not state[5] and not state[6])
 state=logic.toolkits({items={}},{[3]=true,[5]=true})
 assert(state[1] and state[2] and state[3] and state[5] and not state[6])
end)
pass('refreshing toolkit flags does not override native material permission or result count',function()
 local w=native_window();object(40,'itm_ammokit',1,91);w:On_CC_Mouse1('list',1)
 assert(w.craft_allow_r and w.craft_item_r[2]==15)
 w.craft_allow_r=nil;w.craft_allow[1]=false
 w:UpdateItem(nil,'ammo_out',1,true,5,'itm_ammokit')
 assert(not w.craft_allow_r and not w.btn_craft.enabled and warning=='craft_warning_4')
end)
local function aggregate_plan(a,b)
 info.casings={box=15}
 object(1,'casings',1,90,nil,a);object(2,'casings',1,0,nil,b)
 local inv=logic.scan(90)
 return assert(logic.plan(inv,recipe('ammo_out',{'casings',1}),{[1]={inv.items[1]}}))
end
pass('actual native aggregation reproduces 14+14 redistribution and divisible incoming ID deletion',function()
 aggregate_plan(14,14);world[1].owner=0;real_aggregation(world[1])
 assert(world[1].rounds==13 and world[2].rounds==15)
 reset();aggregate_plan(8,7);world[1].owner=0;real_aggregation(world[1])
 assert(not world[1] and world[2].rounds==15)
end)
pass('own exact partial TAKE bypasses only merging, waits ACK and spends original pinned IDs',function()
 local p=aggregate_plan(14,14)
 world[90].transfer_item=function(self,o) o.owner=0;o.server_owner=90;item_weapon.ammo_aggregation(o) end
 local w=craft(p);assert(world[1].rounds==14 and world[2].rounds==14 and #outputs==0)
 world[1].server_owner=0;clock=100;w:Update()
 assert(not world[1] and world[2].rounds==13 and #outputs==1 and outputs[1].data.ammo==15)
end)
pass('own divisible partial batch preserves selected IDs until ACK then charges exact total',function()
 local p=aggregate_plan(8,7)
 world[90].transfer_item=function(self,o) o.owner=0;o.server_owner=90;item_weapon.ammo_aggregation(o) end
 local w=craft(p);assert(world[1].rounds==8 and world[2].rounds==7 and #outputs==0)
 world[1].server_owner=0;clock=100;w:Update()
 assert(not world[1] and not world[2] and #debits==2 and outputs[1].data.ammo==15)
end)
pass('partial disassembly TAKE preserves exact native target rounds and other box',function()
 CUIScriptWnd={Update=noop}
 object(1,'rounds',1,90,nil,6);object(2,'rounds',1,0,nil,4);object(3,'swiss_knife',1)
 world[90].transfer_item=function(self,o) o.owner=0;o.server_owner=90;item_weapon.ammo_aggregation(o) end
 local inv=logic.scan(90)
 local w=setmetatable({_bench_ui={open=true,breakdown={Enable=noop}},owner={stashId=90,Close=noop},btn_craft={Enable=noop},IsShown=function() return true end},{__index=ui_workshop.UIWorkshopCraft})
 hook.disassemble(w,{item=inv.items[1],tool=inv.items[3]})
 assert(world[1].rounds==6 and world[2].rounds==4 and #outputs==0)
 world[1].server_owner=0;clock=100;w:Update()
 assert(not world[1] and world[2].rounds==4 and outputs[1].n==6 and outputs[2].n==6)
end)
pass('Close Reset ListItems and reload remove own TAKE exclusion before late callback',function()
 for _,method in ipairs({'Close','Reset','ListItems','reload'}) do
  reset();local p=aggregate_plan(14,14);world[90].transfer_item=function(self) end
  local w=craft(p)
  if method=='reload' then local installed=item_weapon.ammo_aggregation;hook.on_game_start();assert(item_weapon.ammo_aggregation==installed)
  else w[method](w) end
  world[1].owner=0;item_weapon.ammo_aggregation(world[1]);assert(world[1].rounds==13 and world[2].rounds==15 and #outputs==0)
 end
end)
pass('one-shot exclusion delegates second call and ordinary foreign pickup unchanged',function()
 local p=aggregate_plan(14,14);world[90].transfer_item=function(self) end
 local w=craft(p);world[1].owner=0;item_weapon.ammo_aggregation(world[1])
 assert(world[1].rounds==14 and world[2].rounds==14)
 item_weapon.ammo_aggregation(world[1]);assert(world[1].rounds==13 and world[2].rounds==15)
 clock=100;w:Update();assert(#outputs==0 and #debits==0 and w._bench_reason=='changed')
 reset();aggregate_plan(14,14);world[1].owner=0
 item_weapon.ammo_aggregation(world[2]);assert(world[1].rounds==15 and world[2].rounds==13)
end)
pass('source access loss and expired TAKE never suppress native aggregation or allow debit',function()
 for _,expired in ipairs({false,true}) do
  reset();local p=aggregate_plan(14,14);world[90].transfer_item=function(self) end
  local w=craft(p);world[1].owner=0
  local scan=trio_nearby_storage.scan
  if expired then clock=7000 else trio_nearby_storage.scan=function() return {items={},by_id={}} end end
  item_weapon.ammo_aggregation(world[1]);assert(world[1].rounds==13 and world[2].rounds==15)
  clock=clock+100;w:Update();assert(#outputs==0 and #debits==0)
  trio_nearby_storage.scan=scan
 end
end)
pass('native bad verybad and buck-self normalization keeps original behavior and return',function()
 string_find=string.find;string_gsub=string.gsub;_NO_DAMAGED_AMMO=true
 ini_sys.section_exist=function(_,s) return info[s]~=nil end
 alife_release=function(o) return alife_release_id(o:id()) end
 for _,case in ipairs({{'ammo_test_bad','ammo_test',nil},{'ammo_test_verybad','ammo_test',true},{'ammo_12x70_buck_self','ammo_12x70_buck',true}}) do
  reset();info[case[1]]={box=15};info[case[2]]={box=15}
  object(1,case[1],1,90,nil,14)
  local p=assert(logic.plan(logic.scan(90),recipe('ammo_out',{case[1],1})))
  -- Add a full input only to make the recipe's fifteen-round budget complete.
  object(2,case[1],1,0,nil,15);p=assert(logic.plan(logic.scan(90),p.recipe))
  world[90].transfer_item=function(self,o) o.owner=0;local result=item_weapon.ammo_aggregation(o);assert(result==case[3]) end
  local w=craft(p);assert(not world[1] and #outputs==1 and outputs[1].sec==case[2] and outputs[1].data.ammo==14)
  clock=100;w:Update();assert(#outputs==1 and w._bench_reason=='changed')
 end
 _NO_DAMAGED_AMMO=false
end)
pass('wrong count role recipient or dead tab delegates native and never enables a debit',function()
 for _,mode in ipairs({'count','role','recipient','tab'}) do
  reset();local p=aggregate_plan(14,14);world[90].transfer_item=function() end
  local w=craft(p);world[1].owner=0
  if mode=='count' then world[1].rounds=13
  elseif mode=='role' then XrrPeerWorldOrphaned=true
  elseif mode=='tab' then w.IsShown=function() return false end end
  -- A different explicit recipient is never part of our actor TAKE; use an
  -- actor-like proxy only to exercise native default delegation without boxes.
  local recipient=mode=='recipient' and {id=function() return 99 end,iterate_inventory=function(_,f) actor:iterate_inventory(f) end} or nil
  item_weapon.ammo_aggregation(world[1],recipient)
  assert(world[2].rounds==15)
  clock=100;w:Update();assert(#outputs==0)
  XrrPeerWorldOrphaned=nil
 end
end)
pass('callback access or window errors delegate safely then reject only our transaction',function()
 for _,mode in ipairs({'scan','window'}) do
  reset();local p=aggregate_plan(14,14);world[90].transfer_item=function() end
  local w=craft(p);world[1].owner=0
  local scan=trio_nearby_storage.scan
  if mode=='scan' then trio_nearby_storage.scan=function() error('access probe failure') end
  else w.IsShown=function() error('window destroyed') end end
  local ok=pcall(item_weapon.ammo_aggregation,world[1]);assert(ok and world[1].rounds==13 and world[2].rounds==15)
  trio_nearby_storage.scan=scan;clock=100;w:Update()
  assert(not w._bench_tx and w._bench_reason=='changed' and #outputs==0 and #debits==0)
 end
end)
-- Exercise real native selection + UpdateItem + GAR delayed UpdateUi together.
local message_ui=env(work..'trio_bench_craft_ui.script')
trio_bench_craft_ui.paint=message_ui.paint;trio_bench_craft_ui.spent_hint=message_ui.spent_hint
zzzzzzzzzz_trio_bench_craft=hook
local function post_window(r,pins)
 local w=native_window(r);w.toolkits_workshop[r.tool]=true
 local function text() return {SetText=function(s,v) s.text=v end,Show=function(s,v) s.shown=v end,Enable=noop,SetTextColor=noop} end
 w._bench_ui.hit={};w._bench_ui.preview=text();w._bench_ui.conditions={text()}
 w._bench_ui.panel={Show=noop}
 gate_env.IterateStashesInRange=function(f,_,excluded) for _,id in ipairs({90,91}) do if id~=excluded then world[id]:iterate_inventory_box(f) end end end
 w:On_CC_Mouse1('list',1)
 if pins then w._bench_pins=pins;hook.refresh(w) end
 w.last_cont='list'
 local queue={}
 CreateTimeEvent=function(_,_,_,f,...) local args={...};queue[#queue+1]=function() return f(unpack(args)) end end
 return w,queue
end
local function pick(w,row,id)
 w._bench_inv=logic.scan(90);local s=w._bench_ui;s.row=row;s.disassemble=false;s.open=true;s.rows={assert(w._bench_inv.items[id])}
 message_ui.choose(w,1)
end
pass('single picker confirms same ID without unpinning and replaces it with 94 percent for actual debit',function()
 object(1,'meat',.94);object(2,'meat',.67)
 local w=post_window(recipe('twist',{'meat',1}))
 local badge=w._bench_ui.conditions[1]
 assert(badge.shown and badge.text=='94%')
 pick(w,1,2);pick(w,1,2)
 assert(badge.shown and badge.text=='67%')
 assert(w._bench_pins[1][1].id==2 and #w._bench_pins[1]==1 and not w._bench_ui.open)
 near(logic.preview(w._bench_plan,'twist').condition,.67)
 pick(w,1,1)
 assert(w._bench_pins[1][1].id==1 and #w._bench_pins[1]==1 and not w._bench_ui.open)
 near(logic.preview(w._bench_plan,'twist').condition,.94)
 assert(badge.shown and badge.text=='94%')
 w:Craft();assert(not badge.shown);assert(not world[1] and world[2] and #debits==1);near(outputs[1].data.cond,.94)
end)
pass('own selected 67 percent debit resets only used pins and survives long real refresh without false donor preview',function()
 object(1,'meat',.94);object(2,'meat',.67);object(3,'meat',.35);object(4,'rag');object(5,'rag')
 local inv=logic.scan(90)
 local w,q=post_window(recipe('twist',{'meat',1},{'rag',1}),{[1]={inv.items[2]}})
 w:Craft();assert(not world[2] and world[1] and world[3]);near(outputs[1].data.cond,.67)
 assert(w._bench_reselect[1]=='meat' and next(w._bench_pins)==nil and not w._bench_plan and not w.btn_craft.enabled)
 w:Craft();assert(#outputs==1 and #q==1)
 clock=5000;q[1]();q[1]() -- delayed and duplicate callback must not create another item
 assert(w.craft_allow_r and w._bench_reason=='spent_selection' and not w.btn_craft.enabled and #outputs==1)
 assert(w._bench_ui.preview.text:find('spent_selection',1,true) and not w._bench_ui.preview.text:find('94',1,true))
 assert(w.info_text.text:find('spent_detail',1,true) and w.info_text.text:find('meat',1,true))
 assert(w.itm_name[1].text=='[!] meat')
 w:On_CC_Mouse1('list',1);assert(w._bench_reason=='spent_selection')
 pick(w,2,5);assert(w._bench_reselect[1]=='meat' and not w.btn_craft.enabled)
 pick(w,1,1);assert(not w._bench_reselect and not w._bench_reason and w.btn_craft.enabled and #outputs==1)
 assert(w.itm_name[1].text=='meat' and w.itm_name[1].color==42)
 q[1]();assert(w._bench_pins[1][1].id==1 and not w._bench_reason and #outputs==1)
end)
pass('own consumed manual ID with empty remainder stays an explicit selection barrier and allows missing-material path',function()
 object(1,'casings',1,0,nil,15)
 local inv=logic.scan(90);local w,q=post_window(recipe('ammo_out',{'casings',1}),{[1]={inv.items[1]}})
 w:Craft();clock=5000;q[1]()
 assert(w._bench_reason=='spent_selection' and w._bench_plan.missing and w._bench_plan.rows[1].paid==0 and not w.btn_craft.enabled)
 assert(w._bench_reselect[1]=='casings' and next(w._bench_pins)==nil and #outputs==1)
end)
pass('automatic plans including empty pin rows gain no manual barrier after native delayed refresh',function()
 object(1,'drug',1,0,5)
 local w,q=post_window(recipe('rag',{'drug',1}),{[1]={}})
 w:Craft();assert(world[1].uses==4 and w._bench_done and not w._bench_reselect)
 w:Craft();assert(#outputs==1);clock=5000;q[1]()
 assert(not w._bench_reason and not w._bench_done and w.btn_craft.enabled and w._bench_plan.cost[1].stock==4)
 reset();object(1,'rag');w,q=post_window(recipe('rag',{'rag',1}),{})
 w:Craft();q[1]();assert(w._bench_reason=='missing' and not w._bench_reselect and not w.btn_craft.enabled)
end)
pass('foreign loss of selected 67 percent remains changed through real refresh and never substitutes 94 percent',function()
 object(1,'meat',.94);object(2,'meat',.67);object(3,'meat',.35)
 local inv=logic.scan(90);local w=post_window(recipe('twist',{'meat',1}),{[1]={inv.items[2]}})
 world[2]=nil;w:Craft();assert(w._bench_reason=='changed' and not w._bench_reselect and #outputs==0)
 clock=5000;w:UpdateUi();assert(w._bench_reason=='changed' and w._bench_pins[1][1].id==2 and world[1] and world[3])
end)
pass('list rebuild clears visual hint and colors but does not unlock the same spent recipe',function()
 object(1,'meat',.67);object(2,'meat',.94)
 local inv=logic.scan(90);local w,q=post_window(recipe('twist',{'meat',1}),{[1]={inv.items[1]}})
 w:Craft();q[1]();assert(w.itm_name[1].color~=42)
 w:ListItems();assert(not w._bench_recipe and not w._bench_reason and w._bench_ui.preview.text=='' and w.itm_name[1].color==42)
 w:On_CC_Mouse1('list',1);assert(w._bench_reason=='spent_selection' and not w.btn_craft.enabled)
 w.recipes[1][2]={sec='rag',tool=1,rsp='ammo_recipe'};w.CC.list.cell[2]={flags={info=2}}
 w:On_CC_Mouse1('list',2);assert(not w._bench_reselect and not w._bench_reason and w.btn_craft.enabled)
end)
print('50 craft regression groups passed (including Playtest 1 ingredient gestures/API); actual active GAMMA Craft and ammo_maker/DIT executed. No game/network claim.')

local flow_env=setmetatable({hook=hook,logic=logic,env=env,pass=pass,object=object,noop=noop,
 world=function() return world end,outputs=function() return outputs end,set_clock=function(n) clock=n end,
 work=work},{__index=_G,__newindex=_G})
setfenv(assert(loadfile('tests/bench_disassembly_flow.lua')),flow_env)()
