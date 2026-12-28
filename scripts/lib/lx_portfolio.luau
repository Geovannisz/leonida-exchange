-- Values are cents. The broker never owns a copy of the external bank balance.
local Dividends = require("lx_dividends")
local P = {}
P.events = {"open","close","partial","liquidation","sl","tp","trail","be","add","remove","increase",
    "placed","cancel","expire","pause","resume","armed","fill","skip","income","stop","take","alert","reject"}
P.fields = {"count","wins","streak","run","duration","timed","liquidated","long","short","result",
    "best","worst","index","factor","high","drawdown","prior","capital","sample","samples"}

function P.new()
    return {orders={},history={},curve={},nextId=1,byAsset={},count=0,wins=0,streak=0,run=0,
        duration=0,timed=0,liquidated=0,long=0,short=0,result=0,factor=1,high=1,drawdown=0,samples=0}
end

function P.copy(m)
    local d=table.clone(m.desk)
    for _,k in {"orders","history","curve","byAsset"} do d[k]=table.clone(d[k]) end
    return d
end

function P.id(m)
    local d=m.desk
    local n=d.nextId
    d.nextId+=1
    return n
end

function P.record(m,kind,p,amount,pnl)
    local d=m.desk
    local h={kind="desk_"..kind,minute=m.gameMinute or 0,ticker=p.ticker,side=p.side or 1,
        leverage=p.leverage or 1,mark=m.symbols[p.ticker].mark,amount=amount or 0,pnl=pnl,id=p.id or 0}
    table.insert(d.history,1,h)
    if #d.history>96 then table.remove(d.history) end
    m.revision+=1
    m.dirty=true
    return h
end

function P.notify(m,h,category,priority)
    if m.wakeMinute then
        m.deskSkipped=(m.deskSkipped or 0)+1
        if not m.sleepEvent or priority>m.sleepEvent.priority then
            m.sleepEvent={h=h,category=category,priority=priority}
        end
        return
    end
    m:queueNotice({key=h.kind,ticker=h.ticker,mark=h.mark,amount=h.pnl or h.amount,desk=true,
        category=category or "market"},priority)
end

function P.resume(m)
    local best=m.sleepEvent
    if not best then return end
    m.sleepEvent=nil
    P.notify(m,best.h,best.category,best.priority)
    if m.deskSkipped>1 then m:queueNotice({key="desk_sleep",count=m.deskSkipped,category="market"},3) end
    m.deskSkipped=nil
end

-- Partials affect cash P&L now. Count one outcome when the entire lot exits.
function P.realize(m,p,pnl,final,forced)
    local d=m.desk
    local a=m.symbols[p.ticker]
    d.byAsset[a.index]=(d.byAsset[a.index] or 0)+pnl
    if p.side>0 then d.long+=pnl else d.short+=pnl end
    if forced then d.liquidated+=math.max(0,-pnl) end
    if not final then return end
    local result=pnl+(p.realized or 0)
    d.count+=1
    d.result+=result
    if result>0 then d.wins+=1 d.run+=1 else d.run=0 end
    d.streak=math.max(d.run,d.streak)
    d.best=math.max(d.best or result,result)
    d.worst=math.min(d.worst or result,result)
    if p.opened and m.gameMinute and m.gameMinute>=p.opened then
        d.duration+=m.gameMinute-p.opened
        d.timed+=1
    end
end

local function receivable(m)
    local gross=0
    for _,r in m.dividends.rows do gross+=r.due end
    return Dividends.net(m.dividends,gross)
end

-- Chain returns from changes in combined investment P&L, never bank movements.
-- At ex-date include net receivables until converted to paid income.
function P.sample(m)
    local d=m.desk
    if not d.prior and #m.positions==0 then return end
    local capital,open=0,0
    for _,p in m.positions do
        local gain=m:pnl(p)
        capital+=p.margin+gain
        open+=gain
    end
    local due=receivable(m)
    local current=d.long+d.short+open+m.dividends.total+due
    -- A zero NAV cannot be used as a divisor. Start the next funded period
    -- at one while retaining lifetime cash results and the historic drawdown.
    if d.factor==0 and d.capital==0 and capital>0 then
        d.factor,d.high,d.samples,d.index=1,1,0,nil
    end
    if d.prior and d.capital>0 then
        local ratio=math.max(0,1+(current-d.prior)/d.capital)
        d.factor=math.min(1e100,d.factor*ratio)
        d.high=math.max(d.high,d.factor)
        d.drawdown=math.max(d.drawdown,100*(1-d.factor/d.high))
        if current~=d.prior then d.samples+=1 end
    end
    if not d.index and m.symbols.LDX then d.index=m.symbols.LDX.mark end
    d.prior,d.capital=current,capital+due
    local slot=math.floor((m.gameMinute or 0)/60)
    if not d.sample or slot>d.sample then
        table.insert(d.curve,capital+due)
        if #d.curve>48 then table.remove(d.curve,1) end
        d.sample=slot
    elseif slot==d.sample then d.curve[#d.curve]=capital+due end
end

-- Only compare entries covered by the retained news window. A match describes
-- timing, never proof of a trader's intent. All amounts use account cents.
function P.profile(m)
    local book=P.summary(m)
    local total,largest,sectors=0,0,0
    for _,value in book.sectors do
        if value>0 then total+=value largest=math.max(largest,value) sectors+=1 end
    end
    local gains=book.earned
    for _,value in m.desk.byAsset do gains+=math.max(0,value) end
    local events,entries=0,0
    local oldest=m.headlines[24]
    local since=if oldest then oldest.minute else nil
    for _,trade in m.desk.history do
        if trade.kind~="desk_open" and trade.kind~="desk_increase" then continue end
        if trade.minute<=0 or (since and trade.minute-30<since) then continue end
        entries+=1
        for _,h in m.headlines do
            if not h.minute or h.archived or h.minute>trade.minute or trade.minute-h.minute>30 then continue end
            if h.ticker~=trade.ticker and h.origin~=trade.ticker then continue end
            if h.key=="explosion" or h.key=="impact_drop" or h.key=="rival_move" or h.key:match("^robbery_")
                or h.key:match("^story_") or (h.key:match("^live_") and h.outlet) then
                events+=1
                break
            end
        end
    end
    local spread=if total>0 then 1-largest/total else nil
    local income=if gains>0 then book.earned/gains else nil
    local timing=if entries>0 then events/entries else nil
    local style=if entries>=3 and timing>=0.5 then "pr_world"
        elseif income and income>=0.5 and book.earned>0 then "pr_div"
        elseif sectors>=3 and spread>=0.5 then "pr_wide"
        elseif total>0 and spread<=0.25 then "pr_focus"
        elseif total>0 or m.desk.count>=3 then "pr_mixed" else "pr_new"
    return {style=style,spread=spread,income=income,timing=timing,events=events,entries=entries,book=book}
end

function P.stats(m)
    local d=m.desk
    local out={count=d.count,wins=d.wins,streak=d.streak,liquidated=d.liquidated,long=d.long,
        short=d.short,result=d.long+d.short,best=d.best,worst=d.worst}
    if d.count>0 then out.average=d.result/d.count end
    if d.timed>0 then out.minutes=d.duration/d.timed end
    if d.samples>0 then
        out.returnPct=100*(d.factor-1)
        out.drawdown=d.drawdown
        if d.index then out.ldxPct=100*(m.symbols.LDX.mark/d.index-1) end
    end
    if d.drawdown>0 then out.drawdown=d.drawdown end
    local top,bySector=-math.huge,{}
    for i,a in m.assets do
        local value=d.byAsset[i]
        if value then
            if value>top then out.company,top=a.ticker,value end
            bySector[a.sector]=(bySector[a.sector] or 0)+value
        end
    end
    top=-math.huge
    for _,sector in m.filters do
        if bySector[sector] and bySector[sector]>top then out.sector,top=sector,bySector[sector] end
    end
    return out
end

function P.summary(m)
    local d=m.desk
    local out={rows={},sectors={},curve=table.clone(d.curve),cost=0,value=0,margin=0,equity=0,exposure=0,
        pnl=0,realized=m.realized,reserved=0,pending=m.cash+m.dividends.pending+receivable(m),earned=m.dividends.total,forecast=0}
    for _,o in d.orders do out.reserved+=o.reserved end
    local map={}
    for _,p in m.positions do
        local a=m.symbols[p.ticker]
        local r=map[p.ticker]
        if not r then
            r={ticker=p.ticker,index=a.index,units=0,entry=0,cost=0,value=0,margin=0,equity=0,
                exposure=0,pnl=0,realized=d.byAsset[a.index] or 0,weight=0,earned=a.dividend and a.dividend.earned or 0,
                forecast=0,long=0,short=0}
            map[p.ticker]=r
            table.insert(out.rows,r)
        end
        local profit=m:pnl(p)
        local value=p.margin+profit
        if p.side==1 and p.leverage==1 then
            r.units+=p.margin/p.entry
            r.cost+=p.margin
            r.value+=value
            r.entry=r.cost/r.units
            if a.dividend then r.forecast=math.floor(r.units*a.dividend.dps*0.9+1e-7) end
        else
            r.margin+=p.margin
            r.exposure+=(p.notional or p.margin*p.leverage)*a.mark/p.entry
        end
        if p.side>0 then r.long+=value else r.short+=value end
        r.equity+=value
        r.pnl+=profit
        out.sectors[a.sector]=(out.sectors[a.sector] or 0)+value
        out.equity+=value
    end
    for _,r in out.rows do
        r.weight=100*r.equity/math.max(1,out.equity)
        for _,k in {"cost","value","margin","exposure","pnl","forecast"} do out[k]+=r[k] end
    end
    out.total=out.equity+out.reserved+out.pending
    return out
end

return P
