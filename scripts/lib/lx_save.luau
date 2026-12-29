local DeskSave=require("lx_desk_save")
local Economy = require("lx_economy")
local Dividends = require("lx_dividends")
local Save = {maxTrades = 256}
local PAGE, MAX = 4096, 16 * 4096

local kinds = {"deposit", "withdraw", "open", "close"}
local pack, unpack = string.pack, string.unpack

-- Two running sums over 32-bit words detect torn multi-blob saves.
local function checksum(s)
    local b = buffer.fromstring(s)
    local x, y = #s, 0
    local n = #s - #s % 4
    for i = 0, n - 1, 4 do
        x = (x + buffer.readu32(b, i)) % 4294967291
        y = (y + x) % 4294967291
    end
    for i = n, #s - 1 do
        x = (x + buffer.readu8(b, i)) % 4294967291
        y = (y + x) % 4294967291
    end
    return pack("<I4I4", x, y)
end

local function uint(n)
    if n < 128 then return string.char(n) end
    return string.char(128 + n % 128) .. uint(math.floor(n / 128))
end

-- Closed bars are immutable. Keep the range at the front for level tests.
local function deltaBytes(o, h, l, c, v)
    local d = o - c
    return uint(if d < 0 then -2*d-1 else 2*d) .. uint(h - math.max(o, c))
        .. uint(math.min(o, c) - l) .. uint(v)
end

function Save.freeze(start, o, h, l, c, v)
    return pack("<I4I4I4I4I4d", start, l, h, o, c, v) .. deltaBytes(o, h, l, c, v)
end

function Save.thaw(b)
    if type(b) ~= "string" then return b end
    local start, l, h, o, c, v = unpack("<I4I4I4I4I4d", b)
    return {start = start, o = o, h = h, l = l, c = c, v = v}
end

-- LX3. Typical deltas use a fixed number of bits per period. All-ones
-- escapes to an unsigned varint for gaps, shocks and exceptional volume.
local widths = {{1,6,4,4,7},{1,8,6,6,12},{1,9,7,7,15}}
local function history(m, depth, b)
    local bit = 0
    local function put(value, width)
        local escape = 2^width-1
        buffer.writebits(b,bit,width,math.min(value,escape))
        bit += width
        if value >= escape then
            repeat
                buffer.writebits(b,bit,8,value%128 + (if value>=128 then 128 else 0))
                bit += 8
                value = math.floor(value/128)
            until value == 0
        end
    end
    for _,a in m.assets do
        for i,f in m.frames do
            if bit>MAX*8 then return nil end
            local bars = a.series[i] or {}
            local n = math.min(#bars, math.max(0,f.count+depth))
            local slot = math.floor((m.gameMinute or 0)/f.minutes)
            local w = widths[i]
            put(n,6)
            if n == 0 then continue end
            -- LX6 stores a single continuity flag for a gapless, current series.
            local oldest=bars[#bars-n+1]
            local first=if type(oldest)=="string" then string.unpack("<I4",oldest) else oldest.start
            local continuous=first==(slot-n+1)*f.minutes
            buffer.writebits(b,bit,1,if continuous then 1 else 0)
            bit+=1
            local function writeBar(bar)
                local d = bar.o-bar.c
                if not continuous then put(slot-bar.start/f.minutes,1) end
                put(if d<0 then -2*d-1 else 2*d,w[2])
                put(bar.h-math.max(bar.o,bar.c),w[3])
                put(math.min(bar.o,bar.c)-bar.l,w[4])
                put(bar.v,w[5])
                slot = bar.start/f.minutes-1
            end
            if bit > MAX*8 then return nil end
            writeBar(Save.thaw(bars[#bars]))
            if n == 1 then continue end
            -- Only the newest candle is mutable. The frozen suffix is identical
            -- for every trade until a rollover, rewind or load replaces it.
            local cache = a.savedBars and a.savedBars[i]
            local count = n-1
            if cache and cache.continuous==continuous and cache.slot == slot and cache.ends[count] then
                for k=1,count do
                    if bars[#bars-k] ~= cache.bars[k] then cache = nil break end
                end
            else
                cache = nil
            end
            if cache then
                local bits = cache.ends[count]
                if bit+bits > MAX*8 then return nil end
                for offset=0,bits-1,32 do
                    local size = math.min(32,bits-offset)
                    buffer.writebits(b,bit+offset,size,buffer.readbits(cache.data,offset,size))
                end
                bit += bits
            else
                local start = bit
                local entry = {continuous=continuous,slot=slot, bars=table.create(count), ends=table.create(count)}
                for k=1,count do
                    if bit > MAX*8 then return nil end
                    local frozen = bars[#bars-k]
                    writeBar(Save.thaw(frozen))
                    entry.bars[k] = frozen
                    entry.ends[k] = bit-start
                end
                local bits = bit-start
                entry.data = buffer.create(math.ceil(bits/8))
                for offset=0,bits-1,32 do
                    local size = math.min(32,bits-offset)
                    buffer.writebits(entry.data,offset,size,buffer.readbits(b,start+offset,size))
                end
                a.savedBars = a.savedBars or {}
                a.savedBars[i] = entry
            end
        end
    end
    if bit%8~=0 then buffer.writebits(b,bit,8-bit%8,0) end
    return buffer.readstring(b,0,math.ceil(bit/8))
end

-- LX4 stores structured events so changing language never freezes the old text.
local messages = require("lx_messages_en")
local languages = {"en","pt-BR","pt-PT","fr","de","it","es-ES","es-MX","pl","ru","ko","ja","zh-CN","zh-TW"}
-- LX5 news flags: reserve bits 31 and 30 for expanded and all tips. Older readers
-- preserve unknown flags. Strip it before exposing the campaign mask.
local EXPANDED_HUD,ALL_HUD = 0x80000000,0x40000000
local function encodeNews(m,limit)
    local rows, size = {}, 0
    for _, h in m.headlines do
        local a = h.args
        local row = pack("<I4BBs1s1s2s1", h.minute or 0, h.variant or 1, h.archived and 1 or 0,
            h.key, h.category or "", h.outlet or "", h.ticker or "")
        if h.category=="dividends" then
            row ..= pack("<d",a[1])
        elseif h.key:sub(1,5)=="live_" then
            row ..= pack("<s1B", h.origin or "", if h.positive then 1 else 0)
        elseif h.move then
            row ..= pack("<d",h.move)
        elseif h.key == "external" then
            local translations = {}
            for _, tag in languages do
                if a[1][tag] then table.insert(translations, pack("<s1s2",tag,a[1][tag])) end
            end
            row ..= pack("<s1B",h.eventId or "",#translations) .. table.concat(translations)
        elseif h.key == "position_result" then
            row ..= pack("<s1d",a[2],a[3])
        elseif h.key == "rival_move" then
            row ..= pack("<ds1",a[2],a[3])
        elseif h.key == "impact_drop" or h.key == "alert_hit" then
            row ..= pack("<d",a[2])
        end
        -- Bound unusually large third-party translations, newest first.
        if size + #row > (limit or 12288) then break end
        size += #row
        table.insert(rows,row)
    end
    local flags=if m.economy.expanded and not m.economy.muted then bit32.bor(m.storyMask,EXPANDED_HUD) else m.storyMask
    if m.economy.allNotices and not m.economy.muted then flags=bit32.bor(flags,ALL_HUD) end
    return pack("<I4B",flags,#rows) .. table.concat(rows)
end

local function restoreNews(m,data,pos)
    local count
    m.storyMask,count,pos = unpack("<I4B",data,pos)
    assert(count <= 24)
    for i=1,count do
        local at,variant,archived,key,category,outlet,ticker
        at,variant,archived,key,category,outlet,ticker,pos = unpack("<I4BBs1s1s2s1",data,pos)
        assert((variant==1 or variant==2) and archived<=1 and (messages[key] or key=="external"))
        local previous=Economy.previousSector[ticker]
        if previous and category==m.sectors[previous] and m.symbols[ticker] then
            category=m.sectors[m.symbols[ticker].sector]
        end
        assert((outlet~="" or messages[category]) and (ticker=="" or m.symbols[ticker]))
        local h = {key=key, variant=variant, archived=archived==1,
            minute=if at>0 then at else nil, category=if category~="" then category else nil,
            outlet=if outlet~="" then outlet else nil, ticker=if ticker~="" then ticker else nil}
        if key:sub(1,6)=="story_" and not h.archived then h.positive=false end
        if category=="dividends" then
            local amount
            amount,pos=unpack("<d",data,pos)
            assert(amount>=0 and amount<2^53 and amount%1==0 and key:sub(1,4)=="div_")
            h.args={amount}
        elseif key:sub(1,5)=="live_" then
            local origin,sign
            origin,sign,pos=unpack("<s1B",data,pos)
            assert((origin=="" or m.symbols[origin]) and sign<=1 and messages[category])
            h.origin,h.positive=if origin~="" then origin else nil,sign==1
        elseif key:sub(1,5)=="econ_" then
            h.move,pos = unpack("<d",data,pos)
            assert(h.move~=0 and math.abs(h.move)<math.huge)
        elseif key=="external" then
            local n, translations = nil, {}
            h.eventId,n,pos = unpack("<s1B",data,pos)
            assert(n<=#languages)
            for _=1,n do
                local tag,value
                tag,value,pos = unpack("<s1s2",data,pos)
                assert(table.find(languages,tag) and #value<=320)
                translations[tag]=value
            end
            assert(translations.en)
            h.args = {translations}
        elseif key=="position_result" then
            local side,pnl
            side,pnl,pos = unpack("<s1d",data,pos)
            assert(h.ticker and (side=="long" or side=="short") and math.abs(pnl)<=99999999900)
            h.args={ticker,side,pnl}
        elseif key=="rival_move" then
            local gain,source
            gain,source,pos = unpack("<ds1",data,pos)
            assert(h.ticker and m.symbols[source] and gain>=0 and gain<math.huge)
            h.args={ticker,gain,source}
        elseif key=="impact_drop" or key=="alert_hit" then
            local value
            value,pos = unpack("<d",data,pos)
            assert(h.ticker and value>=0 and value<=999999999)
            h.args={ticker,value}
        end
        m.variants[key] = m.variants[key] or variant
        m.headlines[i] = h
    end
    return pos
end

function Save.encode(m, budget)
    local desk=if m.recoverLegacy then "" else DeskSave.encode(m)
    local out = {pack("<s2I4dd", m:portfolio(#desk>0), m.gameMinute or 0, m.clock, m.crime)}
    for _, p in m.positions do table.insert(out, pack("<I4", p.opened or 0)) end
    table.insert(out, pack("<I2", #m.ledger+(if #desk>0 then 32768 else 0)))
    -- LX6 omits fields absent from cash history. Flag repeated minutes
    -- explicitly so rewinds, nil times and simultaneous fills round-trip.
    local previous,last,repeats=0,nil,0
    local function flush()
        if repeats>0 then table.insert(out,string.char(0,repeats)) repeats=0 end
    end
    for _,t in m.ledger do
        -- TD1 reserves tag zero for repeated records within a single minute.
        if #desk>0 and last and last.minute==t.minute and last.kind==t.kind and last.amount==t.amount
            and last.ticker==t.ticker and last.side==t.side and last.leverage==t.leverage and last.mark==t.mark then
            repeats+=1
            continue
        end
        flush()
        last=t
        local at=t.minute or 0
        local kind=table.find(kinds,t.kind)
        local tag=kind+(if at==previous then 8 else 0)
        table.insert(out,string.char(tag)..(if at==previous then "" else pack("<I4",at))..uint(t.amount))
        if kind>=3 then
            table.insert(out,pack("<Bi1",m.symbols[t.ticker].index,t.side*t.leverage)..uint(t.mark))
        end
        previous=at
    end
    flush()
    for _, a in m.assets do
        local anchor = a.anchor
        table.insert(out, pack("<s1I4I4ddd", a.ticker, if anchor then anchor.minute else 0,
            if anchor then anchor.mark else 0, a.trend, a.variance, a.fraction))
    end
    local news=encodeNews(m)
    local account=table.concat(out)
    local state=Economy.encode(m) .. Dividends.encode(m,uint) .. desk
    local remaining=math.min(budget or MAX,MAX)-15-#account-#state
    local scratch
    -- Preserve the entire account even for pathological high-volume histories.
    local depth = 12
    while true do
        -- Trades and HUD settings leave every candle unchanged. Reuse the
        -- whole bitstream until a quote, calendar tick or depth change.
        local cache=m.historyCache
        local suffix
        if cache and cache.depth==depth then
            suffix=cache.data
        else
            scratch=scratch or buffer.create(MAX+128)
            suffix=history(m,depth,scratch)
        end
        -- Once all candle history is gone, bound archived news before refusing a trade.
        -- Keep the five-byte flags/count header and all financial records.
        if depth==-30 and suffix and #news+#suffix>remaining then
            news=encodeNews(m,remaining-#suffix-5)
        end
        if suffix and #news+#suffix<=remaining then
            m.historyCache={depth=depth,data=suffix}
            local body = table.concat({account,news,state,suffix})
            return "LX6" .. pack("<I4", #body) .. checksum(body) .. body
        end
        depth -= 6
        assert(depth >= -30)
    end
end

local function readAccount(m,data,income,living,hasNews)
    local portfolio, minute, clock, crime, pos = unpack("<s2I4dd", data, 16)
    assert(m:readPortfolio(portfolio) and math.floor(clock) == m.clock and crime >= 0 and crime <= 1)
    m.gameMinute, m.clock, m.crime = if minute > 0 then minute else nil, clock, crime
    for _, p in m.positions do
        local opened
        opened, pos = unpack("<I4", data, pos)
        if opened > 0 then p.opened = opened end
    end
    local count
    count, pos = unpack("<I2", data, pos)
    local extended=income and count>=32768
    if extended then count-=32768 end
    assert(count <= Save.maxTrades)
    local previous=0
    local function amountField()
        local x=0
        for k=0,5 do
            local v=string.byte(data,pos)
            pos+=1
            x+=v%128*128^k
            if v<128 then return x end
        end
        error("invalid amount")
    end
    local copies=0
    for i = 1, count do
        if extended then
            if copies==0 and string.byte(data,pos)==0 then
                copies,pos=unpack("<B",data,pos+1)
                assert(i>1 and copies>0 and i+copies-1<=count)
            end
            if copies>0 then
                m.ledger[i]=table.clone(m.ledger[i-1])
                copies-=1
                continue
            end
        end
        local kind, at, amount, index, side, leverage, mark
        if income then
            kind,pos=unpack("<B",data,pos)
            if kind>=8 then kind-=8 at=previous else at,pos=unpack("<I4",data,pos) end
            previous=at
            amount=amountField()
            if kind>=3 then
                local exposure
                index,exposure,pos=unpack("<Bi1",data,pos)
                side,leverage=math.sign(exposure),math.abs(exposure)
                mark=amountField()
            end
        else
            kind, at, amount, index, side, leverage, mark, pos = unpack("<BI4I4Bi1BI4", data, pos)
        end
        assert(kinds[kind] and amount <= 99999999900)
        local t = {kind = kinds[kind], minute = if at > 0 then at else nil, amount = amount}
        if kind >= 3 then
            assert(math.abs(side) == 1 and table.find({1,2,5,10}, leverage) and mark > 0 and mark <= 999999999)
            t.ticker, t.side, t.leverage, t.mark = m.assets[index].ticker, side, leverage, mark
        end
        m.ledger[i] = t
    end
    -- LX2 stores quotes and histories in append-only catalog order.
    local _, savedCount = string.gsub(portfolio, "\nQ ", "")
    assert(savedCount > 0 and savedCount <= #m.assets)
    for index = 1, savedCount do
        local a = m.assets[index]
        local ticker, at, mark
        ticker, at, mark, a.trend, a.variance, a.fraction, pos = unpack("<s1I4I4ddd", data, pos)
        assert(ticker == a.ticker and at <= minute and mark <= 999999999)
        assert(math.abs(a.trend) <= 0.45 and a.variance >= 0.3 and a.variance <= 8 and math.abs(a.fraction) <= 0.5)
        if mark > 0 then a.anchor = {minute = at, mark = mark} end
    end
    if hasNews then
        pos = restoreNews(m,data,pos)
    end
    if living then
        pos = Economy.restore(m,data,pos)
        m.economy.expanded = not m.economy.muted and bit32.btest(m.storyMask,EXPANDED_HUD)
        m.economy.allNotices = m.economy.expanded and bit32.btest(m.storyMask,ALL_HUD)
        m.storyMask = bit32.band(m.storyMask,bit32.bnot(bit32.bor(EXPANDED_HUD,ALL_HUD)))
    end
    if income then pos=Dividends.restore(m,data,pos,savedCount) end
    if extended then pos=DeskSave.restore(m,data,pos) m.hasDeskData=true else DeskSave.migrate(m) end
    return pos,minute,savedCount
end

-- Offline salvage only. Never fall back to this from Save.restore.
function Save.inspectUntradedLX5(m,data)
    assert(data:sub(1,3)=="LX5" and #data<MAX)
    local pos,_,count=readAccount(m,data,false,true,true)
    assert(count==#m.assets and #m.positions==0 and #m.ledger==0)
    assert(m.cash==0 and m.realized==0 and #m.alerts==0 and not next(m.favorites))
    assert(pos-1<=math.floor((#data-1)/PAGE)*PAGE)
    return pos-1
end

function Save.restore(m, data)
    assert(type(data) == "string" and #data <= MAX)
    if data:sub(1,3) == "LX1" then
        assert(m:readPortfolio(data))
        DeskSave.migrate(m)
        return
    end
    local income = data:sub(1,3)=="LX6"
    local living = income or data:sub(1,3) == "LX5"
    local hasNews = living or data:sub(1,3) == "LX4"
    local compact = hasNews or data:sub(1,3) == "LX3"
    assert((compact or data:sub(1,3) == "LX2") and unpack("<I4", data, 4) == #data - 15)
    assert(data:sub(8,15) == checksum(data:sub(16)), "story checksum mismatch")
    local pos,minute,savedCount=readAccount(m,data,income,living,hasNews)
    local financialEnd=pos-1
    local bits,bit = buffer.fromstring(data), (pos-1)*8
    local function read(width)
        if compact then
            local n = buffer.readbits(bits,bit,width)
            bit += width
            if n < 2^width-1 then return n end
            local value,mul = 0,1
            for _=1,7 do
                local byte = buffer.readbits(bits,bit,8)
                bit += 8
                value += byte%128*mul
                if byte<128 then return value end
                mul *= 128
            end
            error("invalid LX3 delta")
        end
        local first = string.byte(data, pos)
        pos += 1
        if first < 128 then return first end
        local value, mul = first - 128, 128
        for _ = 1, 6 do
            local byte = string.byte(data, pos)
            pos += 1
            value += (byte % 128) * mul
            if byte < 128 then return value end
            mul *= 128
        end
        error("invalid candle")
    end
    for index = 1, savedCount do
        local a = m.assets[index]
        for i, frame in m.frames do
            local w = widths[i]
            local n = read(6)
            assert(n <= frame.count + 12)
            local continuous=false
            if income and n>0 then
                continuous=buffer.readbits(bits,bit,1)==1
                bit+=1
            end
            local bars = table.create(n)
            local slot, close = math.floor(minute / frame.minutes), a.mark
            for j = n, 1, -1 do
                if not continuous then slot -= read(1) end
                local begin = pos
                local d = read(w[2])
                local open = close + (if d % 2 == 0 then d / 2 else -(d+1) / 2)
                local high = math.max(open, close) + read(w[3])
                local low = math.min(open, close) - read(w[4])
                assert(slot >= 0 and low >= 1 and high <= 999999999)
                local volume = read(w[5])
                if j == n then
                    bars[j] = {start = slot * frame.minutes, o = open, h = high, l = low, c = close, v = volume}
                else
                    bars[j] = Save.freeze(slot*frame.minutes,open,high,low,close,volume)
                end
                slot, close = slot - 1, open
            end
            a.series[i] = bars
        end
    end
    assert(if compact then math.ceil(bit/8)==#data else pos == #data+1)
    return financialEnd
end

-- Keep the original save key. Publish the length and checksum last.
local function key(name, i)
    return if i == 1 then name else name .. " p" .. i
end

-- GameUI returns false, status on failure, but generation, nil, "not_read"
-- when the name is registered and unavailable for this load.
function Save.read(api,name,expected,i)
    local read,gen,part,err=pcall(api.save_get,key(name,i))
    if not read then return nil,nil,"read exception page "..i.." "..tostring(gen) end
    if type(gen)~="number" then
        local status=err or part or "unavailable"
        local detail=if status=="out_of_memory" or status=="full"
            then " (shared entry limit or allocation failure; check a copy with offline recovery)" else ""
        return nil,nil,"unread page "..i.." "..tostring(status)..detail,status
    end
    if gen<0 or gen>9007199254740992 or gen%1~=0 then return nil,nil,"invalid generation" end
    if expected and gen~=expected then return nil,nil,"generation changed at page "..i end
    if err then return nil,nil,"unread page "..i.." "..tostring(err),err end
    if part~=nil and (type(part)~="string" or #part==0 or #part>PAGE) then
        return gen,nil,"invalid length page "..i
    end
    return gen,part
end

function Save.load(api, name, generation, first)
    local pages = {first}
    if first==nil then
        -- Each probe permanently registers a shared VISE name. Do not scan
        -- every possible page when the root and first continuation are absent.
        local gen,tail,err=Save.read(api,name,generation,2)
        if err then return nil,err,gen~=nil end
        if tail then return nil,"missing root with surviving page 2",true end
        return pages
    end
    if type(first)~="string" or #first>PAGE then return nil,"invalid length page 1" end
    if first:sub(1,3)=="LX1" then return pages end
    if not first:match("^LX[2-6]") then return nil,"unsupported story format" end
    if #first<15 then return nil,"truncated story header" end
    local size=unpack("<I4",first,4)+15
    if size>MAX or size<=15 then return nil,"invalid story size" end
    if #first~=math.min(PAGE,size) then return nil,"invalid length page 1" end
    for i=2,math.ceil(size/PAGE) do
        local _,part,err=Save.read(api,name,generation,i)
        if err then return nil,err end
        if not part then return nil,"missing page "..i end
        if #part~=math.min(PAGE,size-(i-1)*PAGE) then return nil,"invalid length page "..i end
        pages[i]=part
    end
    return pages
end

local function writePage(api,name,generation,part)
    local called,ok,status=pcall(api.save_set,name,generation,part)
    if not called then return false,tostring(ok) end
    return ok,status
end

function Save.commit(api, name, generation, previous, data, market)
    if type(data)~="string" or #data==0 or #data>MAX then return nil,nil,"invalid checkpoint size" end
    local original=data
    -- Register new names in ascending order. A failed high page must not
    -- consume the last available name ahead of a lower page.
    local function fit(limit)
        local ok,small=pcall(Save.encode,market,limit)
        if ok then data=small end
        return ok
    end
    if market then
        if market.snapshots and #data>12*PAGE then fit(12*PAGE) end
        if market.saveBudget and #data>market.saveBudget and not fit(market.saveBudget) then return nil,nil,"insufficient story capacity" end
        if api.save_get then
            for i=math.max(2,#previous+1),math.ceil(#data/PAGE) do
                local _,_,err,status=Save.read(api,name,generation,i)
                if err then
                    if status~="out_of_memory" and status~="full" then return nil,i,err end
                    if not fit((i-1)*PAGE) then return nil,i,err end
                    market.saveBudget=(i-1)*PAGE
                    break
                end
            end
        end
    end
    local pages = {}
    for i = math.ceil(#data / PAGE), 1, -1 do
        local part = data:sub((i-1)*PAGE + 1, i*PAGE)
        pages[i] = part
        if i == 1 or part ~= previous[i] then
            local ok,status=writePage(api,key(name,i),generation,part)
            if not ok then
                -- Newly registered pages were already checked in ascending
                -- order. A rejected write can be a load in progress.
                local torn=false
                local failed="write page "..i.." "..tostring(status or "rejected")
                for j, written in pages do
                    if j > i and previous[j] and previous[j] ~= written then
                        if not writePage(api,key(name,j),generation,previous[j]) then
                            torn=true
                            failed ..= " rollback failed page "..j
                        end
                    end
                end
                return nil,i,failed,torn
            end
        end
    end
    if market and market.snapshots and data~=original then
        local ok,written=pcall(market.snapshots,data,original)
        if not (ok and written) then market.snapshots=nil end
    end
    return pages
end

return Save
