-- Run from installation root: luajit <mod>/tests/search_scroll.lua <mod> [comparison-utils-ui]
-- Execute the real GAMMA scrolling methods against the native page clamp.
local base=arg[1] or 'YaruncleAddons'
local function read(path)
    local f=assert(io.open(path));local s=f:read('*a');f:close();return s:gsub('\r','')
end
local winner='GAMMA/mods/G.A.M.M.A. Guns Have No Condition/gamedata/scripts/utils_ui.script'
local src=read(winner)
-- Optional comparison against another installation, supplied by the caller.
local comparison=arg[2] and read(arg[2])
local methods={}
for _,name in ipairs({'Scroll_SetPos','On_Scroll','Scroll_Reinit'}) do
    local body=assert(src:match('function UICellContainer:'..name..'%b().-\nend%f[%W]'),name)
    setfenv(assert(loadstring(body,'@GAMMA/'..name)),setmetatable({UICellContainer=methods},{__index=_G}))()
    if comparison then
        assert(body==comparison:match('function UICellContainer:'..name..'%b().-\nend%f[%W]'),'comparison differs: '..name)
    end
end
function clamp(n,a,b)return math.max(a,math.min(n,b))end
function vector2()return {set=function(self,x,y)self.x,self.y=x,y;return self end}end
local tick,elapsed=100,30
function get_time()tick=tick+elapsed;return tick end
local search=setmetatable({}, {__index=_G})
setfenv(assert(loadfile(base..'/gamedata/scripts/trio_search_lists.script')),search)()
local function container()
    local scroll={pos=0,max=1000,page=200}
    function scroll:GetHeight()return self.page end
    function scroll:GetWidth()return 100 end
    function scroll:GetMinScrollPos()return 0 end
    function scroll:GetMaxScrollPos()return self.max end
    function scroll:GetCurrentScrollPos()return self.pos end
    -- CUIScrollBar::SetScrollPosClamped (UIScrollBar.cpp):
    -- clamp(m_iScrollPos, m_iMinPos, m_iMaxPos - m_iPageSize + 1).
    function scroll:SetScrollPos(y)self.pos=clamp(math.floor(y),0,self.max-self.page+1)end
    function scroll:Clear()self.pos=0 end
    function scroll:AddWindow()end
    local pad={IsShown=function()return true end,SetWndPos=function(self,p)self.y=p.y end}
    local cc=setmetatable({scroll=scroll,pad=pad,prof={GetWidth=function()return 100 end},
        pd={power=5},hold={},owner={},grid_size=50,grid_line=1,scolling_power=1,
        row_end=24,scroll_pos=0,Scroll_Pad_Ctrl=function()end,Scroll_DragDrop_Ctrl=function()end,
        st={SetWndSize=function()end,SetAutoDelete=function()end},Scroll_GetHeight=function()return 1224 end},
        {__index=methods})
    return cc
end
-- The unpatched method stores 1000 while the native offset is 801. Without any
-- new wheel input subsequent frames move UP to 796: a feedback jump.
local old=container()
old:Scroll_SetPos(1000)
assert(old.scroll_pos==1000 and old.scroll.pos==801)
old:On_Scroll()
assert(old.scroll.pos==801 and old.scroll_pos==949)
for i=1,4 do old:On_Scroll()end
assert(old.scroll.pos==796,'baseline bottom feedback no longer reproduced')
old.scroll:SetScrollPos(846);old:On_Scroll()
assert(old.scroll.pos==801 and old.scroll_pos==847)
old:On_Scroll();assert(old.scroll.pos==796,'repeat wheel must reproduce the oscillation')
print('CAUSE native range=1000 page=200 accepted=801; stock cache=1000; repeated wheel + idle oscillates 801/796')
local cc=container()
assert(search.install_scroll(cc))
local hook=cc.Scroll_SetPos
assert(search.install_scroll(cc) and cc.Scroll_SetPos==hook,'hook must be idempotent')
cc:Scroll_SetPos(1000)
assert(cc.scroll_pos==801 and cc.pad.y==801/5)
for i=1,120 do
    -- Wheel down remains pressed/repeated at the lower boundary.
    cc.scroll:SetScrollPos(cc.scroll.pos+50)
    cc:On_Scroll()
    assert(cc.scroll_pos==801 and cc.scroll.pos==801,'bottom oscillation')
end
-- Upward input must immediately leave the boundary, then remain still.
cc.scroll:SetScrollPos(790);cc:On_Scroll()
assert(cc.scroll_pos==750 and cc.scroll.pos==750)
for i=1,10 do cc:On_Scroll();assert(cc.scroll.pos==750)end
cc:Scroll_SetPos(-500);assert(cc.scroll_pos==0 and cc.pad.y==0)
-- Native Reinit(force) and view geometry changes must use accepted readback.
cc:Scroll_SetPos(1000,true);cc.scroll.page=300;cc:Scroll_Reinit(true)
assert(cc.scroll_pos==701 and cc.scroll.pos==701)
cc:On_Scroll();assert(cc.scroll_pos==701)
cc.ignore_scroll=true;cc:Scroll_Reinit();assert(cc.scroll_pos==701)
cc.ignore_scroll=false;cc:Scroll_Reinit(false);assert(cc.scroll_pos==701)
cc.disable_scroll=true;cc:Scroll_Reinit();assert(cc.scroll_pos==0)
cc.disable_scroll=false;cc.row_end=1;cc:Scroll_SetPos(500);assert(cc.scroll_pos==0)
-- A paused pad/drag position can exceed the range; it is normalized too.
cc.row_end=24;cc.scroll_pause=true;cc.scroll_pos=5000;cc:On_Scroll()
assert(cc.scroll_pos==701 and cc.pad.y==701/5)
local other=container();assert(other.Scroll_SetPos==methods.Scroll_SetPos,'global class changed')
assert(not search.install_scroll(nil) and not search.install_scroll({}))

-- The bag's XML scroll starts without a height (native page size zero).
-- The viewport is resized later. A wheel tick can therefore reach max + 1
-- between two of GAMMA's throttled updates, outside the single grid window.
local function edge(patched)
    local bag=container()
    local sc=bag.scroll
    sc.max,sc.page=98,0
    function sc:GetHeight()return 547 end
    bag.grid_size,bag.grid_line,bag.row_end=41,2,14
    if patched then search.install_scroll(bag) end
    bag:Scroll_SetPos(98)
    bag.scroll_tg=tick
    elapsed=0
    sc:SetScrollPos(sc.pos+4)
    assert(sc.pos==99 and bag.scroll_pos==98)
    bag:On_Scroll()
    -- CUIScrollView only draws the grid if its bottom intersects the view.
    local drawn=sc.max-sc.pos>=0
    elapsed=30
    bag:On_Scroll()
    assert(sc.pos==98 and bag.scroll_pos==98,'following frame must be at the limit')
    sc:SetScrollPos(sc.pos-4);bag:On_Scroll()
    assert(sc.pos==55,'wheel up must still move one row')
    return drawn
end
assert(not edge(false),'stock skipped tick should cull the entire bag for one frame')
assert(edge(true),'continued wheel input must never hide the grid on a skipped tick')
print('PASS native zero-page boundary, skipped tick, one-frame culling and return up')
print('PASS scroll: real GAMMA methods, bottom hold 120 frames, upward/idle, force/reinit, geometry, short grid, pause/drag, instance isolation')
