"""Run python tests/take_saves.py [path-to-unpacked-1.4.x] with Luau on PATH."""
from pathlib import Path
import subprocess
import sys
import tempfile


def bundle(root):
    names = ("messages_en", "sites", "catalog", "clock", "dividends", "economy",
             "portfolio", "desk", "desk_save", "save", "market")
    parts = ["(function() local modules={} local function require(k) return assert(modules[k],k) end"]
    for name in names:
        path = root / "scripts/lib" / f"lx_{name}.luau"
        parts.append(f"modules.lx_{name}=(function()\n{path.read_text(encoding='utf-8-sig')}\nend)()")
    return "\n".join(parts) + "\nreturn modules end)()"


source = "local current=" + bundle(Path(__file__).resolve().parents[1])
source += "\nlocal stock=" + (bundle(Path(sys.argv[1])) if len(sys.argv) > 1 else "nil")
source += """
local function fresh(api)
    local m = api.lx_market.new(api.lx_catalog)
    m:setGameMinute(1065000000)
    m.cash = 10000000
    m.symbols.ECL.mark = 10000
    return m
end
local function create(api, kind, side, take)
    local m = fresh(api)
    local limit = if kind == "market" then nil elseif side == 1 then 9500 else 10500
    assert(m:place({ticker="ECL", side=side, kind=kind, limit=limit,
        leverage=5, margin=5000, take=take}))
    return m:encode()
end
for _, kind in {"limit", "market"} do
    for _, side in {1, -1} do
        for _, take in {95, 96, 255, 256, 300} do
            local data = create(current, kind, side, take)
            local m = fresh(current)
            assert(m:decode(data) and m:encode()==data, "unstable save")
            local item = if kind == "limit" then m.desk.orders[1] else m.positions[1]
            assert(item.take == take)
            if stock then
                if take == 95 then
                    assert(create(stock, kind, side, take) == data)
                    assert(fresh(stock):decode(data))
                else
                    assert(not fresh(stock):decode(data), "stock accepted extended TP")
                    item.take = 95
                    assert(fresh(stock):decode(m:encode()), "downgrade after lowering TP failed")
                end
            end
        end
    end
end
print("PASS 20 TP round trips (long/short, pending/open); stock comparison:", stock ~= nil)
"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "take.luau"
    path.write_text(source, encoding="utf8")
    subprocess.run(["luau", str(path)], check=True)
