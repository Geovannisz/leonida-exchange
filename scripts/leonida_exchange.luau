local DeskUI = require("lx_desk_ui")
local Save = require("lx_save")
local Dividends = require("lx_dividends")
local Market = require("lx_market")
local Catalog = require("lx_catalog")
local View = require("lx_view")
local Game = require("lx_game")
local Handset = require("lx_handset")
local Locale = require("lx_locale")
local PhoneHud = require("lx_phone_hud")
local Badges = require("lx_badges")
local Account = require("lx_account")

local NAME = "Leonida Exchange 0.1" -- Stable story save key across releases.
local LIMIT = 999999999
local VERSION = "1.4.2"
local phone = vise.gameui.phone
local input = vise.input
local app = {
    market = Market.new(Catalog), view = View.new(), game = Game.new(), handset = Handset.new(),
    locale = Locale.new("en"), nextLocaleCheck = 0, phoneHud = PhoneHud.new(),
    account = Account.new(), linkPending = nil, splitPending = nil, pendingIncome = 0,
    laBalance = nil, bmBalance = nil, bmSpendable = nil, receiptReview = nil,
    accountSaveFault = false,
    sellChoices = {}, quantity = 1, tab = 3, asset = 1, frame = 1,
    filter = 1, newsRow = 1,
    amounts = {5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000, 50000},
    overlay = false, awaiting = true, generation = nil,
    time = 0, lastWorld = -1, lastBank = -1, mountAt = -1,
    invalidate = true, painted = -1, held = {},
}

function app:recomputeTotals()
    local la = if self.account and self.account:active() then self.account:balance() else nil
    local bm = self.bmBalance
    local bmSpend = self.bmSpendable
    local total = if la ~= nil or bm ~= nil then (la or 0) + (bm or 0) else nil
    local spend = if la ~= nil or bmSpend ~= nil then (la or 0) + (bmSpend or 0) else nil
    if self.laBalance ~= la or self.bankBalance ~= total or self.spendable ~= spend then
        self.laBalance = la
        self.bankBalance = total
        self.spendable = spend
        self.invalidate = true
    end
end

function app:pollBalances()
    local ready = self.game:bankReady()
    local bm = if ready then self.game:bank(0) else nil
    local bmSpend = if ready then self.game:spendable() else nil
    if self.bmBalance ~= bm or self.bmSpendable ~= bmSpend then
        self.bmBalance = bm
        self.bmSpendable = bmSpend
        self.invalidate = true
    end
    self:recomputeTotals()
    self.lastBank = self.time
end

app.account.onUpdate = function()
    app:recomputeTotals()
end

app.account.onLateReply = function(amb, e)
    if app.awaiting or not app.market then return end
    local cur = app.market
    app:recomputeTotals()
    app.invalidate = true
    if amb.op == "add" then
        if e and e.ok == true then
            local added = math.floor(tonumber(e.amount) or 0)
            if added > 0 then
                local deducted = math.min(cur.cash, added * 100)
                cur.cash -= deducted
                local paidIncome = math.min(app.pendingIncome or 0, deducted)
                app.pendingIncome = math.max(0, (app.pendingIncome or 0) - paidIncome)
                if paidIncome > 0 then
                    cur:queueNotice(cur:news("dividends", "div_paid", {paidIncome}), 3)
                end
                cur.dirty = true
                if not app:checkpoint() then
                    app.accountSaveFault = true
                    app:messageFor("bank_locked")
                end
                app.game.amountDelta = added
                if app.overlay then
                    app.phoneDelta, app.phoneDeltaUntil = added, app.time + 3
                elseif paidIncome == 0 then
                    cur:queueNotice({key="bank_delta",category="market",delta=added,provider=app:bankLabel()},3)
                end
                vise.log("[LX] leonida-account late add reconciled amount="..tostring(added).." laBalance="..tostring(app.laBalance))
            end
        else
            app.nextCredit = math.max(app.nextCredit or 0, app.time + 1)
            vise.log("[LX] leonida-account late add declined; settlement unlocked err="..tostring(e and e.error))
        end
    elseif amb.op == "take" then
        if e and e.ok == true then
            local taken = math.floor(tonumber(e.amount) or 0)
            if taken > 0 then
                cur.cash += taken * 100
                cur.dirty = true
                if not app:checkpoint() then
                    app.accountSaveFault = true
                    app:messageFor("bank_locked")
                end
                app.nextCredit = 0
                vise.log("[LX] leonida-account late take buffered into LX6 cash for refund amount="..tostring(taken))
            end
        else
            vise.log("[LX] leonida-account late take declined; settlement unlocked err="..tostring(e and e.error))
        end
    end
end

function app:bankLocked()
    return self.bankFault == true or self.accountSaveFault == true or self.market.desk.booking ~= nil or (self.account ~= nil and self.account:locked())
end

function app:txNote(kind, ticker)
    local zh = self.locale.tag == "zh-CN"
    if kind == "dividend" then return if zh then "股息派发" else "Dividend payout" end
    if kind == "buy" then return (if zh then "买入 " else "Buy ") .. (ticker or "") end
    if kind == "sell" then return (if zh then "卖出 " else "Sell ") .. (ticker or "") end
    return if zh then "交易结算" else "Trade settlement"
end

function app:bankReady()
    if self.account and self.account:active() then return true end
    return self.game:bankReady()
end

function app:bankLabel(compact)
    if self.account and self.account:active() then
        if self.locale.tag == "zh-CN" then return "银行账户" end
        return if compact then "Bank" else "Leonida Account"
    end
    if self.locale.tag == "zh-CN" then return "元交账户" end
    return "BuckMe"
end

function app:readSpendable()
    local la = if self.account and self.account:active() then self.account:spendable() else nil
    local bm = if self.game:bankReady() then self.game:spendable() else nil
    if la == nil and bm == nil then return nil end
    return (la or 0) + (bm or 0)
end

function app:readBankBalance()
    local la = if self.account and self.account:active() then self.account:balance() else nil
    local bm = if self.game:bankReady() then self.game:bank(0) else nil
    if la == nil and bm == nil then return nil end
    return (la or 0) + (bm or 0)
end

local function sound(cue)
    if vise.audio and vise.audio.play then
        pcall(vise.audio.play,"lib/lx_" .. cue .. ".wav")
    end
end

local function log(message)
    vise.log("[LX] " .. message)
end

function app:messageFor(message)
    self.message = if type(message) == "string" then {key = message} else message
    self.messageUntil = self.time + 4
    self.invalidate = true
end

function app:refreshLocale()
    if self.time < self.nextLocaleCheck then return end
    self.nextLocaleCheck = self.time + 1
    local id = Game.language()
    if id == nil or id == self.localeId then return end
    local tag = Locale.resolve(id) or "en"
    if self.locale.tag ~= tag then
        self.locale = Locale.new(tag)
        self.account:setFrom(self.locale:brand())
        self.invalidate = true
    end
    self.localeId = id
    log(string.format("game language 0x%08X -> %s", id, tag))
end

local function wrap(index, count)
    return (index - 1) % count + 1
end

function app:checkpoint(payload)
    if self.awaiting or self.generation == nil then return false end
    if not payload then
        local ok,result=pcall(self.market.encode,self.market)
        if ok then payload=result end
    end
    local pages,_,reason,torn
    if payload then
        pages,_,reason,torn=Save.commit(vise.gameui,NAME,self.generation,self.pages,payload,self.market)
    else
        reason="story encoding failed"
    end
    if not pages then
        if self.writeError~=reason then log("story checkpoint blocked: "..tostring(reason)) end
        self.writeError=reason
        if torn then
            self.awaiting,self.badSave,self.readAfter=true,true,self.time+1
            self.protectedGeneration=self.generation
        end
        self.market.dirty = true
        self.retryAt = self.time + 2
        self:messageFor("save_unavailable")
        return false
    end
    self.retryAt,self.writeError=nil,nil
    self.accountSaveFault=false
    self.market.dirty = false
    self.pages = pages
    return true
end

-- Revalidate the generation before changing money, without serializing
-- the whole chart twice in one VISE callback.
function app:preflight()
    if self.awaiting or not self.generation then return false end
    if not self.pages[1] then return self:checkpoint() end
    local gen,root,err=Save.read(vise.gameui,NAME,self.generation,1)
    if gen and not err and root==self.pages[1] and vise.gameui.save_set(NAME,gen,root) then return true end
    self:messageFor("save_unavailable")
    return false
end

function app:session()
    local generation,blob,err=Save.read(vise.gameui,NAME,nil,1)
    if err then
        if err=="unread page 1 unavailable" and not self.waitingBridge then
            self.waitingBridge=true
            log("VISE story save API offline. Check save blob installation in vise.log. On Tequila try the standard renderer. No account created.")
        end
        if generation then self.protectedGeneration=generation end
        if self.readError~=err then log("story read unavailable: "..err) end
        self.readError=err
        self.awaiting,self.invalidate=true,true
        return false
    end
    if self.waitingBridge then
        self.waitingBridge=nil
        log("story save API ready; validating account")
    end
    if generation==self.generation and not self.badSave and blob==self.pages[1]
        and self.protectedGeneration~=generation then
        if self.awaiting then self.invalidate=true end
        self.awaiting,self.readError=false,nil
        return true
    end
    if generation==self.generation and self.badSave and self.time<self.readAfter then return false end
    local pages,reason,orphan
    if generation==self.generation and not self.badSave and self.pages[1] then self.protectedGeneration=generation end
    if not blob and self.protectedGeneration==generation then
        reason="previously observed story data disappeared"
    else
        pages,reason,orphan=Save.load(vise.gameui,NAME,generation,blob)
    end
    local candidate=Market.new(Catalog)
    local valid=pages~=nil
    if valid and blob then valid,reason=candidate:decode(table.concat(pages),input.lx_snapshot) end
    if not valid then
        if blob or orphan then self.protectedGeneration=generation end
        if self.readError~=reason or generation~=self.generation then
            log("story generation "..generation.." protected: "..tostring(reason))
        end
        -- Only repeated slot exhaustion on a known root can schedule repair.
        local page=type(reason)=="string" and reason:match("^unread page (%d+) out_of_memory")
        if page and blob and #blob==4096 and input.lx_recover and self.recoveryRoot~=blob then
            if self.capacityRoot==blob and generation==self.generation and self.readError==reason then
                self.recoveryRoot=blob
                local ok,started=pcall(input.lx_recover,blob,tonumber(page)-1)
                log(if ok and started then "recovery queued for game exit; see Leonida-Recovery/automatic.log"
                    else "automatic recovery unavailable; use Recover.cmd")
            end
            self.capacityRoot=blob
        else self.capacityRoot=nil end
        self.readError=reason
        self.generation,self.badSave,self.awaiting=generation,true,true
        self.readAfter,self.invalidate=self.time+1,true
        return false
    end
    self.retryAt,self.writeError=nil,nil
    self.readError,self.protectedGeneration=nil,nil
    self.reading, self.origin, self.noticeLink, self.article = nil, nil, nil, nil
    self.bankFault = false
    self.accountSaveFault = false
    self.receiptReview=nil
    self.income,self.incomeReport,self.spendable,self.deferredDrip=nil,nil,nil,nil
    self.quantity,self.quantityTicker,self.accel=1,nil,nil
    self.sellChoices={}
    self.nextCredit, self.desk, self.lastBank = self.time + 1.5, nil, -1
    self.linkPending, self.splitPending, self.pendingIncome = nil, nil, 0
    self.laBalance, self.bmBalance, self.bmSpendable = nil, nil, nil
    self.nextAlert,self.hudPreview,self.hudResume,self.hudReason = nil,nil,nil,nil
    self.checkHudAt,self.hudBlocked=nil,nil
    self.generation = generation
    self.report, self.quick, self.chartEnd = nil, nil, nil
    self.phoneDelta=nil
    self.market = candidate
    local adjusted=candidate:settleFractionalShares()
    if adjusted>0 then log("legacy fractional lots settled: "..adjusted) end
    self.market.archive = input.lx_history
    self.market.snapshots = input.lx_snapshot
    self.game = Game.new()
    self.filter, self.newsRow, self.bankBalance, self.painted = 1, 1, nil, -1
    self.pages,self.badSave,self.awaiting,self.invalidate=pages,false,false,true
    self.account:reset(self.time)
    log("story generation "..generation.." loaded format="..(if blob then blob:sub(1,3) else "new")..
        " pages="..#pages.." positions="..#candidate.positions.." trades="..#candidate.ledger)
    return true
end

local function snapshotOrders(m)
    return {desk=m:deskSnapshot(),revision=m.revision,dirty=m.dirty,dividends=table.clone(m.dividends),pendingAlerts=table.clone(m.pendingAlerts),turnover=table.clone(m.turnover), cash = m.cash, realized = m.realized, positions = table.clone(m.positions),
        variants = table.clone(m.variants), alerts = table.clone(m.alerts), ledger = table.clone(m.ledger), headlines = table.clone(m.headlines)}
end

local function rollback(m, snapshot)
    for k, v in snapshot do m[k] = v end
end

-- m.cash persists only unposted credits and fractional dollars. BuckMe
-- itself is never copied into the portfolio or restored from a story blob.
-- A queued bank transaction may not show in the inventory until later.
-- A persisted reservation is only observed, never submitted a second time.
-- A receipt can be missed when another game transaction changes the total.
-- Clearing a reservation never sends, reverses or simulates a bank operation.
function app:clearReceipt(tx,manual)
    local m=self.market
    local account=if tx==m.desk.booking then m.desk else m.dividends
    local key=if account==m.desk then "booking" else "transfer"
    if not tx or account[key]~=tx then return false end
    account[key]=nil
    if not self:checkpoint() then
        account[key]=tx
        self.invalidate=true
        return false
    end
    self.bankFault=false
    self.receiptReview=nil
    self.invalidate=true
    if manual then log("BuckMe pending receipt acknowledged by player, no money moved") end
    return true
end

function app:reviewReceipt(request,confirm)
    local m=self.market
    local tx=m.desk.booking or m.dividends.transfer
    local r=self.receiptReview
    if not tx or self.tab~=5 or self.income or self.awaiting or self.opening or m.wakeMinute
        or not self.overlay or not self.handset.visible then
        self.receiptReview=nil
        return false
    end
    if r and (r.tx~=tx or r.generation~=self.generation or self.time>=r.expires) then
        self.receiptReview=nil
        self.invalidate=true
        return true
    end
    if not tx.reviewAt or self.time<tx.reviewAt then return false end
    if not tx.reviewVisible then
        tx.reviewVisible=true
        self.invalidate=true
    end
    if not request and not r then return false end
    if r and not confirm then return true end
    local total,stack=self.game:bank(0),self.game:spendable()
    if not total or not stack or stack>total then
        self.receiptReview=nil
        self:messageFor("bank_unavailable")
        return true
    end
    if not r then
        self.receiptReview={tx=tx,generation=self.generation,total=total,stack=stack,
            expected=tx.total or tx.before+tx.amount,expires=self.time+20}
        self.invalidate=true
        return true
    end
    if not r.shown or self.time-r.shown<2 then return true end
    self.receiptReview=nil
    self.invalidate=true
    if total~=r.total or stack~=r.stack or total==r.expected and (not tx.stack or tx.stack==stack) then
        tx.poll=nil
        self:messageFor("td_dirty")
    elseif self:preflight() and self:clearReceipt(tx,true) then
        self.bmBalance,self.bmSpendable,self.lastBank=total,stack,self.time
        self:recomputeTotals()
        self.nextCredit=self.time+2
    end
    return true
end

function app:observeCredit()
    -- A crash between the synchronous stack write and its receipt can leave
    -- the post-trade portfolio reserved. Never repeat the original mutation.
    local pending=self.market.desk.booking
    if pending then
        if self.time<(pending.poll or 0) then return end
        pending.reviewAt=pending.reviewAt or self.time+30
        pending.poll=self.time+0.25
        local total,stack=self.game:bank(0),self.game:spendable()
        if total==pending.total and stack==pending.stack then
            if not self:clearReceipt(pending,false) then return end
            self.bmBalance,self.bmSpendable,self.lastBank=total,stack,self.time
            self:recomputeTotals()
            self.invalidate=true
            log("BuckMe interrupted booking reconciled by readback")
        elseif not pending.warned then
            pending.warned=true
            self:messageFor("bank_locked")
            log("BuckMe interrupted booking unresolved, no resend")
        end
        return
    end
    local b=self.market.dividends
    local tx=b.transfer
    if not tx or self.time<(tx.poll or 0) then return end
    tx.reviewAt=tx.reviewAt or self.time+30
    tx.poll=self.time+(if self.time<tx.reviewAt then 0.05 else 0.25)
    local total=self.game:bank(0)
    if total==tx.before+tx.amount then
        if not self:clearReceipt(tx,false) then return end
        self.game.amountDelta=tx.amount
        if tx.income>0 then self.market:queueNotice(self.market:news("dividends","div_paid",{tx.income}),3) end
        self.bmBalance,self.bmSpendable,self.lastBank=total,self.game:spendable(),self.time
        self:recomputeTotals()
        self.invalidate=true
        log("BuckMe native credit confirmed delta="..tx.amount)
    elseif not tx.deadline then tx.deadline=self.time+10
    elseif self.time>tx.deadline and not tx.warned then
        tx.warned=true
        log("BuckMe credit unresolved, no resend. expected="..(tx.before+tx.amount).." observed="..tostring(total))
        self:messageFor("bank_locked")
    end
end

function app:rejectOrder(key)
    self:messageFor(key)
    self.message.rejected=true
    sound("reject")
    log("order rejected: "..key)
end

function app:trade(cost, mutate, automatic, onDone, note)
    local timer=vise.perf and vise.perf.now_ms
    local start=timer and timer()
    local previous=self.message
    local function finishTiming()
        if start then
            local ms=timer()-start
            if ms>=30 then log(string.format("slow settlement %.1f ms, pages=%d",ms,#(self.pages or {}))) end
        end
    end
    if self:bankLocked() then
        self:messageFor("bank_locked")
        if not automatic then self:rejectOrder("bank_locked") end
        if onDone then onDone(false) end
        finishTiming()
        return false
    end
    local laActive = self.account and self.account:active()
    if cost > 0 then
        if laActive then
            if self.market.wakeMinute then
                self:messageFor("trade_sync")
                if not automatic then self:rejectOrder("trade_sync") end
                if onDone then onDone(false) end
                finishTiming()
                return false
            end
            if self.market.dividends.transfer or self.linkPending or self.splitPending or self.account:busy() then
                self:messageFor("trade_wait")
                if not automatic then self:rejectOrder("trade_wait") end
                if onDone then onDone(false) end
                finishTiming()
                return false
            end
            if self:bankLocked() then
                self:messageFor("bank_locked")
                if not automatic then self:rejectOrder("bank_locked") end
                if onDone then onDone(false) end
                finishTiming()
                return false
            end
            self:pollBalances()
            local availLA = self.laBalance
            local availBM = self.bmSpendable
            if availLA == nil and availBM == nil then
                self:messageFor("bank_unavailable")
                if not automatic then self:rejectOrder("bank_unavailable") end
                if onDone then onDone(false) end
                finishTiming()
                return false
            end
            local sumLA = availLA or 0
            local sumBM = availBM or 0
            if cost > LIMIT or cost > sumLA + sumBM then
                self:messageFor("bank_limit")
                if not automatic then self:rejectOrder("bank_limit") end
                if onDone then onDone(false) end
                finishTiming()
                return false
            end
            local fromLA = math.min(cost, sumLA)
            local fromBM = cost - fromLA
            if fromLA == 0 then
                local ok = self:book(fromBM, mutate)
                if not ok and not automatic then
                    self:rejectOrder(if self.message and self.message~=previous then self.message.key else "order_rejected")
                end
                if onDone then onDone(ok == true) end
                finishTiming()
                return ok
            elseif fromBM == 0 then
                local ok, pending = self:bookAccount(fromLA, mutate, automatic, onDone, note)
                if not ok and not pending and not automatic then
                    self:rejectOrder(if self.message and self.message~=previous then self.message.key else "order_rejected")
                end
                if not ok and not pending and onDone then onDone(false) end
                finishTiming()
                return ok
            else
                local ok, pending = self:bookSplit(cost, fromLA, fromBM, mutate, automatic, onDone, note)
                if not ok and not pending and not automatic then
                    self:rejectOrder(if self.message and self.message~=previous then self.message.key else "order_rejected")
                end
                if not ok and not pending and onDone then onDone(false) end
                finishTiming()
                return ok
            end
        end
        local ok=self:book(cost,mutate)
        if not ok and not automatic then
            self:rejectOrder(if self.message and self.message~=previous then self.message.key else "order_rejected")
        end
        if onDone then onDone(ok == true) end
        finishTiming()
        return ok
    end
    if laActive then
        local ok, pending = self:bookAccount(0, mutate, automatic, onDone, note)
        if not ok and not pending and not automatic then
            self:rejectOrder(if self.message and self.message~=previous then self.message.key else "order_rejected")
        end
        if not ok and not pending and onDone then onDone(false) end
        finishTiming()
        return ok
    end
    local ok=self:book(0,mutate)
    if not ok and not automatic then
        self:rejectOrder(if self.message and self.message~=previous then self.message.key else "order_rejected")
    end
    if onDone then onDone(ok == true) end
    finishTiming()
    return ok
end

function app:bookSplit(cost, fromLA, fromBM, mutate, automatic, onDone, note)
    if self.market.wakeMinute then self:messageFor("trade_sync") return false end
    if self.market.dividends.transfer or self.linkPending or self.splitPending or self.account:busy() then
        self:messageFor("trade_wait")
        return false
    end
    if self:bankLocked() then self:messageFor("bank_locked") return false end
    if not self:preflight() then return false end
    local g, m = self.game, self.market
    local laBefore = self.account:spendable()
    local bmBefore = if g:bankReady() then g:bank(0) else nil
    local bmStack = if g:bankReady() then g:spendable() else nil
    self.bmBalance, self.bmSpendable = bmBefore, bmStack
    self:recomputeTotals()
    if not laBefore or not bmBefore or not bmStack then
        self:messageFor(if self.account:busy() then "trade_wait" else "bank_unavailable")
        return false
    end
    if laBefore < fromLA or bmBefore < fromBM or bmStack < fromBM or bmStack > bmBefore then
        self:messageFor("bank_limit")
        return false
    end
    if m.cash + cost * 100 > LIMIT * 100 then self:messageFor("trade_wait") return false end
    local drySnap = snapshotOrders(m)
    m.cash += cost * 100
    local dryOk, dryAccepted, dryReason = pcall(mutate)
    rollback(m, drySnap)
    if not dryOk or not dryAccepted then
        if not dryOk then log("split order dry-run aborted: "..tostring(dryAccepted)) end
        self:messageFor(if type(dryReason) == "string" then dryReason else "order_rejected")
        return false
    end
    local gen = self.generation
    local takeNote = note or self:txNote("settlement")
    self.linkPending = { op = "take", cost = cost, fromLA = fromLA, fromBM = fromBM, note = takeNote, startedAt = self.time }
    self.splitPending = {
        gen = gen, cost = cost, fromLA = fromLA, fromBM = fromBM,
        mutate = mutate, automatic = automatic, onDone = onDone, note = takeNote, reply = nil,
    }
    self.invalidate = true
    local sent, errKey = self.account:take(fromLA, takeNote, function(r)
        if self.splitPending and self.splitPending.gen == gen then
            self.splitPending.reply = r or { ok = false, error = "empty_reply" }
        else
            self.linkPending = nil
        end
    end)
    if not sent then
        self.linkPending = nil
        self.splitPending = nil
        self:messageFor(errKey or "bank_unavailable")
        return false
    end
    return false, true
end

function app:finishSplit()
    local sp = self.splitPending
    if not sp or not sp.reply then return end
    self.splitPending = nil
    self.linkPending = nil
    if self.generation ~= sp.gen or self.awaiting then return end
    self:recomputeTotals()
    self.invalidate = true
    local r = sp.reply
    if not r or not r.ok then
        local reason = if r and r.ambiguous then "bank_locked"
            elseif r and r.timeout then "trade_wait"
            elseif r and type(r.who) == "string" and r.who ~= "" and type(r.balance) == "number" and r.balance < sp.fromLA then "bank_limit"
            elseif r and (type(r.who) ~= "string" or r.who == "") then "bank_unavailable"
            else "bank_declined"
        log("split take rejected fromLA="..tostring(sp.fromLA).." err="..tostring(r and r.error))
        if not sp.automatic then self:rejectOrder(reason) end
        if sp.onDone then sp.onDone(false, reason) end
        return
    end
    local taken = math.floor(tonumber(r.amount) or 0)
    local g, cur = self.game, self.market
    local snap = snapshotOrders(cur)
    local bookingPersisted = false
    local function refundTaken(reason)
        rollback(cur, snap)
        if taken > 0 then
            cur.cash += taken * 100
            cur.dirty = true
        end
        local saved = if taken > 0 or bookingPersisted then self:checkpoint() else true
        if taken > 0 then
            self.nextCredit = 0
            log("split take buffered for refund amount="..tostring(taken).." reason="..reason)
        end
        if bookingPersisted and not saved then
            self.bankFault = true
        elseif taken > 0 and not saved then
            self.accountSaveFault = true
        end
        self:pollBalances()
        local finalReason = if self.bankFault or self.accountSaveFault then "bank_locked" else reason
        if not sp.automatic then self:rejectOrder(finalReason) end
        if sp.onDone then sp.onDone(false, finalReason) end
    end
    if taken ~= sp.fromLA then
        refundTaken("bank_declined")
        return
    end
    local bmBefore = if g:bankReady() then g:bank(0) else nil
    local bmStackNow = if g:bankReady() then g:spendable() else nil
    if not bmBefore or not bmStackNow or bmStackNow > bmBefore or bmStackNow < sp.fromBM then
        refundTaken(if bmStackNow and bmStackNow < sp.fromBM then "bank_limit" else "bank_declined")
        return
    end
    cur.cash += (taken + sp.fromBM) * 100
    local completed, accepted, rejectKey = pcall(sp.mutate)
    if not completed or not accepted then
        if not completed then log("split order aborted after take: "..tostring(accepted)) end
        refundTaken(if type(rejectKey) == "string" then rejectKey else "order_rejected")
        return
    end
    local okEnc, payload = pcall(cur.encode, cur)
    if not okEnc then
        refundTaken("save_unavailable")
        return
    end
    local expected = bmBefore - sp.fromBM
    local booking = { total = expected, stack = bmStackNow - sp.fromBM }
    cur.desk.booking = booking
    if not self:checkpoint() then
        refundTaken("save_unavailable")
        return
    end
    bookingPersisted = true
    local called, reported, observed, uncertain, stale = pcall(g.bank, g, -sp.fromBM, bmBefore)
    local after = observed
    local verified = called and reported == expected and after == expected
    if verified then cur.desk.booking = nil end
    if not verified or not self:checkpoint(payload) then
        if called and after and after ~= bmBefore and after == reported then
            local reverted, _, restored, mismatch = pcall(g.bank, g, bmBefore - after, after)
            uncertain = not reverted or mismatch or restored ~= bmBefore
        end
        self.bmBalance, self.bmSpendable = g:bank(0), g:spendable()
        self:recomputeTotals()
        if not stale and (not called or uncertain or (after and after ~= bmBefore and after ~= reported)) then
            cur.desk.booking = booking
            self.bankFault = true
            self:messageFor("bank_locked")
            if not sp.automatic then self:rejectOrder("bank_locked") end
            if sp.onDone then sp.onDone(false, "bank_locked") end
        else
            refundTaken(if not verified then "bank_declined" else "save_unavailable")
        end
        return
    end
    self.bmBalance, self.bmSpendable = after, g:spendable()
    self:recomputeTotals()
    self.lastBank = self.time
    self.invalidate = true
    g.amountDelta = -sp.cost
    if self.overlay then
        self.phoneDelta, self.phoneDeltaUntil = -sp.cost, self.time + 3
        log("split receipt on handset delta=-"..tostring(sp.cost).." minute="..tostring(cur.gameMinute))
    else
        cur:queueNotice({
            key = "bank_delta", category = "market", delta = -sp.cost,
            provider = if self.locale.tag == "zh-CN" then "银行账户 + 元交账户" else "Bank + BuckMe",
        }, 3)
    end
    log("split settled cost="..tostring(sp.cost).." fromLA="..tostring(taken).." fromBM="..tostring(sp.fromBM).." bmAfter="..tostring(after))
    if sp.onDone then sp.onDone(true) end
end

function app:bookAccount(cost, mutate, automatic, onDone, note)
    if self.market.wakeMinute then self:messageFor("trade_sync") return false end
    if self.market.dividends.transfer or self.linkPending or self.splitPending or self.account:busy() then
        self:messageFor("trade_wait")
        return false
    end
    if self:bankLocked() then self:messageFor("bank_locked") return false end
    if not self:preflight() then return false end
    local m = self.market
    local before = self.account:balance()
    local spend = self.account:spendable()
    self:recomputeTotals()
    if not before or not spend then
        self:messageFor(if self.account:busy() then "trade_wait" else "bank_unavailable")
        return false
    end
    if cost > 0 then
        if spend < cost or before < cost then self:messageFor("bank_limit") return false end
        if m.cash + cost * 100 > LIMIT * 100 then self:messageFor("trade_wait") return false end
        -- Dry-run mutation before debiting leonida-account so invalid orders never move money.
        local drySnap = snapshotOrders(m)
        m.cash += cost * 100
        local dryOk, dryAccepted, dryReason = pcall(mutate)
        rollback(m, drySnap)
        if not dryOk or not dryAccepted then
            if not dryOk then log("order dry-run aborted: "..tostring(dryAccepted)) end
            self:messageFor(if type(dryReason) == "string" then dryReason else "order_rejected")
            return false
        end
        local gen = self.generation
        local takeNote = note or self:txNote("settlement")
        self.linkPending = { op = "take", cost = cost, note = takeNote, startedAt = self.time }
        self.invalidate = true
        local sent, errKey = self.account:take(cost, takeNote, function(r)
            self.linkPending = nil
            if self.generation ~= gen or self.awaiting then return end
            self:recomputeTotals()
            self.invalidate = true
            if not r or not r.ok then
                local reason = if r and r.ambiguous then "bank_locked"
                    elseif r and r.timeout then "trade_wait"
                    elseif r and type(r.who) == "string" and r.who ~= "" and type(r.balance) == "number" and r.balance < cost then "bank_limit"
                    elseif r and (type(r.who) ~= "string" or r.who == "") then "bank_unavailable"
                    else "bank_declined"
                log("leonida-account take rejected cost="..tostring(cost).." err="..tostring(r and r.error))
                if not automatic then self:rejectOrder(reason) end
                if onDone then onDone(false, reason) end
                return
            end
            local taken = math.floor(tonumber(r.amount) or 0)
            local cur = self.market
            local snap = snapshotOrders(cur)
            cur.cash += taken * 100
            local completed, accepted, rejectKey = pcall(mutate)
            if not completed or not accepted then
                if not completed then log("order aborted after take: "..tostring(accepted)) end
                rollback(cur, snap)
                -- Keep taken funds safely in m.cash (saved in LX6) so the sweep immediately refunds them.
                cur.cash += taken * 100
                cur.dirty = true
                local saved = self:checkpoint()
                if not saved then
                    self.accountSaveFault = true
                end
                self.nextCredit = 0
                local reason = if not saved then "bank_locked" elseif type(rejectKey) == "string" then rejectKey else "order_rejected"
                log("leonida-account take buffered for refund amount="..tostring(taken).." reason="..reason)
                if not automatic then self:rejectOrder(reason) end
                if onDone then onDone(false, reason) end
                return
            end
            if not self:checkpoint() then
                cur.dirty = true
                self.accountSaveFault = true
                self:messageFor("bank_locked")
            end
            if taken > 0 then
                self.game.amountDelta = -taken
                if self.overlay then
                    self.phoneDelta, self.phoneDeltaUntil = -taken, self.time + 3
                    log("leonida-account receipt on handset delta=-"..tostring(taken).." minute="..tostring(cur.gameMinute))
                else
                    cur:queueNotice({key="bank_delta",category="market",delta=-taken,provider=self:bankLabel()},3)
                end
                log("leonida-account take settled amount="..tostring(taken).." laBalance="..tostring(self.laBalance).." who="..tostring(r.who))
            end
            if onDone then onDone(true) end
        end)
        if not sent then
            self.linkPending = nil
            self:messageFor(errKey or "bank_unavailable")
            return false
        end
        return false, true
    end

    -- Credit / zero-cost path: mutate and checkpoint m.cash into LX6 BEFORE emitting op="add".
    local snapshot = snapshotOrders(m)
    local completed, accepted, rejectKey = pcall(mutate)
    if not completed or not accepted then
        if not completed then log("order aborted: "..tostring(accepted)) end
        rollback(m, snapshot)
        self:messageFor(if type(rejectKey) == "string" then rejectKey else "order_rejected")
        return false
    end
    local b = m.dividends
    local room = math.max(0, LIMIT * 100 - m.cash)
    local income = math.min(b.pending, room)
    income = math.min(income, math.max(0, math.floor((m.cash + income) / 100) * 100 - m.cash))
    if income > 0 then
        b.pending -= income
        m.cash += income
    end
    local credit = math.floor(m.cash / 100)
    if automatic and credit == 0 and income == 0 and snapshot.revision == m.revision then
        rollback(m, snapshot)
        return false
    end
    local okEnc, payload = pcall(m.encode, m)
    if not okEnc or not self:checkpoint(payload) then
        rollback(m, snapshot)
        self:messageFor("save_unavailable")
        return false
    end
    if income > 0 then
        self.pendingIncome = (self.pendingIncome or 0) + income
    end
    self.invalidate = true

    if credit > 0 and not self.linkPending and not self.account:busy() and not self.account:locked() then
        local gen = self.generation
        local addNote = note or (if income > 0 and (self.pendingIncome or 0) >= credit * 100 then self:txNote("dividend") else self:txNote("settlement"))
        self.linkPending = { op = "add", credit = credit, note = addNote, startedAt = self.time }
        local sent = self.account:add(credit, addNote, function(r)
            self.linkPending = nil
            if self.generation ~= gen or self.awaiting then return end
            self:recomputeTotals()
            self.invalidate = true
            if r and r.ok then
                local cur = self.market
                local added = math.floor(tonumber(r.amount) or 0)
                local deducted = math.min(cur.cash, added * 100)
                cur.cash -= deducted
                local paidIncome = math.min(self.pendingIncome or 0, deducted)
                self.pendingIncome = math.max(0, (self.pendingIncome or 0) - paidIncome)
                if paidIncome > 0 then
                    cur:queueNotice(cur:news("dividends", "div_paid", {paidIncome}), 3)
                end
                cur.dirty = true
                if not self:checkpoint() then
                    self.accountSaveFault = true
                    self:messageFor("bank_locked")
                end
                if cur.cash + cur.dividends.pending < 100 then self.nextCredit = 0 end
                if added > 0 then
                    self.game.amountDelta = added
                    if self.overlay then
                        self.phoneDelta, self.phoneDeltaUntil = added, self.time + 3
                        log("leonida-account receipt on handset delta=+"..tostring(added).." minute="..tostring(cur.gameMinute))
                    elseif paidIncome == 0 then
                        cur:queueNotice({key="bank_delta",category="market",delta=added,provider=self:bankLabel()},3)
                    end
                    log("leonida-account add settled amount="..tostring(added).." laBalance="..tostring(self.laBalance).." who="..tostring(r.who))
                end
            elseif r and r.ambiguous then
                self:messageFor("bank_locked")
                log("leonida-account add ambiguous (saved in LX6, settlement locked, no resend) credit="..tostring(credit).." id="..tostring(r.id))
            else
                self.nextCredit = math.max(self.nextCredit, self.time + 2)
                log("leonida-account add deferred (saved in LX6) credit="..tostring(credit).." err="..tostring(r and r.error))
            end
        end)
        if not sent then
            self.linkPending = nil
        end
    end
    if onDone then onDone(true) end
    return true
end

function app:book(cost, mutate)
    if self.market.wakeMinute then self:messageFor("trade_sync") return end
    if self.market.dividends.transfer or self.linkPending or self.splitPending or (self.account and self.account:busy()) then self:messageFor("trade_wait") return end
    if self:bankLocked() then self:messageFor("bank_locked") return end
    if not self:preflight() then return end
    local g, m = self.game, self.market
    local before = g:bank(0)
    self.bmBalance = before
    self.bmSpendable = if g:bankReady() then g:spendable() else nil
    self:recomputeTotals()
    if not before then self:messageFor("bank_unavailable") return end
    if before < cost then self:messageFor("bank_limit") return end
    if cost==0 and before==LIMIT and m.cash+m.dividends.pending>=100 then
        self:messageFor("bank_limit")
        return
    end
    local snapshot = snapshotOrders(m)
    m.cash += cost * 100
    local completed,accepted=pcall(mutate)
    if not completed or not accepted then
        if not completed then log("order aborted: "..tostring(accepted)) end
        rollback(m, snapshot)
        self:messageFor("order_rejected")
        return
    end
    -- Settle whole dollars only. Preserve attribution and the sub-dollar
    -- balance across a partial posting, including bank capacity constraints.
    local b=m.dividends
    local income=0
    if not (cost > 0 and self.account and self.account:active()) then
        local room=math.max(0,(LIMIT-before+cost)*100-m.cash)
        income=math.min(b.pending,room,math.max(0,LIMIT*100-m.cash))
        income=math.min(income,math.max(0,math.floor((m.cash+income)/100)*100-m.cash))
        if income>0 then
            b.pending-=income
            m.cash+=income
        end
    end
    local credit = math.floor(m.cash / 100)
    local delta = credit - cost
    local expected = before + delta
    if expected > LIMIT then
        rollback(m, snapshot)
        self:messageFor("bank_limit")
        return
    end
    m.cash -= credit * 100
    -- Fail over only BEFORE submission. Never compensate an asynchronous write.
    -- An accepted queued transaction is not a receipt. With an existing
    -- bank item use the read-back verified path for both directions.
    local empty=delta>0 and g:spendable()==0
    local capacity=if empty then g:creditRoom() else 0
    if empty and capacity<delta then
        -- No cash item exists to mutate. Keep unposted proceeds with this
        -- portfolio until the bank can receive them. Never count income twice.
        local unpaid=(delta-capacity)*100
        local retained=math.min(income,unpaid)
        b.pending+=retained
        income-=retained
        m.cash+=unpaid-retained
        delta=capacity
        expected=before+delta
        if delta==0 then
            self.nextCredit=self.time+10
            if cost==0 and snapshot.revision==m.revision and #snapshot.ledger==#m.ledger and snapshot.cash==m.cash and snapshot.dividends.pending==b.pending then
                rollback(m,snapshot)
                return
            end
            local encoded,payload=pcall(m.encode,m)
            if not encoded or not self:checkpoint(payload) then
                rollback(m,snapshot)
                self:messageFor("save_unavailable")
                return
            end
            log("BuckMe: empty bank, proceeds saved pending capacity")
            self.invalidate=true
            return true
        end
    end
    if empty and delta>0 and capacity>=delta then
        b.transfer={before=before,amount=delta,income=income}
        local encoded,reserved=pcall(m.encode,m)
        if not encoded or not self:checkpoint(reserved) then
            rollback(m,snapshot)
            self:messageFor("save_unavailable")
            return
        end
        -- A reservation is reversible only until submission.
        local accepted=if g:bank(0)==before and g:spendable()==0 then g:creditOnce(delta) else 0
        log("BuckMe native credit requested="..delta.." accepted="..tostring(accepted))
        self.invalidate=true
        if accepted==0 then
            -- VISE 0.9.7 returns zero only when no change was committed.
            rollback(m,snapshot)
            if not self:checkpoint() then self.bankFault=true end
            self.nextCredit=self.time+5
            self:messageFor("bank_declined")
            return
        end
        if accepted~=delta then
            if type(accepted)=="number" and accepted>0 and accepted<delta and accepted%1==0 then
                b.transfer.amount=accepted
                local unpaid=(delta-accepted)*100
                local retained=math.min(unpaid,income)
                b.pending+=retained
                b.transfer.income-=retained
                m.cash+=unpaid-retained
                m.dirty=true
                self:checkpoint()
            else
                self:messageFor("bank_locked")
                return
            end
        end
        self:observeCredit()
        return true
    end
    -- Serialize before touching live money, including at maximum history depth.
    if income>0 then m:queueNotice(m:news("dividends","div_paid",{income}),3) end
    local ok, payload = pcall(m.encode, m)
    if not ok then
        rollback(m, snapshot)
        self:messageFor("save_unavailable")
        return
    end
    local booking
    if delta~=0 then
        local stack=g:spendable()
        if not stack or stack>before or stack+delta<0 or g:bank(0)~=before then
            rollback(m,snapshot)
            self:messageFor(if stack and stack+delta<0 then "bank_limit" else "bank_declined")
            return
        end
        booking={total=expected,stack=stack+delta}
        m.desk.booking=booking
        if not self:checkpoint() then
            rollback(m,snapshot)
            return
        end
    end
    local called,reported,observed,uncertain,stale=pcall(g.bank,g,delta,before)
    local after=if delta==0 then before else observed
    local verified=called and reported==expected and after==expected
    if verified then m.desk.booking=nil end
    if not verified or not self:checkpoint(payload) then
        if called and after and after~=before and after==reported then
            -- Undo only an observed change. If that fails, keep the original
            -- reservation so a reload cannot submit a second payment.
            local reverted,_,restored,mismatch=pcall(g.bank,g,before-after,after)
            uncertain=not reverted or mismatch or restored~=before
        end
        self.bmBalance,self.bmSpendable=g:bank(0),g:spendable()
        self:recomputeTotals()
        if booking and not stale and (not called or uncertain or (after and after~=before and after~=reported)) then
            m.desk.booking=booking
            self.bankFault=true
        else
            rollback(m,snapshot)
            self.bankFault=booking and not self:checkpoint() or false
        end
        if self.bankFault then self:messageFor("bank_locked")
        elseif not verified then self:messageFor("bank_declined") end
        return
    end
    self.bmBalance = after
    self.bmSpendable = g:spendable()
    self:recomputeTotals()
    self.lastBank = self.time
    self.invalidate = true
    if delta~=0 then
        g.amountDelta=delta
        if self.overlay then
            self.phoneDelta,self.phoneDeltaUntil=delta,self.time+3
            log("BuckMe receipt on handset delta="..delta.." minute="..tostring(m.gameMinute))
        elseif income==0 then
            -- Dividends already own a div_paid notice. All other background
            -- transfers use the same gated phone queue, never a second HUD.
            m:queueNotice({key="bank_delta",category="market",delta=delta,provider=if self.locale.tag=="zh-CN" then "元交账户" else "BuckMe"},3)
        end
        log("BuckMe verified delta="..delta.." before="..before.." after="..after)
    end
    return true
end

function app:shareLimit()
    local a=self.market.assets[self.asset]
    local room=LIMIT*100
    for _,p in self.market.positions do
        if p.quick and p.ticker==a.ticker then room-=p.margin break end
    end
    local funds=(self.spendable or 0)*100+self.market.cash%100
    return math.max(0,math.floor(math.min(room,funds)/a.mark))
end

function app:shareCount()
    local ticker=self.market.assets[self.asset].ticker
    if self.quantityTicker~=ticker then
        self.quantity,self.quantityTicker,self.accel=1,ticker,nil
    end
    self.quantity=math.clamp(self.quantity,1,math.max(1,self:shareLimit()))
    return self.quantity
end

function app:sellCount()
    local ticker=self.market.assets[self.asset].ticker
    local maximum=self.market:sellable(ticker)
    -- A preview must never pin the default to the pre-purchase quantity.
    local chosen=self.sellChoices[ticker]
    if maximum==0 then self.sellChoices[ticker]=nil end
    return math.min(maximum,chosen or maximum),maximum
end

function app:stepShares(direction)
    local count,maximum
    if self.quick==2 then
        count,maximum=self:sellCount()
    else count,maximum=self:shareCount(),self:shareLimit() end
    local key=if direction>0 then "UP" else "DOWN"
    local start=self.accel
    if not start or start.key~=key or self.time-start.last>0.42 then
        start={key=key,at=self.time}
        self.accel=start
    end
    start.last=self.time
    local held=math.max(0,self.time-start.at-0.4)
    local jump=2^math.min(37,math.floor(held/0.15))
    local nextCount=math.clamp(count+direction*jump,1,math.max(1,maximum))
    if self.quick==2 then
        self.sellChoices[self.market.assets[self.asset].ticker]=if nextCount>=maximum then nil else nextCount
    else self.quantity=nextCount end
end

function app:quickTrade()
    local m = self.market
    local ticker = m.assets[self.asset].ticker
    local buy = self.quick == 1
    local cents=0
    if buy then
        self:pollBalances()
        if not self.spendable then
            self:rejectOrder(if self.account and self.account:active() and self.account:busy() then "trade_wait" else "bank_unavailable")
            return
        end
        if self.quantityTicker==ticker and self.quantity>self:shareLimit() then
            self:shareCount()
            self:rejectOrder("bank_limit")
            return
        end
        if self:shareLimit()<1 then self:rejectOrder("bank_limit") return end
        cents=self:shareCount()*m.assets[self.asset].mark
    end
    local cost=math.ceil(math.max(0,cents-m.cash%100)/100)
    local sellUnits=if buy then 0 else self:sellCount()
    if not buy and sellUnits<1 then self:rejectOrder("trade_empty") return end
    local origMark=m.assets[self.asset].mark
    local note=self:txNote(if buy then "buy" else "sell", ticker)
    self:trade(cost, function()
        if buy then
            if m.symbols[ticker].mark ~= origMark then return false, "td_dirty" end
            return m:buyQuick(ticker,cents)
        end
        local _,ok=m:sale(ticker,sellUnits,true)
        return ok
    end, false, function(ok)
        if not ok then return end
        if not buy and m:sellable(ticker)==0 then self.sellChoices[ticker]=nil end
        sound(if buy then "buy" else "sell")
        self:messageFor(if (m.cash>=100 and not self.linkPending) or m.dividends.transfer then "bank_pending" else "order_filled")
    end, note)
end

function app:filterMarket(step)
    local m = self.market
    self.filter = wrap(self.filter + step, #m.filters)
    local list = m:filtered(self.filter)
    if not table.find(list, self.asset) then self.asset = list[1] or self.asset end
    self.invalidate = true
end

function app:favorite()
    local m = self.market
    if #m:filtered(self.filter) == 0 or not self:preflight() then return end
    local ticker = m.assets[self.asset].ticker
    local old = m.favorites[ticker]
    m.favorites[ticker] = if old then nil else true
    if not self:checkpoint() then m.favorites[ticker] = old else sound("favorite") end
    self:filterMarket(0)
end

function app:pan(direction)
    local oldest, live = self.market:bounds(self.frame)
    local spec = Market.frames[self.frame]
    local step = spec.minutes * 3
    local finish = math.clamp((self.chartEnd or live) + step * direction, oldest, live)
    self.chartEnd = if finish < live then finish else nil
    self.quick, self.invalidate = nil, true
end

function app:openChart(index)
    sound("select")
    self.origin = {tab=self.tab, asset=self.asset, frame=self.frame, filter=self.filter, income=self.income, parent=self.origin}
    self.income=nil
    self.asset, self.tab = index, 1
    self.quick, self.chartEnd, self.held = nil, nil, {}
    self.invalidate = true
end

function app:toggleIncome()
    if self.income then self.income=nil
    else
        local list=Dividends.calendar(self.market)
        self.income={account=self.tab==2 or self.tab==5,index=list[1],row=1}
    end
    self.invalidate=true
    sound("select")
end

function app:readArticle(item)
    self.tab,self.reading=4,item
    self.newsRow=table.find(self.market.headlines,item) or math.max(1,#self.market.headlines)
    self.article={item=item,offset=0,goal=0,limit=0,choice=1}
    self.held,self.invalidate={},true
end

function app:move(up, sideways, select)
    if self.awaiting then return end
    local m = self.market
    if self.income then
        local s=self.income
        if sideways~=0 then s.account=not s.account sound("tab") end
        if s.account then
            local list=m.dividends.receipts
            s.row=math.clamp(s.row+up,1,math.max(1,#list))
            if select and list[s.row] then
                self:openChart(list[s.row].index)
                self.report,self.incomeReport=true,true
            end
        else
            local list=Dividends.calendar(m)
            s.index=list[wrap((table.find(list,s.index) or 1)+up,#list)]
            if select then
                self:openChart(s.index)
                self.report,self.incomeReport=true,true
            end
        end
        self.invalidate=true
        return
    end
    if self.tab == 1 then
        if self.report then
            if select then self.report,self.incomeReport=nil,nil sound("select")
            elseif up~=0 then self.incomeReport=not self.incomeReport sound("select")
            elseif sideways~=0 then
                local list=m.alphabetical
                self.asset=list[wrap(table.find(list,self.asset)+sideways,#list)]
                sound("symbol")
            end
            self.invalidate=true
            return
        end
        if self.quick then
            self.quick = wrap(self.quick + sideways, 2)
            if sideways~=0 then self.accel=nil end
            if up~=0 then self:stepShares(-up) end
            if select then self:quickTrade() end
            self.invalidate = true
            return
        end
        if select then sound("select") elseif up~=0 then sound("scale") elseif sideways~=0 then sound("symbol") end
        self.frame = wrap(self.frame + up, 3)
        if self.chartEnd and up ~= 0 then self:pan(0) end
        if select then
            if self.chartEnd then self.chartEnd = nil else self.quick = 1 end
        end
        if sideways ~= 0 then
            local list = m.alphabetical
            self.asset = list[wrap(table.find(list, self.asset) + sideways, #list)]
        end
    elseif self.tab == 2 or self.tab == 5 then
        DeskUI.move(self,up,sideways,select,sound)
    elseif self.tab == 3 then
        local list = m:filtered(self.filter)
        if #list > 0 then
            self.asset = list[wrap((table.find(list, self.asset) or 1) + up, #list)]
            if select then self:openChart(self.asset)
            elseif up~=0 and #list>1 then sound("market") end
        end
        if sideways~=0 and not select then sound("scale") end
        self.frame = wrap(self.frame + sideways, #Market.frames)
    elseif self.tab == 4 then
        if self.reading then self.newsRow = table.find(m.headlines,self.reading) or self.newsRow end
        self.newsRow = math.clamp(self.newsRow + up, 1, math.max(1, #m.headlines))
        local item = m.headlines[self.newsRow]
        self.reading = if self.newsRow > 1 then item else nil
        if select and item then
            self:readArticle(item)
            sound("select")
        end
    end
    self.invalidate = true
end

-- VISE 0.9.0 scripts/lib/ui_kit_game.luau (READ and RAW), ui_kit_draw.luau.
-- 1.0.2.1 menu, script pad and frontend aliases. These identify actions,
-- not the physical device, so only enable this route by explicit chord.
local actions = {
    DPAD_UP={0x911CB09E,0x0DC15ADD,0x6319DB71},
    DPAD_DOWN={0x4403F97F,0xB1DA5574,0x05CA7C52},
    DPAD_LEFT={0xAD7FCC5B,0x1AF81D9E,0xA65EBAB4},
    DPAD_RIGHT={0x65F9EC5B,0x82A9B758,0xDEB34313},
    A={0x43DBF61F,0x37933367,0xC7B5340A},
    B={0x308588E6,0x22A3B800,0x156F7119},
    Y={0xD596CFB0,0x771D6E13,0x7C0162C0},
    LB={0xCBD5B26E,0xE624C062,0xE885EF16},
    RB={0x110AD1D2,0x91E9231C,0x17BEC168},
}
local function readAction(key)
    for _,hash in actions[key] do
        local ok,value=pcall(vise.native.call,"0x6A8DA5B50C5DE432","i32,u32->b",0,hash)
        if not ok or type(value)~="boolean" then return nil end
        if value then return true end
    end
    return false
end

local bridge={down={},edge={},probe=0}
local function resetBridge()
    bridge.active,bridge.since,bridge.wait,bridge.probe=false,nil,false,0
    bridge.ready=false
    table.clear(bridge.down)
    table.clear(bridge.edge)
end

local function pollBridge(now,visible)
    table.clear(bridge.edge)
    if bridge.active or bridge.since then
        -- A keyboard binding can also surface as a game action. Switch
        -- routes before dispatch, never replay the same key as a pad edge.
        for _,key in {"ENTER","SHIFT","SPACE","I","BACKSPACE","R","F","G","Q","E","PGUP","PGDN","UP","DOWN","LEFT","RIGHT","ALT"} do
            if input.just_pressed(key) then
                resetBridge()
                app.held={}
                return
            end
        end
    end
    if not visible then
        if bridge.active or bridge.since or bridge.ready then resetBridge() end
        return
    end
    if not bridge.active then
        -- Require a fresh, uninterrupted chord after opening. A working
        -- shoulder on the direct path always vetoes recovery.
        if not bridge.since and now<bridge.probe then return end
        bridge.probe=now+0.08
        if input.pad_is_down("LB") or input.pad_is_down("RB")
            or input.pad_just_pressed("LB") or input.pad_just_pressed("RB") then
            bridge.since,bridge.ready=nil,false
            return
        end
        local left,right=readAction("LB"),readAction("RB")
        if not left or not right then
            if left==false and right==false then bridge.ready=true
            elseif bridge.since then bridge.ready=false end
            bridge.since=nil
            return
        end
        if not bridge.ready then return end
        bridge.since=bridge.since or now
        if now-bridge.since<1 then return end
        for key in actions do
            if key~="LB" and key~="RB" and (readAction(key)~=false
                or input.pad_is_down(key) or input.pad_just_pressed(key)) then
                resetBridge()
                return
            end
        end
        bridge.active,bridge.wait=true,true
        app.held={}
        app.pad,app.invalidate=true,true
        log("game menu controls enabled by shoulder chord")
    end
    local neutral=true
    for key in actions do
        local down=readAction(key)
        if down==nil then
            resetBridge()
            log("game menu controls unavailable")
            return
        end
        -- Some runners expose only shoulders as game actions. Merge
        -- before edge detection so a held or duplicated confirm fires once.
        down=down or input.pad_is_down(key) or input.pad_just_pressed(key)
        if down then neutral=false end
        bridge.edge[key]=not bridge.wait and down and not bridge.down[key]
        bridge.down[key]=down
    end
    if bridge.down.LB and bridge.down.RB then
        bridge.wait=true
        table.clear(bridge.edge)
    elseif neutral then bridge.wait=false end
end

local directKeys={"ENTER","SHIFT","SPACE","I","BACKSPACE","R","F","G","Q","E","PGUP","PGDN","UP","DOWN","LEFT","RIGHT","ALT","F9"}
local directButtons={"RS","DPAD_UP","DPAD_DOWN","DPAD_LEFT","DPAD_RIGHT","A","B","Y","LB","RB"}
local prior,directEdges={},{}
local function sampleDirect(accept)
    table.clear(directEdges)
    for _,key in directKeys do
        local down=input.is_down(key)
        local edge=input.just_pressed(key)
        directEdges[key]=accept and (down or edge) and not prior[key]
        prior[key]=down
    end
    for _,key in directButtons do
        local down=input.pad_is_down(key)
        directEdges[key]=accept and down and not prior[key]
        prior[key]=down
    end
    if prior.LB and prior.RB then directEdges.LB,directEdges.RB=false,false end
end

local function keyPressed(key)
    if app.direct then return directEdges[key] end
    return input.just_pressed(key)
end

local function padPressed(key)
    if bridge.active and key~="RS" then return bridge.edge[key] end
    if app.direct then return directEdges[key] end
    return input.pad_just_pressed(key)
end

local function padDown(key)
    if bridge.active then return not bridge.wait and bridge.down[key] end
    return input.pad_is_down(key)
end

local function pressed(key, pad)
    return keyPressed(key) or padPressed(pad)
end

function app:repeatKey(key, pad)
    if pressed(key, pad) then
        self.accel=nil
        self.held[key] = self.time + 0.35
        return true
    end
    if not input.is_down(key) and not padDown(pad) then
        self.held[key] = nil
    elseif self.held[key] and self.time >= self.held[key] then
        self.held[key] = self.time + 0.11
        return true
    end
    return false
end

-- One step per deflection. Re-arm near centre to ignore stick jitter.
function app:stickStep()
    if bridge.active and bridge.wait then return 0 end
    local x = input.pad_axis and input.pad_axis("RX") or 0
    if math.abs(x) < 0.32 then self.stick,self.stickLocked=nil,nil return 0 end
    if self.stickLocked and self.direct then return 0 end
    if math.abs(x) < 0.68 then return 0 end
    local direction = if x < 0 then -1 else 1
    if self.stick ~= direction then
        self.stick = direction
        self.stickNext = self.time + 0.40
    elseif self.tab ~= 1 or self.time < self.stickNext then
        return 0
    else
        self.stickNext = self.time + 0.12
    end
    return direction
end

-- Trust a real phone command even when the host's foreground-window
-- heuristic has stopped changing after an Alt-Tab.
function app:updateDevice()
    if bridge.active then
        local kind=input.pad_type and input.pad_type()
        local sony=kind=="dualsense" or kind=="dualshock"
        if not self.pad or self.sony~=sony then self.invalidate=true end
        self.pad,self.sony=true,sony
        return
    end
    local raw = input.last_pad and input.last_pad() or false
    -- last_pad also falls on cursor motion and unrelated Windows keys.
    -- Keep a connected controller active until a phone key takes over.
    local connected = not input.pad_connected or input.pad_connected()
    local pad = connected and ((raw and not self.rawPad) or self.pad == true)
    self.rawPad = raw
    for _,key in {"UP","DOWN","LEFT","RIGHT","ENTER","SHIFT","R","BACKSPACE","PGUP","PGDN","Q","E","F","G","I"} do
        if keyPressed(key) then pad = false break end
    end
    for _,key in {"RS","DPAD_UP","DPAD_DOWN","DPAD_LEFT","DPAD_RIGHT","A","B","Y","LB","RB"} do
        if connected and padPressed(key) then pad = true break end
    end
    local family = connected and input.pad_type and input.pad_type()
    local sony = family == "dualsense" or family == "dualshock"
    if self.pad ~= pad or self.sony ~= sony then
        self.pad, self.sony, self.invalidate = pad, sony, true
    end
end

function app:toggleDividendMode()
    if self.awaiting or not self.generation then return end
    local m=self.market
    local b=m.dividends
    b.drip=not b.drip
    -- The preference moves no money. Preserve the selection on a transient
    -- save failure and let the normal dirty-page retry persist it.
    m.dirty=true
    if not self:checkpoint() then
        log("dividend preference pending save retry")
    end
    self.invalidate=true
    sound("select")
end

-- F/Y also opens Income from Orders. Consume one physical press even if
-- the input backend reports both an edge and a held button across frames.
function app:dividendPressed()
    local down=input.is_down("F") or padDown("Y")
    local fired=not self.dividendHeld and (down or pressed("F","Y"))
    self.dividendHeld=down
    return fired
end

local function readStory(self,story)
    local m=self.market
    local h=story.item
    local n=#story.links
    if pressed("LEFT","DPAD_LEFT") then story.choice=wrap(story.choice-1,n) self.invalidate=true end
    if pressed("RIGHT","DPAD_RIGHT") then story.choice=wrap(story.choice+1,n) self.invalidate=true end
    if pressed("ENTER","A") or keyPressed("SHIFT") then
        local link=story.links[story.choice]
        if link.index then
            self:openChart(link.index)
            if h.minute and m.gameMinute and not h.archived then
                self.frame=1
                local oldest,live=m:bounds(self.frame)
                local spec=Market.frames[self.frame]
                local slot=h.minute-h.minute%spec.minutes
                if slot>=oldest-(spec.count-1)*spec.minutes and slot<live-(spec.count-1)*spec.minutes then
                    self.chartEnd=math.clamp(slot+math.floor(spec.count/2)*spec.minutes,oldest,live)
                end
            end
        else
            self.origin={tab=4,asset=self.asset,frame=self.frame,filter=self.filter}
            self.tab,self.filter,self.held=3,link.filter,{}
            self.asset=m:filtered(link.filter)[1] or self.asset
            self.invalidate=true
            sound("select")
        end
        return
    end
    local wheel=if input.lx_wheel then input.lx_wheel(true) else 0
    local elapsed=math.clamp(self.time-(story.last or self.time),0,0.1)
    story.last=self.time
    local function step(k,b)
        if pressed(k,b) then return 65 end
        return if input.is_down(k) or padDown(b) then elapsed*310 else 0
    end
    story.goal=math.clamp(story.goal+step("DOWN","DPAD_DOWN")-step("UP","DPAD_UP")-wheel*94,0,story.limit)
    local nextY=story.offset+(story.goal-story.offset)*(1-math.exp(-elapsed*15))
    if math.abs(nextY-story.goal)<1 then nextY=story.goal end
    if math.round(nextY)~=math.round(story.offset) then self.invalidate=true end
    story.offset=nextY
end

function app:controller()
    local stick = self:stickStep()
    if stick ~= 0 then self.pad, self.invalidate = true, true end
    local old = self.tab
    if padPressed("LB") and padPressed("RB") and not (keyPressed("PGUP") or keyPressed("PGDN")) then return end
    local position = table.find(View.tabs,old)
    if pressed("PGUP", "LB") then self.tab = View.tabs[wrap(position - 1, #View.tabs)]
    elseif pressed("PGDN", "RB") then self.tab = View.tabs[wrap(position + 1, #View.tabs)] end
    if old ~= self.tab then
        self.article=nil
        DeskUI.leave(self)
        self.income,self.incomeReport,self.accel=nil,nil,nil
        sound("tab")
        self.origin = nil
        self.report, self.quick, self.chartEnd = nil, nil, nil
        self.invalidate = true
        self.message = nil
        if self.tab == 3 then self:filterMarket(0) end
        if self.tab == 4 then self.reading, self.newsRow = nil, 1 end
        return
    end
    if self.awaiting then return end
    if self.tab==4 and self.article then
        if self.article.links then readStory(self,self.article) end
        return
    end
    if self.income and self:dividendPressed() then
        self:toggleDividendMode()
        return
    end
    if not self.income and (self.tab==2 or self.tab==5) then
        if self.tab==2 then
            if keyPressed("Q") or stick<0 then DeskUI.switch(self,-1) sound("tab") return end
            if keyPressed("E") or stick>0 then DeskUI.switch(self,1) sound("tab") return end
            if pressed("I","RS") then DeskUI.precision(self) sound("scale") return end
        end
        if self.tab==5 and pressed("G","RS") then DeskUI.toggleStats(self) sound("tab") return end
        if self.desk and self.desk.review and pressed("F","Y") then return end
    end
    if (self.tab==3 and (keyPressed("I") or padPressed("RS")))
        or ((self.tab==2 or self.tab==5) and not self.income and pressed("F","Y")) then
        self.dividendHeld=input.is_down("F") or padDown("Y")
        self:toggleIncome()
        return
    end
    if self.tab==1 and not self.quick and not self.chartEnd and pressed("F","Y") then
        self.incomeReport=nil
        self.report,self.invalidate=not self.report,true
        sound("select")
        return
    end
    if self.tab==4 and pressed("F","Y") then
        local m=self.market
        m:cycleNotices()
        local e=m.economy
        log("HUD mode="..(if e.muted then "hud_off" elseif e.allNotices then "hud_all" elseif e.expanded then "hud_expanded" else "hud_on"))
        self.invalidate=true
        sound("select")
        return
    end
    if self.tab == 3 and not self.income then
        if pressed("F", "Y") then self:favorite() return end
        if keyPressed("Q") or stick < 0 then sound("sector") self:filterMarket(-1) return end
        if keyPressed("E") or stick > 0 then sound("sector") self:filterMarket(1) return end
    end
    if self.tab == 1 then
        local alt = input.is_down("ALT")
        if not self.report and not self.quick and (alt or stick ~= 0) then
            self.held.LEFT, self.held.RIGHT = nil, nil
            local direction = stick
            if alt then
                for sign,key in {[-1]="LEFT",[1]="RIGHT"} do
                    local id = "ALT_" .. key
                    if not input.is_down(key) then self.held[id] = nil
                    elseif keyPressed(key) or not self.held[id] then
                        self.held[id] = self.time + 0.40
                        direction += sign
                    elseif self.time >= self.held[id] then
                        self.held[id] = self.time + 0.12
                        direction += sign
                    end
                end
            end
            if direction ~= 0 then self:pan(math.sign(direction)) end
            return
        end
        self.held.ALT_LEFT, self.held.ALT_RIGHT = nil, nil
    end
    local up = (if self:repeatKey("DOWN", "DPAD_DOWN") then 1 else 0)
        - (if self:repeatKey("UP", "DPAD_UP") then 1 else 0)
    local sideways = (if self:repeatKey("RIGHT", "DPAD_RIGHT") then 1 else 0)
        - (if self:repeatKey("LEFT", "DPAD_LEFT") then 1 else 0)
    local select = pressed("ENTER", "A") or keyPressed("SHIFT")
    if up ~= 0 or sideways ~= 0 or select then self:move(up, sideways, select) end
end

-- VISE can reset the occupancy token when the home grid is rebuilt.
-- Never take over an active app. Reclaim only a vacant slot.
local function claimPhone(tile)
    local state=phone.screen_state()
    if not state or not state.home_active then return false end
    if state.native_overlay_busy then return state.overlay_token==tile end
    return phone.overlay_set(tile,true,app.locale:brand())==true
end

-- Never discard a rejected release or clear another app's token.
function app:releasePhone()
    local token=self.claimed
    if not token then return end
    local ok, released=pcall(phone.overlay_set,token,false)
    if ok and released==true then
        self.claimed=nil
        return
    end
    local read,state=pcall(phone.screen_state)
    if read and state and type(state.overlay_token)=="number" and state.overlay_token~=token then
        self.claimed=nil
    else
        self.retryRelease=self.time+0.15
        self.retryFrames=0
    end
end

function app:close()
    self.receiptReview=nil
    self.article=nil
    if input.lx_wheel then input.lx_wheel(false) end
    if self.overlay then
        if bridge.active then self.pad,self.rawPad=false,nil end
        resetBridge()
    end
    self.origin,self.income,self.incomeReport,self.accel = nil,nil,nil,nil
    local wasOpen = self.overlay
    self.overlay, self.nativeDirty = false, false
    self.report, self.quick, self.chartEnd = nil, nil, nil
    self.held = {}
    self.stalledAt,self.stalledFrames = nil,0
    self.pendingOpen=nil
    self.opening,self.firstVisible,self.prepared=nil,nil,nil
    -- Restore the stock screen before letting the home grid take over.
    if wasOpen then
        local ok,status=pcall(self.handset.restore,self.handset,self.time,false,self.claimed)
        log("screen handoff: "..tostring(if ok then status else "failed"))
        self.handset:endSession()
    end
    self:releasePhone()
    if wasOpen then log("phone exit; release="..(if self.claimed then "retry" else "done")) end
    self.phoneHud:close()

end

-- VISE ABI 1.11. Query only on an alert or failure, never in the idle loop.
local function spriteBudget()
    if type(vise.gameui.sprite_budget)~="function" then return nil end
    local ok,b=pcall(vise.gameui.sprite_budget)
    if ok and type(b)=="table" then return b end
end

function app:recover(reason)
    self:close()
    local budget=spriteBudget()
    if budget then log("sprites current/cap="..tostring(budget.current).."/"..tostring(budget.cap)) end
    log("phone closed: " .. tostring(reason))
end

local function compatible()
    local ui = vise.gameui
    return type(phone.screen_state)=="function" and type(phone.overlay_set)=="function"
        and type(ui.picture_rgba) == "function" and type(phone.app_hud) == "function"
        and type(phone.app_add) == "function" and type(phone.app_poll) == "function"
        and type(ui.picture_release) == "function" and type(vise.joaat) == "function"
end

function app:runtimeWarning(reason)
    if self.warned then return end
    self.warned = true
    log("phone disabled (" .. tostring(reason) .. "). Close game and rerun Install.cmd")
end

function app:mount()
    if self.time < self.mountAt then return end
    -- VISE deduplicates by name. Keep polling the allocated ID while the
    -- native grid is closed and retry only during an open phone session.
    if self.tile and (not self.gridPending or self.overlay or self.claimed or not phone.is_open()) then return end
    self.mountAt = self.time + (if self.gridPending then 0.25 else 1)
    if not compatible() then self:runtimeWarning("missing LX extensions") return end
    if not self.icon then
        local key, reason = vise.gameui.picture_load("leonida_exchange/icon.png", "lx_tile_023")
        if type(key) == "string" then
            self.icon, self.iconError = key, nil
        elseif tostring(reason) ~= self.iconError then
            self.iconError = tostring(reason)
            log("phone icon unavailable: " .. self.iconError .. ". Check scripts/leonida_exchange/icon.png and rerun Install.cmd")
        end
    end
    if self.icon then
        -- A custom Luau plugin can be paired with a stock core. Check both.
        if not self.probed then
            local key, why = vise.gameui.picture_rgba(self.handset.namespace .. "_probe", 1, 1, buffer.create(4))
            if type(key) ~= "string" then
                if why == "not_supported" then self:runtimeWarning(why) end
                return
            end
            self.probed = true
            vise.gameui.picture_release(key)
        end
        local tile, reason = phone.app_add("leonida_exchange", self.locale:brand(), self.icon)
        if type(tile) == "number" and tile > 0 then
            local repeated = self.tile==tile and self.gridPending and reason=="pending"
            self.tile, self.tileError = tile, nil
            self.gridPending = reason=="pending"
            if repeated then return end
            log((reason=="pending" and "native tile pending grid fill " or "native tile registered as ") .. tile)
        elseif reason ~= self.tileError then
            self.tileError = reason
            log("native tile waiting: " .. tostring(reason))
        end
    end
end

function app:paint()
    local m = self.market
    if not self.invalidate and m.revision == self.painted then return end
    if self.tab == 4 and self.reading and not self.article then
        self.newsRow = table.find(m.headlines, self.reading) or math.max(1, #m.headlines)
        self.reading = m.headlines[self.newsRow]
    end
    local view = self.view
    self.frameNews=nil
    self.showingCatchUp=m.wakeMinute~=nil
    view:header(self)
    if self.awaiting then
        view:loading(self)
        self.painted,self.invalidate,self.nativeDirty=m.revision,false,true
        return
    end
    if m.wakeMinute then
        view:catchUp(self)
        self.painted,self.invalidate,self.nativeDirty=m.revision,false,true
        return
    end
    if self.income then view:income(self)
    elseif self.tab == 1 then
        if self.chartEnd then self:pan(0) end
        local series = m:candles(m.assets[self.asset], self.frame, 12, false, self.chartEnd)
        view:quote(self, series)
        if self.report then view:report(self) else view:chart(self, series) end
    elseif self.tab == 2 or self.tab == 5 then view:order(self)
    elseif self.tab == 3 then view:market(self)
    else self.frameNews=view:news(self) end
    view:guide(self)
    self.painted, self.invalidate = m.revision, false
    self.nativeDirty = true
end

-- Keep the picture alive beyond the five-second card. Never edit a shared
-- market sprite or recycle a key while the native HUD still holds it.
local portraits={}
local function releasePortraits(now)
    for i=#portraits,1,-1 do
        local pic=portraits[i]
        if now>=pic.expires then
            local ok,done=pcall(vise.gameui.picture_release,pic.key)
            if ok and done then table.remove(portraits,i) else pic.expires=now+10 end
        end
    end
end

local function portraitFor(asset,sign)
    if not asset then return nil end
    for _,pic in portraits do
        if pic.ticker==asset.ticker and pic.sign==sign then
            pic.expires=app.time+12
            return pic.key
        end
    end
    local budget=spriteBudget()
    if #portraits>=6 or (budget and budget.over) then return nil end
    local hd=Badges.imageHD(asset.ticker)
    local badge=hd or Badges.image(asset.ticker)
    local side=if hd then 96 else 48
    if not badge or buffer.len(badge)~=side*side*4 then return nil end
    -- Fit the entire square inside the ring. The shared HD cache stays immutable.
    local size,pad=side*1.5,side/4
    local pixels=buffer.create(size*size*4)
    local ring=if sign>0 then 0xFF94EE64 elseif sign<0 then 0xFF5E63FF else 0xFFFBD560
    local ground=bit32.bor(buffer.readu32(badge,0),0xff000000)
    local radius=size/2
    for y=0,size-1 do
        local dy=y+0.5-radius
        local span=math.sqrt(radius*radius-dy*dy)
        local inner=math.sqrt(math.max(0,(radius-side/24)^2-dy*dy))
        for x=math.floor(radius-span),math.ceil(radius+span)-1 do
            local dx=math.abs(x+0.5-radius)
            local color=if dx>=inner then ring else ground
            local at=(y*size+x)*4
            buffer.writeu32(pixels,at,color)
            if dx>span-1 then
                buffer.writeu8(pixels,at+3,math.round(255*math.clamp(span+0.5-dx,0,1)))
            end
        end
        if y>=pad and y<pad+side then
            buffer.copy(pixels,(y*size+pad)*4,badge,(y-pad)*side*4,side*4)
        end
    end
    local name=app.handset.namespace.."_hud_"..asset.ticker..tostring(sign+1)
    local ok,key=pcall(vise.gameui.picture_rgba,name,size,size,pixels)
    if not ok or type(key)~="string" then return nil end
    table.insert(portraits,{ticker=asset.ticker,sign=sign,key=key,expires=app.time+12})
    return key
end

-- VISE timed notifications display INPUT_PHONE (core game_ui.cpp, phone_action).
-- Observe the edge, but let the game open the handset and allocate the home grid.
local function phonePressed()
    local ok,value=pcall(vise.native.call,"0x6A8DA5B50C5DE432","i32,u32->b",0,0x4CF871D0)
    return (ok and value==true) or input.is_down("UP") or input.pad_is_down("DPAD_UP")
end

local function noticeTime()
    return if vise.time and vise.time.clock then vise.time.clock() else app.time
end

local function followNotice(homeOpen,cancel,grid)
    local link=app.noticeLink
    if not link then return nil end
    local now=noticeTime()
    if cancel or app.overlay or app.claimed or now>link.untilAt or app.market.economy.muted
        or (grid and grid.native_overlay_busy) or (not homeOpen and app.homeWasOpen) then
        app.noticeLink=nil
        return nil
    end
    if not link.pressed then
        local down=phonePressed()
        if not link.down and (down or input.just_pressed("UP") or input.pad_just_pressed("DPAD_UP")) then
            link.pressed,link.untilAt=true,now+1.5
        end
        link.down=down
    end
    if homeOpen and not link.pressed then app.noticeLink=nil end
    return if link.pressed and homeOpen then link.item else nil
end

local function tick(dt)
    app.time += math.clamp(dt or 0, 0, 0.25)
    if not vise.native.available() or not vise.gameui.available() then
        if app.overlay then app:recover("runtime unavailable") end
        return
    end
    if app.claimed and not app.overlay then
        app.retryFrames=(app.retryFrames or 0)+1
        if app.time>=(app.retryRelease or 0) or app.retryFrames>=12 then app:releasePhone() end
    end
    if #portraits>0 then releasePortraits(app.time) end
    app:refreshLocale()
    local homeOpen = phone.is_open()
    -- The phone can rebuild its grid while the app ID remains registered.
    local diagnostic=homeOpen and input.just_pressed("F6")
    if diagnostic then
        local tx=app.market and (app.market.desk.booking or app.market.dividends.transfer)
        if tx then
            log("F6 BuckMe pending kind="..(if tx.stack then "booking" else "credit")
                .." review="..tostring(tx.reviewAt~=nil and app.time>=tx.reviewAt))
        end
        local report=phone.screen_state and phone.screen_state() or {}
        local h=app.handset
        log("F6 phone state tile="..tostring(app.tile).." token="..tostring(report.overlay_token)
            .." focus="..tostring(report.focused_app_id).." home="..tostring(report.home_active)
            .." shown="..tostring(h.visible).." original="..tostring(h.original)
            .." output="..tostring(h.id).." uploads="..tostring(h.seq))
    end
    local grid=homeOpen and not app.overlay and not app.claimed and phone.screen_state and phone.screen_state()
    if grid then
        local filling=grid.home_fill_active
        -- VISE fills registered tiles itself. Calling app_add during a clear can
        -- flush into the unfinished grid before the native labels are bound.
        if app.tile and filling then
            app.mountAt=app.time+0.1
        elseif app.gridPending and (app.filling or not app.homeWasOpen) then
            app.mountAt=app.time
        end
        app.filling=filling
    elseif not homeOpen then
        app.filling=nil
    end
    app:mount()
    -- Capture before ownership recovery can override homeOpen. Never replay
    -- old alerts or settings previews after leaving any phone screen.
    local phoneBusy=homeOpen or app.overlay
    if phoneBusy then
        table.clear(app.market.pendingAlerts)
        app.hudPreview,app.nextAlert,app.hudReason=nil,nil,nil
        app.hudResume=app.time+1
    end
    app.market.phoneBusy=phoneBusy
    local emergency = input.is_down("F10") or (app.overlay and input.just_pressed("ESCAPE"))
    -- A missing story service must never keep the phone captive.
    if app.overlay and app.waitingBridge then
        app.offlineAt=app.offlineAt or app.time
        app.offlineFrames=(app.offlineFrames or 0)+1
        if app.time-app.offlineAt>=4 or app.offlineFrames>=240 then
            log("automatic exit: story API offline")
            emergency=true
        elseif input.pad_just_pressed("B") or input.just_pressed("BACKSPACE") or input.just_pressed("R") then
            emergency=true
        end
    else
        app.offlineAt,app.offlineFrames=nil,nil
    end
    if emergency then
        app.vehicleGuard,app.gameGuard,app.homeBackUntil=nil,nil,nil
    end
    if app.tile and not app.overlay and not app.claimed and (emergency or (grid and grid.overlay_token==app.tile)) then
        local state=grid or phone.screen_state()
        if state and state.overlay_token==app.tile then
            app.claimed=app.tile
            app:releasePhone()
            app.pendingOpen=nil
            emergency=true
        end
    end
    app.direct=app.overlay and app.directSession
    if app.direct then
        sampleDirect(app.handset.visible and not app.opening and app.time-app.openAt>=0.18)
    end
    pollBridge(app.time,app.overlay and app.handset.visible and homeOpen and not emergency)
    local exit = emergency or pressed("BACKSPACE", "B") or keyPressed("R")
    if app.direct and not bridge.active then
        -- Back stays available during loading and short presses between snapshots.
        exit=exit or (not app.backDown and (input.pad_just_pressed("B") or input.pad_is_down("B")
            or input.just_pressed("BACKSPACE") or input.just_pressed("R")))
        app.backDown=input.pad_is_down("B") or input.is_down("BACKSPACE") or input.is_down("R")
    else app.backDown=nil end
    local linked=followNotice(homeOpen,exit,grid)
    local function ownsFocus(state)
        if not state or not app.tile then return false end
        if state.focused_app_id==app.tile or state.focused_tile_id==app.tile then return true end
        if (state.focused_app_id or 0)~=0 or (state.focused_tile_id or 0)~=0 then return false end
        if phone.selected_app then
            local row=phone.selected_app()
            if type(row)=="table" then return row.custom and row.id==app.tile and not row.locked end
        end
        if phone.home_apps and state.focused_slot and state.focused_slot>=0 then
            local rows=phone.home_apps()
            if type(rows)=="table" then
                for _,row in rows do
                    if row.slot==state.focused_slot then return row.custom and row.id==app.tile and not row.locked end
                end
            end
        end
        return false
    end
    if app.tile then
        -- Drain any queued launch at the closing edge, then leave the
        -- native phone alone while the player is driving with it closed.
        local launch, pollReason
        if homeOpen or app.homeWasOpen then
            launch, pollReason = phone.app_poll(app.tile)
            -- Only not_found proves that registration was lost. A closed
            -- grid can return unavailable while still owning the tile.
            if pollReason == "not_found" and not app.overlay and not app.claimed then
                log("native tile lost, retrying registration")
                app.tile, app.pendingOpen, app.mountAt = nil, nil, app.time + 0.1
            end
        end
        app.homeWasOpen = homeOpen
        local requested = type(launch) == "number" and launch > 0
        local ready = app.tile ~= nil and homeOpen and not exit and not app.overlay and not app.claimed
        if not ready then app.pendingOpen = nil end
        local accepted = false
        -- Sample levels even while LX owns the phone. A held button must not reopen it.
        local down=homeOpen and (input.pad_is_down("A") or input.is_down("ENTER"))
        local edge=down and app.homeConfirmDown==false
        app.homeConfirmDown=if homeOpen then down==true else nil
        local confirm = ready and not requested and (edge or pressed("ENTER","A") or keyPressed("SHIFT"))
        if ready and (linked or requested or app.pendingOpen or confirm) then
            local state = phone.screen_state()
            local focused = ownsFocus(state)
            local vacant = state and state.home_active and not state.native_overlay_busy
            if app.pendingOpen and app.time>app.pendingOpen then app.pendingOpen=nil end
            if requested or (confirm and focused) then
                if not app.pendingOpen then app.pendingOpen,app.tapAt=app.time+1.25,app.time end
            end
            if state and state.native_overlay_busy then
                -- A transient native busy frame may precede grid readiness.
                -- Never defer a launch across another app's ownership.
                if (state.overlay_token or 0)~=0 or not focused then app.pendingOpen=nil end
            elseif vacant and (not state.home_fill_active or (app.pendingOpen and app.time-app.tapAt>=0.6)) then
                if not linked and not requested and not focused and ((state.focused_app_id or 0)~=0 or (state.focused_tile_id or 0)~=0) then
                    app.pendingOpen=nil
                end
                if linked or app.pendingOpen then
                    accepted=claimPhone(app.tile)
                    if accepted then app.pendingOpen=nil end
                end
            end
            if requested and not accepted then
                log("phone launch deferred or blocked, focus="..tostring(state and state.focused_app_id).." token="..tostring(state and state.overlay_token))
            end
        end
        if accepted then
            app.claimed,app.nextCheck,app.claimLost=app.tile,app.time+0.2,nil
            app.overlay, app.invalidate = true, true
            app.tab, app.filter, app.asset = 3, 1, app.market.alphabetical[1]
            DeskUI.leave(app)
            app.noticeLink=nil
            if linked then app:readArticle(linked) end
            app.held = {}
            app.openAt = app.time
            app.opening,app.firstVisible,app.prepared=true,nil,nil
            app.introDuration=if linked and app.hasPresented then 0 elseif app.hasPresented then 0.25 else 1
            app.introStaged,app.introFrames=false,0
            app.frameLogged=nil
            app.nativeDirty,app.frameNews=false,nil
            app.lastHeld = nil
            app.account:onOverlayOpen(app.time)
            app:pollBalances()
            local kind=input.pad_type and input.pad_type() or "unknown"
            local backend=input.pad_backend and input.pad_backend() or "unknown"
            app.phoneHud:update(app.tile,app.locale,app.time,false)
            -- Darner exposes app_hud on VISE 1.2.1 but still recycles full-size uploads.
            app.handset.stripUploads=true
            app.directSession=not app.phoneHud.supported or backend=="xinput" or backend=="gameinput"
            if app.directSession then
                -- Track held buttons through the one-second opening screen.
                app.direct=true
                sampleDirect(false)
                app.stickLocked=true
            end
            log("overlay accepted; pad="..tostring(kind).." backend="..tostring(backend).." strips="..tostring(app.handset.stripUploads))
        end
    end
    if app.overlay then app:updateDevice() end
    -- Raw VISE input still reaches the app. Block the game actions before
    -- dispatch, including render stalls and a held shortcut across close.
    local interactive=app.overlay and (app.handset.visible or app.direct)
    if not emergency and (interactive or app.vehicleGuard) then
        if bridge.active then app.gameGuard=bridge.down.Y
        elseif app.gameGuard then app.gameGuard=readAction("Y")==true end
        app.vehicleGuard = app.gameGuard or input.is_down("F") or padDown("Y")
        if interactive or app.vehicleGuard then Game.blockVehicleInteraction() end
    end
    if app.overlay and homeOpen then
        if app.direct and not app.handset.visible then Game.blockPhone() end
        if app.time>=app.nextCheck then
            app.nextCheck=app.time+0.2
            if not claimPhone(app.tile) then
                local state=phone.screen_state()
                if state and state.native_overlay_busy and state.overlay_token~=app.tile then homeOpen=false
                elseif app.claimLost and app.time-app.claimLost>=0.45 then homeOpen=false
                else app.claimLost=app.claimLost or app.time end
            else app.claimLost=nil end
        end
        local held = app.handset:isHeld(app.time)
        if held == true then
            if not app.lastHeld then log("handset attached") end
            app.attachGap=nil
            app.lastHeld = app.time
        elseif app.opening and app.time-app.openAt<1.5 then
            -- The native grid may briefly detach its phone during the handoff.
            if not app.attachGap then log("waiting for handset") end
            app.attachGap=true
        elseif (held == false and app.lastHeld) or (not app.lastHeld and app.time - app.openAt > 0.75) then
            homeOpen = false
        end
    end
    if exit and not emergency and homeOpen and app.overlay and app.receiptReview then
        app.receiptReview,app.invalidate,app.held=nil,true,{}
        exit=false
    elseif exit and not emergency and homeOpen and app.overlay and app.tab==4 and app.article then
        app.article,app.invalidate,app.held=nil,true,{}
        exit=false
    elseif exit and not emergency and homeOpen and app.overlay and app.income then
        app:toggleIncome()
        exit=false
    elseif exit and not emergency and homeOpen and app.overlay and (app.tab==2 or app.tab==5) and DeskUI.back(app) then
        sound("select")
        exit=false
    elseif exit and not emergency and homeOpen and app.overlay and (app.report or app.quick or app.chartEnd) then
        app.report, app.quick, app.chartEnd, app.incomeReport = nil, nil, nil, nil
        app.invalidate, app.message = true, nil
        exit = false
    elseif exit and not emergency and homeOpen and app.overlay and app.origin then
        local source = app.origin
        app.tab, app.asset, app.frame = source.tab, source.asset, source.frame
        app.filter,app.income = source.filter,source.income
        if source.desk then app.desk=source.desk end
        if source.tab==4 and app.reading then
            app.newsRow=table.find(app.market.headlines,app.reading) or math.max(1,#app.market.headlines)
        end
        app.origin, app.held, app.invalidate, app.message = source.parent, {}, true, nil
        exit = false
    end
    -- Consume the closing press even after releasing the phone overlay.
    -- A fresh press after release belongs to the home grid.
    if emergency or not homeOpen or app.overlay then app.homeBackUntil=nil end
    if exit and app.overlay and homeOpen and not emergency then
        app.gameBack=bridge.active
        app.homeBackUntil=app.time+0.18
        app.backDeadline=app.time+0.65
    end
    if app.homeBackUntil then
        -- A held controller button must not suppress INPUT_PHONE after closing.
        if not homeOpen or app.time >= app.backDeadline or (not app.overlay and exit) then
            app.homeBackUntil,app.gameBack=nil,nil
        elseif (app.gameBack and readAction("B")) or input.is_down("BACKSPACE") or input.is_down("R") or padDown("B") then
            app.homeBackUntil=app.time+0.10
        elseif app.time>=app.homeBackUntil then
            app.homeBackUntil=nil
        end
        if app.homeBackUntil then Game.blockHomeBack() end
    end
    if (exit or not homeOpen) and (app.overlay or app.claimed) then
        if app.overlay then log("closing: "..(if exit then "back" else "phone or ownership lost")) end
        app:close()
    end
    if app.overlay and not app.handset.supported then app:recover("renderer unavailable") end
    if not compatible() then
        if app.overlay then app:recover("phone API unavailable") end
        return
    end
    local previousGeneration=app.generation
    if not app:session() then
        resetBridge()
        if app.overlay then app:messageFor("save_unavailable") end
    else
        if previousGeneration~=app.generation then resetBridge() end
        local m, g = app.market, app.game
        m.phoneBusy=phoneBusy or app.overlay
        g:amountHud(app.time,app.locale)
        local risk
        if app.time - app.lastWorld >= 0.15 then
            app.lastWorld = app.time
            risk = g:world(m)
        end
        app.account:tick(app.time, app.overlay, g.ped)
        if app.splitPending and app.splitPending.reply then app:finishSplit() end
        if g.vehicleBatch and not risk then g:drainVehicles(m,6) end
        local start=m.sleepStart
        local simulated=m:advanceSleep()
        local catching=m.wakeMinute~=nil
        if simulated and not catching then
            if app.deferredDrip then
                app.deferredDrip=nil
                app:toggleDividendMode()
            end
            app.lastWorld=-1
            app.invalidate=true
            if m.gameMinute-start>1 then
                log("market resumed after "..(m.gameMinute-start).." minutes, news="..#m.headlines)
            end
        end
        local changed = if simulated then not catching else m:tick(math.clamp(dt or 0, 0, 0.25), g.hour, g.heat)
        local settled = not simulated and m:sweep(risk)
        if settled then
            m.dirty = true
        end
        local credited = false
        app:observeCredit()
        if not catching and not m.dividends.transfer and not app:bankLocked() and not app.linkPending and not app.splitPending and not app.account:busy() and m.cash+m.dividends.pending >= 100 and app.time >= app.nextCredit then
            app.nextCredit = app.time + 2
            local sweepNote = app:txNote(if m.dividends.pending >= 100 and m.cash < 100 then "dividend" else "settlement")
            credited = app:trade(0, function() return true end, true, nil, sweepNote)
            if credited and m.cash+m.dividends.pending<100 then app.nextCredit = 0 end
        end
        if catching then
            if (m.gameMinute-start)%60==0 and app.time>=(app.retryAt or 0) then app:checkpoint() end
        elseif (changed and not credited) or (m.dirty and app.time >= (app.retryAt or 0)) then app:checkpoint() end
        local q=m.pendingAlerts
        -- Let the native phone finish its closing transition before posting.
        -- Drop suppressed intervals, including the last simulated sleep minute.
        -- Keep one fresh market headline per display window, independent of
        -- the financial queue. The News page still retains every story.
        if not simulated and m.sleepEvent then m:resumeDesk() end
        local blocked=m.phoneBusy or simulated or m.economy.muted
        if not blocked and (#q>0 or app.hudPreview) and app.time>=(app.checkHudAt or 0) then
            app.checkHudAt=app.time+0.25
            app.hudBlocked=not g:canNotify()
        end
        if blocked or app.hudBlocked then
            table.clear(q)
            g.retryToast=nil
            app.hudPreview=nil
            app.hudResume=app.time+1
        end
        if #q>0 then
            local best=nil
            for i=#q,1,-1 do
                local h=q[i]
                h.queuedAt=h.queuedAt or app.time
                if (h.priority or 0)<3 then
                    if app.time-h.queuedAt>12 then
                        table.remove(q,i)
                    elseif not best or (h.priority or 0)>(best.priority or 0) then
                        if best then table.remove(q,table.find(q,best)) end
                        best=h
                    else
                        table.remove(q,i)
                    end
                end
            end
        end
        if not blocked and (#q>0 or app.hudPreview) and not m.economy.muted and app.time >= (app.nextAlert or 0) then
            local function trace(reason)
                if app.hudReason~=reason then
                    app.hudReason=reason
                    log("HUD "..reason.." pending="..#q)
                end
            end
            if app.time < (app.hudResume or 0) then
                trace("waiting for phone close")
            elseif m.dirty and q[1] and (q[1].priority or 0)>=3 then
                trace("waiting for checkpoint")
            else
                for i=#q,1,-1 do
                    if q[i].expires and q[i].expires<m.clock then
                        trace("expired "..q[i].key)
                        table.remove(q,i)
                    end
                end
                local item=q[1]
                local preview=app.hudPreview and (not item or (item.priority or 0)<3)
                if preview or (item and (m.economy.allNotices or item.priority~=0 or app.time >= (m.nextExtraNotice or 0))) then
                    local title,line,asset
                    if not preview and item.key=="bank_delta" then
                        title,line=item.provider or app:bankLabel(),app.locale:number(item.delta,0,"money",true)
                    elseif preview then
                        title,line=app.locale:brand(),app.locale:t(app.hudPreview)
                    else
                        title,line,asset=app.locale:notice(item,m.symbols)
                    end
                    local sign=if preview then 0 else Market.eventDirection(item)
                    local sent,reason=g:alert(line,app.icon,title,function() return portraitFor(asset,sign) end,app.locale:brand())
                    trace((if preview then app.hudPreview else item.key).." "..tostring(reason))
                    if sent then
                        -- The exact headline object survives reordering or eviction during the intro.
                        app.noticeLink=nil
                        if not preview and table.find(m.headlines,item) then
                            app.noticeLink={item=item,untilAt=noticeTime()+5,down=phonePressed()}
                        end
                        if preview then
                            app.hudPreview=nil
                        else
                            table.remove(q,1)
                            if item.priority==0 and not m.economy.allNotices then m.nextExtraNotice=app.time+10 end
                        end
                        app.nextAlert=app.time+(if m.economy.allNotices then 5.5 else 8)
                    else
                        if item and not preview then
                            item.failures=(item.failures or 0)+1
                            if item.failures>=2 then
                                table.remove(q,1)
                                g.retryToast=nil
                            end
                        else
                            app.hudPreview=nil
                        end
                        app.nextAlert=app.time+2
                    end
                end
            end
        end
        if app.overlay and app.time - app.lastBank > 0.35 then
            app:pollBalances()
        end
    end
    if app.phoneDelta and (not app.overlay or app.time>=app.phoneDeltaUntil) then
        app.phoneDelta,app.invalidate=nil,true
    end
    if app.message and app.time >= app.messageUntil then
        app.message, app.invalidate = nil, true
    end
    app.handset.scrolling=app.tab==4 and app.article~=nil and app.overlay
    if app.overlay then
        if app.handset.visible and not app.opening and (not app.direct or app.time-app.openAt>=0.18) then
            if app:reviewReceipt(diagnostic,input.just_pressed("F7")) then
                -- Freeze ticket navigation while the balance review is visible.
            elseif keyPressed("F9") then
                app.dynamicIsland=not app.dynamicIsland
                app.invalidate=true
            elseif not app.market.wakeMinute then
                app:controller()
            elseif not app.awaiting and (app.quick or (app.tab==2 and not app.income)) and (pressed("ENTER","A") or keyPressed("SHIFT")) then
                app:rejectOrder("trade_sync")
            elseif app.income and not app.awaiting and not app.showingCatchUp and app:dividendPressed() then
                -- Keep historical payments on the previous setting until catch-up ends.
                app.deferredDrip=not app.deferredDrip
            end
        end
        if app.overlay and app.lastHeld then
            if app.handset:pollLogo(app.time) or app.handset.repaint then
                app.invalidate,app.handset.repaint=true,nil
            end
            -- Coalesce navigation bursts before rasterizing the 8 MiB phone frame.
            if app.opening then
                if app.introDuration==0 and not app.firstVisible then
                    app:paint()
                    app.prepared=true
                elseif not app.firstVisible then
                    if not app.introStaged and not app.nativeDirty then
                        app.view:opening(app)
                        app.nativeDirty=true
                    end
                elseif not app.prepared and app.time-app.firstVisible>=0.15 then
                    app:paint()
                    app.prepared=true
                elseif app.prepared and app.time-app.firstVisible>=app.introDuration then
                    -- Refresh quotes and logos only if they changed during the intro.
                    app:paint()
                end
            elseif (app.article and not app.article.links) or app.time-app.handset.lastStage>=(if app.handset.scrolling then 0.045 else 0.12) then app:paint() end
        end
    end
    if input.lx_wheel and not (app.tab==4 and app.article) then input.lx_wheel(false) end
    if not app.overlay then
        -- Never prime a render target while the native phone is closing.
        app.handset:releaseFrames(app.time,false)
    end
    local displayingIntro=app.opening and app.firstVisible and app.time-app.firstVisible<app.introDuration
    if app.overlay and app.nativeDirty and not displayingIntro and app.handset:stage(app.time, app.view.pixels,app.view.badges,app.frameNews) then
        app.nativeDirty = false
        if app.opening then app.introStaged=true end
        if app.opening and app.prepared then
            app.opening,app.firstVisible,app.prepared=nil,nil,nil
        end
    end
    if app.overlay then
        local shown=app.handset:tick(app.time, dt, true)
        if shown then
            -- Identity matters: subsequent events may reuse the same ticker and template.
            local queue=app.market.pendingAlerts
            for i=#queue,1,-1 do
                local item=queue[i]
                if shown[item] and (item.priority or 0)<3 then table.remove(queue,i) end
            end
        end
        local ready = app.handset.visible and app.handset.supported and app.lastHeld == app.time
        if ready and app.opening and not app.firstVisible then app.firstVisible=app.time end
        if app.opening then
            app.introFrames+=1
            if app.time-app.openAt>=4 then app:recover("opening timeout") return end
            if app.introFrames>=600 then app:recover("opening timeout") return end
        end
        if not ready or (app.nativeDirty and not displayingIntro) then
            app.stalledAt = app.stalledAt or app.time
            app.stalledFrames=(app.stalledFrames or 0)+1
            if not app.handset.supported or app.time - app.stalledAt >= 2 or app.stalledFrames>=480 then
                app:recover("handset render timeout")
                return
            end
        else
            app.stalledAt,app.stalledFrames = nil,0
        end
        if ready and not app.opening and not app.frameLogged then
            app.frameLogged,app.hasPresented=true,true
            log("opened from native phone tile; frame submitted; target="..tostring(app.handset.id).." awaiting="..tostring(app.awaiting))
        end
        if ready then
            if not app.opening then app.phoneHud:update(app.tile, app.locale, app.time, app.income ~= nil or app.report == true or app.quick ~= nil or app.chartEnd ~= nil or app.origin ~= nil) end
            Game.blockPhone()
            return
        end
    end
    app.phoneHud:close()
end

-- Shop visits repeat while the door is open. Refresh nearby vehicle data once
-- per visit window. The shop signal alone never implies a sale or damage.
vise.events.on("vise:vehicle_shop", function(e)
    if app.awaiting or type(e)~="table" or type(e.vehicle)~="number" or type(e.shop_types)~="table" then return end
    local game,now=app.game,app.market.clock
    if now < (game.shopRefreshAt or 0) then return end
    game.shopRefreshAt=now+10
    game.nextVehicles=now
end)

-- Optional provider bridge. The upstream reader must classify and attribute an
-- event before publishing it. The built-in vehicle tracker does its own attribution.
local function safeHeadline(value)
    if type(value) ~= "string" or #value == 0 or #value > 320 then return nil end
    return (string.gsub(value, "[%c~]", " "))
end

vise.events.on("leonida_exchange.world", function(e)
    if app.awaiting or type(e) ~= "table" or type(e.id) ~= "string" or #e.id > 80 then return end
    if e.kind == "news" then
        for _,h in app.market.headlines do if h.eventId == e.id then return end end
        if not app.market.seen[e.id] then
            local headlines = {}
            local fallback = safeHeadline(e.headline)
            if type(e.headlines) == "table" then
                for tag, value in e.headlines do
                    if type(tag) == "string" and #tag <= 10 then headlines[tag] = safeHeadline(value) end
                end
            end
            headlines.en = headlines.en or fallback
            if not headlines.en then return end
            app.market.seen[e.id] = app.market.clock
            local item = app.market:news(nil, "external", {headlines}, "Leonida News", false, e.ticker)
            item.eventId = e.id
        end
    elseif (e.kind == "robbery" or e.kind == "asset_loss") and e.player == true and type(e.ticker) == "string" then
        app.market:impact(e.ticker, e.severity, if e.kind == "robbery" then "robbery" else "asset_loss", e.id)
    end
end)

local lastError
vise.on_tick(function(dt)
    local ok, err = pcall(tick, dt)
    if not ok and (app.overlay or app.claimed) then pcall(app.recover,app,err) end
    if not ok and err ~= lastError then
        lastError = err
        log(tostring(err))
    end
end)

vise.on_unload(function()
    Game.releaseAmountHud()
    releasePortraits(math.huge)
    pcall(app.close,app)
    pcall(app.handset.unload, app.handset)
    if app.tile then pcall(phone.app_remove, app.tile) end
    if app.icon then pcall(vise.gameui.picture_release, app.icon) end
end)

log(VERSION.." loaded (VISE 1.2.1) adapter r28")
log("settlement: LX6 TD1 / verified bank v4 / corporate actions F/Y / persistent amount HUD")

