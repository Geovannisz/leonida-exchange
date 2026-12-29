local Desk = require("lx_desk")
local Book = require("lx_portfolio")
local Economy = require("lx_economy")
local Dividends = require("lx_dividends")
local Clock = require("lx_clock")
local Save = require("lx_save")
local Market = {}
Market.__index = Market
Market.profile=Book.profile
Market.deskSnapshot,Market.portfolioSummary,Market.stats=Book.copy,Book.summary,Book.stats
Market.recordDesk,Market.adjustContracts,Market.resumeDesk=Book.record,Desk.adjust,Book.resume
Market.place,Market.cancel,Market.pause=Desk.place,Desk.cancel,Desk.pause
Market.preview,Market.positionPreview=Desk.preview,Desk.positionPreview
Market.manage,Market.managePreview=Desk.manage,Desk.managePreview
Market.maxTake,Market.MAX_TAKE=Desk.maxTake,Desk.MAX_TAKE

Market.sectors = {
    Automotive = "sector_automotive", Banking = "sector_banking", Beverages = "sector_beverages",
    Consumer = "sector_consumer", Crypto = "sector_crypto", Food = "sector_food", Fuel = "sector_fuel",
    Hospitality = "sector_hospitality", Insurance = "sector_insurance", Logistics = "sector_logistics",
    Media = "sector_media", Retail = "sector_retail", Security = "sector_security",
    ["Sector Index"] = "sector_index", Technology = "sector_technology", Transport = "sector_transport",
}
Market.frames = {
    {label = "range_hour", minutes = 2, count = 30},
    {label = "range_day", minutes = 60, count = 24},
    {label = "range_week", minutes = 360, count = 28},
}
local LIMIT = 999999999
local MONEY = LIMIT*100 -- BuckMe caps dollars, positions use cents.
local MAX_ORDERS = 12
local MAX_ALERTS = 12
local IMPACT = {0.054, 0.042, 0.032, 0.023}
local LEVERAGE = {[1] = true, [2] = true, [5] = true, [10] = true}

local function isInteger(n, min, max)
    return type(n) == "number" and n >= min and n <= max and n % 1 == 0
end

local function price(n)
    return math.clamp(math.round(n), 1, LIMIT)
end

-- Constant weights on log returns. Never derive a price from a delayed quote.
local digital = {{"LFI",25},{"RNT",20},{"RME",20},{"SCO",10},{"WZL",15},{"MGM",10}}

function Market.new(catalog, random)
    local self = setmetatable({
        desk=Book.new(), turnover = {}, assets = {}, alphabetical = {}, symbols = {}, positions = {}, alerts = {}, headlines = {},
        cash = 0, realized = 0, clock = 0, tickIndex = 0, revision = 0,
        catalog = catalog, random = random or math.random, ledger = {},
        pathCache = {}, storyMask = 0, heads = {}, favorites = {}, filters = {"all", "favorites"}, variants = {},
        crime = 0, economy = Economy.new(), seen = {}, pendingAlerts = {},
    }, Market)
    for index, record in catalog do
        local ticker, name, sector, dollars, size, rival = table.unpack(record)
        local asset = {
            ticker = ticker, name = name, sector = sector, base = dollars * 100,
            mark = dollars * 100, size = size, index = index, rival = rival, rivals = {},
            growth = 1, trend = 0, variance = 1, fraction = 0, series = {}, impactAt = -120,
        }
        if not table.find(self.filters, sector) then table.insert(self.filters, sector) end
        asset.sectorId = table.find(self.filters, sector)
        table.insert(self.assets, asset)
        self.symbols[ticker] = asset
        table.insert(self.alphabetical, index)
    end
    -- Deduplicate undirected pairs once, outside the market tick.
    for _,a in self.assets do
        local b=self.symbols[a.rival]
        if b and b~=a and not table.find(a.rivals,b.ticker) then
            table.insert(a.rivals,b.ticker)
            table.insert(b.rivals,a.ticker)
        end
    end
    for _,a in self.assets do
        table.sort(a.rivals)
        a.rivalText=table.concat(a.rivals,"  ")
    end
    if self.symbols.LDX then
        self.symbols.LDX.basket=digital
        for _,row in digital do self.symbols[row[1]].digitalWeight=row[2]/100 end
    end
    -- Save records use catalog indices. Sort only the presentation order.
    table.sort(self.alphabetical, function(a, b)
        return self.assets[a].ticker < self.assets[b].ticker
    end)
    self.dividends=Dividends.new(self)
    return self
end

local function slot(minute, step)
    return minute - minute % step
end

function Market:bounds(frame)
    local f = self.frames[frame]
    local now = self.gameMinute or 0
    local oldest = Clock.previousMonth(now)
    local right = slot(now, f.minutes)
    local left = slot(oldest, f.minutes) + (f.count-1)*f.minutes
    return math.min(left, right), right
end

-- Capture the closing values once per interval, before any events in the
-- next one. The save holds three heads per bank of 107 native rows.
function Market:archiveUntil(minute)
    local previous = self.gameMinute
    if not previous or not self.archive then return end
    for frame, spec in self.frames do
        local start, nextSlot = slot(previous,spec.minutes), slot(minute,spec.minutes)
        if start == nextSlot then continue end
        for base=0,#self.assets-1,107 do
            local key=frame+3*(base/107)
            local head = self.heads[key] or {0,0}
            local id, hash
            if nextSlot < start then
                id, hash = self.archive(frame,head[1],head[2],math.max(0,nextSlot-1),1,math.max(0,nextSlot-1))
            else
                local rows = table.create(107,string.rep("\0",24))
                for i=1,math.min(107,#self.assets-base) do
                    local a=self.assets[base+i]
                    local bars = a.series[frame]
                    local b = bars and Save.thaw(bars[#bars])
                    if b and b.start == start then
                        rows[i] = string.pack("<I4I4I4I4d",b.o,b.h,b.l,b.c,b.v)
                    else
                        rows[i] = string.pack("<I4I4I4I4d",a.mark,a.mark,a.mark,a.mark,0)
                    end
                end
                id, hash = self.archive(frame,head[1],head[2],start,0,table.concat(rows))
            end
            if id then
                self.heads[key] = if id > 0 then {id,hash} else nil
            elseif not self.archiveError then
                self.archiveError = true
                vise.log("[LX] chart history write failed")
            end
        end
    end
end

function Market:pastBars(asset,frame,first,last,history)
    local head = self.heads[frame+3*math.floor((asset.index-1)/107)]
    if not head or not self.archive then return history end
    local _, _, bytes = self.archive(frame,head[1],head[2],last,(asset.index-1)%107+1,first)
    if not bytes or #bytes == 0 then return history end
    local merged = {}
    local oldest = if #history > 0 then Save.thaw(history[1]).start else math.huge
    for pos = #bytes-27,1,-28 do
        local start,o,h,l,c,v = string.unpack("<I4I4I4I4I4d",bytes,pos)
        if start < oldest then
            local split=asset.dividend and asset.dividend.split
            if split and start<slot(split,self.frames[frame].minutes) then
                local function half(v) return math.max(1,math.round(v/2)) end
                o,h,l,c=half(o),half(h),half(l),half(c)
            end
            table.insert(merged,{start=start,o=o,h=h,l=l,c=c,v=v})
        end
    end
    table.move(history,1,#history,1+#merged,merged)
    return merged
end

function Market:splitStock(a)
    local function half(v) return math.max(1,math.round(v/2)) end
    self:adjustContracts(a.ticker,2,0)
    a.base/=2
    a.mark/=2
    a.fraction/=2
    if a.anchor then a.anchor.mark=half(a.anchor.mark) end
    for _,p in self.positions do
        if p.ticker==a.ticker then
            p.entry/=2
            p.ex=(p.ex or 0)/2
        end
    end
    for _,alert in self.alerts do
        if alert.ticker==a.ticker then alert.target=half(alert.target) end
    end
    for _,bars in a.series do
        for j,bar in bars do
            local b=Save.thaw(bar)
            b.o,b.h,b.l,b.c=half(b.o),half(b.h),half(b.l),half(b.c)
            if type(bar)=="string" then bars[j]=Save.freeze(b.start,b.o,b.h,b.l,b.c,b.v) end
        end
    end
    self.historyCache=nil
    self.revision+=1
end

local recordMark
-- One calendar minute normally spans six seconds, or three market updates.
-- Keep world sampling separate: historical ticks must not replay live crimes.
function Market:observeMinute(minute)
    if not minute then return end
    local previous=self.gameMinute
    if not previous or minute<previous then
        self.wakeMinute,self.sleepStart=nil,nil
        self:setGameMinute(minute)
        self.minuteTick=self.tickIndex
        return
    end
    if self.wakeMinute then
        if minute==previous then
            self.wakeMinute,self.sleepStart=nil,nil
            self.dirty=true
        else self.wakeMinute=minute end
        return
    end
    if minute==previous then
        self.minuteTick=self.minuteTick or self.tickIndex
        return
    end
    -- Rewound mission time has already been priced.
    local high=self.dividends.cursor or previous
    if previous<high then
        self:setGameMinute(math.min(minute,high))
        previous=self.gameMinute
        self.minuteTick=self.tickIndex
    end
    local observed=self.tickIndex-(self.minuteTick or self.tickIndex)
    if minute-previous>1 or (minute>previous and self.minuteTick and observed<2 and previous==high) then
        self.wakeMinute,self.sleepStart=minute,previous
        self.sleepTicks=math.max(0,3-observed)
    else
        self:setGameMinute(minute)
        self.minuteTick=self.tickIndex
    end
end

-- Finish a whole minute per callback. Never save or trade at a partial quote.
function Market:advanceSleep()
    local target=self.wakeMinute
    if not target then return false end
    local hour=math.floor(self.gameMinute/60)%24
    for _=1,self.sleepTicks do
        self:tick(2,hour,0)
        self:sweep()
    end
    self:setGameMinute(self.gameMinute+1)
    self:sweep()
    self.minuteTick,self.sleepTicks=self.tickIndex,3
    if self.gameMinute>=target then
        self.wakeMinute,self.sleepStart=nil,nil
        self.dirty=true
    end
    return true
end

function Market:setGameMinute(minute)
    if minute == nil or minute == self.gameMinute then return end
    self.historyCache=nil
    self:archiveUntil(minute)
    if not self.gameMinute then
        for _, a in self.assets do a.anchor = a.anchor or {minute=minute,mark=a.mark} end
    end
    -- A mission reset can move the calendar backwards. Keep positions and the
    -- traded mark. Retain only completed bars before the reset slot.
    if self.gameMinute and minute < self.gameMinute then
        for _,c in self.economy.cases do
            if c.due and not c.winner then c.due=minute+math.clamp(c.due-self.gameMinute,0,5) end
        end
        for i = #self.headlines,1,-1 do
            local h = self.headlines[i]
            if h.minute and h.minute > minute then table.remove(self.headlines,i) end
        end
        for _, asset in self.assets do
            if asset.anchor and asset.anchor.minute > minute then asset.anchor = nil end
            for index, bars in asset.series do
                local step = Market.frames[index].minutes
                local start = minute - minute % step
                while #bars > 0 and Save.thaw(bars[#bars]).start >= start do table.remove(bars) end
                local prior = if #bars > 0 then Save.thaw(bars[#bars]).c else asset.mark
                local mark = asset.mark
                if #bars > 0 and type(bars[#bars]) == "table" then
                    local b = bars[#bars]
                    bars[#bars] = Save.freeze(b.start, b.o, b.h, b.l, b.c, b.v)
                end
                if #bars >= Market.frames[index].count + 12 then table.remove(bars, 1) end
                table.insert(bars, {start = start, o = prior, h = math.max(prior, mark),
                    l = math.min(prior, mark), c = mark, v = 0})
            end
        end
    end
    local step=Market.frames[1].minutes
    local previous=self.gameMinute
    self.gameMinute = minute
    Dividends.advance(self,minute,recordMark)
    -- Count observed candles only. A time skip cannot dump all remaining demand.
    if previous and math.floor(minute/step)>math.floor(previous/step) then
        self:advanceDemand()
    end
    if previous and minute>previous then
        for _,c in self.economy.cases do
            local p=c.pending
            if not p then continue end
            p.left-=minute-previous
            self.dirty=true
            if p.left>0 then continue end
            c.pending=nil
            c.start=self.clock
            self:publishImpact(c,p.severity,p.source,p.event,p.outlet)
            self:advanceDemand(c)
        end
    end
    self.revision += 1
end

recordMark = function(asset, minute, newMark, volume)
    local old = asset.mark
    asset.mark = newMark
    asset.fraction = 0
    if minute == nil then return end
    asset.anchor = asset.anchor or {minute = minute, mark = old}
    for index, frame in Market.frames do
        local start = minute - minute % frame.minutes
        local history = asset.series[index]
        if not history then
            history = {}
            asset.series[index] = history
        end
        local candle = history[#history]
        if not candle or candle.start ~= start then
            if candle then
                history[#history] = Save.freeze(candle.start, candle.o, candle.h, candle.l, candle.c, candle.v)
            end
            candle = {start = start, o = old, h = old, l = old, c = old, v = 0}
            table.insert(history, candle)
            if #history > frame.count + 12 then
                table.remove(history, 1)
            end
        end
        candle.h = math.max(candle.h, newMark)
        candle.l = math.min(candle.l, newMark)
        candle.c = newMark
        candle.v += volume
    end
end

-- Counter-based draws keep chart queries independent of live market RNG.
-- Two 16-bit multipliers keep the integer products exact in a Luau double.
local function mix(x)
    x = bit32.band(bit32.bxor(x,bit32.rshift(x,16))*40503,0xffffffff)
    x = bit32.band(bit32.bxor(x,bit32.rshift(x,13))*65521,0xffffffff)
    return bit32.bxor(x,bit32.rshift(x,16))
end

local function noise(x)
    return (bit32.band(x,1023)+bit32.extract(x,10,10)+bit32.extract(x,20,10)-1534.5)/512
end

local function session(hour, crypto)
    if crypto then return if hour < 6 or hour >= 20 then 1.25 else 1 end
    if hour < 8 or hour >= 20 then return 0.72 end
    if hour == 8 or hour == 19 then return 1.32 end
    return if hour >= 12 and hour < 14 then 0.88 else 1
end

local function scaleFor(a)
    return if a.sector=="Crypto" then 0.00165 else (0.00105-0.000115*a.size)*1.25
end

-- Work backwards from the first observed mark. Shared innovations drive
-- market and sector co-movement. Volatility regimes last several hours.
local function prepare(a, anchor, first)
    local p = a.path
    if not p or p.at ~= anchor.minute or p.mark ~= anchor.mark then
        p = {at=anchor.minute,mark=anchor.mark,from=anchor.minute,exact=anchor.mark,hours={},bars={}}
        a.path = p
    end
    local crypto = a.sector=="Crypto"
    while p.from > first do
        local hour = math.floor((p.from-1)/60)
        local start = hour*60
        local n = math.ceil((p.from-start)/2)
        local seed = mix(hour + a.index*1000003)
        local market = noise(mix(hour+500000003))
        local sector = noise(mix(hour+a.sectorId*5000011+700000001))
        local regime = noise(mix(math.floor(hour/5)+a.index*3000017))
        local activity = session(hour%24,crypto)
        local sigma = scaleFor(a)*activity*math.exp(0.32*regime-0.08)
        local jump = if bit32.rshift(seed,25)==0 then 3.5*noise(mix(seed+71)) else 0
        local move = (if crypto then 0.1 else 0.39)*market + 0.45*sector + 0.81*noise(seed)
        local delta = sigma*math.sqrt(n)*(move+jump)
        local open = math.clamp(p.exact*math.exp(-delta),1,LIMIT)
        p.hours[start] = {open=open,finish=p.exact,n=n,seed=seed,sigma=sigma,activity=activity,jump=jump}
        p.from,p.exact = start,open
    end
    return p
end

-- A random bridge distributes each hourly return unevenly. A price gap
-- lands on one trade. Fine candles are the only source of highs and volume.
local function buildHour(a,p,start,detail)
    local h = p.hours[start]
    if h.bar and (not detail or p.bars[start]) then return h.bar end
    local n, state = h.n,h.seed
    local draws = table.create(n)
    local sum = 0
    for i=1,n do
        state = (state*1664525 + 1013904223)%4294967296
        local z = noise(state)
        draws[i],sum = z,sum+z
    end
    local gap = h.jump*math.sqrt(n)
    local gapAt = h.seed%n+1
    local drift = (math.log(h.finish/h.open)/h.sigma-sum-gap)/n
    local current, last = h.open, price(h.open)
    local high,low,volume = last,last,0
    for i=1,n do
        local z = draws[i]+drift+(if i==gapAt then gap else 0)
        current *= math.exp(h.sigma*z)
        local close = price(if i==n then h.finish else current)
        state = (state*1664525 + 1013904223)%4294967296
        local width = current*h.sigma/1024
        local top = price(math.max(last,close)+width*bit32.band(state,1023))
        local bottom = price(math.min(last,close)-width*bit32.extract(state,10,10))
        local v = math.max(1,math.round((4+3*a.size)*h.activity*(1+math.abs(z))*(0.5+state/4294967296)))
        high,low,volume = math.max(high,top),math.min(low,bottom),volume+v
        if detail then
            local t = start+(i-1)*2
            p.bars[t]={start=t,o=last,h=top,l=bottom,c=close,v=v,indicative=true}
        end
        last = close
    end
    h.bar = {start=start,o=price(h.open),h=high,l=low,c=last,v=volume,indicative=true}
    return h.bar
end

local function synthetic(a,p,start,finish,step,closeOnly)
    if step==2 then
        buildHour(a,p,slot(start,60),true)
        return table.clone(p.bars[start])
    end
    local o,c = price(p.hours[start].open),price(p.hours[slot(finish-1,60)].finish)
    local result = {start=start,o=o,h=math.max(o,c),l=math.min(o,c),c=c,v=0,indicative=true}
    if not closeOnly then
        for t=start,finish-1,60 do
            local b = buildHour(a,p,t,false)
            result.h,result.l = math.max(result.h,b.h),math.min(result.l,b.l)
            result.v += b.v
        end
    end
    return result
end

-- Only interpolate missing two-minute slots. Subdivide the entire gap
-- deterministically, so panning never moves the known prices at either end.
local function gapPrice(a,left,right,lo,hi,t)
    if t<=left then return lo end
    if t>=right then return hi end
    local sigma = scaleFor(a)
    while right-left>2 do
        local mid = left + 2*math.floor((right-left)/4)
        local fraction = (mid-left)/(right-left)
        local volatility = sigma*math.sqrt(math.min(30,(right-left)/2)*fraction*(1-fraction))
        local z = noise(mix(mid+a.index*1000003))
        local value = (lo+(hi-lo)*fraction)*math.exp(volatility*z)
        if t==mid then return price(value) end
        if t<mid then right,hi=mid,value else left,lo=mid,value end
    end
    return price(lo)
end

function Market:candles(asset, frame, warmup, closeOnly, endMinute)
    local spec = Market.frames[frame]
    local history = asset.series[frame] or {}
    local step = spec.minutes
    local minute = self.gameMinute or 0
    local live = slot(minute,step)
    local last = live
    if endMinute then last = math.clamp(slot(endMinute,step),self:bounds(frame)) end
    local count = spec.count + (warmup or 0)
    local first = last - (count - 1) * step
    local oldest = Save.thaw(history[1])
    if (endMinute and last < live) or ((frame==1 or self.heads[frame+3*math.floor((asset.index-1)/107)]) and (not oldest or oldest.start>first)) then
        history = self:pastBars(asset,frame,first,last,history)
    end
    local anchor = asset.anchor or {minute = minute, mark = asset.mark}
    local out, index = table.create(count), 1
    local prior = anchor.mark
    local bar = Save.thaw(history[1])
    -- Earlier releases retained only a short window. Tie any missing
    -- prehistory to the oldest known open, never to today's live quote.
    if frame==1 and not bar and anchor.minute<first then
        anchor = {minute=live,mark=asset.mark}
        prior = asset.mark
    elseif (endMinute or frame==1) and bar and bar.start > anchor.minute + step and first < bar.start then
        anchor = {minute=bar.start, mark=bar.o}
        prior = bar.o
    end
    local path
    if first < anchor.minute then
        -- Keep the visible nine symbols warm without retaining a full
        -- month for every instrument scrolled past on the market screen.
        local cache = self.pathCache
        local old = table.find(cache,asset)
        if old then table.remove(cache,old) end
        table.insert(cache,asset)
        if #cache > 12 then
            local evicted = table.remove(cache,1)
            evicted.path = nil
        end
        path = prepare(asset,anchor,first)
    end
    local left = slot(anchor.minute,step)
    for start = first, last, step do
        while bar and bar.start < start do
            left = bar.start+step
            prior, index = bar.c, index + 1
            bar = Save.thaw(history[index])
        end
        if bar and bar.start == start then
            if start < anchor.minute then
                local prefix = synthetic(asset,path,start,anchor.minute,step,closeOnly)
                prefix.h,prefix.l = math.max(prefix.h,bar.h),math.min(prefix.l,bar.l)
                prefix.c,prefix.v = bar.c,prefix.v+bar.v
                out[#out+1] = prefix
            else
                out[#out + 1] = bar
            end
            left = bar.start+step
            prior, index = bar.c, index + 1
            bar = Save.thaw(history[index])
        elseif start < anchor.minute then
            out[#out+1] = synthetic(asset,path,start,math.min(start+step,anchor.minute),step,closeOnly)
        elseif frame==1 and start<live then
            local right = if bar then bar.start else live
            local target = if bar then bar.o else asset.mark
            local o = gapPrice(asset,left,right,prior,target,start)
            local c = gapPrice(asset,left,right,prior,target,start+2)
            local seed = mix(start+asset.index*101)
            local wick = math.max(1,math.round(o*scaleFor(asset)*(0.15+seed%61/100)))
            out[#out+1] = {start=start,o=o,c=c,h=price(math.max(o,c)+wick),
                l=price(math.min(o,c)-wick),v=4+seed%19+math.abs(c-o),indicative=true}
        else
            local mark = if start == live then asset.mark else prior
            out[#out + 1] = {start = start, o = prior, h = math.max(mark, prior), l = math.min(mark, prior),
                c = mark, v = 0, indicative = true}
        end
    end
    return out
end

-- Only use a recorded candle for the publication interval. Never infer
-- a price from the synthetic history drawn across gaps on the chart.
function Market:newsBar(item,asset)
    if item.archived or not item.minute then return nil end
    local start=slot(item.minute,self.frames[1].minutes)
    local bars=asset.series[1] or {}
    for i=#bars,1,-1 do
        local bar=Save.thaw(bars[i])
        if bar.start==start then return bar end
        if bar.start<start then break end
    end
    return nil
end

function Market:newsFilter(item)
    if not item or item.ticker then return nil end
    if item.category == "market" then return 1 end
    for i = 3,#self.filters do
        if Market.sectors[self.filters[i]] == item.category then return i end
    end
    return nil
end

function Market:filtered(filter)
    local list = {}
    for _, index in self.alphabetical do
        local a = self.assets[index]
        if not filter or filter == 1 or (filter == 2 and self.favorites[a.ticker])
            or a.sector == self.filters[filter] then table.insert(list, a.index) end
    end
    return list
end

function Market:news(category, key, args, outlet, archived, ticker)
    if args and (key=="impact_drop" or key=="rival_move" or key=="alert_hit" or key=="position_result") then
        ticker = args[1]
    end
    local item = {category = category, key = key, args = args, outlet = outlet, archived = archived}
    if self.symbols[ticker] then item.ticker = ticker end
    -- The array already orders ties. Never push simultaneous events into a future candle.
    item.minute = self.gameMinute
    self.variants[key] = (self.variants[key] or 0) % 2 + 1
    item.variant = self.variants[key]
    self.dirty = true
    table.insert(self.headlines, 1, item)
    if #self.headlines > 24 then
        table.remove(self.headlines)
    end
    self.revision += 1
    if self.economy.allNotices and not archived then self:queueNotice(item,0) end
    return item
end

-- Direction describes the event, not the net return of the entire candle.
function Market.eventDirection(h)
    if h.desk then return math.sign(h.amount) end
    if h.move then return math.sign(h.move) end
    if h.key=="impact_drop" then return -1 end
    if h.key=="rival_move" then return 1 end
    if h.key=="position_result" then return math.sign(h.args[3]) end
    if h.positive~=nil then return if h.positive then 1 else -1 end
    return 0
end

function Market:chartEvents(ticker,frame,start,finish,selected)
    local events={}
    local step=Market.frames[frame].minutes
    for _,h in self.headlines do
        if h.archived or h.ticker~=ticker or not h.minute or h.minute<start
            or h.minute>=finish+step or h.minute>(self.gameMinute or 0) then continue end
        local slot=h.minute-h.minute%step
        local sign=Market.eventDirection(h)
        local mark=events[slot]
        if not mark then
            mark={sign=sign,count=0}
            events[slot]=mark
        elseif mark.sign~=sign and sign~=0 then
            if mark.sign~=0 then mark.mixed=true end
            mark.sign=sign
        end
        if h.category=="dividends" then mark.income=true end
        mark.count+=1
        if h==selected then mark.selected=true end
    end
    local r=self.symbols[ticker] and self.symbols[ticker].dividend
    if r and r.last>0 and r.cut<=(self.gameMinute or 0) then
        local slot=r.cut-r.cut%step
        if slot>=start and slot<=finish then
            events[slot]=events[slot] or {sign=0,count=1}
            events[slot].ex=true
        end
    end
    return events
end

function Market:cycleNotices()
    local e=self.economy
    if e.muted then
        e.muted,e.expanded=false,false
    elseif e.allNotices then
        e.muted,e.expanded,e.allNotices=true,false,false
        table.clear(self.pendingAlerts)
        self.nextExtraNotice=nil
    elseif e.expanded then
        e.allNotices=true
    else
        e.expanded=true
    end
    self.dirty=true
end

-- A committed action stays in News even when the transient HUD queue is muted.
function Market:queueNotice(item, priority)
    if self.phoneBusy or self.economy.muted then return end
    if priority == 0 then
        if not item.ticker and not self.economy.expanded then return end
        priority = if self.favorites[item.ticker] then 1 else 0
        for _,p in self.positions do
            if p.ticker==item.ticker then priority=2 break end
        end
        if priority==0 and not self.economy.expanded then return end
    end
    local q = self.pendingAlerts
    for i=#q,1,-1 do
        local old=q[i]
        -- The producer can promote the same headline after news() returns.
        if old==item then
            priority=math.max(priority,old.priority)
            table.remove(q,i)
        elseif not self.economy.allNotices and old.ticker==item.ticker and old.category==item.category and old.key==item.key then
            item.grouped=(old.grouped or 1)+1
            table.remove(q,i)
        end
    end
    item.priority,item.expires=priority,self.clock+(if priority>=3 or self.economy.allNotices then 180 else 60)
    local i=#q+1
    while i>1 and (q[i-1].priority or 0)<priority do i-=1 end
    table.insert(q,i,item)
    local limit=if self.economy.allNotices then 24 else 12
    if #q>limit then table.remove(q) end
end

function Market:pnl(position)
    return Desk.pnl(position,self.symbols[position.ticker].mark,false)
end

-- Only committed orders should survive to the next market update. Saturate
-- gross turnover per instrument, independent of wealth and order splitting.
function Market:volumeFor(ticker, notional)
    local a=self.symbols[ticker]
    local depth=250000*a.size*a.size
    self.turnover[ticker]=math.min(12,(self.turnover[ticker] or 0)+notional/depth)
end

local function participation(m,a)
    local v=m.turnover[a.ticker]
    if not v then return 0,0 end
    m.turnover[a.ticker]=nil
    local share=v/(1+v)
    return math.round(35*share),share
end

function Market:logTrade(kind, amount, position)
    local p = position or {}
    if kind=="open" or kind=="close" then self:volumeFor(p.ticker,amount*p.leverage) end
    table.insert(self.ledger, {
        kind = kind, minute = self.gameMinute, amount = amount, ticker = p.ticker,
        side = p.side, leverage = p.leverage, mark = p.ticker and self.symbols[p.ticker].mark,
    })
    if #self.ledger > Save.maxTrades then table.remove(self.ledger, 1) end
end

-- A quick holding represents the sum of fractional units bought in Chart.
-- Replace the row so a failed bank/save transaction can restore its snapshot.
function Market:buyQuick(ticker, margin, reinvest)
    local asset = self.symbols[ticker]
    if not asset or not isInteger(margin, 1, math.min(self.cash, MONEY)) then return false end
    local index = #self.positions + 1
    local p = {ticker=ticker, side=1, leverage=1, stop=0, take=0, quick=true,
        margin=margin, opened=self.gameMinute, entry=asset.mark}
    for i, old in self.positions do
        if old.quick and old.ticker == ticker then
            if old.margin > MONEY - margin then return false end
            index = i
            p.margin += old.margin
            p.opened = old.opened
            p.id,p.realized,p.peak,p.trough=old.id,old.realized,old.peak,old.trough
            if old.entry ~= asset.mark then
                p.entry = p.margin / (old.margin / old.entry + margin / asset.mark)
            end
            break
        end
    end
    self.cash -= margin
    p.id=p.id or Book.id(self)
    p.realized,p.peak,p.trough,p.trail=p.realized or 0,p.peak or 0,p.trough or 0,0
    self.positions[index] = p
    Book.record(self,"open",p,-margin)
    if not reinvest then Book.sample(self) end
    self:logTrade("open", margin, p)
    self.revision += 1
    return true
end

function Market:open(ticker, side, margin, leverage, stop, take)
    local orders = 0
    for _, p in self.positions do
        if not p.quick then orders += 1 end
    end
    local asset = self.symbols[ticker]
    if not asset or (side ~= 1 and side ~= -1) or not LEVERAGE[leverage]
        or not isInteger(margin, 1, math.min(self.cash,MONEY)) or not isInteger(stop, 0, 95)
        or not isInteger(take, 0, Desk.maxTake(side, leverage)) or orders >= MAX_ORDERS then
        return false
    end
    self.cash -= margin
    table.insert(self.positions, {
        ticker = ticker, side = side, margin = margin, leverage = leverage,
        id=Book.id(self),realized=0,peak=0,trough=0,trail=0,
        opened = self.gameMinute, entry = asset.mark, stop = stop, take = take,
    })
    Book.record(self,"open",self.positions[#self.positions],-margin)
    Book.sample(self)
    self:logTrade("open", margin, self.positions[#self.positions])
    self.revision += 1
    return true
end

function Market:close(index, reason, liquidate, cause)
    local p = self.positions[index]
    if not p then return false end
    local pnl = if liquidate then -p.margin else self:pnl(p)
    local gross = p.margin + pnl
    if gross > MONEY - self.cash then return false end
    local credited = gross
    self.cash += credited
    self.realized = math.clamp(self.realized + credited - p.margin, -MONEY, MONEY)
    self:logTrade("close", credited, p)
    table.remove(self.positions, index)
    Desk.unlink(self,p.id)
    Book.realize(self,p,pnl,true,liquidate)
    local receipt=Book.record(self,if liquidate then "liquidation" else cause or "close",p,credited,pnl)
    Book.sample(self)
    local h = self:news(reason, "position_result", {p.ticker, if p.side == 1 then "long" else "short", credited - p.margin})
    if liquidate then
        local i=table.find(self.pendingAlerts,h)
        if i then table.remove(self.pendingAlerts,i) end
        Book.notify(self,receipt,reason,5)
    elseif reason=="stop_loss" or reason=="take_profit" then self:queueNotice(h,4) end
    return true
end

function Market:sweep(risk)
    local settled = false
    for i = #self.positions, 1, -1 do
        local p = self.positions[i]
        local mark=self.symbols[p.ticker].mark
        local cause=Desk.protect(p,mark)
        if (risk and p.leverage>=5) or (p.leverage>1 and self:pnl(p)<=-p.margin*0.95) then
            settled=self:close(i,risk or "liquidation",true) or settled
        elseif cause then
            settled=self:close(i,if cause=="tp" then "take_profit" else "stop_loss",false,cause) or settled
        end
    end
    settled=Desk.match(self) or settled
    if self.deskRevision~=self.revision then
        Book.sample(self)
        self.deskRevision=self.revision
    end
    for i = #self.alerts, 1, -1 do
        local alert = self.alerts[i]
        local mark = self.symbols[alert.ticker].mark
        if (alert.direction == 1 and mark >= alert.target) or (alert.direction == -1 and mark <= alert.target) then
            local item = self:news("price_alert", "alert_hit", {alert.ticker, mark})
            self:queueNotice(item,3)
            Book.record(self,"alert",alert,mark)
            table.remove(self.alerts, i)
            settled = true
        end
    end
    return settled
end

function Market:alert(ticker, target)
    local asset = self.symbols[ticker]
    if not asset or not isInteger(target, 1, LIMIT) or target == asset.mark or #self.alerts >= MAX_ALERTS then
        return false
    end
    for _, alert in self.alerts do
        if alert.ticker == ticker and alert.target == target then return false end
    end
    table.insert(self.alerts, {ticker = ticker, direction = if target > asset.mark then 1 else -1, target = target})
    Book.record(self,"placed",asset,target)
    return true
end

function Market:removeAlert(index)
    local alert=self.alerts[index]
    if not alert then return false end
    table.remove(self.alerts,index)
    Book.record(self,"cancel",alert,alert.target)
    return true
end

-- Only unprotected, unleveraged long lots belong to the chart shortcut.
function Market:holdings(ticker)
    local value, lots = 0, {}
    for i, p in self.positions do
        if p.ticker == ticker and p.side == 1 and p.leverage == 1 and p.stop == 0 and p.take == 0 and not p.be and not p.guard then
            value += p.margin + self:pnl(p)
            table.insert(lots, i)
        end
    end
    return value, lots
end

local function heldUnits(self,ticker)
    local _,lots=self:holdings(ticker)
    local units=0
    for _,i in lots do
        local p=self.positions[i]
        units+=p.margin/p.entry
    end
    return if math.abs(units-math.round(units))<1e-8 then math.round(units) else units
end

function Market:sellable(ticker)
    return math.floor(heldUnits(self,ticker))
end

-- Older quick purchases and reinvestments could hold fractional shares.
-- Settle just the remainder at the saved quote, preserving liquidation value
-- and realized + unrealized P&L. The normal BuckMe queue owns the cash.
function Market:settleFractionalShares()
    local changed=0
    for i=#self.positions,1,-1 do
        local p=self.positions[i]
        if not p.quick then continue end
        local units=p.margin/p.entry
        if math.abs(units-math.round(units))<1e-8 then continue end
        local whole=math.floor(units)
        local oldValue=p.margin+self:pnl(p)
        local basis=math.round(whole*p.entry)
        local credit=oldValue-whole*self.symbols[p.ticker].mark
        if credit<0 or credit>MONEY-self.cash then continue end
        self.cash+=credit
        local profit=credit-(p.margin-basis)
        self.realized=math.clamp(self.realized+profit,-MONEY,MONEY)
        Book.realize(self,p,profit,whole==0)
        Book.record(self,if whole==0 then "close" else "partial",p,credit,profit)
        if whole==0 then
            Desk.unlink(self,p.id)
            table.remove(self.positions,i)
        else
            p.realized=(p.realized or 0)+profit
            p.margin,p.entry=basis,basis/whole
        end
        self.dirty=true
        changed+=1
    end
    if changed>0 then Book.sample(self) end
    return changed
end

-- FIFO. Settle differences in liquidation value to conserve cents.
function Market:sale(ticker, units, execute)
    local available=heldUnits(self,ticker)
    if not isInteger(units,1,available) then return 0,false end
    local total,lots=self:holdings(ticker)
    if units==available then
        if execute then
            if total>MONEY-self.cash then return 0,false end
            for i=#lots,1,-1 do
                if not self:close(lots[i],"market_closed",false) then return 0,false end
            end
        end
        return total,true
    end
    local credit,basis,remove=0,0,0
    local rest
    for _,i in lots do
        if units<1e-8 then break end
        local p=self.positions[i]
        local held=p.margin/p.entry
        local left=held-units
        local value=p.margin+self:pnl(p)
        local cost=p.margin
        if left>1e-8 then
            rest=table.clone(p)
            rest.margin=math.max(1,math.round(left*p.entry))
            rest.entry=rest.margin/left
            if rest.entry<1 or rest.entry>LIMIT then return 0,false end
            value-=rest.margin+self:pnl(rest)
            cost-=rest.margin
        else remove+=1 end
        credit+=value
        basis+=cost
        units-=held
    end
    if credit<=0 or credit>MONEY-self.cash then return credit,false end
    if execute then
        self:logTrade("close",credit,self.positions[lots[1]])
        for j=1,remove do
            local sold=self.positions[lots[j]]
            local profit=self:pnl(sold)
            Book.realize(self,sold,profit,true)
            Book.record(self,"close",sold,sold.margin+profit,profit)
            Desk.unlink(self,sold.id)
        end
        if rest then
            local old=self.positions[lots[remove+1]]
            local profit=self:pnl(old)-self:pnl(rest)
            rest.realized=(old.realized or 0)+profit
            rest.notional=nil
            Book.realize(self,old,profit,false)
            Book.record(self,"partial",old,old.margin-rest.margin+profit,profit)
            self.positions[lots[remove+1]]=rest
        end
        for i=remove,1,-1 do table.remove(self.positions,lots[i]) end
        self.cash+=credit
        self.realized=math.clamp(self.realized+credit-basis,-MONEY,MONEY)
        self:news("partial_sale","position_result",{ticker,"long",credit-basis})
        Book.sample(self)
    end
    return credit,true
end

function Market:disruption(group, region, severity, id, key, action)
    if not id or self.seen[id] or not (severity>0 and severity<=1) then return false end
    local weight,incident=Economy.start(self,group,nil,region,severity,action)
    if not weight then return false end
    self.seen[id]=self.clock
    local category=({carLoot="Insurance",delivery="Logistics",cargoLoot="Logistics",air="Transport",port="Logistics",industry="Consumer"})[group] or group
    local h=self:news(Market.sectors[category] or "market",key,nil,region)
    incident.cause=h
    h.positive=false
    self:queueNotice(h,if action or severity>=0.55 then 2 else 0)
    return true
end

-- Phi^-1(0.999) places 0.1% of draws above a one-for-one gain.
local RIVAL_MEAN = 2 / 3
local RIVAL_SIGMA = (1 - RIVAL_MEAN) / 3.090232306167813
function Market:rivalRatio()
    -- Fixed two-draw Box-Muller, independent of the tick generator's spare.
    local u = math.max(self.random(), 2^-53)
    local z = math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * self.random())
    return math.max(0, RIVAL_MEAN + RIVAL_SIGMA * z)
end

local function recordShock(m,asset,change)
    local old = asset.mark
    local volume = 8500 * math.abs(change)
    recordMark(asset,m.gameMinute,price(old*(1+change)),math.round(volume))
    if asset.digitalWeight then
        local d=m.symbols.LDX
        local exact=math.clamp((d.mark+d.fraction)*(asset.mark/old)^asset.digitalWeight,1,LIMIT)
        recordMark(d,m.gameMinute,price(exact),math.round(volume*asset.digitalWeight))
        d.fraction=exact-d.mark
    end
end

-- Recreate the same irregular weights after a save without consuming tick RNG.
local function demandWeight(c,i)
    local seed=math.floor(c.capture*1000000000)+i*2654435761
    local u=mix(seed)/4294967296
    -- Keep the original schedule for partially settled V8 saves.
    if c.front then
        return (0.55+u)*math.exp(-3*(i-1)/c.bars)
    end
    return (0.18+u*u)*(1.4-0.8*(i-1)/(c.bars-1))
end

local function applyDemand(m,a,gain,part)
    -- Add the event in log-return space. Never overwrite a live market price.
    local old=a.mark+a.fraction
    local exact=math.clamp(old*math.exp(math.log(1+gain)*part),1,LIMIT)
    recordShock(m,a,exact/a.mark-1)
    a.fraction=exact-a.mark
end

function Market:advanceDemand(only)
    for _,c in self.economy.cases do
        if only and only~=c then continue end
        if not c.bars or c.paid>=c.bars then continue end
        local sum=0
        for i=1,c.bars do sum+=demandWeight(c,i) end
        c.paid+=1
        local part=demandWeight(c,c.paid)/sum
        if c.winner then
            applyDemand(self,self.symbols[c.winner],c.gain,part)
        else
            for _,a in self.assets do
                if a.ticker~=c.ticker and a.sector==c.group and not a.basket then
                    local reach=Economy.exposure(a.ticker,c.region)
                    applyDemand(self,a,c.gain*(0.4+0.6*reach),part)
                end
            end
        end
        self.dirty=true
    end
end

function Market:impact(ticker, severity, source, eventId, event, outlet, region, action, cause)
    local asset = self.symbols[ticker]
    if not asset or asset.basket or asset.sector=="Crypto" or type(severity)~="number" or not (severity>0 and severity<=1)
        or not eventId or self.seen[eventId] or self.clock - asset.impactAt < 30 then return false end
    for _,c in self.economy.cases do
        if c.pending and c.ticker==ticker then return false end
    end
    local weight,incident=Economy.start(self,asset.sector,ticker,region,severity,action)
    if not weight then return false end
    incident.cause=cause
    self.seen[eventId],asset.impactAt = self.clock,self.clock
    -- Story Flow owns its headline and timing. Other player incidents wait
    -- for the in-game clock, including while the phone is closed.
    if action and self.gameMinute and source~="bank_robbery" then
        incident.pending={left=2+math.min(3,math.floor(self.random()*4)),severity=severity,
            source=source,event=event,outlet=outlet}
    else
        self:publishImpact(incident,severity,source,event,outlet)
    end
    return true
end

function Market:publishImpact(incident,severity,source,event,outlet)
    local ticker,action=incident.ticker,incident.action
    local asset=self.symbols[ticker]
    local weight=if action then incident.strength/(2-severity) else incident.strength
    -- An impaired business has less remaining value exposed to a second loss.
    local unpriced = math.clamp((asset.mark/asset.base-0.42)/0.55,0.03,1)
    -- Price the immediate surprise separately from physical damage.
    -- Amplify localized surprises more than already severe losses.
    local response = weight / math.sqrt(severity)
    if action then
        local premium = if source=="fleet_loss" and ticker~="FGX" then 1.4 else 1.85-0.50*severity
        response *= premium
    end
    local shock = math.min(0.08,IMPACT[asset.size]*response*unpriced*(1+0.30*(self.random()-self.random())))
    if action then shock *= Economy.actionScale end
    self.historyCache=nil
    local old = asset.mark
    recordShock(self,asset,-shock)
    local drop = (old-asset.mark)/old
    outlet=outlet or incident.region
    if event then incident.cause=self:news("world",event,nil,outlet,false,ticker) end
    if drop > 0 then
        local h=self:news(source,"impact_drop",{ticker,drop*100},outlet)
        h.cause=incident.cause
        incident.cause=incident.cause or h
        if action and (incident.due or source~="fleet_loss") then
            local gain
            if incident.due then
                incident.due = self.gameMinute or 0
                if Economy.captureRival(self,incident,asset) then gain=drop*self:rivalRatio() end
            else
                -- Independent outlets divert a small fraction to each local brand.
                gain=math.min(0.012,drop*0.08)
            end
            if gain then
                -- Sum of two uniform 0..3 draws: triangular, centered on seven.
                local function draw() return math.min(3,math.floor(self.random()*4)) end
                incident.front=true
                incident.bars,incident.paid,incident.gain=4+draw()+draw(),0,gain
            end
        end
        -- Story Flow has already queued its own headline for this robbery.
        if source~="bank_robbery" then self:queueNotice(h,if action or drop>=0.035 then 2 else 0) end
    end
    self.crime=math.min(1,self.crime+0.08*weight)
    return true
end

-- Marsaglia polar transform. Keep the spare draw local to this market.
local function normal(m)
    if m.spare then
        local z = m.spare
        m.spare = nil
        return z
    end
    local x, y, r
    repeat
        x, y = 2 * m.random() - 1, 2 * m.random() - 1
        r = x*x + y*y
    until r > 0 and r < 1
    local scale = math.sqrt(-2 * math.log(r) / r)
    m.spare = y * scale
    return x * scale
end

-- Test the previous half hour, excluding the candle still being formed.
-- Weak approaches fade. Strong moves through a level attract follow-through.
local function pressure(a, minute, sigma, flow)
    local bars = a.series[1]
    if not bars or not minute then return 0 end
    local low, high, count = LIMIT, 0, 0
    for i = #bars, 1, -1 do
        local b = bars[i]
        local start, l, h
        if type(b) == "string" then start, l, h = string.unpack("<I4I4I4", b)
        else start, l, h = b.start, b.l, b.h end
        if start < minute - 31 then break end
        local r=a.dividend
        if r and r.last>0 and start<r.cut then
            if start+2>r.cut then continue end
            l-=r.last
            h-=r.last
        end
        if start + 2 <= minute then
            low, high, count = math.min(low, l), math.max(high, h), count + 1
        end
    end
    local width = math.max(1, a.mark * sigma)
    if count < 4 or high - low < 3 * width then return 0 end
    local direction = if a.mark > (low + high) / 2 then 1 else -1
    local distance = (if direction == 1 then high - a.mark else a.mark - low) / width
    if distance < 0 or distance > 1.5 then return 0 end
    if direction * flow > distance + 0.65 then return direction * 0.32 end
    return -direction * 0.18 * (1 - distance / 1.5)
end

-- Economic bulletins describe the observed return, never a second price impact.
-- Cause selection uses a separate deterministic draw and cannot affect the tape.
function Market:bulletin(category, ticker, shock, change, scope, seed)
    if shock*change <= 0 or math.abs(change)<0.005 then return end
    local first = scope + (if shock>0 then 1 else 7)
    local key = "econ_" .. (first + mix(self.tickIndex*257+seed)%6)
    if self.headlines[1] and self.headlines[1].key==key then
        key = "econ_" .. (first + (mix(self.tickIndex*257+seed)%6+1)%6)
    end
    local h = self:news(category,key,nil,nil,false,ticker)
    h.move = change
    self:queueNotice(h,if category=="market" and math.abs(change)>=0.4 then 2 else 0)
end

function Market:tick(dt, hour, heat)
    self.clock += dt
    if math.floor(self.clock / 2) <= self.tickIndex then return false end
    local elapsed=math.min(10,(math.floor(self.clock/2)-self.tickIndex)*2)
    self.tickIndex = math.floor(self.clock / 2)
    self.historyCache=nil
    if not self.economy.seed then self.economy.seed=math.floor(self.random()*1000000000)+1 end
    Economy.step(self,elapsed)
    self.crime *= 0.98
    -- Rare common shocks affect a whole market or sector in the same tick.
    local systemic = if self.random()<0.0008 then normal(self)*3.2 else 0
    local market, sectors = normal(self)+systemic, {}
    local groups,total = {},0
    local basketReturn,basketVolume=0,0
    for _, a in self.assets do
        if a.basket then
            local extra=participation(self,a)
            local exact=math.clamp((a.mark+a.fraction)*math.exp(basketReturn),1,LIMIT)
            recordMark(a,self.gameMinute,price(exact),math.round(basketVolume)+extra)
            a.fraction=exact-a.mark
            continue
        end
        local crypto = a.sector == "Crypto"
        local sector = sectors[a.sector]
        if not sector then
            sector = normal(self)
            if self.random()<0.0015 then
                local impulse = normal(self)*3
                sector += impulse
                groups[a.sector] = {shock=impulse,sum=0,count=0,id=a.sectorId}
            end
            sectors[a.sector] = sector
        end
        local adjustment, sensitivity = Economy.price(self,a,elapsed)
        local beta = if crypto then 0.10 else 0.39 + 0.12*(sensitivity-0.86) - 0.04*self.economy.confidence
        local shock = beta * market + 0.45 * sector + math.sqrt(1 - beta*beta - 0.45^2) * normal(self)
        local activity = session(hour,crypto)
        local scale = scaleFor(a)*activity*(if crypto then 1+0.15*heat+self.crime else 1)
        local sigma = scale * math.sqrt(a.variance)
        local jump = if self.random() < 0.002 then normal(self) * 4 else 0
        local flow = shock + jump + a.trend
        local level = pressure(a, self.gameMinute, sigma, flow)
        -- Persistent order flow and conditional variance, in standardized units.
        a.trend = math.clamp(0.974 * a.trend + 0.023 * normal(self) + 0.012 * shock + 0.12 * level, -0.45, 0.45)
        -- Downside surprises increase subsequent risk more than gains.
        local surprise = shock+jump
        local weight = if surprise<0 then 0.078 else 0.05
        a.variance = math.clamp(0.024 + a.variance * (0.91 + weight * surprise^2), 0.3, 8)
        -- Amplify only the unpredictable innovation, never the trend or the
        -- order direction. No self-induced guaranteed profit on reversal.
        local extra,share=participation(self,a)
        local change = sigma * (flow + level + 0.12*share*shock) - 0.5 * sigma^2 + adjustment
        local exact = math.clamp((a.mark + a.fraction) * math.exp(change), 1, LIMIT)
        local volume = math.round((4 + 3 * a.size) * activity * (1 + math.abs(change) / scaleFor(a)) * (0.5 + self.random()))
        local previous = a.mark
        volume+=extra
        recordMark(a, self.gameMinute, price(exact), volume)
        if a.digitalWeight then
            basketReturn+=a.digitalWeight*math.log(a.mark/previous)
            basketVolume+=a.digitalWeight*volume
        end
        local realized = 100*(a.mark-previous)/previous
        total += realized
        local group = groups[a.sector]
        if group then
            group.sum += realized
            group.count += 1
        end
        -- Only headline exceptional single-name jumps across individual symbols.
        if math.abs(jump)>=6 then
            local scope = if crypto or a.sector=="Sector Index" then 12 else 0
            self:bulletin(Market.sectors[a.sector],a.ticker,jump,realized,scope,a.index)
        end
        a.fraction = exact - a.mark
    end
    for sector,g in groups do
        self:bulletin(Market.sectors[sector],nil,g.shock,g.sum/g.count,12,200+g.id)
    end
    if systemic~=0 then self:bulletin("market",nil,systemic,total/(#self.assets-(if self.symbols.LDX then 1 else 0)),24,255) end
    if self.tickIndex % 30 == 0 then
        for id, t in self.seen do
            if self.clock - t > 180 then self.seen[id] = nil end
        end
    end
    self.revision += 1
    return true
end

function Market:portfolio(hideExtendedTake)
    local lines = {string.format("LX1 %.0f %.0f %d", self.cash, self.realized, math.floor(self.clock))}
    for frame = 1,6 do
        local head = self.heads[frame]
        if head then table.insert(lines,string.format("H %d %u %u",frame,head[1],head[2])) end
    end
    for _, a in self.assets do
        if self.favorites[a.ticker] then lines[#lines + 1] = "F " .. a.ticker end
        lines[#lines + 1] = string.format("Q %s %d %d", a.ticker, a.mark, math.floor(a.impactAt))
    end
    for _, p in self.positions do
        local take = if hideExtendedTake and (p.take or 0) > 95 then 0 else p.take
        lines[#lines + 1] = string.format(if p.quick then "B %s %d %.0f %d %.17g %d %d" else "P %s %d %.0f %d %.17g %d %d",
            p.ticker, p.side, p.margin, p.leverage, p.entry, p.stop, take)
    end
    for _, a in self.alerts do
        lines[#lines + 1] = string.format("A %s %d %d", a.ticker, a.direction, a.target)
    end
    return table.concat(lines, "\n")
end

function Market:readPortfolio(payload)
    if type(payload) ~= "string" or #payload > 16384 then return false end
    local lines = string.split(payload, "\n")
    local header, cash, realized, clock = string.match(lines[1], "^(LX1) (%d+) (%-?%d+) (%d+)$")
    cash, realized, clock = tonumber(cash), tonumber(realized), tonumber(clock)
    if not header or not isInteger(cash, 0, MONEY) or not isInteger(realized, -MONEY, MONEY)
        or not isInteger(clock, 0, 2147483647) then return false end
    local quick, orders = {}, 0
    local restored, positions, alerts, favorites = {}, {}, {}, {}
    for i = 2, #lines do
        local f = string.split(lines[i], " ")
        if f[1] == "H" then
            local frame,id,hash = tonumber(f[2]),tonumber(f[3]),tonumber(f[4])
            if #f ~= 4 or not isInteger(frame,1,6) or self.heads[frame]
                or not isInteger(id,1,4294967295) or not isInteger(hash,0,4294967295) then return false end
            self.heads[frame] = {id,hash}
            continue
        end
        local a = self.symbols[f[2]]
        if not a then return false end
        local x, y, z, u, v, w = tonumber(f[3]), tonumber(f[4]), tonumber(f[5]),
            tonumber(f[6]), tonumber(f[7]), tonumber(f[8])
        if f[1] == "F" and #f == 2 and not favorites[a.ticker] then
            favorites[a.ticker] = true
        elseif f[1] == "Q" and #f == 4 and not restored[a.ticker]
            and isInteger(x, 1, LIMIT) and isInteger(y, -120, clock) then
            restored[a.ticker] = {x, y}
        elseif f[1] == "B" and #f == 8 and not quick[a.ticker] and x == 1 and z == 1 and v == 0 and w == 0
            and isInteger(y, 1, MONEY) and u and u >= 1 and u <= LIMIT then
            quick[a.ticker] = true
            table.insert(positions, {ticker=a.ticker, side=1, margin=y, leverage=1, entry=u, stop=0, take=0, quick=true})
        elseif f[1] == "P" and #f == 8 and orders < MAX_ORDERS and (x == 1 or x == -1)
            and isInteger(y, 1, MONEY) and LEVERAGE[z] and (u and u>=1 and u<=LIMIT)
            and isInteger(v, 0, 95) and isInteger(w, 0, if x == 1 then Desk.MAX_TAKE else Desk.maxTake(-1, 10)) then
            orders += 1
            positions[#positions + 1] = {ticker = a.ticker, side = x, margin = y, leverage = z, entry = u, stop = v, take = w}
        elseif f[1] == "A" and #f == 4 and #alerts < MAX_ALERTS and (x == 1 or x == -1) and isInteger(y, 1, LIMIT) then
            alerts[#alerts + 1] = {ticker = a.ticker, direction = x, target = y}
        else
            return false
        end
    end
    for _, a in self.assets do
        local quote = restored[a.ticker]
        if quote then a.mark, a.impactAt = quote[1], quote[2] end
    end
    self.cash, self.realized, self.clock = cash, realized, clock
    self.positions, self.alerts, self.favorites = positions, alerts, favorites
    self.tickIndex = math.floor(clock / 2)
    self.revision += 1
    return true
end

function Market:encode()
    return Save.encode(self)
end

function Market:decode(payload,snapshots)
    local candidate = Market.new(self.catalog, self.random)
    local ok, err = pcall(Save.restore, candidate, payload)
    if not ok then return false, err end
    -- External data can supply bars only, never balances or trading state.
    if snapshots and payload:sub(1,3)=="LX6" then
        local hit,full=pcall(snapshots,payload)
        if hit and type(full)=="string" and #full>#payload and #full<=65536 then
            local extra=Market.new(self.catalog,self.random)
            local valid,last=pcall(Save.restore,extra,full)
            if valid and last==err and full:sub(16,last)==payload:sub(16,last) then
                for i,a in candidate.assets do a.series=extra.assets[i].series end
            end
        end
    end
    candidate.snapshots=snapshots
    candidate.archive = self.archive
    candidate.revision = self.revision + 1
    table.clear(self)
    for k, v in candidate do self[k] = v end
    return true
end

return Market
