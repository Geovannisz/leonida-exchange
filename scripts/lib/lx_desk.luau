-- One price observation per engine step. Pending entries own a funded reserve.
-- Only the app's existing transaction boundary can touch BuckMe.
local Book=require("lx_portfolio")
local Desk={kinds={"market","limit","stop","stoplimit","oco","recurring"}}
local MAX,MONEY=999999999,99999999900
Desk.MAX_TAKE=MAX

-- Profit targets use return on posted margin. Short proceeds are bounded
-- by exposure, including changes to collateral after entry.
function Desk.targetLimit(order)
    if order.side==1 then return MAX end
    local ratio=order.leverage or 1
    if order.notional and order.margin and order.margin>0 then ratio=order.notional/order.margin end
    return math.clamp(math.floor(ratio*99),1,MAX)
end

function Desk.maxTake(side,leverage,margin,notional)
    return Desk.targetLimit({side=side,leverage=leverage,margin=margin,notional=notional})
end

local function integer(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi and n%1==0
end

local function find(list,id)
    if id then
        for i,v in list do if v.id==id then return v,i end end
    end
end

local function nominal(p)
    return p.notional or p.margin*p.leverage
end

local function now(m)
    return math.max(m.gameMinute or 0,m.dividends.cursor or 0)
end

function Desk.pnl(p,mark,protect)
    local delta=mark-p.entry
    if protect or p.side<0 or p.leverage>1 then delta+=p.ex or 0 end
    local gain=p.side*nominal(p)*delta/p.entry
    if (p.quick or p.notional or p.entry%1~=0) and
        math.abs(gain-math.round(gain))<math.max(1e-6,nominal(p)*1e-14) then gain=math.round(gain) end
    return math.max(-p.margin,math.floor(gain))
end

local function moving(p,mark)
    local rate=p.trail or 0
    if rate==0 then return nil end
    local nextPrice=mark*(100-p.side*rate)/100
    return if p.side==1 then math.max(p.guard or 0,math.max(1,math.floor(nextPrice)))
        else math.min(p.guard or MAX,math.min(MAX,math.ceil(nextPrice)))
end

function Desk.protect(p,mark)
    local pnl=Desk.pnl(p,mark,true)
    local net=Desk.pnl(p,mark,false)+(p.realized or 0)
    p.peak=math.max(p.peak or 0,net)
    p.trough=math.min(p.trough or 0,net)
    p.guard=moving(p,mark)
    if p.be and (mark+(p.ex or 0)-p.entry)*p.side<=0 then return "be" end
    if p.guard and (mark-p.guard)*p.side<=0 then return "trail" end
    if p.stop>0 and pnl<=-p.margin*p.stop/100 then return "sl" end
    if p.take>0 and pnl>=p.margin*p.take/100 then return "tp" end
end

-- Integer marks and floor(P&L) make the short-side boundary asymmetric.
-- Search the exact predicate used by sweep, including ex-date neutralization.
local function threshold(p,pct,above)
    if pct==0 then return nil end
    local target=p.margin*pct/100
    local function reached(mark)
        local v=Desk.pnl(p,mark,true)
        return if above then v>=target else v<=-target
    end
    local up=(p.side>0)==above
    local yes,no=if up then MAX else 1,if up then 0 else MAX+1
    if not reached(yes) then return nil end
    while math.abs(yes-no)>1 do
        local mid=math.floor((yes+no)/2)
        if reached(mid) then yes=mid else no=mid end
    end
    return yes
end

local function preview(m,p,mark)
    local stop=threshold(p,p.stop,false)
    local take=threshold(p,p.take,true)
    if p.be then stop=if p.side>0 then math.floor(p.entry-(p.ex or 0)) else math.ceil(p.entry-(p.ex or 0)) end
    local trail=moving(p,mark)
    local liq=if p.leverage>1 then threshold(p,95,false) else nil
    local bound=stop
    for _,price in {trail,liq} do
        if not bound or (price-bound)*p.side>0 then bound=price end
    end
    local function at(level)
        if not level then return nil end
        if liq and (level-liq)*p.side<=0 then return p.margin end
        return math.max(0,-Desk.pnl(p,level,false))
    end
    local loss=at(bound) or p.margin
    local gain=if take then math.max(0,Desk.pnl(p,take,false)) else nil
    local units=nominal(p)/p.entry
    local risk=10*units*mark/p.margin+(if not stop and not trail then 10 else 0)
    if liq and math.abs(mark-liq)/mark<=0.05 then risk=100 end
    return {entry=p.entry,margin=p.margin,units=units,exposure=units*mark,stopPrice=stop,takePrice=take,
        stopLoss=at(stop),trailLoss=at(trail),effective=nominal(p)/p.margin,
        distance=if liq then 100*math.abs(mark-liq)/mark else nil,
        trailPrice=trail,liquidation=liq,gain=gain,loss=loss,risk=math.clamp(math.round(risk),0,100),
        reward=if gain and loss>0 then gain/loss else nil,cost=0}
end

function Desk.positionPreview(m,p)
    return preview(m,p,m.symbols[p.ticker].mark)
end

local function prepare(m,t)
    if type(t)~="table" or not m.symbols[t.ticker] or not table.find(Desk.kinds,t.kind) then return nil end
    local linked=find(m.positions,t.position)
    local kind=t.kind
    if t.position and (not linked or linked.ticker~=t.ticker or kind=="recurring") then return nil end
    local o={kind=kind,ticker=t.ticker,side=if linked then -linked.side else t.side,
        leverage=if linked then linked.leverage else t.leverage or 1,margin=if linked then 0 else t.margin,
        position=t.position,stop=t.stop or 0,take=t.take or 0,trail=t.trail or 0,ttl=t.ttl or 0}
    if not integer(o.margin,if linked then 0 else 1,MONEY) or not table.find({1,2,5,10},o.leverage)
        or (o.side~=1 and o.side~=-1) or not integer(o.stop,0,95) or not integer(o.take,0,Desk.targetLimit(o))
        or not integer(o.trail,0,95) or not table.find({0,1440,10080},o.ttl) then return nil end
    if kind=="limit" or kind=="stoplimit" or kind=="oco" then
        if not integer(t.limit,1,MAX) then return nil end
        o.limit=t.limit
    end
    if kind=="stop" or kind=="stoplimit" or kind=="oco" then
        if not integer(t.trigger,1,MAX) then return nil end
        o.trigger=t.trigger
    end
    if kind=="oco" and (o.trigger-o.limit)*o.side<=0 then return nil end
    if kind=="recurring" then
        if not table.find({1440,10080},t.period) or not integer(t.count,1,52) or o.side~=1
            or o.leverage~=1 or o.stop+o.take+o.trail+o.ttl~=0 then return nil end
        o.period,o.count=t.period,t.count
    end
    o.reserved=o.margin*(o.count or 1)
    if o.reserved>MONEY then return nil end
    return o,linked
end

function Desk.preview(m,t)
    local o,p=prepare(m,t)
    if not o then return nil end
    local mark=m.symbols[t.ticker].mark
    local price=o.limit or o.trigger or mark
    if o.kind=="stop" and (mark-o.trigger)*o.side>=0 then price=mark end
    if o.kind=="oco" and ((mark-o.limit)*o.side<=0 or (mark-o.trigger)*o.side>=0) then price=mark end
    if o.kind=="stoplimit" and (t.armed or (mark-o.trigger)*o.side>=0) and (mark-o.limit)*o.side<=0 then price=mark end
    if o.kind=="limit" and (mark-price)*o.side<=0 then price=mark end
    if p then
        local v=preview(m,p,mark)
        v.credit=p.margin+Desk.pnl(p,price,false)
        v.realized=v.credit-p.margin
        return v
    end
    o.entry=price
    local v=preview(m,o,price)
    if o.kind=="recurring" then
        v.units=math.floor(o.margin/mark)
        v.exposure=v.units*mark
    end
    v.cost=math.ceil(math.max(0,o.reserved-m.cash%100)/100)
    return v
end

local function open(m,o)
    if not m:open(o.ticker,o.side,o.margin,o.leverage,o.stop,o.take) then return false end
    local p=m.positions[#m.positions]
    p.trail=o.trail
    p.guard=moving(p,p.entry)
    return true
end

function Desk.place(m,t)
    local o,p=prepare(m,t)
    if not o or o.reserved>m.cash then return false end
    if o.kind=="market" then
        if p then
            local _,i=find(m.positions,p.id)
            return m:close(i,"market_closed",false)
        end
        return open(m,o)
    end
    if #m.desk.orders>=24 or not m.gameMinute then return false end
    if o.ttl>0 then o.expires=now(m)+o.ttl end
    if o.period then o.due=now(m)+o.period end
    o.id=Book.id(m)
    m.cash-=o.reserved
    table.insert(m.desk.orders,o)
    Book.record(m,"placed",o,-o.reserved)
    return true
end

local function refund(m,i,reason)
    local o=m.desk.orders[i]
    if not o or o.reserved>MONEY-m.cash then return false end
    m.cash+=o.reserved
    table.remove(m.desk.orders,i)
    local h=Book.record(m,reason,o,o.reserved)
    if reason~="cancel" then Book.notify(m,h,nil,3) end
    return true
end

function Desk.cancel(m,id)
    local _,i=find(m.desk.orders,id)
    return i~=nil and refund(m,i,"cancel")
end

function Desk.unlink(m,id)
    if not id then return end
    for i=#m.desk.orders,1,-1 do
        if m.desk.orders[i].position==id then refund(m,i,"cancel") end
    end
end

function Desk.pause(m,id)
    local old,i=find(m.desk.orders,id)
    if not old or not old.period then return false end
    local o=table.clone(old)
    o.paused=not old.paused
    if not o.paused then o.due=now(m)+o.period end
    m.desk.orders[i]=o
    Book.record(m,if o.paused then "pause" else "resume",o,o.reserved)
    return true
end

local function eligible(m,o,mark)
    local stop=o.trigger and (mark-o.trigger)*o.side>=0
    local limit=o.limit and (mark-o.limit)*o.side<=0
    if o.kind=="stoplimit" then
        if stop and not o.armed then
            o.armed=true
            Book.record(m,"armed",o)
        end
        return o.armed and limit
    end
    return stop or limit
end

local function match(m,i,minute)
    local o=m.desk.orders[i]
    if o.expires and minute>=o.expires then return refund(m,i,"expire") end
    local mark=m.symbols[o.ticker].mark
    if o.period then
        if o.paused or minute<o.due or m.cash>MONEY-o.margin then return false end
        -- Never synthesize a missed price. Normal sleep steps every minute.
        local cost=o.margin-o.margin%mark
        o.due+=o.period*(1+math.floor((minute-o.due)/o.period))
        o.count-=1
        o.reserved-=o.margin
        m.cash+=o.margin
        local ok=cost>0 and m:buyQuick(o.ticker,cost)
        local h=Book.record(m,if ok then "fill" else "skip",o,if ok then -cost else o.margin)
        Book.notify(m,h,nil,3)
        if o.count==0 then table.remove(m.desk.orders,i) end
        return true
    end
    if not eligible(m,o,mark) then return false end
    if o.position then
        local p,index=find(m.positions,o.position)
        if not p then return refund(m,i,"cancel") end
        local value=p.margin+m:pnl(p)
        if value>MONEY-m.cash then return false end
        table.remove(m.desk.orders,i)
        assert(m:close(index,"market_closed",false))
        Book.notify(m,Book.record(m,"fill",o,value),nil,4)
    else
        if m.cash>MONEY-o.margin then return false end
        m.cash+=o.margin
        if not open(m,o) then
            m.cash-=o.margin
            return refund(m,i,"reject")
        end
        table.remove(m.desk.orders,i)
        Book.notify(m,Book.record(m,"fill",o,-o.margin),nil,3)
    end
    return true
end

function Desk.match(m)
    local minute=now(m)
    local changed=false
    -- No allocation on an idle quote. Linked exits can remove earlier siblings,
    -- so resume at the first remaining ID above the one just processed.
    local list=m.desk.orders
    local i=1
    while i<=#list do
        local o=list[i]
        if match(m,i,minute) then
            changed=true
            if o.position then
                while i>1 and (not list[i-1] or list[i-1].id>o.id) do i-=1 end
            end
        end
        if list[i]==o then i+=1 end
    end
    return changed
end

function Desk.adjust(m,ticker,divisor,distribution)
    for _,o in m.desk.orders do
        if o.ticker~=ticker then continue end
        for _,k in {"limit","trigger"} do
            if o[k] then o[k]=math.max(1,math.round(o[k]/divisor)-distribution) end
        end
        -- Split rounding can collapse an adjacent pair onto the same tick.
        if o.kind=="oco" and o.limit==o.trigger then
            if o.side>0 then o.trigger+=1 else o.limit+=1 end
        end
    end
    for _,p in m.positions do
        if p.ticker==ticker and p.guard then p.guard=math.max(1,math.round(p.guard/divisor)-distribution) end
    end
end

local function change(m,id,action,value)
    local old,i=find(m.positions,id)
    if not old or (old.quick and action~="close") then return nil end
    local mark=m.symbols[old.ticker].mark
    local p=table.clone(old)
    local credit,pnl=0,nil
    if action=="close" then
        if not integer(value,1,100) then return nil end
        if value==100 then return p,i,p.margin+m:pnl(p),m:pnl(p),true end
        local remaining=1-value/100
        if p.quick then
            local units=old.margin/old.entry
            if math.abs(units-math.round(units))<1e-8 then units=math.round(units) end
            local sold=math.floor(units*value/100)
            if sold<1 or sold>=units then return nil end
            p.margin=math.round((units-sold)*p.entry)
            p.entry=p.margin/(units-sold)
            if p.entry<1 or p.entry>MAX then return nil end
        else
            p.margin=math.round(old.margin*remaining)
            if p.side==1 and p.leverage==1 then
                p.entry=p.margin/(old.margin/old.entry*remaining)
                if p.entry<1 or p.entry>MAX then return nil end
                p.notional=nil
            else p.notional=nominal(old)*remaining end
        end
        if p.margin<1 or p.margin>=old.margin then return nil end
        pnl=m:pnl(old)-m:pnl(p)
        credit=old.margin-p.margin+pnl
        if credit<0 then return nil end
        p.realized=(p.realized or 0)+pnl
    elseif action=="be" then
        p.be=if value==nil then not old.be else value==true
        if p.be and (mark+(p.ex or 0)-p.entry)*p.side<=0 then return nil end
    elseif action=="stop" or action=="take" or action=="trail" then
        local ceiling=if action=="take" then Desk.targetLimit(p) else 95
        if not integer(value,0,ceiling) then return nil end
        p[action]=value
        if action=="stop" then p.be=false end
        if action=="trail" then p.guard=moving(p,mark) end
    elseif action=="add" or action=="remove" or action=="increase" then
        if not integer(value,1,MONEY) then return nil end
        credit=if action=="remove" then value else -value
        p.margin=old.margin-credit
        if p.margin<1 or p.margin>MONEY then return nil end
        if action=="increase" then
            local units=nominal(old)/old.entry
            local total=units+value*p.leverage/mark
            p.notional=nominal(old)+value*p.leverage
            p.entry=math.clamp(p.notional/total,1,MAX)
            p.ex=(old.ex or 0)*units/total
            if p.side==1 and p.leverage==1 then p.notional=nil end
        else
            if old.leverage==1 then return nil end
            p.notional=nominal(old)
            if p.notional>10*p.margin then return nil end
        end
    else return nil end
    if p.take>Desk.targetLimit(p) then p.take=Desk.targetLimit(p) end
    if p.leverage>1 and m:pnl(p)<=-p.margin*0.95 then return nil end
    return p,i,credit,pnl,false
end

function Desk.managePreview(m,id,action,value)
    local p,_,credit,pnl,full=change(m,id,action,value)
    if not p then return nil end
    local v=Desk.positionPreview(m,p)
    v.credit,v.realized=credit,pnl
    if full then
        v.stopLoss,v.trailLoss,v.distance,v.effective=nil,nil,nil,0
        v.margin,v.units,v.exposure,v.risk=0,0,0,0
        v.stopPrice,v.takePrice,v.liquidation,v.trailPrice,v.gain,v.loss,v.reward=nil,nil,nil,nil,nil,0,nil
    end
    return v
end

function Desk.manage(m,id,action,value)
    local p,i,credit,pnl,full=change(m,id,action,value)
    if not p or credit+m.cash<0 or credit+m.cash>MONEY then return false end
    if full then return m:close(i,"market_closed",false) end
    local old=m.positions[i]
    m.cash+=credit
    m.positions[i]=p
    if action=="close" then
        Book.realize(m,old,pnl,false)
        m.realized=math.clamp(m.realized+pnl,-MONEY,MONEY)
        m:logTrade("close",credit,p)
        m:news("partial_sale","position_result",{p.ticker,if p.side>0 then "long" else "short",pnl})
    elseif action=="increase" then
        m:logTrade("open",value,p)
    end
    local amount=credit
    if action=="trail" then amount=p.guard or 0
    elseif action=="be" then amount=if p.be then math.round(p.entry) else 0
    elseif action=="stop" or action=="take" then amount=threshold(p,value,action=="take") or 0 end
    Book.record(m,if action=="close" then "partial" else action,p,amount,pnl)
    Book.sample(m)
    return true
end

function Desk.validate(m,o)
    local checked=prepare(m,o)
    return checked and checked.side==o.side and checked.leverage==o.leverage and checked.reserved==o.reserved
        and checked.margin==o.margin and checked.limit==o.limit and checked.trigger==o.trigger
        and checked.period==o.period and checked.count==o.count and (o.due~=nil)==(o.period~=nil)
        and (o.expires~=nil)==(o.ttl>0) and (not o.paused or o.period~=nil) and (not o.armed or o.kind=="stoplimit")
end

return Desk
