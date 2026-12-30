-- LX6 keeps its cache key and page framing. The ledger high bit tells
-- earlier readers to fail closed before interpreting any Trading Desk fields.
-- Encodes canonical 1.4.2 format (version 1; order flag bit 2 for TP >= 256).
-- Restore also accepts legacy local preview version 2 saves seamlessly.
local Book=require("lx_portfolio")
local Desk=require("lx_desk")
local S={}
local pack,unpack=string.pack,string.unpack
local MAX=999999999
local function flag(b,n) return if b then n else 0 end
local function optional(n) return if n~=0 then n else nil end

function S.encode(m)
    local d=m.desk
    if d.nextId==1 and #d.history==0 and not d.prior and not d.booking then return "" end
    local out={pack("<BI4B",1,d.nextId,flag(d.booking,1))}
    if d.booking then
        table.insert(out,pack("<I4I4",d.booking.total,d.booking.stack))
    end
    for _,k in Book.fields do
        local v=d[k]
        table.insert(out,if v==nil then "\0" else "\1"..pack("<d",v))
    end
    table.insert(out,string.char(#d.curve))
    for _,v in d.curve do table.insert(out,pack("<d",v)) end
    for i in m.assets do
        if d.byAsset[i] then table.insert(out,pack("<Bd",i,d.byAsset[i])) end
    end
    table.insert(out,"\0")
    for _,p in m.positions do
        local flags=flag(p.be,1)+flag(p.notional,2)+flag((p.realized or 0)~=0,4)
            +flag((p.peak or 0)~=0 or (p.trough or 0)~=0,8)+flag((p.ex or 0)%1~=0,16)
        table.insert(out,pack("<I4BB",p.id,flags,p.trail or 0))
        if p.guard then table.insert(out,pack("<I4",p.guard)) end
        if p.notional then table.insert(out,pack("<d",p.notional)) end
        if bit32.btest(flags,4) then table.insert(out,pack("<d",p.realized)) end
        if bit32.btest(flags,8) then table.insert(out,pack("<dd",p.peak,p.trough)) end
        if bit32.btest(flags,16) then table.insert(out,pack("<d",p.ex)) end
    end
    table.insert(out,string.char(#d.orders))
    for _,o in d.orders do
        -- Retain the original byte layout for small orders. Bit 2 means
        -- the full percentage follows the record, as in the local previews.
        local bits=flag(o.paused,1)+flag(o.armed,2)
        local byte=o.take
        if byte>=256 then
            bits+=4
            byte=0
        end
        table.insert(out,pack("<I4BBi1BBBBdI4I4I4I4I4I2I2BB",o.id,m.symbols[o.ticker].index,table.find(Desk.kinds,o.kind),
            o.side,o.leverage,o.stop,byte,o.trail,o.margin,o.position or 0,o.limit or 0,o.trigger or 0,
            o.expires or 0,o.due or 0,o.ttl,o.period or 0,o.count or 0,bits))
        if bits>=4 then table.insert(out,pack("<I4",o.take)) end
    end
    table.insert(out,string.char(#d.history))
    for _,h in d.history do
        local code=table.find(Book.events,h.kind:sub(6))
        table.insert(out,pack("<BBi1I4I4I4d",code+flag(h.pnl,128),m.symbols[h.ticker].index,h.side*h.leverage,
            h.id,h.minute,h.mark,h.amount))
        if h.pnl then table.insert(out,pack("<d",h.pnl)) end
    end
    return table.concat(out)
end

function S.restore(m,data,pos)
    local d=m.desk
    local function read(fmt)
        local parts={unpack("<"..fmt,data,pos)}
        pos=table.remove(parts)
        return table.unpack(parts)
    end
    local function money(n)
        assert(n%1==0 and math.abs(n)<2^53)
        return n
    end
    local function count(n)
        local v=read("B")
        assert(v<=n)
        return v
    end
    local version
    version,d.nextId=read("BI4")
    assert((version==1 or version==2) and d.nextId>0)
    if count(1)==1 then
        local total,stack=read("I4I4")
        assert(total<=MAX and stack<=total and not m.dividends.transfer)
        d.booking={total=total,stack=stack}
    end
    local ids={}
    local function check(id)
        assert(id>0 and id<d.nextId and not ids[id])
        ids[id]=true
    end
    for _,k in Book.fields do
        if count(1)==1 then
            local v=read("d")
            assert(math.abs(v)<math.huge)
            if k~="drawdown" and k~="factor" and k~="high" then money(v) end
            d[k]=v
        else assert(d[k]==nil) end
    end
    assert(d.factor>=0 and d.high>=1 and d.high>=d.factor and d.drawdown>=0 and d.drawdown<=100)
    assert(d.count>=d.wins and d.wins>=d.streak and d.streak>=d.run and d.run>=0 and d.timed<=d.count)
    assert((not d.index or d.index>0) and (not d.prior or (d.capital and d.capital>=0)))
    for i=1,count(48) do d.curve[i]=money(read("d")) end
    assert((#d.curve>0)==(d.sample~=nil))
    for _=1,#m.assets+1 do
        local i=read("B")
        if i==0 then break end
        assert(m.assets[i] and not d.byAsset[i])
        d.byAsset[i]=money(read("d"))
    end
    for _,p in m.positions do
        local flags
        p.id,flags,p.trail=read("I4BB")
        check(p.id)
        assert(flags<(if version==2 then 64 else 32) and p.trail<=95)
        p.be=bit32.btest(flags,1)
        if p.trail>0 then p.guard=read("I4") assert(p.guard>=1 and p.guard<=MAX) end
        if bit32.btest(flags,2) then
            p.notional=read("d")
            assert(not p.quick and p.notional>0 and p.notional<=MAX*1000)
        end
        p.realized=if bit32.btest(flags,4) then money(read("d")) else 0
        p.peak,p.trough=0,0
        if bit32.btest(flags,8) then
            p.peak,p.trough=read("dd")
            assert(p.peak>=0 and p.trough<=0 and p.peak<math.huge and p.trough>-math.huge)
        end
        if bit32.btest(flags,16) then p.ex=read("d") assert(p.ex>=0 and p.ex<2^32) end
        if bit32.btest(flags,32) then
            assert(p.take==0)
            p.take=read("I4")
            assert(p.take>95)
        end
        assert(p.take<=Desk.targetLimit(p))
        assert(not p.quick or (not p.be and not p.guard))
    end
    for i=1,count(24) do
        local o={}
        local asset,kind,flags
        o.id,asset,kind,o.side,o.leverage,o.stop,o.take,o.trail,o.margin,o.position,o.limit,o.trigger,
            o.expires,o.due,o.ttl,o.period,o.count,flags=read("I4BBi1BBBBdI4I4I4I4I4I2I2BB")
        check(o.id)
        assert(kind>1 and flags<=7)
        if flags>=4 then
            local extended=read("I4")
            assert(extended>=(if version==2 then 96 else 256) and o.take==0)
            o.take=extended
        end
        o.kind,o.ticker=Desk.kinds[kind],m.assets[asset].ticker
        for _,k in {"position","limit","trigger","expires","due","period","count"} do o[k]=optional(o[k]) end
        o.paused,o.armed=bit32.btest(flags,1),bit32.btest(flags,2)
        o.reserved=o.margin*(o.count or 1)
        assert(Desk.validate(m,o))
        d.orders[i]=o
    end
    for i=1,count(96) do
        local code,index,signed,id,minute,mark,amount=read("BBi1I4I4I4d")
        local event=Book.events[code%128]
        assert(event and mark>0 and mark<=MAX and table.find({1,2,5,10},math.abs(signed)))
        d.history[i]={kind="desk_"..event,ticker=m.assets[index].ticker,side=math.sign(signed),leverage=math.abs(signed),
            id=id,minute=minute,mark=mark,amount=money(amount),pnl=if code>=128 then money(read("d")) else nil}
    end
    return pos
end

function S.migrate(m)
    for _,p in m.positions do
        assert(p.take<=Desk.targetLimit(p))
        p.id=Book.id(m)
        p.be=false
        p.realized,p.peak,p.trough,p.trail=0,0,0,0
    end
    Book.sample(m)
end

return S
