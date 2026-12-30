"""Run with python tests/account_receipts.py and a Luau CLI on PATH."""
from pathlib import Path
import subprocess
import tempfile

bridge = Path(__file__).resolve().parents[1] / "scripts/lib/lx_account.luau"
source = """
local handlers = {}
local vise = {events = {
    on = function(k, fn) handlers[k] = fn end,
    emit = function() end,
}}
local Account = (function()
""" + bridge.read_text(encoding="utf8") + """
end)()
for _, op in {"add", "take"} do
    for _, late in {false, true} do
        for _, approved in {false, true} do
            local a = Account.new("LX")
            local function connect()
                handlers["leonida_account.ready"]({v=1, who="Jason", balance=500})
            end
            connect()
            local callbacks, reconciled = 0, 0
            a.onLateReply = function(tx, reply)
                assert(tx.op == op and reply.ok == approved)
                reconciled += 1
            end
            local sent, id = a[op](a, 100, "test", function(r)
                callbacks += 1
                if late then assert(r.ambiguous) else assert(r.ok == approved) end
            end)
            assert(sent)
            local reply = handlers["leonida_account.reply"]
            if late then
                a:tick(3, false, nil)
                connect()
                assert(a:locked() and callbacks == 1 and not a:add(1))
            end
            local function invalid(event)
                reply(event)
                assert(if late then a:locked() and reconciled == 0 else a:busy() and callbacks == 0)
            end
            invalid({v=1,id=id})
            invalid({v=1,id=id,ok=true,who="Jason",amount=99,balance=401})
            invalid({v=1,id=id,ok=true,who="Lucia",amount=100,balance=400})
            invalid({v=1,id=id,ok=true,who="Jason",amount=100,balance=0/0})
            invalid({v=1,id=id,ok=false,who="Jason",amount=100,balance=500})
            invalid({v=1,id=id,ok=true,who="Jason",amount=100,balance=400,op="balance"})
            -- Protocol 1 echoes the ID, not the operation. A decline carries zero.
            local r = {v=1,id=id,ok=approved,who="Jason",amount=if approved then 100 else 0,
                balance=if not approved then 500 elseif op=="take" then 400 else 600}
            reply(r)
            reply(r)
            assert(callbacks == 1 and reconciled == (if late then 1 else 0))
            assert(not a:locked() and not a:busy() and a:balance()==r.balance)
        end
    end
end
-- Character switch with request in flight: matching original account triggers refresh without
-- leaking the previous character's balance; mismatched account stays rejected and locks on timeout.
for _, op in {"add", "take"} do
    local a = Account.new("LX")
    handlers["leonida_account.ready"]({v=1, who="Jason", balance=500})
    local cbResult = nil
    local sent, id = a[op](a, 100, "switch", function(r) cbResult = r end)
    assert(sent)
    a:onPedChange("ped_lucia", 2)
    assert(a:busy() and a:balance() == nil)
    -- Mismatched account while switched must not resolve the Jason request.
    handlers["leonida_account.reply"]({v=1, id=id, ok=true, who="Lucia", amount=100, balance=900})
    assert(cbResult == nil and a:busy())
    -- Genuine reply for Jason resolves callback and triggers balance refresh for Lucia.
    local afterBal = if op == "take" then 400 else 600
    handlers["leonida_account.reply"]({v=1, id=id, ok=true, who="Jason", amount=100, balance=afterBal})
    assert(cbResult and cbResult.ok == true and a.refreshing == true and a:balance() == nil)
    handlers["leonida_account.ready"]({v=1, who="Lucia", balance=900})
    assert(not a:busy() and not a:locked() and a.who == "Lucia" and a:balance() == 900)
end
-- Character switch with request in flight, then save reload (reset) before reply arrives:
-- stale reply from the previous session generation is ignored cleanly.
for _, op in {"add", "take"} do
    local a = Account.new("LX")
    handlers["leonida_account.ready"]({v=1, who="Jason", balance=500})
    local callbacks, reconciled = 0, 0
    a.onLateReply = function() reconciled += 1 end
    local sent, id = a[op](a, 100, "reload", function() callbacks += 1 end)
    assert(sent)
    a:onPedChange("ped_lucia", 2)
    a:reset(10)
    assert(not a:busy() and not a:locked())
    handlers["leonida_account.reply"]({v=1, id=id, ok=true, who="Jason", amount=100,
        balance=if op == "take" then 400 else 600})
    assert(callbacks == 0 and reconciled == 0 and a:balance() == nil)
    handlers["leonida_account.ready"]({v=1, who="Jason", balance=500})
    assert(a:active() and not a:locked() and a:balance() == 500)
end
print("PASS Protocol 1: add/take, timely/late, success/decline, invalid/duplicate, ped-switch and reload receipts")
"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "account.luau"
    path.write_text(source, encoding="utf8")
    subprocess.run(["luau", str(path)], check=True)
