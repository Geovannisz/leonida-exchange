-- Injected by recover.py from the packaged game modules. All payload bytes
-- are escaped decimal literals. Never execute code from an archive.
local S = modules.lx_save
local function market()
    return modules.lx_market.new(modules.lx_catalog)
end

local source = market()
local function load(data)
    local function part(i) return data:sub((i - 1) * 4096 + 1, i * 4096) end
    local api = {save_get = function(key)
        return 1, part(tonumber(key:match(" p(%d+)$")))
    end}
    return table.concat(assert(S.load(api, "Leonida Exchange 0.1", 1, part(1))))
end
local preserved
if salvage then
    preserved=S.inspectUntradedLX5(source,raw)
else
    assert(source:decode(load(raw)))
end
if cached then
    local n = S.restore(market(), raw)
    assert(#cached > #raw and S.restore(market(), cached) == n)
    assert(raw:sub(16,n) == cached:sub(16,n), "mismatched cache")
    assert(source:decode(raw, function() return cached end))
end
-- Recovery only compacts the original financial schema. Migration belongs
-- to the live app. Dropping an existing TD1 block would discard reserves.
source.recoverLegacy=not source.hasDeskData
local full = S.encode(source)
local compact = S.encode(source, budget)
if preserved then
    assert(full==compact and full:sub(16,preserved)==raw:sub(16,preserved), "account changed")
end
local fullEnd = S.restore(market(), full)
local compactEnd = S.restore(market(), compact)
assert(fullEnd == compactEnd and full:sub(16, fullEnd) == compact:sub(16, compactEnd))
local restored = market()
assert(restored:decode(load(compact), function(k)
    assert(k == compact)
    return full
end))

local function same(a, b)
    if type(a) ~= "table" then
        assert(a == b, "financial or history mismatch")
        return
    end
    for k, v in a do same(v, b[k]) end
    for k in b do assert(a[k] ~= nil, "unexpected field "..tostring(k)) end
end

assert(source:portfolio() == restored:portfolio())
for _, p in source.positions do p.ex = p.ex or 0 end
same(source.positions, restored.positions)
same(source.ledger, restored.ledger)
-- LX5 did not have a dividend cursor. Encoding initializes it at load time.
if raw:sub(1,3) == "LX6" then
    same(source.dividends.transfer, restored.dividends.transfer)
    assert(source.dividends.pending == restored.dividends.pending)
end
restored.recoverLegacy=not restored.hasDeskData
assert(S.encode(restored) == full, "unstable re-encoding")
local bars = 0
for i, asset in source.assets do
    for j, series in asset.series do
        local other = restored.assets[i].series[j]
        assert(#series == #other, "cache lost history")
        for k, v in series do same(S.thaw(v), S.thaw(other[k])) end
        bars += #series
    end
end
local function hex(s)
    return (s:gsub(".", function(c) return string.format("%02x", string.byte(c)) end))
end
print(#source.positions, #source.ledger, bars)
print(hex(compact))
print(hex(full))
