local Dividends = require("lx_dividends")
local Economy = require("lx_economy")
local Font = require("lx_font")
local Market = require("lx_market")
local Badges = require("lx_badges")
local Clock = require("lx_clock")

local DeskUI = require("lx_desk_ui")
local View = {tabs = {3,1,2,5,4}}
View.__index = View
-- Keep the logical grid stable for input and the software fallback.
local hd = vise.input and vise.input.lx_draw
View.width, View.height = if hd then 1024 else 512, if hd then 2048 else 1024

local function rgb(r, g, b)
    return 0xFF000000 + b * 65536 + g * 256 + r
end

local C = {
    guide = rgb(43,49,49), rewardZone = rgb(19,47,36), riskZone = rgb(57,31,34), orange = rgb(255,152,65),
    mint = rgb(45,226,207), rose = rgb(255,150,201),
    focus = rgb(25, 64, 46),
    bg = rgb(12,14,15), panel = rgb(25,29,30), grid = rgb(61,68,69),
    white = rgb(241,247,252), dim = rgb(178,187,185), blue = rgb(96,213,251),
    ink = rgb(8,24,19), green = rgb(100,238,148), red = rgb(255,99,94),
    amber = rgb(246,201,105), violet = rgb(188,153,252),
}

local sectors = Market.sectors

function View.new()
    local self = setmetatable({pixels = buffer.create(View.width * View.height * 4), brushRows = {}, font = Font.new()}, View)
    for _, color in C do
        local row = buffer.create(512 * 4)
        buffer.writeu32(row, 0, color)
        local size = 4
        while size < 2048 do
            buffer.copy(row, size, row, 0, size)
            size *= 2
        end
        self.brushRows[color] = row
    end
    return self
end

-- Keep glyphs and strokes at native size.
local function screenY(v,y)
    if not v.island then return y end
    if v.inHeader then return y+40 end
    return 102+math.round((y-62)*922/962)
end
local function span(v,y,h)
    if not v.island then return y,h end
    local top=screenY(v,y)
    return top,math.max(1,screenY(v,y+h)-top)
end
function View:rect(x,y,w,h,color)
    y,h=span(self,y,h)
    self:fill(x,y,w,h,color)
end
function View:fill(x, y, w, h, color)
    if hd then return hd(self.pixels,0,color,x,y,w,h) end
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    local right, bottom = math.min(512, x + w), math.min(1024, y + h)
    x, y = math.max(0, x), math.max(0, y)
    if right <= x or bottom <= y then return end
    local bytes = (right - x) * 4
    local start = (y * 512 + x) * 4
    if x == 0 and right == 512 then
        buffer.copy(self.pixels, start, self.brushRows[color], 0, bytes)
        local done = 1
        while done < bottom - y do
            local n = math.min(done, bottom - y - done)
            buffer.copy(self.pixels, start + done * bytes, self.pixels, start, n * bytes)
            done += n
        end
        return
    end
    for row = y, bottom - 1 do
        buffer.copy(self.pixels, (row * 512 + x) * 4, self.brushRows[color], 0, bytes)
    end
end

function View:badge(asset, x, y)
    local original=y
    y=screenY(self,y)
    if hd and Badges.drawHD(self.pixels,asset.ticker,x,y) then return end
    local key=not Badges.hasArtwork(asset.ticker) and self.handset and self.handset:badgeKey(asset.ticker)
    if key then
        table.insert(self.badges,{key,x,y})
        return
    end
    local icon = Badges.image(asset.ticker)
    if icon then
        if hd then return hd(self.pixels,4,C.bg,x,y,icon) end
        for dy = 0, 47 do
            buffer.copy(self.pixels, ((y + dy) * 512 + x) * 4, icon, dy * 192, 192)
        end
        return
    end
    self:rect(x, original, 48, 48, C.grid)
end

function View:text(x, y, value, scale, color, width, wrap)
    self.font:draw(self.pixels, self.brushRows[color], x, screenY(self,y), value, scale, width or 490 - x, wrap)
end

function View:line(x1, y1, x2, y2, color)
    y1,y2=screenY(self,y1),screenY(self,y2)
    if hd then return hd(self.pixels,2,color,x1,y1,x2,y2) end
    local dx = x2 - x1
    if dx < 1 then return end
    for i = 0, dx do
        local y = math.floor(y1 + (y2 - y1) * i / dx)
        local nextY = math.floor(y1 + (y2 - y1) * math.min(i + 1, dx) / dx)
        self:fill(x1 + i, math.min(y, nextY), 1, math.abs(nextY - y) + 2, color)
    end
end

-- The HD renderer already blends line edges. Give software fallback
-- sparklines a two-pixel stroke with fractional coverage on the major axis.
function View:trace(x1,y1,x2,y2,color)
    y1,y2=screenY(self,y1),screenY(self,y2)
    if hd then
        hd(self.pixels,2,color,x1,y1,x2,y2)
        hd(self.pixels,2,color,x1,y1+1,x2,y2+1)
        return
    end
    local dx,dy=x2-x1,y2-y1
    local steep=math.abs(dy)>math.abs(dx)
    local n=math.max(math.abs(dx),math.abs(dy))
    if n==0 then return end
    local function mix(offset,alpha)
        if alpha<1 or offset<0 or offset+4>buffer.len(self.pixels) then return end
        local old=buffer.readu32(self.pixels,offset)
        local rb=(bit32.band(old,0xff00ff)*(256-alpha)+bit32.band(color,0xff00ff)*alpha)
        local g=bit32.band(old,0xff00)*(256-alpha)+bit32.band(color,0xff00)*alpha
        buffer.writeu32(self.pixels,offset,0xff000000+bit32.band(math.floor(rb/256),0xff00ff)+bit32.band(math.floor(g/256),0xff00))
    end
    local stride=if steep then 4 else 2048
    for i=0,n do
        local x,y=x1+i*dx/n,y1+i*dy/n
        local edge=if steep then x else y
        local f=math.round(256*(edge-math.floor(edge)))
        local offset=(math.floor(y)*512+math.floor(x))*4
        mix(offset,256-f)
        mix(offset+stride,256)
        mix(offset+2*stride,f)
    end
end

function View:round(x, y, w, h, r, color)
    y,h=span(self,y,h)
    if self.island then r=math.min(r,math.floor(h/2)) end
    if hd then return hd(self.pixels,1,color,x,y,w,h,r) end
    if h>2*r then self:fill(x, y + r, w, h - 2*r, color) end
    for i = 0, r-1 do
        local cut = math.round(r - math.sqrt(r*r - (r-i-0.5)^2))
        self:fill(x+cut, y+i, w-2*cut, 1, color)
        self:fill(x+cut, y+h-i-1, w-2*cut, 1, color)
    end
end

function View:center(x, y, w, label, scale, color)
    local width = 0
    for _, entry in self.font:layout(label, scale, w, false).entries do width += entry[2] end
    self:text(x + math.max(0, math.floor((w-width)/2)), y, label, scale, color, w)
end

function View:logo(x, y, color)
    for i, h in {14, 26, 19} do self:round(x + (i-1)*10, y+26-h, 7, h, 2, color) end
end

-- One upload per launch. The market can reuse the CPU buffer while this
-- image stays resident on the handset.
function View:opening(app)
    self.island=nil
    self.handset,self.badges=app.handset,{}
    if self.language~=app.locale.tag then
        self.font:select(app.locale.tag)
        self.language=app.locale.tag
    end
    if hd and hd(self.pixels,5,0,0,0) then
        if app.locale.tag == "zh-CN" then
            self:fill(40,418,432,47,rgb(13,28,51))
            self:fill(40,465,432,50,rgb(13,29,51))
            self:fill(40,515,432,27,rgb(13,30,51))
            self:fill(40,542,432,17,rgb(14,32,53))
            self:center(16,438,480,"雷奥尼达交易所",5,C.white)
            self:center(24,510,464,"交易台",3,C.mint)
        end
        return
    end
    self:rect(0,0,512,1024,C.bg)
    self:rect(0,0,512,3,C.mint)
    for i,h in {51,96,70} do
        self:round(203+(i-1)*38,461-h,28,h,7,if i==2 then C.mint else C.white)
    end
    self:center(16,503,480,app.locale:brand(),5,C.white)
    local points={830,820,842,801,786,815,803,756,772,750,699,719,683,664,700,680,628}
    for i=1,#points-1 do
        local x=(i-1)*32
        for j=0,3 do
            self:line(x,points[i]+j,x+31,points[i+1]+j,C.focus)
        end
    end
    self:center(24,928,464,if app.locale.tag == "zh-CN" then "交易台" else "Trading Desk",3,C.mint)
end

function View:header(app)
    self.island=nil
    -- A staged image owns its placements even while the next view is painted.
    self.handset,self.badges=app.handset,{}
    local l = app.locale
    if self.language ~= l.tag then
        self.font:select(l.tag)
        self.language = l.tag
    end
    self:rect(0, 0, 512, 1024, C.bg)
    self:rect(0, 0, 512, 3, C.focus)
    self.island,self.inHeader=app.dynamicIsland,true
    if app.message and app.message.rejected then
        self:round(18,9,476,46,10,C.panel)
        self:rect(18,16,4,32,C.red)
        self:center(26,22,460,l:headline(app.message),2,C.red)
        self:rect(18,62,476,1,C.grid)
        self.inHeader=nil
        return
    end
    self:logo(20, 20, C.green)
    self:text(60, 20, l:brand(), 3, C.white, 210)
    if app.phoneDelta and (not app.message or app.message.key=="order_filled") then
        self:center(272,22,224,l:number(app.phoneDelta,0,"money",true),3,if app.phoneDelta<0 then C.red else C.white)
    elseif app.message then
        self:center(282, 23, 210, l:headline(app.message), 2, C.amber)
    elseif (app.account and app.account:locked()) or app.bankFault or app.accountSaveFault then
        self:center(276,23,216,l:t("bank_locked"),2,C.amber)
    elseif (app.tab==2 or app.tab==5) and (app.market.dividends.transfer or app.market.desk.booking or app.linkPending) then
        self:center(276,23,216,l:t("bank_pending"),2,C.amber)
    else
        local lbl1 = if l.tag == "zh-CN" then "银行账户" else "Bank"
        local lbl2 = if l.tag == "zh-CN" then "元交账户" else "BuckMe"
        local val1 = if app.laBalance then l:money(app.laBalance * 100) else "--"
        local val2 = if app.bmBalance then l:money(app.bmBalance * 100) else "--"
        local wVal1 = self.font:measure(val1, 1)
        local wVal2 = self.font:measure(val2, 1)
        local colValW = math.max(wVal1, wVal2)
        local colLblW = math.max(self.font:measure(lbl1, 1), self.font:measure(lbl2, 1))
        local gap = 6
        local lblX = math.max(268, 494 - colValW - gap - colLblW)
        local maxValW = math.max(1, 494 - (lblX + colLblW + gap))
        local drawW1 = math.min(wVal1, maxValW)
        local drawW2 = math.min(wVal2, maxValW)
        self:text(lblX, 15, lbl1, 1, C.dim, colLblW)
        self:text(494 - drawW1, 15, val1, 1, if app.laBalance then C.green else C.dim, drawW1)
        self:text(lblX, 35, lbl2, 1, C.dim, colLblW)
        self:text(494 - drawW2, 35, val2, 1, if app.bmBalance then C.green else C.dim, drawW2)
    end
    self:rect(18, 62, 476, 1, C.grid)
    self.inHeader=nil
end

function View:periods(app, y)
    for i, period in Market.frames do
        local x = 18 + (i - 1) * 66
        self:round(x, y, 60, 32, 15, if app.frame == i then C.green else C.panel)
        self:center(x, y + 6, 60, app.locale:t(period.label), 2, if app.frame == i then C.ink else C.white)
    end
end

local function change(asset, data, first)
    return 100 * (data[#data].c / data[first].o - 1)
end

local function stamp(l, minute, date)
    if not minute then return "--:--" end
    if not date then return string.format("%02d:%02d", math.floor(minute/60)%24, minute%60) end
    local d, m = Clock.dayAndMonth(minute)
    if l.tag == "en" or l.tag == "ja" or l.tag == "ko" or l.tag:sub(1,2) == "zh" then d,m = m,d end
    return string.format("%02d/%02d", d,m)
end

function View:quote(app, data)
    local l = app.locale
    local asset = app.market.assets[app.asset]
    self:badge(asset, 18, 78)
    self:text(78, 71, asset.ticker, 4, C.white, 140)
    self:text(78, 109, l:name(asset) .. " / " .. l:t(sectors[asset.sector]), 2, C.dim, 414)
    self:center(211, 74, 172, l:money(data[#data].c), 4, C.white)
    local move = change(asset, data, #data - Market.frames[app.frame].count + 1)
    self:center(389, 80, 105, l:percent(move, 2, true), 3, if move < 0 then C.red else C.green)
    self:rect(18, 141, 476, 1, C.grid)
    if app.report then return end
    self:periods(app, 153)
    for i, color in {C.amber, C.violet} do
        local x = 248 + (i-1)*127
        self:round(x, 164, 10, 10, 5, color)
        self:text(x+16, 159, if i == 1 then l:t("sma",8) else l:t("ema",13), 2, color, 86)
    end

end

local function dateTime(l,t)
    return if t then stamp(l,t,true).."  "..stamp(l,t,false) else "--"
end

DeskUI.setup(C,dateTime)

local function divKey(r)
    if r.target==0 then return "div_none" end
    if r.dps==0 then return "div_stop" end
    if r.old==0 then return "div_resume" end
    if r.dps>r.old then return "div_up" end
    if r.dps<r.old then return "div_down" end
    return "div_hold"
end

function View:loading(app)
    self:center(20,405,472,app.locale:brand().."  ·  v1.4.2",3,C.white)
    self:center(20,485,472,app.locale:t("save_unavailable"),2,C.amber)
    local reason=app.readError or app.writeError or ""
    if reason=="unread page 1 unavailable" then
        self:center(20,535,472,if app.locale.tag == "zh-CN" then "VISE 离线  /  F10  /  自动关闭" else "VISE offline  /  F10  /  Auto-close",2,C.white)
    elseif reason:match("^unread page %d+ not_read$") then
        self:center(20,535,472,app.locale:t("reload_story"),2,C.white)
    end
    local page,status=reason:match("^unread page (%d+) ([%w_]+)")
    if page then self:center(20,580,472,"VISE  ·  "..status.."  ·  p"..page,2,C.amber) end
    self:center(20,630,472,"vise.log  ·  [LX]",2,C.white)
end

function View:catchUp(app)
    local m,l=app.market,app.locale
    local progress=(m.gameMinute-m.sleepStart)/(m.wakeMinute-m.sleepStart)
    self:center(18,365,476,l:t("market"),4,C.white)
    self:center(18,440,476,dateTime(l,m.gameMinute).." → "..dateTime(l,m.wakeMinute),2,C.dim)
    self:round(50,508,412,10,5,C.panel)
    self:round(50,508,math.max(10,math.floor(412*progress)),10,5,C.mint)
    self:center(18,566,476,l:percent(progress*100,0),3,C.mint)
end

function View:income(app)
    local l,m,s=app.locale,app.market,app.income
    local b=m.dividends
    self:text(20,76,l:t(if s.account then "div_record" else "dividends"),4,C.mint,263)
    self:center(285,84,205,"← "..l:t(if s.account then "dividends" else "div_record").." →",2,C.white)
    self:center(20,765,472,l:t("dividends").."  →  "..(if b.drip then l:t("div_equity") else app:bankLabel()),2,if b.drip then C.mint else C.white)
    if s.account then
        local due=0
        for _,r in b.rows do due+=r.due end
        for i,row in {{"div_total",b.total},{"div_due",Dividends.net(b,due)},{"div_wait",b.pending+(if b.transfer then b.transfer.income else 0)}} do
            local x=18+(i-1)*160
            self:round(x,131,156,86,10,C.panel)
            self:center(x+4,141,148,l:t(row[1]),2,C.dim)
            self:center(x+4,174,148,l:money(row[2]),3,if i==3 then C.rose else C.mint)
        end
        local pnl=m.realized+b.total+Dividends.net(b,due)
        for _,p in m.positions do pnl+=m:pnl(p) end
        self:text(22,226,l:t("div_return"),2,C.dim,230)
        self:center(261,223,227,l:money(pnl,true),3,if pnl<0 then C.red else C.green)
        
        local bankDue=math.floor(m.cash/100)*100+(if b.transfer then b.transfer.amount*100 else 0)
        if bankDue>0 then
            self:text(22,259,l:t("bank_pending"),2,C.dim,213)
            self:center(241,258,245,l:money(bankDue),2,C.rose)
        end
        self:text(22,296,l:t("div_tax").."  "..l:money(b.tax),2,C.rose,244)
        self:center(267,296,223,l:t("div_auto").."  "..l:money(b.reinvested),2,C.mint)
        local n=#b.receipts
        if n==0 then self:center(30,490,445,"—",3,C.dim) end
        local first=math.clamp(s.row-3,1,math.max(1,n-5))
        for j=first,math.min(n,first+5) do
            local h=b.receipts[j]
            local a=m.assets[h.index]
            local y=341+69*(j-first)
            self:round(18,y,476,63,10,if j==s.row then C.focus else C.panel)
            self:badge(a,26,y+7)
            self:text(86,y+18,a.ticker,3,C.white,80)
            if h.invested then self:text(86,y+42,l:t("div_equity"),1,C.mint,83) end
            self:center(170,y+20,146,dateTime(l,h.at),2,C.dim)
            self:center(323,y+7,161,l:money(h.cents,true),3,C.mint)
            self:center(318,y+39,168,l:t("div_tax").." "..l:money(h.tax or 0),1,C.dim)
        end
        return
    end
    local list=Dividends.calendar(m)
    local current=table.find(list,s.index) or 1
    self:text(20,120,l:t("div_cycle"),2,C.rose,256)
    self:center(278,120,214,dateTime(l,m.gameMinute),2,C.white)
    local selected=m.assets[list[current]]
    local cut=b.cursor and Dividends.nextCut(selected.dividend,b.cursor)
    self:round(18,154,476,68,10,C.panel)
    self:text(30,176,selected.ticker,3,C.mint,93)
    self:center(124,178,165,l:t("div_pay"),2,C.dim)
    self:center(291,178,193,dateTime(l,if cut then cut+Dividends.delay else nil),2,C.white)
    self:text(22,234,l:t("symbol"),2,C.dim,138)
    self:center(161,234,169,l:t("div_cut"),2,C.dim)
    self:center(335,234,154,l:t("div_share"),2,C.dim)
    local first=math.clamp(current-3,1,math.max(1,#list-6))
    for j=first,math.min(#list,first+6) do
        local a=m.assets[list[j]]
        local r=a.dividend
        local at=b.cursor and Dividends.nextCut(r,b.cursor)
        local y=262+(j-first)*70
        self:round(18,y,476,64,10,if j==current then C.focus else C.panel)
        if j==current then self:round(18,y+8,5,48,2,C.mint) end
        self:badge(a,29,y+8)
        self:text(86,y+5,a.ticker,3,C.white,83)
        self:text(86,y+36,l:percent(100*r.dps/a.mark,2),2,C.mint,79)
        self:center(169,y+6,160,dateTime(l,at),2,C.white)
        self:center(169,y+36,160,l:t(if at and r.declared==at then "div_fixed" else "div_est"),2,C.dim)
        self:center(336,y+5,149,l:money(r.dps),3,C.white)
        self:center(331,y+36,158,l:t(divKey(r)),1,if r.dps<r.old or r.dps==0 then C.rose else C.mint)
    end
    self:rect(490,262+math.floor((first-1)*554/#list),3,math.floor(554*8/#list),C.mint)
end

function View:dividendReport(app,a)
    local l,m=app.locale,app.market
    local r=a.dividend
    self:text(20,155,l:t("dividends"),3,C.mint,260)
    self:center(284,160,201,l:t("div_cycle"),2,C.dim)
    if not r or r.target==0 then
        self:center(23,391,466,l:t("div_none"),4,C.white)
        return
    end
    local t=m.dividends.cursor
    local at=t and Dividends.nextCut(r,t)
    local units=Dividends.units(m,a.ticker)
    for i,k in {"div_share","div_rate"} do
        local x=18+(i-1)*243
        self:round(x,195,233,89,10,C.panel)
        self:text(x+12,203,l:t(k),2,C.dim,207)
        self:text(x+12,230,if i==1 then l:money(r.dps) else l:percent(100*r.dps/a.mark,2),4,C.mint,207)
    end
    self:text(22,296,l:t(divKey(r)),3,if r.dps<r.old or r.dps==0 then C.rose else C.white,296)
    self:center(323,299,167,l:t(if at and r.declared==at then "div_fixed" else "div_est"),2,C.blue)
    self:round(18,337,476,79,10,C.panel)
    local reason=if r.extra then "div_special" elseif r.reason==1 then "div_soft" elseif r.reason==2 then "div_strong" else "div_steady"
    self:text(30,346,l:t(reason),2,C.dim,195)
    self:text(30,375,l:money(r.old).." → "..l:money(r.dps),2,C.white,208)
    local peak=1
    for _,v in r.history do peak=math.max(peak,v) end
    for j=1,6 do
        local v=r.history[j]
        local height=if v then math.max(3,math.round(56*v/peak)) else 3
        self:rect(480-j*39,405-height,29,height,if v then C.mint else C.grid)
    end
    local due=r.due>0
    local rows={{"div_cut",dateTime(l,if due then r.cut else at)},{"div_pay",dateTime(l,if due then r.cut+Dividends.delay elseif at then at+Dividends.delay else nil)},
        {"div_equity",l:number(units,4,"shares")},
        {if due then "div_due" else "div_est",l:money(Dividends.net(m.dividends,if due then r.due else units*r.dps))},
        {"div_total",l:money(r.earned)},
        {"div_tax","10%"}}
    if r.retired>0 then table.insert(rows,{"div_retired",l:percent(100*(1-0.99^r.retired),2)}) end
    for j,row in rows do
        local y=428+(j-1)*49
        self:text(25,y+5,l:t(row[1]),2,C.dim,232)
        self:center(255,y+1,232,row[2],3,if j>=4 then C.mint else C.white)
        self:rect(22,y+40,468,1,C.grid)
    end

end

function View:report(app)
    local l,m=app.locale,app.market
    local a=m.assets[app.asset]
    if app.incomeReport then return self:dividendReport(app,a) end
    if a.basket then
        local frame=app.frame or 1
        self:text(20,157,l:t("basket"),3,C.white,246)
        self:center(270,160,98,l:t("weight"),2,C.dim)
        self:center(375,160,110,l:t(Market.frames[frame].label),2,C.blue)
        local members={}
        local indicative=false
        for i,row in a.basket do
            local b=m.symbols[row[1]]
            members[b.ticker]=true
            local bars=m:candles(b,frame,0,true)
            indicative=indicative or bars[1].indicative
            local delta=change(b,bars,1)
            local y=198+(i-1)*69
            self:round(18,y,476,63,10,C.panel)
            self:badge(b,28,y+7)
            self:text(88,y+4,b.ticker,3,C.white,165)
            self:text(88,y+35,l:name(b),2,C.dim,172)
            self:center(265,y+12,102,l:percent(row[2],0),2,C.blue)
            self:round(275,y+42,80,5,2,C.grid)
            self:round(275,y+42,math.round(80*row[2]/25),5,2,C.blue)
            self:center(366,y+20,123,l:percent(delta,2,true),2,if delta<0 then C.red else C.green)
        end
        self:text(20,625,l:t("news"),3,C.white,180)
        if indicative then self:center(206,630,284,l:t("indicative"),2,C.amber) end
        local y=671
        for _,h in m.headlines do
            if h.ticker~=a.ticker and not members[h.ticker] and not members[h.origin] then continue end
            self:text(22,y,h.ticker or h.origin,2,C.blue,58)
            self:text(85,y,l:headline(h),2,C.white,407,true)
            y+=47
            if y>780 then break end
        end
        if y==671 then self:center(18,715,476,l:t("unavailable"),2,C.dim) end
        return
    end
    local info=Economy.snapshot(m,a)
    local function meter(x,y,label,value,neutral)
        self:round(x,y,232,103,14,C.panel)
        self:text(x+14,y+10,l:t(label),2,C.dim,204)
        local color=if neutral then C.blue elseif value<0.5 then C.red elseif value<0.85 then C.amber else C.green
        self:text(x+14,y+35,l:percent(value*100,1),4,color,204)
        self:round(x+14,y+84,204,6,3,C.grid)
        local width=math.clamp(math.round(value*204),0,204)
        if width>=2 then self:round(x+14,y+84,width,6,math.min(3,math.floor(width/2)),color) end
    end
    self:text(20,157,l:t("report"),3,C.white,316)
    self:center(341,160,150,l:t("simulated"),2,C.blue)
    if a.sector~="Crypto" then
        meter(18,196,"capacity",info.capacity,false)
        meter(262,196,"inventory",info.stock,false)
        meter(18,310,"demand",info.demand,true)
        meter(262,310,"confidence",(1+m.economy.confidence)/2,true)
    else
        self:round(18,196,476,217,14,C.panel)
        self:center(24,260,464,l:t("sector_crypto"),4,C.violet)
        self:center(24,324,464,l:t("market").." / "..l:t("confidence").."  "..l:percent((1+m.economy.confidence)*50,1),2,C.white)
    end
    local pressure=a.pressure or 0
    self:text(22,431,l:t("pressure"),2,C.dim,265)
    self:center(299,425,190,l:percent(pressure*100,2,true),3,if pressure<0 then C.red elseif pressure>0 then C.green else C.dim)
    self:round(18,468,476,152,14,C.panel)
    for i,row in {{"supplier",info.supplier},{"rival_label",a.rivalText},{"customers",table.concat(info.customers,"  ")}} do
        local y=482+(i-1)*46
        self:text(34,y,l:t(row[1]),2,C.dim,196)
        self:center(234,y-2,242,if row[2] and row[2]~="" then row[2] else "--",3,C.blue)
    end
    self:text(22,640,l:t("news"),3,C.white,164)
    self:center(187,643,300,if info.region then l:region(info.region) else "",2,C.amber)
    local y=683
    local cause,effects,positive=Economy.development(m,a,l)
    if cause then
        self:round(18,675,476,53,9,C.panel)
        self:text(28,679,cause,2,if positive then C.green else C.red,456)
        self:text(28,703,effects,2,C.white,456)
        y=735
    end
    local initial=y
    local lootShown=false
    for _,h in m.headlines do
        if h.ticker~=a.ticker and h.origin~=a.ticker and h.key~=info.lootKey then continue end
        if h.key==info.lootKey then
            if lootShown then continue end
            lootShown=true
        end
        local color=if h.positive then C.green elseif h.key=="impact_drop" or h.positive==false then C.red else C.white
        self:text(22,y,if h.minute then stamp(l,h.minute,false) else "--",2,C.dim,65)
        self:text(100,y,l:headline(h),2,color,390,true)
        y+=46
        if y>785 then break end
    end
    if y==initial and not cause then self:center(18,715,476,l:t("unavailable"),2,C.dim) end
end

function View:chart(app, data)
    local l = app.locale
    local last = #data
    local first = last - Market.frames[app.frame].count + 1
    local low, high, volume = math.huge, 0, 1
    local sma, ema, sum, e = {}, {}, 0, data[1].c
    for i, bar in data do
        sum += bar.c - (if i > 8 then data[i - 8].c else 0)
        sma[i] = sum / math.min(i, 8)
        e += (bar.c - e) * 2 / 14
        ema[i] = e
        if i >= first then
            low = math.min(low, bar.l, sma[i], ema[i])
            high = math.max(high, bar.h, sma[i], ema[i])
            volume = math.max(volume, bar.v)
        end
    end
    local spread = math.max(1, high - low)
    local function graphY(p)
        return math.floor(534 - (p - low) * 272 / spread)
    end
    -- Reserve the widest localized price plus a five-pixel gutter.
    local left, edge = 18, 500
    local labels, widths, widest = {}, {}, 0
    for k=0,4 do
        local label = l:number((high-spread*k/4)/100,2)
        local pixels = 0
        for _,entry in self.font:layout(label,1,128,false).entries do pixels += entry[2] end
        labels[k], widths[k] = label, pixels
        widest = math.max(widest,pixels)
    end
    local width = edge-left-widest-6
    local stride = width/(last-first+1)
    local candleWidth = 2*math.floor(stride*0.30)+1
    local function center(i)
        return left + math.floor((i-first+0.5)*stride)
    end
    for k=0,4 do
        local x = left + math.round(width*k/4)
        local y = 262 + 68*k
        self:rect(x,252,1,290,C.grid)
        self:rect(left,y,width,1,C.grid)
        self:text(edge-widths[k],y-7,labels[k],1,C.dim,widths[k])
    end
    self:rect(left,545,476,1,C.grid)
    self:text(left,549,l:t("volume"),1,C.dim,205)
    if data[first].indicative then
        self:center(244,549,228,l:t("indicative"),1,C.amber)
    end
    local market=app.market
    local events=market:chartEvents(market.assets[app.asset].ticker,app.frame,
        data[first].start,data[last].start,app.origin and app.origin.tab==4 and app.reading)
    for i = first, last, 1 do
        local bar = data[i]
        local x = center(i)
        local color = if bar.c < bar.o then C.red else C.green
        local top, bot = graphY(math.max(bar.o, bar.c)), graphY(math.min(bar.o, bar.c))
        self:rect(x, graphY(bar.h), 1, math.max(1, graphY(bar.l) - graphY(bar.h)), color)
        self:rect(x - math.floor(candleWidth / 2), top, candleWidth, math.max(2, bot - top + 1), color)
        -- Reserved strip between navigation and plot, clear of wicks and averages.
        local event=events[bar.start]
        if event then
            local sign=if event.mixed then 0 else event.sign
            local tint=if sign>0 then C.green elseif sign<0 then C.red elseif event.mixed then C.amber else C.blue
            if event.ex then tint=C.mint elseif event.income then tint=C.rose end
            if event.selected then self:round(x-7,237,14,15,5,C.white) end
            self:round(x-6,238,12,13,4,C.panel)
            if event.ex then self:text(x-7,235,"EX",1,tint,15)
            elseif sign==0 then
                self:round(x-3,241,6,6,3,tint)
            else
                for j=0,3 do
                    self:rect(x-j,if sign>0 then 240+j else 247-j,1+2*j,1,tint)
                end
                self:rect(x-1,if sign>0 then 244 else 240,3,4,tint)
            end
            if event.count>1 then self:rect(x-3,249,7,1,tint) end
        end
        if bar.v > 0 then
            local v = math.max(2, math.floor(bar.v * 72 / volume))
            self:rect(x - math.floor(candleWidth / 2), 640 - v, candleWidth, v, color)
        end
        if i > first then
            local previous = center(i-1)
            self:line(previous, graphY(sma[i - 1]), x, graphY(sma[i]), C.amber)
            self:line(previous, graphY(ema[i - 1]), x, graphY(ema[i]), C.violet)
        end
    end
    local start, finish = data[first], data[last]
    local function axis(point)
        return stamp(l, app.market.gameMinute and point.start, app.frame == 3)
    end
    self:round(18,199,57,36,9,C.panel)
    self:round(291,199,57,36,9,C.panel)
    self:center(18,204,57,"←",3,C.white)
    self:center(291,204,57,"→",3,C.white)
    local range = axis(start) .. "   -   " .. axis(finish)
    self:center(77,204,212,range,3,C.white)
    self:round(366,199,128,36,10,C.panel)
    self:round(378,212,10,10,5,if app.chartEnd then C.amber else C.green)
    self:center(393,207,94,if app.chartEnd then stamp(l,finish.start,true) else l:t("live"),2,C.white)
    for _, i in {first,math.floor((first+last)/2),last} do
        self:center(math.clamp(center(i)-36,left,left+width-72),650,72,axis(data[i]),2,C.dim)
    end
    self:rect(18,680,476,1,C.grid)
    local m = app.market
    if app.readOnly then return end
    local units,maximum=0,0
    if not app.chartEnd then units,maximum=app:sellCount() end
    local value=m:sale(m.assets[app.asset].ticker,units,false)
    local function quantity(n) return l:number(n,0) end
    local cash = if app.spendable then l:money(app.spendable*100) elseif app.bankBalance then l:money(app.bankBalance*100) else l:t("unavailable")
    if not app.chartEnd and app.quick~=2 then
        app:shareCount()
        local spend=if app.spendable then l:money(app.spendable*100) else "--"
        self:text(20,695,l:t("div_funds").."  "..spend,2,C.white,246)
        self:center(263,694,225,l:t("div_max").."  "..l:number(app:shareLimit(),0),2,C.mint)
    elseif app.quick==2 then
        self:text(20,695,l:t("div_funds").."  "..quantity(maximum),2,C.white,260)
        self:center(280,695,210,l:money(m.assets[app.asset].mark),2,C.mint)
    else self:center(22,693,468,l:t("div_funds") .. "    " .. cash,3,C.white) end
    if app.chartEnd then
        self:round(18,735,476,78,12,C.focus)
        self:center(28,758,456,l:t("live") .. "    " .. l:money(m.assets[app.asset].mark),4,C.green)
        return
    end
    for k, color in {C.green,C.red} do
        local x = 18+(k-1)*243
        local active = app.quick == k
        if active then self:round(x-4,731,241,86,16,C.white) end
        self:round(x,735,233,78,12,if app.quick and not active then C.panel else color)
        local fg = if app.quick and not active then color else C.ink
        local label=l:t(if k==1 then "buy" else "sell")
        if k==2 then label..="  × "..quantity(units) end
        if k==1 then label..="  × "..l:number(app:shareCount(),0) end
        self:center(x+9,742,215,label,if active and k==2 then 3 else 4,fg)
        self:center(x+9,780,215,l:money(if k==2 then value else app:shareCount()*m.assets[app.asset].mark),3,fg)
    end
end

function View:order(app)
    DeskUI.draw(self,app)
end

-- Keep the report pinned to the selected item even if newer stories evict it.
local function articleLines(v,app,r)
    local m,l,h=app.market,app.locale,r.item
    local lines,links={},{}
    local asset=m.symbols[h.ticker]
    local origin=m.symbols[h.origin or (h.key=="rival_move" and h.args[3])]
    local filter=m:newsFilter(h)
    if asset then
        table.insert(links,{index=asset.index,label=asset.ticker.." · "..l:t("chart")})
        filter=table.find(m.filters,asset.sector)
    end
    if origin and origin~=asset then table.insert(links,{index=origin.index,label=origin.ticker.." · "..l:t("chart")}) end
    local sector=if filter and filter>2 then l:t(sectors[m.filters[filter]]) else l:t("market")
    table.insert(links,{filter=filter or 1,label=sector})
    r.links=links
    r.choice=math.min(r.choice,#links)
    local height=0
    local function row(kind,size,value,data)
        lines[#lines+1]={value or "",kind=kind,y=height,h=size,data=data}
        height+=size
    end
    -- A financial expression remains a single unit even when the locale
    -- separates the currency, thousands or percent sign with spaces.
    local function wrapText(text,scale,limit,headline)
        local entries=v.font:layout(text,scale,limit,false).entries
        local widths={[0]=0}
        for i,e in entries do widths[i]=widths[i-1]+e[2] end
        local function char(i) return if entries[i] then entries[i][4] else "" end
        local east=l.tag=="ja" or l.tag=="ko" or l.tag:sub(1,2)=="zh"
        local function legal(i)
            local a,b=char(i),char(i+1)
            if b=="" then return true end
            if string.find(".,:!?%。，、！？：；》”’)]）」』】・ーゃゅょっャュョッ",b,1,true) then return false end
            if entries[i][3] then
                local prev=char(i-1)
                return prev~="$" and prev~="+" and prev~="-" and b~="$"
                    and prev~="·" and b~="·" and not (prev:match("%d") and b:match("%d"))
            end
            return east and (#a>=3 or #b>=3) and not string.find("（「『【《“‘($+-",a,1,true)
                and not entries[i+1][3]
        end
        local breaks={}
        if not headline and not east then
            if not l.breaks then
                local dictionary={}
                for word in l:t("pr_hyphens"):gmatch("%S+") do
                    local points,n={},0
                    for part in word:gmatch("[^-]+") do
                        if n>0 then table.insert(points,n) end
                        -- Count leading bytes in validated locale strings without the optional utf8 library.
                        local _,count=part:gsub("[^\128-\191]","")
                        n+=count
                    end
                    local key=word:gsub("-","")
                    if key~="Leonida" and key~="Sinfrontera" then dictionary[key]=points end
                end
                l.breaks=dictionary
            end
            local start=1
            for i=1,#entries+1 do
                if i>#entries or entries[i][3] then
                    if i-start>=5 then
                        local word={}
                        for k=start,i-1 do word[#word+1]=char(k) end
                        local key=table.concat(word):gsub("[.,;:!?]+$","")
                        local points=l.breaks[key]
                        if points then for _,n in points do breaks[start+n-1]=true end end
                    end
                    start=i+1
                end
            end
        end
        local dash=v.font:layout("-",scale,limit,false).entries[1][2]
        local result,first={},1
        while first<=#entries do
            local remain=widths[#entries]-widths[first-1]
            local last,hyphen=#entries,false
            if remain>limit and not (headline and #result==1) then
                local best=math.huge
                for i=first,#entries-1 do
                    local w=widths[i]-widths[first-1]-(if entries[i][3] then entries[i][2] else 0)
                    if not headline and w>limit and (best<math.huge or hyphen) then break end
                    if legal(i) then
                        -- Only titles balance lines. Prose fills to the last complete word.
                        local score=if headline then math.abs(w-remain*0.5) else math.abs(limit-w)
                        if headline and (remain-w>limit or w>limit) then score+=limit end
                        if score<best then best,last,hyphen=score,i,false end
                    elseif breaks[i] and w+dash<=limit and best>limit*0.055 and widths[#entries]-widths[i]>limit*0.22 then
                        last,hyphen=i,true
                    end
                end
            end
            local out={}
            for i=first,last do out[#out+1]=char(i) end
            result[#result+1]=table.concat(out):gsub(" +$","")..(if hyphen then "-" else "")
            first=last+1
            while entries[first] and entries[first][3] do first+=1 end
        end
        return result
    end
    local function paragraph(text,color)
        for _,value in wrapText(text,3,426,false) do row("body",31,value,color or C.white) end
        height+=12
    end
    local function name(a)
        return l:name(a)
    end
    r.title=wrapText(if h.move then l:t(h.key) else l:headline(h),4,464,true)
    if asset then
        row("lead",68,name(asset),{a=asset,move=h.move})
    elseif h.move then
        row("lead",60,sector,{move=h.move})
    end
    local time=stamp(l,h.minute)
    local subject=if asset then asset.ticker else sector
    local variant=h.variant==2
    local k=h.key
    local n=tonumber(k:match("^econ_(%d+)$"))
    local detail=if h.move then l:t(if variant then "article_2" else "article_1",time,subject,l:percent(h.move,2,true))
        elseif k=="alert_hit" then l:t("article_13",time,h.ticker,l:money(h.args[2]))
        elseif h.desk and h.mark and asset then l:t("article_13",time,asset.ticker,l:money(h.mark))
        elseif k=="impact_drop" or k=="rival_move" then l:t(if variant then "article_2" else "article_1",time,subject,l:percent(h.args[2]*(if k=="impact_drop" then -1 else 1),2,true))
        elseif l.messages[k.."_alt"] then l:t(if variant then k else k.."_alt")..(if l.tag=="ja" or l.tag:sub(1,2)=="zh" then "。" else ".")
        else l:headline(h)
    local angles={
        econ_2=17,econ_8=17,econ_4=18,econ_10=18,econ_11=19,
        econ_26=20,econ_32=20,econ_15=21,econ_21=21,econ_29=21,econ_35=21,
        econ_27=22,econ_33=22,live_vehicle=23,live_fire=23,live_fuel=23,
        live_recovery=24,live_capacity=24,live_hub=24,story_club=25,alert_hit=26,
        desk_alert=26,div_split=27,div_buyback=28,robbery_shop=29,robbery_jewelry=29,
        robbery_fleeca=29,story_bank=29,story_truck=29,live_car=29,live_cargo=29,
    }
    local angle=angles[k]
    local topic=if h.category=="dividends" then 9
        elseif h.desk or k=="position_result" or k=="alert_hit" or k=="desk_sleep" then 10
        elseif k=="live_share" or k=="rival_move" then 8
        elseif n and (n==25 or n==31 or n==17 or n==23) then 6
        elseif n and n<=12 then (if variant then 4 else 3)
        elseif n or k=="live_up" or k=="live_down" or k=="live_orders" or k=="live_demand" or k=="live_security" then 5
        elseif k=="live_cost" then 4
        elseif k:match("^live_") then (if variant then 12 else 7)
        else (if variant then 12 else 11)
    if h.archived or k=="external" or k=="story_club" or k=="desk_sleep" or k=="alert_hit" or k=="desk_alert" or k=="div_split" or k=="div_buyback" or k=="live_recovery" or k=="econ_11" then topic=nil end
    if k=="econ_7" then angle,topic=31,nil end
    if k=="live_jacking" then topic=11 end
    local area=Economy.location(h)
    local areaLabel=if area then l:region(area) else nil
    local pump=k=="explosion" and asset and area and asset.sector=="Fuel" and h.outlet:find(" / ",1,true)
    if pump then
        detail=l:t("article_33",name(asset),areaLabel)
    elseif area then
        detail=l:t("article_34",areaLabel).." "..detail
    end
    local cause=h.cause
    if cause and cause.minute then
        paragraph(l:t("article_32",stamp(l,cause.minute),l:headline(cause)))
    end
    if angle then paragraph(l:t("article_"..angle)) end
    if variant and topic and not area then paragraph(l:t("article_"..topic)) end
    paragraph(detail)
    local focus=if h.category=="dividends" then (if k=="div_buyback" or k=="div_split" then 44 else 45)
        elseif h.desk or k=="desk_sleep" or k=="position_result" or k=="alert_hit" then 44
        elseif origin and asset and origin~=asset and (k=="live_share" or k=="rival_move") then 43
        elseif n==5 then 51
        elseif n and n<=12 and asset then (if n==1 or n==2 or n==6 then 36 else 37)
        elseif n and (n==17 or n==23 or n==25 or n==31) then 47
        elseif n and (n==18 or n==24 or n==14 or n==20) then 51
        elseif n and n>=25 or k=="live_up" or k=="live_down" then 39
        elseif n or k=="live_demand" or k=="live_orders" or k=="live_cost" then 38
        elseif pump or k=="live_fuel" or k=="live_supply" or (k=="impact_drop" and asset and asset.sector=="Fuel") then 42
        elseif k=="robbery_shop" or k=="robbery_jewelry" or k=="live_car" or k=="live_cargo" then 41
        elseif k=="live_security" or k=="robbery_fleeca" or k=="story_sin" or k=="story_bank" or k=="story_truck" or k=="impact_drop" and asset and asset.sector=="Banking" then 50
        elseif k=="external" or k:match("^story_") or k=="live_share" or k=="impact_drop" and asset and asset.sector~="Transport" then 46
        else 40
    if k=="live_jacking" then paragraph(l:t("pr_theft"))
    else paragraph(l:t("article_"..focus,if focus==43 then name(origin) elseif asset then name(asset) else sector,asset and name(asset))) end
    if h.move and not asset then paragraph(l:t("article_30")) end
    if (not variant or area) and topic then paragraph(l:t("article_"..topic)) end
    if h.category=="dividends" and k~="div_split" and k~="div_buyback" then paragraph(l:t("div_explain")) end
    if not asset and not origin and not filter then paragraph(l:t("article_15"),C.dim) end
    local list=m:filtered(filter or 1)
    if area and asset and Economy.hasSite(asset.ticker,area) and not origin then
        for _,ticker in asset.rivals do
            if Economy.hasSite(ticker,area) then
                paragraph(l:t("article_49",name(m.symbols[ticker]),areaLabel))
                break
            end
        end
    end
    -- Compare only observations from the same candle as the report.
    if not asset and not origin and h.minute and filter and not h.archived then
        local up,down,total=0,0,0
        local best,worst,high,low=nil,nil,-math.huge,math.huge
        for _,i in list do
            local a=m.assets[i]
            if a.basket then continue end
            local b=m:newsBar(h,a)
            if not b or b.o<=0 then continue end
            local move=100*(b.c/b.o-1)
            total+=1
            if move>0 then up+=1 elseif move<0 then down+=1 end
            if move>high then best,high=a,move end
            if move<low then worst,low=a,move end
        end
        if total>=2 and high-low>=0.01 then
            paragraph(l:t("article_48",total,up,down,best.ticker,l:percent(high,2,true),worst.ticker,l:percent(low,2,true)))
        end
    elseif h.minute and not h.archived and k~="external" then
        local first=asset or origin
        local bar=first and m:newsBar(h,first)
        for j=0,#list do
            local other=if j==0 then origin else m.assets[list[if variant then #list+1-j else j]]
            if not other or other==first then continue end
            local b=m:newsBar(h,other)
            if not b or b.o<=0 then continue end
            if not first then
                first,bar=other,b
            elseif bar and bar.o>0 then
                paragraph(l:t("article_35",name(first),l:money(bar.o),l:money(bar.c),name(other),l:percent(100*(b.c/b.o-1),2,true)))
                break
            else break end
        end
    end
    local function quote(a)
        local delta=change(a,m:candles(a,1,0,true),1)
        row("quote",62,name(a),{a=a,delta=delta,price=l:money(a.mark)})
    end
    local function event(a)
        if not a then return end
        local bar=m:newsBar(h,a)
        if not bar or bar.o<=0 then return end
        local finish=math.min(bar.start+Market.frames[1].minutes,m.gameMinute or h.minute)
        row("event",94,a.ticker,{time=stamp(l,bar.start).." - "..stamp(l,finish),
            before=l:money(bar.o),after=l:money(bar.c),delta=100*(bar.c/bar.o-1)})
    end
    row("section",42,l:t(if asset or filter then "article_16" else "market"),sector)
    event(asset)
    if origin~=asset then event(origin) end
    row("columns",38,l:t("live").."  "..stamp(l,m.gameMinute))
    if asset then quote(asset) end
    if origin and origin~=asset then quote(origin) end
    local peers=0
    -- Alternate the comparison group without changing the subject of the report.
    for j=1,#list do
        local i=list[if variant then #list+1-j else j]
        local a=m.assets[i]
        if a~=asset and a~=origin then
            quote(a)
            peers+=1
            if peers>=3 then break end
        end
    end
    r.lines,r.locale,r.revision=lines,l,m.revision
    r.limit=math.max(0,height-516)
    r.goal=math.min(r.goal,r.limit)
    r.offset=math.min(r.offset,r.limit)
end

function View:article(app)
    local r,l=app.article,app.locale
    local h=r.item
    if r.locale~=l or r.revision~=app.market.revision then articleLines(self,app,r) end
    local function changeTag(x,y,w,n)
        local color=if n<0 then C.red elseif n>0 then C.green else C.dim
        self:round(x,y,w,32,7,if n<0 then C.riskZone elseif n>0 then C.rewardZone else C.grid)
        self:center(x+4,y+5,w-8,l:percent(n,2,true),2,color)
    end
    local function badge(a,y)
        -- Raster badges scroll with the text. Deferred native sprites bypass clipping.
        local top=screenY(self,y)
        if hd and Badges.drawHD(self.pixels,a.ticker,36,top) then return end
        local icon=Badges.image(a.ticker)
        if icon and hd then hd(self.pixels,4,C.panel,36,top,icon)
        elseif icon then
            for i=0,47 do buffer.copy(self.pixels,((top+i)*512+36)*4,icon,i*192,192) end
        else self:round(36,y,48,48,8,C.grid) end
    end
    self:round(18,266,470,554,14,C.panel)
    for _,line in r.lines do
        local y=285+line.y-math.round(r.offset)
        if y+line.h<=266 or y>=820 then continue end
        local data,label=line.data,line[1]
        if line.kind=="body" then
            self:text(38,y,label,3,data,426)
        elseif line.kind=="lead" then
            if data.a then
                badge(data.a,y)
                self:text(97,y-1,label,3,C.white,if data.move then 244 else 362)
                self:text(97,y+27,if data.a.ticker==label then l:t(sectors[data.a.sector]) else data.a.ticker,2,C.mint,212)
            else self:text(38,y+7,label,3,C.white,300) end
            if data.move then changeTag(351,y+7,116,data.move) end
            self:rect(37,y+line.h-11,430,1,C.grid)
        elseif line.kind=="section" then
            self:rect(38,y+4,4,22,C.mint)
            self:text(52,y,label,3,C.white,if data==label then 410 else 266)
            if data~=label then self:center(322,y+3,148,data,2,C.mint) end
        elseif line.kind=="event" then
            self:round(34,y,438,82,10,C.bg)
            self:text(48,y+10,label.."  ·  "..l:t("td_price"),2,C.mint,276)
            self:center(342,y+10,118,data.time,2,C.dim)
            self:center(43,y+40,127,data.before,3,C.white)
            self:center(171,y+40,30,"→",3,C.dim)
            self:center(203,y+40,130,data.after,3,C.white)
            changeTag(342,y+36,118,data.delta)
        elseif line.kind=="columns" then
            self:text(38,y+6,label,2,C.dim,175)
            self:center(217,y+6,122,l:t("td_price"),2,C.dim)
            self:center(348,y+6,118,l:t("range_hour"),2,C.dim)
        elseif line.kind=="quote" then
            self:rect(36,y,432,1,C.grid)
            badge(data.a,y+7)
            self:text(96,y+6,data.a.ticker,3,C.white,113)
            self:text(96,y+33,if data.a.ticker==label then l:t(sectors[data.a.sector]) else label,2,C.dim,114)
            self:center(214,y+18,128,data.price,3,C.white)
            changeTag(348,y+15,118,data.delta)
        end
    end
    -- Repaint the whole overscan band, including the tallest crossing row.
    -- Use physical boundaries so the unscaled glyphs also clip in island mode.
    local function band(y,bottom,color)
        local top=screenY(self,y)
        self:fill(34,top,438,screenY(self,bottom)-top,color)
    end
    band(177,266,C.bg)
    band(820,906,C.bg)

    local thumb=math.max(24,math.floor(526*516/(516+r.limit)))
    if r.limit>0 then
        self:rect(491,280,3,526,C.grid)
        self:round(490,280+math.round((526-thumb)*r.offset/r.limit),5,thumb,2,C.mint)
    end
    self:rect(24,81,5,17,C.mint)
    self:text(39,78,l:category(h),2,C.mint,275)
    self:center(322,78,164,stamp(l,h.minute,true).."   "..stamp(l,h.minute),2,C.dim)
    for i,line in r.title do
        self:text(24,if #r.title==1 then 128 else 109+(i-1)*36,line,4,C.white,464)
    end
    local count=#r.links
    local w=math.floor(476/count)
    for i,link in r.links do
        local x=18+(i-1)*w
        local active=i==r.choice
        self:round(x,198,w-6,52,10,if active then C.focus else C.panel)
        if link.index then
            for j,tall in {8,19,13} do self:rect(x+7+j*6,233-tall,4,tall,if active then C.mint else C.dim) end
        else
            for j=0,2 do self:rect(x+13,216+j*7,17,3,if active then C.mint else C.dim) end
        end
        self:center(x+36,212,w-53,link.label,2,if active then C.white else C.dim)
        if active then self:rect(x+14,247,w-34,3,C.mint) end
    end
    return {[h]=true}
end

function View:news(app)
    if app.article then return self:article(app) end
    local l, headlines = app.locale, app.market.headlines
    local count = #headlines
    local selected = math.clamp(app.newsRow,1,math.max(1,count))
    self:text(18,80,l:t("insider_news"),4,C.white,340)
    local muted = app.market.economy and app.market.economy.muted
    self:hint(18,118,343,if app.pad then "Y" else "F",l:t(if muted then "hud_off" elseif app.market.economy and app.market.economy.allNotices then "hud_all" elseif app.market.economy and app.market.economy.expanded then "hud_expanded" else "hud_on"),app.pad,app.sony,if muted then C.dim else C.blue)
    self:round(376,116,107,32,9,C.panel)
    self:center(376,122,107,stamp(l,app.market.gameMinute),2,C.white)
    if count == 0 then self:center(24,383,464,l:t("no_bulletins"),3,C.dim) return end
    self:center(365,87,129,string.format("%d / %d",selected,count),2,C.green)
    local first = math.clamp(selected-2,1,math.max(1,count-5))
    local visible={}
    for i = first, math.min(count,first+5) do
        local h, y = headlines[i], 161+(i-first)*110
        visible[h]=true
        local active = i==selected
        local color = if h.positive~=nil then (if h.positive then C.green else C.red) elseif h.move then (if h.move>0 then C.green else C.red) elseif h.archived then C.dim elseif h.key=="rival_move" then C.green
            elseif h.key=="impact_drop" then C.red elseif h.key=="position_result" then
                (if h.args[3]<0 then C.red else C.green) else C.amber
        if h.category=="dividends" then
            color=if h.key=="div_paid" or h.key=="div_up" or h.key=="div_resume" then C.mint else C.rose
        end
        self:round(18,y,466,101,10,if active then C.focus else C.panel)
        self:round(18,y+12,5,77,2,color)
        self:text(34,y+9,l:category(h),2,color,270)
        self:center(309,y+9,167,stamp(l,h.minute,true) .. "   " .. stamp(l,h.minute),2,C.dim)
        self:text(34,y+37,l:headline(h),3,if h.archived and not active then C.dim else C.white,436,true)
    end
    self:rect(491,161,3,651,C.grid)
    self:rect(491,161+(first-1)*651/count,3,651*math.min(6,count)/count,C.green)
    return visible
end

function View:star(x,y,color)
    for i, width in {2,4,6,20,16,12,12,14,16} do
        self:rect(x+10-width/2,y+2*i,width,2,color)
    end
    self:rect(x+8,y+16,4,2,C.panel)
    self:rect(x+6,y+18,8,2,C.panel)
end

function View:market(app)
    local l, market = app.locale, app.market
    local filter = app.filter or 1
    local list = market:filtered(filter)
    local selected = table.find(list,app.asset) or 0
    self:periods(app,81)
    local key = market.filters[filter]
    self:round(226,78,268,39,12,C.focus)
    self:center(239,84,242,"←  " .. l:t(sectors[key] or key) .. "  →",3,C.green)
    self:hint(19,130,224,if app.pad then (if app.sony then "R3" else "RS") else "I",l:t("dividends"),app.pad,app.sony,C.mint)
    self:center(252,135,99,"v1.4.2",2,C.dim)
    self:center(356,135,136,string.format("%d / %d",selected,#list),2,C.dim)
    if #list == 0 then
        self:star(245,379,C.amber)
        self:center(24,415,464,l:t("favorites") .. "   ·   0",3,C.dim)
        return
    end
    local first = math.clamp(selected-4,1,math.max(1,#list-8))
    for i = first, math.min(#list,first+8) do
        local asset = market.assets[list[i]]
        local bars = market:candles(asset,app.frame,0,true)
        local delta = change(asset,bars,1)
        local color = if delta<0 then C.red else C.green
        local y = 172+(i-first)*72
        self:round(18,y,476,65,10,if i==selected then C.focus else C.panel)
        if i==selected then self:round(18,y+10,5,45,2,C.green) end
        self:badge(asset,30,y+8)
        self:text(88,y+5,asset.ticker,3,C.white,108)
        if market.favorites[asset.ticker] then self:star(198,y+7,C.amber) end
        self:text(88,y+35,l:name(asset),2,C.dim,142)
        local low, high = math.huge, 0
        for _, bar in bars do low, high = math.min(low, bar.c), math.max(high, bar.c) end
        local priorX, priorY
        for point, bar in bars do
            local x = 239 + math.round((point - 1) * 104 / (#bars - 1))
            local py = y + 49 - math.round(33 * (bar.c - low) / math.max(1, high - low))
            if priorX then self:line(priorX, priorY, x, py, color) end
            priorX, priorY = x, py
        end
        self:center(350,y+8,135,l:money(asset.mark),2,C.white)
        self:center(350,y+34,135,l:percent(delta,2,true),2,color)
    end
end

-- Draw the four face marks in logical pixels so every font uses the same shapes.
function View:face(x,y,key)
    self:round(x,y,26,26,13,C.white)
    self:round(x+1,y+1,24,24,12,C.bg)
    if key=="A" then
        self:line(x+7,y+6,x+19,y+18,C.white)
        self:line(x+7,y+18,x+19,y+6,C.white)
    elseif key=="B" then
        self:round(x+6,y+6,14,14,7,C.white)
        self:round(x+8,y+8,10,10,5,C.bg)
    elseif key=="X" then
        self:rect(x+7,y+7,12,12,C.white)
        self:rect(x+9,y+9,8,8,C.bg)
    else
        self:line(x+6,y+18,x+13,y+6,C.white)
        self:line(x+13,y+6,x+20,y+18,C.white)
        self:rect(x+6,y+18,15,2,C.white)
    end
end

function View:hint(x,y,w,key,label,button,sony,tint)
    if button and sony and key=="LB/RB" then key="L1/R1" end
    if button and sony and key=="RS ←→" then key="R3 ←→" end
    local color = button and ({A=C.green,B=C.red,X=C.blue,Y=C.amber})[key]
    local size = if color then 26 elseif key=="RS ←→" or key=="R3 ←→" then 65 elseif #key<=2 then 34 elseif #key<=6 then 58 else 78
    if button and (key=="←→" or key=="↑↓") then
        size = 28
        self:rect(x+9,y,10,26,C.grid)
        self:rect(x+1,y+8,26,10,C.grid)
        if key=="←→" then
            self:rect(x+1,y+8,7,10,C.white)
            self:rect(x+20,y+8,7,10,C.white)
        else
            self:rect(x+9,y,10,6,C.white)
            self:rect(x+9,y+20,10,6,C.white)
        end
        key = ""
    elseif color and sony then
        self:face(x,y,key)
        key = ""
    elseif color then
        self:round(x,y,26,26,13,color)
    else
        self:round(x,y,size,26,6,C.grid)
        self:round(x+1,y+1,size-2,24,5,C.bg)
    end
    if key ~= "" then self:center(x+3,y+3,size-6,key,if size==78 then 1 else 2,if color then C.ink else C.white) end
    if label~="" then self:text(x+size+6,y+4,label,2,tint or C.white,w-size-9) end
end

function View:guide(app)
    local l, pad = app.locale, app.pad
    local function hint(x,y,w,key,button,label)
        self:hint(x,y,w,if pad then button else key,l:t(label),pad,app.sony)
    end
    if (app.tab==2 or app.tab==5) and not app.income then
        DeskUI.guide(self,app)
        return self:tabsBar(app)
    end
    local shortcut = app.tab==1 and not app.report and not app.quick and not app.chartEnd
    local top,bottom = 844,884
    if app.income then
        top,bottom = 862,895
        self:round(18,821,476,110,12,C.panel)
        self:round(23,825,466,32,9,C.focus)
        hint(30,828,265,"←→","←→",if app.income.account then "dividends" else "div_record")
        hint(300,828,184,"↑↓","↑↓","scroll")
    elseif shortcut then
        top,bottom = 862,895
        self:round(18,821,476,110,12,C.panel)
        self:round(23,825,466,32,9,C.focus)
        local label = l:t("report")
        local width = 0
        for _,entry in self.font:layout(label,2,413,false).entries do width += entry[2] end
        local x = math.max(30,math.floor(256-(width+(if pad then 32 else 40))/2))
        self:hint(x,828,485-x,if pad then "Y" else "F",label,pad,app.sony,C.white)
    else
        self:round(18,831,476,94,12,C.panel)
    end
    if app.income then
        hint(26,top,460,"F","Y",if app.market.dividends.drip then "div_cash_action" else "div_drip_action")
    elseif app.tab == 3 then
        hint(26,844,196,"Q/E","RS ←→","filter")
        self:hint(227,844,88,if pad then "Y" else "F","",pad,app.sony)
        self:star(270,845,C.amber)
        hint(332,844,155,"←→","←→","period")
    elseif app.tab == 4 then
        hint(30,844,228,"↑↓","↑↓","scroll")
    elseif app.tab==1 and app.report then
        hint(26,844,135,"←→","←→","symbol")
        self:hint(166,844,318,"↑↓",l:t(if app.incomeReport then "report" else "dividends"),pad,app.sony,C.mint)
    elseif app.tab == 1 then
        hint(26,top,132,"←→","←→",if app.quick then "select" else "symbol")
        hint(159,top,127,"↑↓","↑↓",if app.quick then (if app.market.assets[app.asset].dividend then "div_equity" else "div_shares") else "period")
        if not app.quick then hint(288,top,202,"Alt+←→","RS ←→","history") end
    else
        hint(26,844,133,"←→","←→","edit")
        hint(164,844,143,"↑↓","↑↓","select")
        hint(310,844,178,"F","Y","div_record")
    end
    hint(26,bottom,165,"PgUp/Dn","LB/RB","tab")
    local story = app.tab == 4 and app.market.headlines[app.newsRow]
    if app.tab==4 and app.article and #app.article.links>1 then
        hint(242,844,238,"←→","←→","td_switch")
    end
    if app.tab~=4 or story or app.article then
        local label = if app.report then "chart" elseif app.chartEnd then "live" elseif app.quick then "confirm" else "select"
        hint(197,bottom,149,"Enter","A",label)
    end
    hint(349,bottom,140,"R","B","back")
    self:tabsBar(app)
end

function View:tabsBar(app)
    local l=app.locale
    self:rect(18,938,476,1,C.grid)
    local labels = {"chart","td_desk","market","news","wallet"}
    for position,i in View.tabs do
        local key = labels[i]
        local x, y = 18+(position-1)*96, 957
        local c = if app.tab==i then C.green else C.white
        if app.tab==i then self:round(x,947,92,70,12,C.focus) end
        local mid = x+46
        if i==5 then
            local fill=if app.tab==i then C.focus else C.bg
            self:round(mid-16,y+2,30,22,4,c)
            self:round(mid-14,y+4,26,18,3,fill)
            self:round(mid+1,y+8,16,10,2,c)
            self:rect(mid+5,y+12,3,2,fill)
        elseif i==1 then self:logo(mid-13,y,c)
        elseif i==2 then
            for j=0,2 do
                self:line(mid-15,y+6+j*6,mid,y+13+j*6,c)
                self:line(mid,y+13+j*6,mid+15,y+6+j*6,c)
            end
            self:line(mid-15,y+6,mid,y,c)
            self:line(mid,y,mid+15,y+6,c)
        elseif i==3 then
            self:line(mid-16,y+23,mid-4,y+10,c)
            self:line(mid-4,y+10,mid+2,y+16,c)
            self:line(mid+2,y+16,mid+16,y+2,c)
            self:rect(mid+7,y+2,10,2,c)
            self:rect(mid+15,y+2,2,10,c)
        else
            self:round(mid-14,y,28,25,4,c)
            self:round(mid-12,y+2,24,21,2,if app.tab==i then C.focus else C.bg)
            for j=0,2 do self:rect(mid-8,y+6+j*6,if j==2 then 11 else 16,2,c) end
        end
        self:center(x+2,987,88,l:t(key),2,c)
    end
end

return View
