-- All exposures and durations here are LX design data. One case owns its
-- full path. Only world observations can start cases, never derived news.
local Economy = {actionScale=3}
local Dividends = require("lx_dividends")
local sites = require("lx_sites")
local regions, shares, totals = {}, {}, {}
for _, s in sites do
    local ticker, region = s[3], s[5]
    if region == "" or s[4] == "till" then continue end
    regions[region] = true
    local r = shares[ticker] or {}
    r[region] = (r[region] or 0) + 1
    shares[ticker] = r
    totals[ticker] = (totals[ticker] or 0) + 1
end
function Economy.hasSite(ticker,area)
    return shares[ticker] and shares[ticker][area]~=nil
end

function Economy.location(h)
    if not h.outlet or h.key=="external" or h.key:match("^story_") then return nil end
    local area=h.outlet:match(" / (.+)$") or h.outlet
    if regions[area] then return area end
    return nil
end

function Economy.exposure(ticker, region)
    if not region or region == "" then return 1 end
    local r = shares[ticker]
    return if r then 0.14 + 0.86 * math.sqrt((r[region] or 0) / totals[ticker]) else 0.30
end

local proxies = {FGX="Fuel",MRX="Fuel",FDX="Food",CVX="Retail",RTX="Retail",
    JWX="Retail",CLX="Retail",TCX="Technology",PNX="Retail",AVX="Automotive"}
-- First hop = margins or transferred demand. Second hop = downstream
-- distribution, imports, insurance or credit risk. A positive sign is a gain.
-- Named districts verified against LeonidaPedia mapdata interiors-work.
local hubs = {VCIA="air",["Bobcat Key"]="air",["Wild Hog Point"]="air",
    ["Port Vice City"]="port",["Gloriana Key"]="industry"}
for name in hubs do regions[name]=true end
local paths = {
    air={{Transport=-0.85,Hospitality=-0.54,Logistics=-0.42,Insurance=-0.33},{Retail=-0.24,Food=-0.18}},
    port={{Logistics=-0.91,Transport=-0.53,Fuel=-0.41,Insurance=-0.26},{Retail=-0.36,Automotive=-0.32,Food=-0.29}},
    industry={{Consumer=-0.57,Food=-0.48,Beverages=-0.55,Insurance=-0.31},{Retail=-0.23,Hospitality=-0.18}},
    Fuel = {{Logistics=-0.62, Transport=-0.55, Insurance=-0.17}, {Food=-0.27,Retail=-0.22,Beverages=-0.20,Automotive=-0.12}},
    Logistics = {{Retail=-0.47,Food=-0.42,Beverages=-0.33,Technology=-0.25}, {Consumer=-0.22,Automotive=-0.21,Banking=-0.09}},
    Banking = {{Security=0.40,Insurance=-0.35}, {Retail=-0.18,Consumer=-0.17,Automotive=-0.21}},
    Security = {{Banking=-0.38,Insurance=-0.31}, {Retail=-0.15}},
    Hospitality = {{Food=-0.42,Transport=-0.32}, {Beverages=-0.20}},
    Transport = {{Hospitality=-0.38,Logistics=-0.33,Insurance=-0.28}, {Retail=-0.21,Food=-0.19}},
    Food = {{Beverages=-0.38,Logistics=-0.21}, {Consumer=-0.12}},
    Retail = {{Security=0.24,Insurance=-0.33,Consumer=-0.26}, {Logistics=-0.19,Banking=-0.09}},
    Automotive = {{Insurance=-0.33,Logistics=-0.21}, {Banking=-0.11}},
    Beverages = {{Food=-0.35,Retail=-0.23}, {Hospitality=-0.14}},
    Consumer = {{Retail=-0.38}, {Logistics=-0.22}},
    Technology = {{Retail=-0.29}, {Consumer=-0.16}},
    carLoot={{Insurance=-0.45,Security=0.26},{Transport=-0.10}},
    cargoLoot={{Logistics=-0.72,Security=0.28,Insurance=-0.38},{Retail=-0.18,Transport=-0.14}},
    storm = {{Transport=-0.65,Hospitality=-0.58,Insurance=-0.52,Logistics=-0.39}, {Food=-0.22,Retail=-0.25}},
    pursuit = {{Transport=-0.46,Security=0.24}, {Logistics=-0.14}},
}
paths.delivery=paths.Logistics
-- Pre-r25 saves can carry live cases and awards from the previous rival graph.
Economy.previousSector={CEL="Logistics",SHR="Hospitality",CRW="Security",ALC="Retail",GHD="Consumer",FTU="Consumer",BKM="Technology",MRB="Retail"}
local retired={}
for _,pair in {"CEL:GP","GP:CEL","SHR:STR","STR:SHR","GRP:CRW","CRW:GRP","ALC:LCH","LCH:ALC","GHD:TCX","FTU:CLX","NOL:FTU","BOX:CEL","BKM:LFI","KRP:ALC","KRO:FTU","MRB:KRP","PPC:MRB","PHT:GHD","SCP:FTU","VST:SHR","WHZ:BKM","YHT:SHR"} do retired[pair]=true end
local supplier = {BSH="ECL",CLK="SPK",TFS="GP",LTD="SHR",GP="GLO",CEL="BOX",RME="LTD",SCO="RON",
    -- Simulated supply contracts. A category purchase never identifies a store.
    FDX="KWD",CVX="PHT",RTX="BOX",CLX="ERI",TCX="WHZ",AVX="BLG",
    APS="ERI",AZG="KWD",BKR="ALC",BLG="RON",BLT="WHZ",BOX="LTD",
    BVS="WHZ",BKM="WHZ",BUN="FIZ",CHY="JNK",CPP="KWD",CHH="ZST",
    EUR="BLG",ERI="BOX",FIZ="ALC",FFM="WHZ",FLY="PSC",HNK="JLS",
    JLS="KWD",JNK="BOX",KWD="GLO",KRP="BLG",KRO="BLG",MRB="BOX",
    PPC="KWD",PHT="BOX",PSC="KWD",SCP="BLG",SSN="BOX",SNP="WHZ",
    SUB="SSN",TTM="KWD",VST="FFM",WHZ="GP",YHT="BVS",ZST="KWD",
    SHR="GLO",STR="BOX",WZL="WHZ",MGM="WHZ",LCH="SCP",FTU="BLG",
    HTB="JLS",PWE="FIZ",TKB="ZST",POL="JNK",BNM="KWD",ALC="BOX",CRW="BLG",
}
-- One issuer follow-up per disruption, using the existing persisted stage.
local exposure={
    air={FLY=-1,PSC=-0.94,VST=-0.65,YHT=-0.69},
    port={BLG=-1,KWD=-0.85,BOX=-0.72,KRP=-0.49,EUR=-0.47},
    industry={PHT=-0.76,FIZ=-0.70,AZG=-0.64,KWD=-0.46},
    storm={YHT=-0.83,VST=-0.77,FLY=-0.81,PSC=-0.44,WHZ=-0.31},
    delivery={SHR=-0.95,GP=-0.74,BOX=-0.74,KWD=-0.50},
    cargoLoot={SHR=-0.81,KWD=-0.89,BOX=-0.83,BLG=-0.77,BVS=0.38},
    carLoot={BVS=0.36},pursuit={BVS=0.32,BOX=-0.19},
}
local lead={delivery="SHR",air="FLY",port="BLG",industry="PHT",storm="YHT",cargoLoot="KWD"}
local function affected(c)
    if c.group=="storm" and hubs[c.region] then return hubs[c.region] end
    return c.group
end
-- Store a bounded demand impulse, never cash. One active cohort per symbol.
function Economy.spend(m,ticker,region,amount)
    local a=m.symbols[ticker]
    if not a or not (amount>=1 and amount<=500) or a.sector=="Banking" or a.sector=="Crypto" then return false end
    local cases=m.economy.cases
    local strength=0.04+math.sqrt(amount/500)*0.17
    local active=0
    for _,c in cases do
        if c.group~="demand" then continue end
        active+=1
        if c.ticker~=ticker then continue end
        if m.clock-c.start<25 or c.stage==0 or c.stage>=3 or c.region~=region then return false end
        -- At most three independent observations. A later visit cannot reset decay.
        if m.clock-c.start<25*(c.stage+1) then return false end
        c.stage+=1
        c.strength=math.min(0.38,c.strength+strength/c.stage)
        m.dirty=true
        return true
    end
    if active>=6 or #cases>=28 then return false end
    table.insert(cases,{group="demand",ticker=ticker,region=if regions[region] then region else nil,
        start=m.clock,lag=16+math.floor(m.random()*25),strength=strength,stage=0,
        capacity=1,stock=1,capture=m.random(),reach=m.random()})
    m.dirty=true
    return true
end

-- One company-specific development per operating cycle. Independent stream:
-- reading the report never changes market RNG, event timing or quotes.
local metrics={"capacity","inventory","op_sales","op_cost","op_credit"}
local channels={{1,2},{1,3},{1,4},{1,5},{2,3},{2,4},{2,5},{3,4},{3,5},{4,5}}
local drivers={3,4,4,3,1,3,4,4,4,1,5,3,2,3,5,4,1,2,2,3,5,4,1,3}
local sensitive={Fuel=2,Food=2,Retail=3,Consumer=3,Automotive=1,Beverages=2,Technology=1}
local weights={0.19,0.12,0.23,0.17,0.09}
local service={Banking=5,Security=1,Insurance=5,Transport=4,Logistics=1,Hospitality=3,Media=3}
local serviceCauses={1,2,3,5,6,7,8,9,11,12,15,17,18,20,21,23}
local servicePairs={2,3,4,8,9,10}
local function cycle(m,a)
    local focus=sensitive[a.sector] or service[a.sector]
    if not focus or not m.economy.seed then return end
    local base=m.economy.seed+a.index*7919
    local period=240+base%121
    local age=(m.clock+base%period)%period
    local index=math.floor((m.clock+base%period)/period)
    local d=a.development
    if not d or d.index~=index or d.base~=base then
        local x=(base+index*104729)%2147483647
        x=bit32.bxor(x,bit32.lshift(x,13))
        x=bit32.bxor(x,bit32.rshift(x,17))
        x=bit32.bxor(x,bit32.lshift(x,5))
        local function roll()
            x=x*48271%2147483647
            return x
        end
        local svc=service[a.sector]
        local cause=if svc then serviceCauses[1+roll()%#serviceCauses] else 1+roll()%24
        local profile=if svc then servicePairs[1+roll()%#servicePairs] else 1+roll()%10
        local good=(cause-1)%12<6
        local scale=(if good then 1 else -1)*(0.035+roll()%60/1000)*(1.1-0.06*a.size)
        local function effect(id)
            return scale*(if id==drivers[cause] then 1.35 else 1)*(if id==focus then 1.15 else 1)
        end
        local pair=channels[profile]
        d={index=index,base=base,cause=cause,pair=profile,positive=good,
            key=if cause<=12 then "econ_"..cause else "op_"..(cause-12),
            primary=effect(pair[1]),secondary=effect(pair[2])}
        a.development=d
    end
    local first,second=channels[d.pair][1],channels[d.pair][2]
    local fade=math.min(1,age/28,(period-age)/60)
    local left=d.primary*fade
    local right=d.secondary*fade*math.clamp((age-25)/42,0,1)
    d[first],d[second]=left,right
    d.pressure=left*weights[first]+right*weights[second]
    return d
end
function Economy.development(m,a,l)
    local d=cycle(m,a)
    if not d then return end
    local labels={}
    for _,i in channels[d.pair] do
        local n=d[i]*(if i==4 then -1 else 1)
        if math.abs(n)>=0.0005 then table.insert(labels,l:t(metrics[i]).." "..l:percent(100*n,1,true)) end
    end
    if #labels>0 then return l:t(d.key),table.concat(labels,"   "),d.positive end
end

function Economy.snapshot(m,a)
    local result={capacity=1,stock=1,demand=0,supplier=supplier[a.ticker],customers={}}
    for _,b in m.assets do
        if supplier[b.ticker]==a.ticker then table.insert(result.customers,b.ticker) end
    end
    local recent=-1
    for _,c in m.economy.cases do
        if c.pending then continue end
        local direct=c.ticker==a.ticker
        if direct and c.group=="demand" then result.demand=c.strength*c.capacity
        elseif direct then
            result.capacity*=1-c.strength*c.capacity
            result.stock=math.min(result.stock,c.stock)
        end
        if c.action and c.links and c.links[a.index] and (c.group=="carLoot" or c.group=="cargoLoot")
            and c.start>(result.lootAt or -1) then
            result.lootAt,result.lootKey=c.start,if c.group=="carLoot" then "live_car" else "live_cargo"
        end
        if (direct or (c.links and c.links[a.index])) and c.region and c.start>recent then
            result.region,recent=c.region,c.start
        end
    end
    local d=cycle(m,a)
    if d then
        result.capacity=math.clamp(result.capacity*(1+(d[1] or 0)),0,1.2)
        result.stock=math.clamp(result.stock*(1+(d[2] or 0)),0,1.2)
        result.demand+=(d[3] or 0)
    end
    return result
end

local function sector(a) return proxies[a.ticker] or a.sector end
local MAX = 32
function Economy.new()
    return {cases={}, confidence=0, regime=0, nextCycle=0, muted=false, expanded=false, allNotices=false, weatherAt=0, pursuitAt=0}
end

-- Exponential memory over independent hits, with a hard floor on interval.
function Economy.start(m, name, ticker, region, severity, action)
    local e = m.economy
    local a = m.symbols[ticker]
    local group = if a then sector(a) else name
    if not paths[group] and not a then return nil end
    if region == "" or not regions[region] then region = nil end
    local load = 0
    for _, c in e.cases do
        if c.group == group then
            if c.ticker == ticker and m.clock - c.start < 30 then return nil end
            -- A small loss consumes less remaining exposure than a major outage.
            local overlap = if action then 0.48 + 0.52*c.strength else 1
            load += (if c.ticker == ticker then 1 else 0.33) * c.capacity * overlap
        end
    end
    if #e.cases >= MAX then return nil end
    local weight = severity / (1 + 1.8 * load)
    if weight < 0.018 then return nil end
    local c = {action=action==true, group=group, ticker=ticker, region=region, start=m.clock,
        -- The disruption lasts beyond the initial repricing. Store the
        -- effective strength once so reloads cannot reapply the boost.
        strength=if action then weight * (2 - severity) else weight, capacity=1, stock=1, lag=16+math.floor(m.random()*25),
        stage=0, capture=m.random(), reach=m.random()}
    if a and #a.rivals>0 then
        c.due=if m.gameMinute then m.gameMinute+3+math.min(2,math.floor(c.capture*3)) else 0
    end
    table.insert(e.cases,c)
    m.dirty = true
    return weight,c
end

local function report(m,c,key,group,ticker,positive)
    local category = m.sectors[group] or "market"
    local h = m:news(category,key,nil,c.region,false,ticker)
    h.cause=c.cause
    if key=="live_demand" then c.cause=h end
    h.origin, h.positive = c.ticker, positive == true
    m:queueNotice(h,if c.strength >= 0.55 and c.stage == 1 then 2 else 0)
end

-- Persist the beneficiary so reloading or advancing time cannot replay the news.
function Economy.captureRival(m,c,a)
    if not c.due or c.winner then return nil end
    local best=0
    for _,ticker in a.rivals do
        local score=Economy.exposure(ticker,c.region)*(1.3-0.15*m.symbols[ticker].size)
        if score>best then best,c.winner=score,ticker end
    end
    c.links=nil
    report(m,c,"live_share",c.group,c.winner,true)
    return m.symbols[c.winner]
end

local function advance(m,c,dt)
    local age = m.clock-c.start
    local lag = c.lag
    if c.group=="demand" then
        if age>=360 then return false end
        c.capacity=math.exp(-math.max(0,age-2*lag)/85)
        -- Demand has no inventory. The persisted stock bit tracks outstanding supplier news.
        if c.stage>0 and c.stock==1 and age>=lag*2 and c.reach<0.7 and supplier[c.ticker] then
            report(m,c,"live_orders",sector(m.symbols[supplier[c.ticker]]),supplier[c.ticker],true)
            c.stock=0
        end
        if age>=lag and c.stage==0 then
            c.stage=1
            report(m,c,"live_demand",sector(m.symbols[c.ticker]),c.ticker,true)
        end
        return true
    end
    -- capacity = fraction of initial outage still unresolved, stock = inventory
    -- fraction. Supply buffers demand before a shortage reaches customers.
    c.capacity = math.exp(-math.max(0,age-lag)*0.009)
    c.stock = math.clamp(c.stock + dt*((1-c.stock)*0.015 - c.strength*c.capacity*0.019),0,1)
    local a = m.symbols[c.ticker]
    local rival = a and m.symbols[a.rival]
    -- One demand pool, one headline for its largest local beneficiary.
    if c.due==0 and not c.winner and m.gameMinute then c.due=m.gameMinute+3+math.min(2,math.floor(c.capture*3)) end
    if c.due and not c.winner and m.gameMinute and m.gameMinute>=c.due then
        Economy.captureRival(m,c,a)
    end
    if c.stage == 0 and age >= lag then
        c.stage = 1
        local issuer=lead[affected(c)]
        if issuer and m.symbols[issuer] and c.strength>=0.15 and c.stock<0.97 then
            report(m,c,if c.group=="delivery" then "live_cost" else "live_capacity",sector(m.symbols[issuer]),issuer)
        elseif c.group == "Fuel" and c.stock < 0.91 then
            report(m,c,"live_supply","Fuel",c.ticker)
        elseif c.group=="Banking" and c.stock<0.91 and c.action then
            report(m,c,"live_security","Security",nil,true)
        elseif c.strength >= 0.32 and a and c.stock < 0.9 then
            report(m,c,"live_capacity",c.group,c.ticker)
        end
    elseif c.stage == 1 and age >= lag*2 then
        c.stage = 2
        if not c.due and rival and c.capture < 0.58 and c.stock < 0.91 and sector(rival)==c.group then
            c.winner = rival.ticker
            report(m,c,"live_share",c.group,c.winner,true)
        end
    elseif c.stage == 2 and age >= lag*3 then
        c.stage = 3
        local edges = paths[c.group]
        if edges and c.reach < 0.68 and c.stock < 0.86 then
            local strongest, value = nil,0
            for s,w in edges[2] do
                if w < value or (w == value and s < strongest) then strongest,value=s,w end
            end
            report(m,c,"live_cost",strongest,nil)
        end
    end
    if age > 720 or (c.stage == 3 and c.capacity < 0.06 and c.stock > 0.93) then
        -- Mission clocks can stop while the simulation continues.
        if c.bars and c.paid<c.bars then return true end
        if c.strength >= 0.32 then report(m,c,"live_recovery",c.group,c.ticker,true) end
        return false
    end
    return true
end

-- Build a sparse list only when a case changes stage. The list is
-- derived from the catalog, so no host handles or references enter the save.
local function links(m,c)
    local result={}
    for _,a in m.assets do
        if c.group=="demand" then
            if a.ticker==c.ticker then result[a.index]=1
            elseif supplier[c.ticker]==a.ticker and c.reach<0.7 then result[a.index]=0.32 end
            continue
        end
        if a.ticker==c.ticker then continue end
        local s=sector(a)
        local edges = paths[c.group]
        local w = 0
        if c.due and c.winner and table.find(a.rivals,c.ticker) then
            -- The leading rival already receives its complete scheduled gain.
            if c.bars and c.winner==a.ticker then continue end
            w=0.55/#m.symbols[c.ticker].rivals
        elseif c.stage==0 then
            continue
        elseif c.winner==a.ticker then
            w = 0.55
        elseif c.bars and not c.winner and s==c.group then
            continue
        elseif s=="Fuel" and c.group=="Fuel" and c.ticker=="FGX" then
            -- Unbranded supply losses raise regional spot costs for dealers.
            w=-0.32
        elseif s==c.group and not c.ticker then
            w = -0.72
        elseif edges then
            w = edges[1][s] or (if c.stage>=3 and c.reach<0.68 then edges[2][s] else nil) or 0
            if c.ticker and (supplier[a.ticker]==c.ticker or supplier[c.ticker]==a.ticker) then w=-0.68 end
        end
        if c.group=="storm" and hubs[c.region] and paths[hubs[c.region]][1][s] then
            w=math.min(w,paths[hubs[c.region]][1][s]*0.95)
        end
        local direct=exposure[affected(c)]
        local weight=direct and direct[a.ticker]
        if weight and math.abs(weight)>math.abs(w) then w=weight end
        if w~=0 then result[a.index]=w*Economy.exposure(a.ticker,c.region)*(1.3-0.15*a.size) end
    end
    return result
end

function Economy.step(m,dt)
    local e = m.economy
    if m.clock >= e.nextCycle then
        local old = e.regime
        local u = m.random()
        e.regime = if u < 0.24 then -1 elseif u > 0.76 then 1 else 0
        e.nextCycle = m.clock + 600 + math.floor(m.random()*1200)
        if old ~= e.regime and m.clock > 10 then
            local h = m:news("market",if e.regime > old then "live_up" else "live_down")
            h.positive = e.regime > old
            m:queueNotice(h,0)
        end
    end
    e.confidence += (e.regime-e.confidence)*math.min(1,dt/240)
    for _,a in m.assets do
        a.operating,a.actionPressure,a.outage,a.ordersWon=0,0,0,0
        if a.dividend and a.dividend.indexRate and not a.basket then
            a.growth=1+0.018*m.dividends.days
        elseif a.dividend and not a.dividend.indexRate then
            local daily=0.027+0.002*(a.index%5)+(if a.dividend.target==0 then 0.011 else 0)
            local days=m.dividends.days
            a.growth=1+days*(daily+0.00023*math.min(78,days))
        end
    end
    if #e.cases == 0 then return end
    for i=#e.cases,1,-1 do
        local c=e.cases[i]
        if c.pending then continue end
        local stage=c.stage
        if not advance(m,c,dt) then table.remove(e.cases,i) continue end
        if c.ticker and c.group~="demand" then
            local a=m.symbols[c.ticker]
            a.outage+=c.strength*c.capacity*0.6+(1-c.stock)*0.4
            if c.winner and c.bars then m.symbols[c.winner].ordersWon+=0.35*c.strength*c.capacity end
        end
        if c.stage==0 and not c.winner then continue end
        if not c.links or stage~=c.stage then c.links=links(m,c) end
        for index,w in c.links do
            local a=m.assets[index]
            if c.group=="demand" then
                local lag=if m.assets[index].ticker==c.ticker then c.lag else 2*c.lag
                local ramp=math.clamp((m.clock-c.start-lag)/18,0,1)
                a.operating+=w*ramp*c.strength*c.capacity*(0.45+c.capture*0.7)
            else
                local loss=1-c.stock
                if c.due and c.winner and table.find(a.rivals,c.ticker) then
                    loss=math.max(loss,0.32*c.strength*c.capacity)
                end
                if c.action then a.actionPressure+=w*loss else a.operating+=w*loss end
            end
        end
    end
end

-- Return the change in valuation pressure, not a permanent per-tick penalty.
-- A supplier receives either its specific contract exposure or its sector weight.
function Economy.price(m,a,dt)
    local e = m.economy
    local s = sector(a)
    local beta = if s=="Crypto" then 0.08 elseif s=="Banking" or s=="Consumer" then 1.25
        elseif s=="Fuel" or s=="Food" then 0.55 else 0.86
    -- Scale once after saturation. Ambient shocks retain their own ceiling.
    local d=cycle(m,a)
    local localFlow=if d then d.pressure*(if (a.actionPressure or 0)~=0 or (a.operating or 0)~=0 then 0.25 else 1) else 0
    local ordinary = math.clamp(((a.operating or 0)+localFlow)*0.044,-0.055,0.026)
    local player = math.clamp((a.actionPressure or 0)*0.044,-0.055,0.026)
    local target = math.clamp(ordinary + Economy.actionScale*player,-0.165,0.078)
    local delta = (target-(a.pressure or 0))*0.18
    a.pressure = (a.pressure or 0)+delta
    if dt then Dividends.sample(m,a,dt,if d then d.pressure else 0) end
    local gap = math.log(a.base*a.growth/a.mark)
    local drift = math.clamp(gap,-1,1)*(if s=="Crypto" then 0.00008 else 0.00014)
    return delta + drift + e.confidence*beta*0.000008, beta
end

local pack,unpack = string.pack,string.unpack
function Economy.encode(m)
    local e = m.economy
    local rows = {pack("<dbdddBB",e.confidence,e.regime,e.nextCycle,e.weatherAt,e.pursuitAt,if e.muted then 129 else 128,#e.cases),pack("<I4",e.seed or 0)}
    for _,c in e.cases do
        table.insert(rows,pack("<s1s1s1s1ddddddBB",c.group,c.ticker or "",c.region or "",c.winner or "",
            c.start,c.strength,c.capacity,c.stock,c.capture,c.reach,c.stage+(if c.action then 4 else 0)+(if c.due then 8 else 0)+(if c.bars then 16 else 0)
            +(if c.pending then 32 else 0)+(if c.front then 64 else 0),c.lag))
        local p=c.pending
        if p then table.insert(rows,pack("<Bds1s1s1",p.left,p.severity,p.source,p.event or "",p.outlet or "")) end
        if c.bars then table.insert(rows,pack("<BBd",c.bars,c.paid,c.gain)) end
        if c.due then table.insert(rows,pack("<I4",c.due)) end
    end
    for _,a in m.assets do
        if a.pressure and math.abs(a.pressure)>1e-8 then table.insert(rows,pack("<Bd",a.index,a.pressure)) end
    end
    return table.concat(rows) .. "\0"
end

function Economy.restore(m,data,pos)
    local actions=false
    local e, muted, n = m.economy
    e.confidence,e.regime,e.nextCycle,e.weatherAt,e.pursuitAt,muted,n,pos = unpack("<dbdddBB",data,pos)
    -- High bit distinguishes consolidated LX5 from the first private LX5.
    if muted>=128 then
        muted-=128
        actions=true
        local seed
        seed,pos=unpack("<I4",data,pos)
        assert(seed<=1000000001)
        if seed>0 then e.seed=seed end
    end
    assert(math.abs(e.confidence)<=1 and math.abs(e.regime)<=1 and muted<=1 and n<=MAX)
    assert(e.nextCycle>=0 and e.nextCycle<=m.clock+1801 and e.weatherAt>=0 and e.weatherAt<=m.clock+1801
        and e.pursuitAt>=0 and e.pursuitAt<=m.clock+1801)
    e.muted = muted==1
    for i=1,n do
        local c={}
        c.group,c.ticker,c.region,c.winner,c.start,c.strength,c.capacity,c.stock,c.capture,c.reach,c.stage,c.lag,pos =
            unpack("<s1s1s1s1ddddddBB",data,pos)
        -- Private previews and consolidated LX5 use bit 2 for player actions.
        -- Bit 4 is absent in older LX5 saves. Never schedule their priced news again.
        if actions and c.stage>=64 then c.stage-=64 c.front=true end
        if actions and c.stage>=32 then
            c.stage-=32
            local p={}
            p.left,p.severity,p.source,p.event,p.outlet,pos=unpack("<Bds1s1s1",data,pos)
            assert(p.left>=1 and p.left<=5 and p.severity>0 and p.severity<=1)
            assert(p.source=="asset_loss" or p.source=="robbery" or p.source=="fleet_loss")
            if p.event=="" then p.event=nil end
            if p.outlet=="" then p.outlet=nil end
            c.pending=p
        end
        if actions and c.stage>=16 then
            c.stage-=16
            c.bars,c.paid,c.gain,pos=unpack("<BBd",data,pos)
            assert(c.bars>=4 and c.bars<=10 and c.paid<=c.bars and c.gain>=0 and c.gain<=1)
        end
        if actions and c.stage>=8 then
            c.stage-=8
            c.due,pos=unpack("<I4",data,pos)
        end
        c.action = actions and c.stage>=4
        if c.action then c.stage-=4 end
        if c.ticker=="" then c.ticker=nil end
        if c.region=="" then c.region=nil end
        if c.winner=="" then c.winner=nil end
        local a = m.symbols[c.ticker]
        if a and Economy.previousSector[c.ticker]==c.group then c.group=sector(a) end
        assert((if c.ticker then a and (sector(a)==c.group or c.group=="demand") else paths[c.group]) and (not c.region or regions[c.region]))
        assert(not c.due or (a and #a.rivals>0 and c.group~="demand"))
        assert(not c.front or c.bars)
        assert(not c.pending or (a and c.action and c.stage==0 and not c.winner and not c.bars and c.group~="demand"))
        assert(not c.bars or (a and c.action and c.group~="demand" and
            ((c.due and c.winner) or (#a.rivals==0 and not c.winner and c.gain<=0.012))))
        assert(not c.winner or (a and m.symbols[c.winner] and (table.find(a.rivals,c.winner)
            or retired[c.ticker..":"..c.winner] or retired[c.winner..":"..c.ticker])))
        assert(c.start>=0 and c.start<=m.clock and c.stage<=3 and c.lag>=16 and c.lag<=41)
        for _,x in {c.strength,c.capacity,c.stock,c.capture,c.reach} do assert(x>=0 and x<=1) end
        e.cases[i]=c
    end
    local last=0
    while true do
        local i
        i,pos=unpack("<B",data,pos)
        if i==0 then break end
        assert(i>last and m.assets[i])
        last=i
        local a=m.assets[i]
        a.pressure,pos=unpack("<d",data,pos)
        assert(if actions then a.pressure>=-0.166 and a.pressure<=0.079 else math.abs(a.pressure)<=0.056)
    end
    return pos
end
return Economy
