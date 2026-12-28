-- Corporate actions are driven by the save's calendar, never wall time.
-- Prices, distributions and receivables are in cents. No separate RNG stream.
local D = {period=1440, lead=60, delay=30}
-- Daily cuts in local minutes. One stable slot per issuer.
local slots={540,630,720,840,960,1080}
-- Sector weights, calibrated to a daily basket around two percent.
local rates = {Banking=30,Fuel=26,Beverages=24,Food=21,Consumer=18,Logistics=18,
    Insurance=23,Security=16,Hospitality=14,Transport=9,Media=12,Retail=14,Automotive=11}
local overrides = {MZB=34,FLC=29,SHF=24,RON=28,LTD=27,GLO=31,ECL=26,SPK=22,RED=29,
    BSH=23,BNM=18,GP=20,CEL=12,BKM=0,LFI=0,RNT=0,RME=0,SCO=0,COI=0,GHD=0,PEG=6,GRO=7}
local pack,unpack=string.pack,string.unpack

-- Basis points per distribution, before issuer performance adjustments.
local funds={CVX=120,JWX=95,FGX=155,MRX=145,RTX=110,FDX=115,CLX=90,TCX=80,PNX=130,AVX=105,LDX=65}

function D.new(m)
    local book={rows={},pending=0,total=0,days=0,receipts={},dust=0,tax=0,carry=0,reinvested=0,drip=false}
    for _,a in m.assets do
        if a.sector=="Crypto" then continue end
        local rate=overrides[a.ticker] or ((rates[a.sector] or 0)+a.size-2)
        local target=if rate>0 then math.max(1,math.round(a.base*math.min(310,rate*12)/10000)) else 0
        local fund=funds[a.ticker]
        if fund then target=math.max(1,math.round(a.base*fund/10000)) end
        local r={indexRate=fund,retired=0,target=target,dps=target,old=target,score=0,stress=0,earned=0,
            offset=slots[(a.index-1)%#slots+1],history={},due=0,cut=0,last=0}
        book.rows[a.index]=r
        a.dividend=r
    end
    return book
end

function D.nextCut(r,t)
    return t+D.period-(t-r.offset)%D.period
end

function D.calendar(m)
    local list={}
    for _,i in m.alphabetical do
        local r=m.dividends.rows[i]
        if r and r.target>0 then table.insert(list,i) end
    end
    return list
end

function D.units(m,ticker)
    local units=0
    for _,p in m.positions do
        if p.ticker==ticker and p.side==1 and p.leverage==1 then units+=p.margin/p.entry end
    end
    return units
end

-- The slow moving reference absorbs operating results over many market ticks.
-- The 3x instant price multiplier on player shocks is deliberately absent here.
function D.sample(m,a,dt,development)
    local r=a.dividend
    if not r or r.target==0 then return end
    local macro=m.economy.confidence*(if a.sector=="Banking" then 0.24 else 0.14)
    local flow=(a.operating or 0)+(a.actionPressure or 0)+(a.ordersWon or 0)-(a.outage or 0)
    local signal=math.clamp(macro+development*6+flow*2,-1.6,0.8)
    r.score+=(signal-r.score)*math.min(1,dt/190)
    r.stress=math.max(0,r.stress-dt/2200)
    if signal< -0.38 then r.stress=math.min(1.5,r.stress+dt*(-signal)/350) end
end

-- One split per issuer. Defer until all contract prices can be halved
-- exactly, including existing ex-date protection offsets.
local function corporate(m,a,r,at,score,record)
    if r.indexRate or r.dps==0 or score<0 or r.stress>0.2 then return end
    local day=math.floor(at/D.period)+a.index
    local key
    if not r.split and a.mark>=1.7*a.base and a.mark%2==0 and r.dps>=2 then
        for _,p in m.positions do
            if p.ticker==a.ticker and (p.entry<2 or (not p.quick and p.entry%2~=0) or (p.ex or 0)%2~=0) then return end
        end
        m:splitStock(a)
        r.split=at-D.lead
        r.target=math.max(1,math.round(r.target/2))
        r.old,r.dps=math.round(r.old/2),math.round(r.dps/2)
        for j,v in r.history do r.history[j]=math.round(v/2) end
        r.last=r.history[1] or 0
        key="div_split"
    elseif day%11==0 and score>=0.06 and a.mark>=a.base*0.85 then
        local bonus=math.min(math.floor(a.mark*0.009),math.floor(r.dps/2))
        if bonus==0 then return end
        r.dps+=bonus
        r.extra=bonus
        key="div_special"
    elseif day%13==0 and score>=0.02 and a.mark<a.base*a.growth and r.retired<10 then
        -- Retire 1% of the remaining float. Model only partial price
        -- transmission because the purchase consumes corporate cash.
        r.retired+=1
        local price=math.min(999999999,math.round(a.mark*1.004))
        -- A clock jump can cross declaration and cut together. Writing a
        -- buyback at the destination first would encode a negative bar gap.
        record(a,at-D.lead,price,0)
        key="div_buyback"
    end
    if key then
        local h=m:news("dividends",key,{r.extra or 0},nil,false,a.ticker)
        if D.units(m,a.ticker)>0 then m:queueNotice(h,2) end
    end
    return key
end

local function declare(m,a,r,at,record)
    local score=r.score-0.70*r.stress
    local base=r.target*a.growth/(0.99^r.retired)
    if r.indexRate then
        base=a.mark*r.indexRate/10000
        if a.basket then
            score=0
            for _,pair in a.basket do
                local member=m.symbols[pair[1]].dividend
                if member then score+=(member.score-0.7*member.stress)*pair[2]/100 end
            end
        end
    end
    -- Mature issuers retain a growing share of earnings. Keep early payouts
    -- intact and avoid compounding a constant percentage indefinitely.
    base/=1+0.24*math.max(0,(if r.indexRate then 1+0.036*m.dividends.days else a.growth)-1.8)
    local old=r.dps
    r.dps=math.max(0,old-(r.extra or 0))
    r.extra=nil
    r.old=old
    if score< -0.88 or (old==0 and score< -0.2) then
        r.dps=0
    else
        local goal=base*math.clamp(1+score,0.27,1.38)
        if r.indexRate or r.dps~=old then r.dps=math.max(1,math.round(goal))
        elseif old==0 then r.dps=math.max(1,math.round(goal*0.65))
        elseif math.abs(goal-old)>=math.max(0.95,old*0.075) then
            r.dps=math.max(1,math.round(math.clamp(goal,old*0.45,old+math.max(1,base*0.14))))
        end
    end
    -- On accelerated clocks there may be hundreds of distributions but
    -- almost no operating ticks. Stop distributing below the reserve floor.
    if not a.basket and a.mark<a.base*a.growth*(if old==0 then 0.64 else 0.52) then
        r.dps=0
        score=-1
    end
    r.dps=math.min(r.dps,math.floor(a.mark*0.034))
    r.stress*=0.6
    r.reason=if score< -0.18 then 1 elseif score>0.09 then 2 else 0
    r.declared=at
    if corporate(m,a,r,at,score,record) then return end
    local owns=D.units(m,a.ticker)>0
    local important=(old==0)~=(r.dps==0) or math.abs(r.dps-old)>=math.max(2,old*0.25)
    -- At most one untracked corporate bulletin per announcement batch.
    if at<=m.gameMinute then return end -- no stale declaration alerts on a jump
    local general=important and not m.publicDividend
    -- Avoid evicting the entire 24-item feed on diversified saves.
    if m.dividendNews>=3 or (old==r.dps and m.dividendNews>0) then return end
    if (owns or m.favorites[a.ticker] or general) and (r.dps~=old or owns) then
        m.dividendNews+=1
        if general then m.publicDividend=true end
        local key=if r.dps==0 then "div_stop" elseif old==0 then "div_resume"
            elseif r.dps>old then "div_up" elseif r.dps<old then "div_down" else "div_hold"
        local h=m:news("dividends",key,{r.dps},nil,false,a.ticker)
        m:queueNotice(h,if owns and r.dps~=old then 2 else 0)
    end
end

local function cut(m,a,r,at,record)
    local d=math.min(r.dps,a.mark-1)
    r.dps,r.last,r.cut=d,d,at
    table.insert(r.history,1,d)
    if #r.history>6 then table.remove(r.history) end
    if d==0 then r.extra=nil return end
    if r.extra then r.extra=math.min(d,r.extra) end
    local units=D.units(m,a.ticker)
    r.due=units*d
    for _,p in m.positions do
        if p.ticker==a.ticker then
            -- A price-only contract is neutral to the ex-date. Cash longs
            -- only need this offset for protection thresholds, never resale.
            if p.side<0 or p.leverage>1 or p.stop>0 or p.take>0 or p.be or p.guard then
                p.ex=(p.ex or 0)+d
            end
        end
    end
    m:adjustContracts(a.ticker,1,d)
    for _,alert in m.alerts do
        if alert.ticker==a.ticker then alert.target=math.max(1,alert.target-d) end
    end
    local fraction=a.fraction
    record(a,at,a.mark-d,0)
    a.fraction=fraction
    m.historyCache=nil
end

function D.net(b,gross)
    local cents=math.floor(gross+b.dust+1e-7)
    return cents-math.floor((cents+b.carry)/10)
end

local function mature(m,b,r,a)
    local exact=r.due+b.dust
    local amount=math.floor(exact+1e-7)
    b.dust=math.max(0,exact-amount)
    r.due=0
    if amount<=0 then return end
    -- Withhold 10% once at maturity. Carry tenths of a cent across payouts.
    local tax=math.floor((amount+b.carry)/10)
    b.carry=(amount+b.carry)%10
    b.tax+=tax
    amount-=tax
    if amount<=0 then return end
    -- Each issuer buys whole units from its own net payout only.
    local spent=0
    local cost=amount-amount%a.mark
    if b.drip and cost>0 and D.units(m,a.ticker)>0 and m.cash+cost<=99999999900 then
        m.cash+=cost
        if m:buyQuick(a.ticker,cost,true) then
            spent=cost
            b.reinvested+=spent
        else
            m.cash-=cost
        end
    end
    b.pending+=amount-spent
    b.total+=amount
    r.earned+=amount
    m:recordDesk("income",a,amount)
    table.insert(b.receipts,1,{index=a.index,at=r.cut+D.delay,cents=amount,tax=tax,invested=spent>0})
    -- Several issuers can mature out of catalog order on a time skip.
    local j=1
    while j<#b.receipts and b.receipts[j].at<b.receipts[j+1].at do
        b.receipts[j],b.receipts[j+1]=b.receipts[j+1],b.receipts[j]
        j+=1
    end
    if #b.receipts>12 then table.remove(b.receipts) end
end

function D.advance(m,t,record)
    local b=m.dividends
    local from=b.cursor
    if from and t<=from then return end
    b.cursor=t
    if not from then
        for _,r in b.rows do
            local at=D.nextCut(r,t)
            if r.target>0 and at-t<=D.lead then r.declared=at end
        end
        return
    end
    -- No interest on a repeated clock, or years of income on a mission jump.
    b.days=math.min(365,b.days+math.min(2,t-from)/1440)
    if math.floor(from/30)==math.floor(t/30) then return end
    m.publicDividend,m.dividendNews=nil,0
    for i,r in b.rows do
        if r.target==0 then continue end
        local a=m.assets[i]
        if r.due>0 and t>=r.cut+D.delay then mature(m,b,r,a) end
        local at=D.nextCut(r,from)
        if t>=at-D.lead and r.declared~=at then declare(m,a,r,at,record) end
        if t>=at then
            cut(m,a,r,at,record)
            if r.due>0 and t>=at+D.delay then mature(m,b,r,a) end
            local nextAt=D.nextCut(r,t)
            if nextAt-t<=D.lead then declare(m,a,r,nextAt,record) end
        end
    end
    m.dirty=true
end

function D.encode(m,uint)
    local b=m.dividends
    local out={pack("<I4ddddB",b.cursor or m.gameMinute or 0,b.days,b.pending,b.total,b.dust,#b.receipts+32+(if b.guided then 128 else 0)+(if b.transfer then 64 else 0))}
    if b.transfer then table.insert(out,pack("<I4I4d",b.transfer.before,b.transfer.amount,b.transfer.income)) end
    table.insert(out,pack("<ddB",b.tax,b.reinvested,b.carry+(if b.drip then 16 else 0)))
    for _,h in b.receipts do
        table.insert(out,pack("<BI4dd",(if h.index>=128 then 0 else h.index)+(if h.invested then 128 else 0),h.at,h.cents,h.tax or 0))
        -- Index zero escapes the legacy 7-bit receipt field.
        if h.index>=128 then table.insert(out,string.char(h.index)) end
    end
    for i,a in m.assets do
        local r=b.rows[i]
        if not r or r.target==0 then continue end
        local declared=if (r.declared or 0)>r.cut then 4 else 0
        table.insert(out,pack("<ffI4B",r.score,r.stress,r.cut,8*#r.history+declared+(r.reason or 0)))
        table.insert(out,uint(r.dps)..uint(r.old))
        for _,v in r.history do table.insert(out,uint(v)) end
        local mask=(if r.earned>0 then 1 else 0)+(if r.due>0 then 2 else 0)
        table.insert(out,string.char(mask))
        if r.earned>0 then table.insert(out,pack("<d",r.earned)) end
        if r.due>0 then table.insert(out,pack("<d",r.due)) end
        table.insert(out,string.char(r.retired+(if r.split then 16 else 0)+(if r.extra then 32 else 0)))
        if r.split then table.insert(out,pack("<I4",r.split)) end
        if r.extra then table.insert(out,uint(r.extra)) end
    end
    for _,p in m.positions do table.insert(out,pack("<I4",math.floor(p.ex or 0))) end
    return table.concat(out)
end

function D.restore(m,data,pos,savedCount)
    local function amount()
        local value,scale=0,1
        for _=1,5 do
            local byte=string.byte(data,pos)
            pos+=1
            value+=scale*(byte%128)
            if byte<128 then assert(value<=999999999) return value end
            scale*=128
        end
        error("invalid dividend")
    end
    local b,n=m.dividends
    b.cursor,b.days,b.pending,b.total,b.dust,n,pos=unpack("<I4ddddB",data,pos)
    if n>=128 then b.guided=true n-=128 end
    if n>=64 then
        n-=64
        local before,amount,income
        before,amount,income,pos=unpack("<I4I4d",data,pos)
        assert(income>=0 and income%1==0 and income<=b.total)
        assert(amount>0 and before+amount<=999999999)
        b.transfer={before=before,amount=amount,income=income}
    end
    local extended=n>=32
    if extended then
        n-=32
        local flags
        b.tax,b.reinvested,flags,pos=unpack("<ddB",data,pos)
        b.drip=flags>=16
        b.carry=flags%16
        assert(flags<32 and b.carry<10 and b.tax>=0 and b.tax<2^53 and b.tax%1==0)
        assert(b.reinvested>=0 and b.reinvested<=b.total and b.reinvested%1==0)
    end
    assert(b.days>=0 and b.days<=365 and b.dust>=0 and b.dust<1 and n<=12)
    assert(b.pending>=0 and b.pending%1==0 and b.total>=b.pending and b.total<2^53 and b.total%1==0)
    -- Posted, reinvested and reserved income cannot also be outstanding.
    assert(b.pending+b.reinvested+(if b.transfer then b.transfer.income else 0)<=b.total)
    if b.cursor==0 then b.cursor=nil end
    assert((b.cursor or 0)>=(m.gameMinute or 0))
    for _=1,n do
        local h={}
        h.index,h.at,h.cents,pos=unpack("<BI4d",data,pos)
        if extended then
            h.invested=h.index>=128
            h.index%=128
            h.tax,pos=unpack("<d",data,pos)
            if h.index==0 then
                h.index,pos=unpack("<B",data,pos)
                assert(h.index>=128)
            end
            assert(h.index<=(savedCount or #m.assets))
            assert(h.tax>=0 and h.tax<=b.tax and h.tax%1==0)
        end
        assert(b.rows[h.index] and b.cursor and h.at<=b.cursor and h.cents>0 and h.cents<=b.total and h.cents%1==0)
        table.insert(b.receipts,h)
    end
    local total=0
    for i,a in m.assets do
        if savedCount and i>savedCount then break end
        local r=b.rows[i]
        if not r or r.target==0 then continue end
        if r.indexRate and not extended then continue end
        local flags
        r.score,r.stress,r.cut,flags,pos=unpack("<ffI4B",data,pos)
        r.reason,n=flags%4,math.floor(flags/8)
        r.declared=if flags%8>=4 then D.nextCut(r,b.cursor) else r.cut
        r.dps,r.old=amount(),amount()
        assert(math.abs(r.score)<2 and r.stress>=0 and r.stress<=1.5 and n<=6 and r.reason<=2)
        assert(r.cut<=(b.cursor or 0) and r.declared<=(b.cursor or 0)+D.lead)
        assert((r.cut==0 or r.cut%D.period==r.offset) and (r.declared==0 or r.declared%D.period==r.offset))
        for j=1,n do r.history[j]=amount() end
        r.last=r.history[1] or 0
        local mask
        mask,pos=unpack("<B",data,pos)
        assert(mask<=3)
        if mask%2==1 then r.earned,pos=unpack("<d",data,pos) end
        if mask>=2 then r.due,pos=unpack("<d",data,pos) end
        assert(r.earned>=0 and r.earned%1==0 and r.due>=0 and r.due<2^53)
        assert(r.due==0 or (r.cut>0 and b.cursor<r.cut+D.delay))
        if extended then
            local actions
            actions,pos=unpack("<B",data,pos)
            r.retired=actions%16
            assert(actions<64 and r.retired<=10 and (not r.indexRate or actions==0))
            if actions%32>=16 then
                r.split,pos=unpack("<I4",data,pos)
                assert(r.split>0 and r.split<=b.cursor)
                a.base/=2
                r.target=math.max(1,math.round(r.target/2))
            end
            if actions>=32 then r.extra=amount() assert(r.extra>0 and r.extra<=r.dps) end
        end
        total+=r.earned
    end
    assert(total==b.total)
    for _,p in m.positions do p.ex,pos=unpack("<I4",data,pos) end
    return pos
end
return D
