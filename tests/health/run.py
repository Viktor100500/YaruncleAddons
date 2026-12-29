#!/usr/bin/env python3
"""LuaJIT (lupa) tests of the real addon scripts against engine stubs (tests/health/stubs.lua)."""
import glob
import sys
import traceback
import xml.dom.minidom
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fixture  # noqa: E402

ROOT = fixture.ROOT
TESTS = []


def test(f):
    TESTS.append(f)
    return f


def world(give=(), setup=""):
    lua, T = fixture.runtime()
    for sec, uses in give:
        T.give(sec, uses)
    if setup:
        lua.execute(setup)
    return lua, T


# helpers in layer px (prototype coordinates)
LIB = """
function item_at(list,n) local col,row=(n-1)%3,math.floor((n-1)/3);return 14+384+col*61+30,330+(list==1 and 31 or 210.5)+row*50+25 end
function tab_at(t) return 8+6+(t-1)*147.5+70,245+68 end
function zone_at(z) local L={{4,44},{220,44},{4,130},{220,130},{4,244},{220,244}};return 14+78+L[z][1]+30,330+14+L[z][2]-8 end
function click_item(list,sec) local g=trio_health.GUI
 for n,s in ipairs(g.store[list].keys) do if s==sec then T.double_click(item_at(list,n));return true end end error("not listed "..sec) end
function accept() T.click(8+450+70,245+463+18) end
function open() T.now=T.now+1000;assert(trio_health.open());T.run(450,16) end -- past the unfold
function eaten() return table.concat(T.eaten,",") end
function drafted() return table.concat(trio_health.GUI.draft,",") end
"""


def app(give=(), setup=""):
    lua, T = world(give, LIB + setup)
    return lua, T


@test
def xml_and_encodings():
    for f in glob.glob(str(ROOT / "gamedata/**/*trio_health*.xml"), recursive=True):
        raw = Path(f).read_bytes()
        assert b"windows-1251" in raw[:60], f
        xml.dom.minidom.parseString(raw.decode("cp1251").replace('encoding="windows-1251"', ""))
    rus = (ROOT / "gamedata/configs/text/rus/ui_st_trio_health.xml").read_bytes().decode("cp1251")
    assert "Лечение" in rus
    for f in glob.glob(str(ROOT / "gamedata/scripts/trio_health*.script")):
        Path(f).read_bytes().decode("ascii")  # no text in Lua


@test
def dds_sheets():
    for f in glob.glob(str(ROOT / "gamedata/textures/ui/trio_health/*.dds")):
        d = Path(f).read_bytes()
        h, w = int.from_bytes(d[12:16], "little"), int.from_bytes(d[16:20], "little")
        assert d[:4] == b"DDS " and w & (w - 1) == 0 and h & (h - 1) == 0 and len(d) == 128 + w * h * 4


@test
def forecast_matches_prototype_maths():
    lua, T = world()
    gain = lua.eval("function(s,k) return trio_health_model.gain(s,k) end")
    for k, (_, _, first, post, e) in fixture.ITEMS.items():
        pct = lambda a: e[a][0] * e[a][1] * 100 if a in e else 0
        d = e.get("d", {})
        for v in ("hp", "st", "food", "thirst", "sleep", "dizz", "rad", "bleed", "psy"):
            if v == "psy":
                want = 100 if e.get("full") else min(100, e.get("def", {}).get("psy", 0) * 1029)
            elif v in ("hp", "st"):
                want = pct(v) + d.get(v, 0)
            elif v in ("rad", "bleed"):
                want = -pct(v) + d.get(v, 0)
            else:
                want = d.get(v, 0)
            got = gain(fixture.sec(k), v)
            assert abs(got - want) < 1e-6, (k, v, got, want)
    limb = lua.eval("function(b,t,s,z) local p,a,f=trio_health_model.limb({base=b,temp=t,max=trio_health_model.MAX[z]},s,z);return p.base,p.temp,a,f end")
    MAX, G = [11, 11, 5, 5, 5, 5], [0, 1, 2, 2, 3, 3]
    for k, (_, _, first, post, e) in fixture.ITEMS.items():
        for z in range(6):
            for b, t in ((0, 0), (1, 1), (MAX[z] - 1, 0), (2, 3), (MAX[z], 0)):
                add = min(MAX[z] - b - t, first[G[z]] if first else 0)
                add = max(add, 0)
                fix = min(t + add, post[G[z]] if post else 0)
                got = limb(b, t, fixture.sec(k), z + 1)
                assert got == (b + fix, t + add - fix, add, fix), (k, z, b, t, got)


@test
def live_snapshot_and_lists():
    lua, T = world([("bandage", 3), ("medkit", 1), ("bread", 2), ("medkit", 2)])
    s = lua.eval("trio_health_model.snapshot()")
    assert round(s.hp) == 44 and round(s.thirst) == 42 and round(s.psy) == 63 and round(s.dizz) == 35
    assert s.parts[3].base == 1 and s.parts[4].temp == 1
    st = lua.eval("trio_health_model.stock()")
    assert st.medkit.uses == 3 and st.medkit.obj.left == 1  # the most worn copy goes first
    best = lambda k: list(lua.eval(f"trio_health_model.best(trio_health_model.stock(),'{k}')").values())
    assert best("food") == ["bread"] and "bandage" in best("bleed") and best("hp") == ["medkit"]
    rows = lua.eval("trio_health_model.tip_rows('bandage',trio_health_model.stock().bandage.obj)")
    assert [r[1] for r in rows.values()][0] == "time" and any(r[1] == "food" and r[4] for r in rows.values())


@test
def open_close_debounce_refusals():
    lua, T = app()
    lua.execute("""
    local function press() T.fire("on_key_press",DIK_keys.DIK_H) end
    press();assert(trio_health.GUI,"opens")
    press();assert(trio_health.GUI,"same frame repeat is ignored")
    assert(trio_health.GUI:OnKeyboard(DIK_keys.DIK_H,1));assert(trio_health.GUI,"window path debounced too")
    T.now=T.now+300;press();assert(not trio_health.GUI,"closes")
    T.now=T.now+300;press();trio_health.GUI:OnKeyboard(DIK_keys.DIK_ESCAPE,1);assert(not trio_health.GUI,"escape")
    assert(not _GUIs.TrioHealth)
    db.actor.talking=true;local ok,why=trio_health.open();assert(not ok and why=="busy");db.actor.talking=false
    _GUIs.Inventory=true;ok,why=trio_health.open();assert(why=="ui_busy");_GUIs.Inventory=nil
    open();db.actor.talking=true;T.tick();assert(not trio_health.GUI,"forced close");db.actor.talking=false
    """)


@test
def click_to_queue_and_order():
    lua, T = app([("medkit", 2), ("bandage", 2), ("medkit_army", 1)])
    lua.execute("""
    open();click_item(1,"medkit");T.tick();click_item(2,"bandage");T.tick();click_item(1,"medkit_army")
    assert(drafted()=="medkit,bandage,medkit_army",drafted())
    T.run(3000);assert(#T.eaten==0,"nothing runs while the window is open")
    T.click(14+9+45,330+13+58+12);assert(drafted()=="medkit,medkit_army","x removes: "..drafted())
    accept();assert(not trio_health.GUI);T.run(5000)
    assert(eaten()=="medkit,medkit_army",eaten());assert(#trio_health.jobs==0)
    """)


@test
def double_click_takes_one_dose():
    lua, T = app(give=[("bandage", 4), ("tetanus", 4)])
    lua.execute("""
    open();local g=trio_health.GUI
    T.click(zone_at(3))
    local x,y=item_at(1,1)
    local first=g.store[1].keys[1]
    T.click(x,y);T.tick()
    assert(#g.draft==0,"first click must only preview")
    T.click(x+1,y,120);assert(drafted()==first,"second click queues one dose")
    T.click(x,y,120);assert(#g.draft==1,"third click starts another pair")
    T.click(x,y,120);assert(#g.draft==2,"fourth click completes the pair")
    T.click(x,y);T.click(x,y);assert(#g.draft==2,"separated singles")
    T.click(0,0,30);T.click(x,y,30);assert(#g.draft==2,"empty click cancels pending pair")
    local ax,ay=item_at(2,1)
    T.click(ax,ay,100);assert(#g.draft==2,"another cell starts a new pair")
    T.click(ax,ay,100);assert(g.draft[3]==g.store[2].keys[1],"second cell confirmed")
    T.click(x,y)
    T.give("medkit",1);g:Refresh(true)
    g.store[1].keys[1]="medkit";assert(g:Left("medkit")>0)
    T.click(x,y,80);assert(#g.draft==3,"a replacement item cannot inherit a click")
    """)


@test
def single_click_never_uses_medicine():
    lua, T = app([("medkit", 1)])
    lua.execute("""
    open();T.click(item_at(1,1));accept();T.run(3000)
    assert(#T.eaten==0,"closing after one click consumed a dose")
    """)


@test
def count_and_no_over_queue():
    lua, T = app([("bandage", 2)])
    lua.execute("""
    open();local x,y=item_at(2,1)
    T.double_click(x,y);T.tick();T.double_click(x,y);T.tick();T.double_click(x,y)
    assert(drafted()=="bandage,bandage",drafted())
    assert(#trio_health.GUI.store[2].keys==0,"used up in the draft, gone from the list")
    """)


@test
def waits_for_animation_and_appends():
    lua, T = app([("medkit", 3), ("bandage", 3)])
    lua.execute("""
    open();click_item(1,"medkit");T.tick();click_item(2,"bandage");accept()
    check_anim={anim_playing=false}
    T.on_eat=function() check_anim.anim_playing=true end
    T.run(3000);assert(eaten()=="medkit","second waits: "..eaten())
    open();assert(trio_health.GUI,"opens while our queue animates");T.tick();assert(trio_health.GUI,"and stays open")
    click_item(1,"medkit");accept()
    assert(table.concat(trio_health.jobs,",")=="medkit,bandage,medkit")
    T.on_eat=nil;check_anim.anim_playing=false;T.run(6000);assert(eaten()=="medkit,bandage,medkit",eaten())
    enhanced_animations={used_item="bread"};open_fail=not trio_health.open();assert(open_fail,"foreign animation refuses")
    """)


@test
def item_lost_mid_queue():
    lua, T = app([("medkit", 1), ("bandage", 1), ("medkit_army", 1), ("bandage", 1)])
    lua.execute("""
    open();click_item(1,"medkit");T.tick();click_item(1,"medkit_army");T.tick();click_item(2,"bandage");accept()
    T.tick()
    for _,o in ipairs(db.actor.inv) do if o.sec=="medkit_army" then T.drop(o);break end end
    for _,o in ipairs(db.actor.inv) do if o.sec=="bandage" then T.drop(o);break end end
    T.run(6000);assert(eaten()=="medkit,bandage",eaten());assert(#trio_health.jobs==0)
    """)


@test
def never_double_use():
    lua, T = app([("medkit", 3)])
    lua.execute("""
    local gated=0
    T.gate=function() gated=gated+1;return false end -- FDDA: the animation will eat by itself
    open();click_item(1,"medkit");accept();T.run(8000)
    assert(gated==1 and #T.eaten==0 and #trio_health.jobs==0,gated)
    T.gate=nil;open();click_item(1,"medkit");accept();T.run(8000);assert(eaten()=="medkit")
    """)


@test
def death_and_level_change_stop():
    for event in ("actor_on_before_death", "actor_on_net_destroy", "on_before_level_changing", "dead"):
        lua, T = app([("medkit", 3)])
        lua.execute("""
        open();click_item(1,"medkit");T.tick();click_item(1,"medkit");accept();T.run(320,16);assert(next(T.hud))
        """)
        lua.execute("db.actor.dead=true;T.tick()" if event == "dead" else f"T.fire('{event}')")
        lua.execute("assert(#trio_health.jobs==0 and not next(T.hud));db.actor.dead=false;T.run(5000);assert(#T.eaten==1,#T.eaten)")


@test
def forced_close_drops_draft():
    lua, T = app([("medkit", 3)])
    lua.execute("""
    open();click_item(1,"medkit");trio_health.GUI:Close();T.run(3000);assert(#T.eaten==0)
    open();assert(#trio_health.GUI.draft==0)
    """)


@test
def zones_select_and_lists():
    lua, T = app([("medkit", 1), ("tetanus", 1), ("bandage", 1), ("bread", 1)])
    lua.execute("""
    open();local g=trio_health.GUI
    T.click(zone_at(3));assert(g.zone==3)
    assert(g.store[1].keys[1]=="bandage" and g.store[2].keys[1]=="tetanus")
    T.click(zone_at(3));assert(g.zone==nil,"second click clears")
    T.click(zone_at(4));T.click(tab_at(2));assert(g.tab==2 and g.zone==nil)
    T.click(8+200,245+20);assert(g.tab==1,"health ruler leads to treatment")
    T.click(zone_at(1));assert(g.zone==1 and #g.store[1].keys>0,"a healthy zone still lists what treats it")
    -- silhouette itself is clickable
    g.zone=nil;local d=trio_health_atlas.figs[1][2];local h=d.hit[math.floor(#d.hit/2)]
    T.click(14+78+h[1]+h[3]/2,330+14+h[2]+h[4]/2);assert(g.zone==2,tostring(g.zone))
    """)


@test
def hover_forecast_and_tooltip():
    lua, T = app([("tetanus", 1), ("medkit", 1)])
    lua.execute("""
    open();local g=trio_health.GUI;T.run(300)
    local hp=g.bars.hp.cur[1];local n
    for i,s in ipairs(g.store[1].keys) do if s=="medkit" then n=i end end
    T.move(item_at(1,n));T.tick(16)
    assert(g.hover=="medkit" and g.tip.box.shown)
    assert(g.bars.hp.cur[1]>hp and g.bars.hp.cur[1]<g.bars.hp.tgt[1],"slides")
    T.run(400,16);assert(g.bars.hp.cur[1]==g.bars.hp.tgt[1] and not g.bars.hp.bad)
    T.move(900,100);T.run(400,16);assert(not g.tip.box.shown and math.abs(g.bars.hp.cur[1]-hp)<1e-9)
    -- a loss shows as the red part: tetanus costs food
    T.click(tab_at(3));T.run(300)
    T.move(100,100);T.tick()
    """)
    lua.execute("""
    local g=trio_health.GUI;T.click(tab_at(1));T.tick()
    for i,s in ipairs(g.store[1].keys) do if s=="tetanus" then T.move(item_at(1,i)) end end
    T.run(400,16);local b=g.bars.low_food
    assert(b.bad and b.red.shown and b.cur[2]>b.cur[1],"red loss")
    """)


@test
def nil_sources_degrade():
    lua, T = app([("medkit", 1), ("bread", 1), ("bandage", 1)],
                 "actor_status_thirst=nil;actor_status_sleep=nil;arszi_psy=nil;zzz_player_injuries=nil;utils_ui=nil")
    lua.execute("""
    open();local g=trio_health.GUI;T.run(300)
    T.move(item_at(1,1));T.run(100);assert(g.tip.box.shown)
    T.click(zone_at(2));T.run(100)
    for t=2,4 do T.click(tab_at(t));T.run(100) end
    """)


@test
def strips_and_scroll_limits():
    foods = ["bread", "can", "beans", "old", "chili", "corn", "mre", "nuts", "rais", "ru", "ukr", "salm", "saus", "tom", "tush", "sausage", "meat", "chim"]
    meds = ["medkit", "medkit_army", "medkit_scientic", "survival_kit", "stimpack", "stimpack_army", "stimpack_scientic", "morphine",
            "salicidic_acid", "analgetic", "rebirth", "yadylin", "tetanus"]
    lua, T = app([(s, 1) for s in foods + meds])
    lua.execute("""
    open();local g=trio_health.GUI
    local store=g.store[1];assert(#store.keys>9)
    local clears=store.scroll.cleared;T.run(2000);assert(store.scroll.cleared==clears,"no rebuild without change")
    store.scroll:SetScrollPos(1e6);local max=store.scroll:GetCurrentScrollPos()
    assert(max>0);T.run(600);assert(store.scroll:GetCurrentScrollPos()==max,"scroll survives refresh")
    local hit=g:Hit(14+384+30,330+31+149);assert(hit.sec==store.keys[(math.ceil(#store.keys/3)-1)*3+1],"hit follows scroll")
    T.click(tab_at(3));local row=g.pages[3].rows[1]
    assert(#row.keys>14 and row.over==trio_health_ui.strip_over(#row.keys) and row.over>0)
    assert(not row.left.shown and row.right.shown)
    local y=330+9+5+39
    local function left() T.click(14+82+146+10,y) end
    local function right() T.click(14+82+464+10,y) end
    local first=row.ids[1];right();assert(g.off.food==1 and row.left.shown and row.ids[1]~=first)
    T.move(14+82+464+10,y);g:OnKeyboard(DIK_keys.MOUSE_1,1);local a=g.off.food;T.run(2000);assert(g.off.food>a+1 or g.off.food==row.over,"hold repeats")
    g:OnKeyboard(DIK_keys.MOUSE_1,2);local b=g.off.food;T.run(600);assert(g.off.food==b)
    for _=1,40 do right() end assert(g.off.food==row.over and not row.right.shown)
    for _=1,40 do left() end assert(g.off.food==0 and not row.left.shown)
    -- fifth buff row is reached by scrolling
    T.click(tab_at(4));local page=g.pages[4];page.scroll:SetScrollPos(1e6);assert(page.scroll:GetCurrentScrollPos()>0 and page.scroll:GetCurrentScrollPos()<90)
    T.click(tab_at(1));assert(#g.draft==0)
    """)


@test
def queue_column_and_hud():
    lua, T = app([("bandage", 9)])
    lua.execute("""
    open();local g=trio_health.GUI
    for i=1,8 do T.double_click(item_at(2,1));T.tick() end
    assert(#g.draft==8 and g.queue_scroll:GetCurrentScrollPos()>0)
    g.queue_scroll:SetScrollPos(0);accept();T.run(320,16) -- past the fold
    local hud=next(T.hud);assert(hud.more.text=="+5" and hud.progress.shown)
    local k=hud.k;local closed=hud.row.y
    assert(closed/k.y(1)+36<800-193*800/1117-3,"clear of the HUD panel")
    open();T.tick();assert(math.abs((hud.row.y/k.y(1)+36+6)-245)<0.01,"above the window")
    """)


@test
def aspect_ratios_stay_on_screen():
    for w, h in ((1024, 768), (1680, 1050), (1920, 1080), (2560, 1080)):
        lua, T = app([("medkit", 2)], f"T.screen={{width={w},height={h}}}")
        lua.execute("""
        open();T.run(400);local g=trio_health.GUI;T.move(item_at(1,1));T.run(100)
        assert(g.hover=="medkit")
        assert(g.win.x+g.win.w<=1024 and g.win.y+g.win.h<=768)
        assert(g.tip.box.x+g.tip.box.w<=1024 and g.tip.box.y>=0 and g.tip.box.y+g.tip.box.h<=768)
        -- on screen one px must be equally wide and tall
        local sx,sy=g.win.w/600*T.screen.width/1024,g.win.h/505*T.screen.height/768
        assert(math.abs(sx/sy-1)<0.02,sx/sy)
        """)


# control tree as text: geometry, texture rect and visibility of everything that is shown
DUMP = """
function dump(w,out,path)
 out=out or {};path=path or "w"
 if not w.shown then return out end
 local r=w.rect and string.format("%.3f,%.3f,%.3f,%.3f",unpack(w.rect)) or ""
 if r=="" and w.tex=="ui_trio_health_window" then local s=trio_health_atlas.sprites.window
  r=string.format("%.3f,%.3f,%.3f,%.3f",s[1],s[2],s[1]+s[3],s[2]+s[4]) end
 out[#out+1]=string.format("%s %s %.3f,%.3f,%.3f,%.3f %s",path,tostring(w.tex),w.x,w.y,w.w,w.h,r)
 for i,c in ipairs(w.children) do dump(c,out,path.."."..i) end
 return out
end
function tree() return table.concat(dump(trio_health.GUI),"\\n") end
function fold() for w in pairs(T.hud) do if w.folding then return w end end end
function esc() trio_health.GUI:OnKeyboard(DIK_keys.DIK_ESCAPE,1) end
"""


# every visible control with its absolute rect and opacity, keyed by its place in the tree
FRAME = """
function frame(w,out,path,x,y,a)
 out,path,x,y=out or {},path or "w",x or 0,y or 0
 if not w.shown then return out end
 x,y=x+w.x,y+w.y
 local c=w.kind=="text" and w.textcolor or w.tex and w.color
 if (w.tex or w.kind=="text" and w.text~="") and c and c[1]>0 then out[path]={x=x,y=y,w=w.w,h=w.h,a=c[1],name=w.tex or w.text,text=w.kind=="text"} end
 for i,c in ipairs(w.children) do frame(c,out,path.."."..i,x,y) end
 return out
end
function same(a,b,d) return math.abs(a-b)<=(d or 0.01) end
"""


@test
def unfold_ends_at_the_plain_layout():
    lua, T = app([("medkit", 2), ("bandage", 2)], DUMP + FRAME)
    lua.execute("""
    trio_health_ui.OPEN_MS=0;open();local plain=tree();local look=frame(trio_health.GUI);esc();T.run(500)
    trio_health_ui.OPEN_MS=400;T.now=T.now+1000;assert(trio_health.open())
    local g=trio_health.GUI
    T.tick(100);T.tick(20);T.tick(20);assert(g.opening and g.bg.w<g.k.x(600) and tree()~=plain)
    local s=trio_health_atlas.sprites.window
    assert(math.abs((g.bg.rect[3]-g.bg.rect[1])/s[3]-g.bg.w/g.k.x(600))<1e-6,"cropped, not stretched")
    T.run(500,16);assert(not g.opening);assert(tree()==plain,"final geometry")
    for k,v in pairs(frame(g)) do assert(look[k] and look[k].a==v.a,"opacity "..v.name) end
    """)


@test
def first_frame_is_the_hud_panel():
    for w, h in ((1728, 1117), (1728, 1080), (1920, 1080), (1024, 768), (2560, 1080)):
        lua, T = app([("medkit", 2)], DUMP + FRAME + f"T.screen={{width={w},height={h}}}")
        lua.execute("""
        T.now=T.now+1000;assert(trio_health.open());local g=trio_health.GUI
        local sy=768/1117;local sx=sy*(1024/768)*T.screen.height/T.screen.width -- as modxml_trio_status does it
        local x0,y0,x1,y1=1e9,1e9,0,0
        for _,v in pairs(frame(g)) do
         assert(v.x>=9*sx-0.1 and v.y>=768-193*sy-0.1 and v.y+v.h<=768-14*sy+0.1 and (v.text or v.x+v.w<=215*sx+0.1),"outside the panel: "..v.name)
         x0,y0,x1,y1=math.min(x0,v.x),math.min(y0,v.y),math.max(x1,v.x+v.w),math.max(y1,v.y+v.h)
        end
        assert(same(x0,9*sx) and same(x1,215*sx) and same(y0,768-193*sy) and same(y1,768-14*sy))
        local slot={{11,30},{129,30},{11,68},{129,68},{11,106},{129,106}}
        for z,l in ipairs(g.labels) do
         assert(same(g.win.x+g.treat.x+l.red.x,(9+slot[z][1])*sx) and same(g.win.y+g.treat.y+l.red.y,768-(193-slot[z][2])*sy) and same(l.red.w,66*sx),"limb bar "..z)
        end
        """)


@test
def nothing_pops_or_jumps():
    """Between two frames no control may gain or lose more than a third of its opacity or cross the screen."""
    for step in (8, 16, 33):
        lua, T = app([("medkit", 4), ("bandage", 9), ("stimpack", 2), ("medkit_army", 2)], DUMP + FRAME)
        lua.execute("STEP=%d" % step + """
        local limit=STEP<=16 and 90 or 170
        local function run(get,n)
         local old=frame(get())
         for _=1,n do
          T.tick(STEP);local w=get();if not w then return end
          local new=frame(w)
          for k,v in pairs(new) do
           local o=old[k]
           -- bars grow from nothing in length, not in opacity
           assert(o or v.a<=limit or v.w<30,"popped in: "..v.name.." "..k.." "..v.a.." at "..w.p)
           if o then assert(math.abs(o.a-v.a)<=limit,"flash: "..v.name.." "..o.a.."->"..v.a.." at "..w.p)
            assert(math.abs(o.x-v.x)<90 and math.abs(o.y-v.y)<130,"jump: "..v.name) end
          end
          for k,o in pairs(old) do assert(new[k] or o.a<=limit or o.w<30,"vanished: "..o.name.." "..k.." "..o.a.." at "..w.p) end
          old=new
         end
        end
        T.now=T.now+1000;assert(trio_health.open())
        run(function() return trio_health.GUI end,60);assert(not trio_health.GUI.opening)
        esc();run(fold,60);assert(not fold())
        """)


@test
def long_frame_does_not_skip_the_unfold():
    lua, T = app([("medkit", 2)], DUMP)
    lua.execute("""
    T.now=T.now+1000;assert(trio_health.open());local g=trio_health.GUI
    T.tick(16);T.tick(900);assert(g.opening and g.p<=0.11)
    """)


@test
def input_waits_for_the_unfold_but_escape_does_not():
    lua, T = app([("medkit", 2)], DUMP)
    lua.execute("""
    T.now=T.now+1000;assert(trio_health.open());T.tick(16);T.tick(40)
    local g=trio_health.GUI
    T.cursor={x=0,y=0};g:OnKeyboard(DIK_keys.MOUSE_1,1);T.move(tab_at(3));g:OnKeyboard(DIK_keys.MOUSE_1,1);assert(#g.draft==0 and g.tab==1)
    local p=g.p;esc();assert(not trio_health.GUI and not _GUIs.TrioHealth and fold()==g,"close mid-open")
    T.tick(16);assert(g.p<p and g.p>0);T.run(300,16);assert(not fold())
    T.now=T.now+1000;assert(trio_health.open());T.tick(40);T.now=T.now+300;T.fire("on_key_press",DIK_keys.DIK_H)
    assert(not trio_health.GUI,"H mid-open")
    """)


@test
def reopening_turns_the_fold_around():
    lua, T = app([("medkit", 2)], DUMP)
    lua.execute("""
    open();esc();T.run(96,16);local p=fold().p;assert(p>0.3 and p<0.9)
    assert(trio_health.open());assert(not fold() and trio_health.GUI.opening and trio_health.GUI.p==p)
    T.run(450,16);assert(not trio_health.GUI.opening)
    """)


@test
def fold_reopen_and_single_accept():
    lua, T = app([("medkit", 3)], DUMP)
    lua.execute("""
    open();click_item(1,"medkit")
    local g=trio_health.GUI;accept();assert(fold() and #trio_health.jobs==1)
    assert(not trio_health.close(g,true));assert(#trio_health.jobs==1,"accepted once")
    T.tick(50);local f=fold();assert(f)
    T.now=T.now+1000;trio_health.clear_queue();assert(trio_health.open())
    assert(not T.hud[f] and not fold() and trio_health.GUI.opening,"reopen drops the picture")
    T.run(400,16);trio_health.GUI:Close();assert(not fold(),"forced close is not animated")
    """)


@test
def death_and_level_change_remove_the_fold():
    for event in ("actor_on_before_death", "actor_on_net_destroy", "on_before_level_changing", "dead"):
        lua, T = app([("medkit", 1)], DUMP)
        lua.execute("open();esc();assert(fold())")
        lua.execute("db.actor.dead=true;T.tick()" if event == "dead" else f"T.fire('{event}')")
        lua.execute("assert(not fold() and not next(T.hud))")


@test
def unfinished_content_stays_inside_the_panel():
    lua, T = app([("medkit", 2), ("bandage", 2)], DUMP + FRAME)
    lua.execute("""
    T.now=T.now+1000;assert(trio_health.open())
    local g=trio_health.GUI
    for i=1,30 do
     local x,y,w,h=1e9,1e9,0,0
     for i=2,10 do local c=g.children[i-1];x,y,w,h=math.min(x,c.x),math.min(y,c.y),math.max(w,c.x+c.w),math.max(h,c.y+c.h) end
     for _,v in pairs(frame(g)) do assert(v.x>=x-1 and v.y>=y-1 and (v.text or v.x+v.w<=w+1) and v.y+v.h<=h+1,"outside: "..v.name.." at "..g.p) end
     if not g.opening then break end
     T.tick(16)
    end
    assert(not g.opening)
    """)


def main():
    failed = 0
    for t in TESTS:
        try:
            t()
            print("ok  ", t.__name__)
        except Exception:
            failed += 1
            print("FAIL", t.__name__)
            traceback.print_exc(limit=1)
    print(f"{len(TESTS) - failed}/{len(TESTS)} passed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
