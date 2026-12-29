-- Cross-VM Protocol 1 bridge to leonida-account over vise.events.
-- Works with any leonida-account v0.4.0+ without custom extensions.
local Account = {}
Account.__index = Account

local MAX_DISPLAY_BALANCE = 90000000000000 -- Exact cents in IEEE-754 double.
local DEFAULT_FROM = "Leonida Exchange"
local HELLO_INTERVAL = 3.0
local POLL_OVERLAY = 0.5
local POLL_BG = 5.0
local LINK_TTL = 15.0
local TX_TIMEOUT = 2.5
local REFRESH_TIMEOUT = 2.5
local MODEL_POLL = 0.5
local MAX_CONSECUTIVE_ERRS = 3
local BASE_REQ_ID = 768800000 -- Distinct from Vice Living's small sequential IDs.
local ZERO = string.rep("\0", 16)

local function validBalance(value)
    return type(value) == "number" and value >= 0 and value == value and value < math.huge
end

local function clampDisplay(value)
    return math.min(MAX_DISPLAY_BALANCE, math.floor(value))
end

local function pedModel(ped)
    if type(ped) ~= "string" or #ped ~= 16 or ped == ZERO then return nil end
    local native = vise and vise.native
    if not native or type(native.handle_valid) ~= "function" or not native.handle_valid(ped) then
        return nil
    end
    local ok, model = pcall(native.call, "ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
    if ok and model ~= nil then return model end
    return nil
end

local function emitEvent(name, payload)
    local events = vise and vise.events
    if not events or type(events.emit) ~= "function" then return false end
    local ok = pcall(events.emit, name, payload)
    return ok == true
end

local function log(message)
    if vise and type(vise.log) == "function" then
        vise.log("[LX] " .. message)
    end
end

function Account.new(from)
    local self = setmetatable({
        from = if type(from) == "string" and from ~= "" then from else DEFAULT_FROM,
        available = false,
        linked = false,
        refreshing = false,
        who = nil,
        rawBalance = nil,
        lastSeen = -LINK_TTL,
        nextHello = 0,
        nextPoll = 0,
        nextModelCheck = 0,
        lastPed = nil,
        lastModel = nil,
        reqSeq = BASE_REQ_ID,
        sessionSeq = 0,
        pedSeq = 0,
        balanceReq = nil,
        pending = nil,
        ambiguous = nil,
        errCount = 0,
        now = 0,
        overlay = false,
        onUpdate = nil,
        onLateReply = nil,
    }, Account)

    local events = vise and vise.events
    if events and type(events.on) == "function" and type(events.emit) == "function" then
        local okReady = pcall(events.on, "leonida_account.ready", function(e)
            self:_onReady(e)
        end)
        local okReply = pcall(events.on, "leonida_account.reply", function(e)
            self:_onReply(e)
        end)
        self.available = okReady == true and okReply == true
    end
    return self
end

function Account:setFrom(from)
    if type(from) == "string" and from ~= "" then
        self.from = from
    end
end

function Account:_notify()
    if type(self.onUpdate) == "function" then
        pcall(self.onUpdate, self)
    end
end

function Account:_unlink(reason)
    local wasLinked = self.linked or self.refreshing or self.rawBalance ~= nil
    self.linked = false
    self.refreshing = false
    self.who = nil
    self.rawBalance = nil
    self.balanceReq = nil
    self.nextHello = self.now + HELLO_INTERVAL
    if wasLinked then
        if reason then log("leonida-account unlinked (" .. reason .. "); using BuckMe") end
        self:_notify()
    end
end

function Account:_nextId()
    self.reqSeq += 1
    return self.reqSeq
end

function Account:sendHello()
    if not self.available then return false end
    return emitEvent("leonida_account.hello", {
        v = 1,
        from = self.from,
    })
end

function Account:pollBalance()
    if not self.available or self.pending ~= nil or self.balanceReq ~= nil then return false end
    local id = self:_nextId()
    self.balanceReq = {
        id = id,
        sessionSeq = self.sessionSeq,
        pedSeq = self.pedSeq,
        deadline = self.now + REFRESH_TIMEOUT,
    }
    local sent = emitEvent("leonida_account.request", {
        v = 1,
        id = id,
        op = "balance",
        amount = 0,
        note = "",
        from = self.from,
    })
    if not sent then
        self.balanceReq = nil
        return false
    end
    return true
end

function Account:reset(now)
    self.now = now or self.now
    self.sessionSeq += 1
    self.pedSeq += 1
    self.linked = false
    self.refreshing = false
    self.who = nil
    self.rawBalance = nil
    self.pending = nil
    self.ambiguous = nil
    self.balanceReq = nil
    self.errCount = 0
    self.lastPed = nil
    self.lastModel = nil
    self.nextModelCheck = 0
    self.nextPoll = 0
    if self.available then
        self:sendHello()
        self.nextHello = self.now + 1.0
    end
end

function Account:onPedChange(ped, model)
    self.pedSeq += 1
    self.lastPed = ped
    if model ~= nil then self.lastModel = model else self.lastModel = pedModel(ped) end
    local hadBalance = self.rawBalance ~= nil or self.who ~= nil
    self.rawBalance = nil
    self.who = nil
    self.balanceReq = nil
    if self.linked then
        self.refreshing = true
        self.nextPoll = self.now + (if self.overlay then POLL_OVERLAY else POLL_BG)
        self:sendHello()
        self:pollBalance()
    elseif self.available then
        self:sendHello()
        self.nextHello = self.now + HELLO_INTERVAL
    end
    if hadBalance then self:_notify() end
end

function Account:onOverlayOpen(now)
    self.now = now or self.now
    self.overlay = true
    if not self.available then return end
    if not self.linked then
        self:sendHello()
        self.nextHello = self.now + HELLO_INTERVAL
    elseif not self.pending and not self.balanceReq then
        self.nextPoll = self.now + POLL_OVERLAY
        self:pollBalance()
    end
end

function Account:active()
    if not self.available or not self.linked then return false end
    if self.now - self.lastSeen > LINK_TTL then return false end
    return true
end

function Account:busy()
    return self.pending ~= nil or self.refreshing == true
end

function Account:locked()
    return self.ambiguous ~= nil
end

function Account:ambiguousTx()
    return self.ambiguous
end

function Account:balance()
    if not self:active() then return nil end
    return self.rawBalance
end

function Account:spendable()
    return self:balance()
end

function Account:_onReady(e)
    if type(e) ~= "table" then return end
    if e.v ~= nil and e.v ~= 1 then return end
    if type(e.who) ~= "string" or e.who == "" or not validBalance(e.balance) then return end
    local bal = clampDisplay(e.balance)
    local wasLinked = self.linked
    local changed = (not self.linked) or self.refreshing or self.who ~= e.who or self.rawBalance ~= bal
    self.linked = true
    self.refreshing = false
    self.errCount = 0
    self.who = e.who
    self.rawBalance = bal
    self.lastSeen = self.now
    self.balanceReq = nil
    self.nextPoll = self.now + (if self.overlay then POLL_OVERLAY else POLL_BG)
    if not wasLinked then
        log("leonida-account linked who=" .. e.who .. " balance=" .. tostring(bal))
    end
    if changed then self:_notify() end
end

function Account:_onReply(e)
    if type(e) ~= "table" then return end
    if e.v ~= nil and e.v ~= 1 then return end
    local id = tonumber(e.id)
    if not id then return end

    local tx = self.pending
    if tx and tx.id == id then
        self.pending = nil
        if tx.sessionSeq ~= self.sessionSeq then return end
        local who = if type(e.who) == "string" then e.who else ""
        local bal = if validBalance(e.balance) then clampDisplay(e.balance) else nil
        if e.ok == true then
            self.linked = true
            self.errCount = 0
            self.lastSeen = self.now
            if tx.pedSeq == self.pedSeq then
                self.refreshing = false
                self.nextPoll = self.now + (if self.overlay then POLL_OVERLAY else POLL_BG)
                if who ~= "" then self.who = who end
                if bal ~= nil then self.rawBalance = bal end
                self:_notify()
            else
                -- Character switched while tx was in flight; poll live balance for new ped now.
                self.refreshing = true
                self:pollBalance()
            end
        else
            if who == "" then
                self:_unlink("no active account")
            else
                -- Business decline (e.g. insufficient funds): link stays healthy.
                self.lastSeen = self.now
                self.errCount = 0
                if tx.pedSeq == self.pedSeq then
                    self.who = who
                    if bal ~= nil then self.rawBalance = bal end
                    self:_notify()
                else
                    self.refreshing = true
                    self:pollBalance()
                end
            end
        end
        if type(tx.cb) == "function" then
            local ok, err = pcall(tx.cb, e)
            if not ok then log("leonida-account callback error: " .. tostring(err)) end
        end
        return
    end

    local amb = self.ambiguous
    if amb and amb.id == id then
        self.ambiguous = nil
        if amb.sessionSeq ~= self.sessionSeq then return end
        local who = if type(e.who) == "string" then e.who else ""
        local bal = if validBalance(e.balance) then clampDisplay(e.balance) else nil
        if e.ok == true then
            self.linked = true
            self.errCount = 0
            self.lastSeen = self.now
            if amb.pedSeq == self.pedSeq then
                self.refreshing = false
                self.nextPoll = self.now + (if self.overlay then POLL_OVERLAY else POLL_BG)
                if who ~= "" then self.who = who end
                if bal ~= nil then self.rawBalance = bal end
            else
                self.refreshing = true
                self:pollBalance()
            end
        elseif who == "" then
            self:_unlink("no active account")
        else
            self.lastSeen = self.now
            self.errCount = 0
            if amb.pedSeq == self.pedSeq then
                self.who = who
                if bal ~= nil then self.rawBalance = bal end
            else
                self.refreshing = true
                self:pollBalance()
            end
        end
        log("leonida-account late reply resolved op=" .. amb.op .. " id=" .. tostring(id) .. " ok=" .. tostring(e.ok == true))
        if type(self.onLateReply) == "function" then
            local ok, err = pcall(self.onLateReply, amb, e)
            if not ok then log("leonida-account late reply callback error: " .. tostring(err)) end
        end
        self:_notify()
        return
    end

    local req = self.balanceReq
    if req and req.id == id then
        self.balanceReq = nil
        if req.sessionSeq ~= self.sessionSeq then return end
        local who = if type(e.who) == "string" then e.who else ""
        local bal = if validBalance(e.balance) then clampDisplay(e.balance) else nil
        if e.ok == true and who ~= "" and bal ~= nil then
            local wasLinked = self.linked
            local changed = (not wasLinked) or self.refreshing or self.who ~= who or self.rawBalance ~= bal
            self.linked = true
            self.refreshing = false
            self.errCount = 0
            self.lastSeen = self.now
            if req.pedSeq == self.pedSeq then
                self.who = who
                self.rawBalance = bal
            end
            if not wasLinked then
                log("leonida-account linked who=" .. who .. " balance=" .. tostring(bal))
            end
            if changed then self:_notify() end
        elseif who == "" then
            self:_unlink("account unavailable")
        else
            self.errCount += 1
            if self.errCount >= MAX_CONSECUTIVE_ERRS then
                self:_unlink("consecutive poll errors")
            end
        end
    end
end

function Account:_requestTx(op, rawAmount, note, cb)
    if self.ambiguous ~= nil then return false, "bank_locked" end
    if not self:active() then return false, "bank_unavailable" end
    if self.pending ~= nil or self.refreshing then return false, "trade_wait" end
    local amount = math.floor(tonumber(rawAmount) or 0)
    if amount <= 0 then return false, "order_rejected" end
    local id = self:_nextId()
    self.pending = {
        id = id,
        op = op,
        amount = amount,
        sessionSeq = self.sessionSeq,
        pedSeq = self.pedSeq,
        deadline = self.now + TX_TIMEOUT,
        cb = cb,
    }
    local sent = emitEvent("leonida_account.request", {
        v = 1,
        id = id,
        op = op,
        amount = amount,
        note = if type(note) == "string" then note else "",
        from = self.from,
    })
    if not sent then
        self.pending = nil
        return false, "bank_unavailable"
    end
    return true, id
end

function Account:take(amount, note, cb)
    return self:_requestTx("take", amount, note, cb)
end

function Account:add(amount, note, cb)
    return self:_requestTx("add", amount, note, cb)
end

function Account:tick(now, overlay, ped)
    self.now = now
    self.overlay = overlay == true
    if not self.available then return end

    if ped ~= nil then
        if self.lastPed ~= nil and ped ~= self.lastPed then
            self:onPedChange(ped)
        elseif self.lastPed == nil then
            self.lastPed = ped
            self.lastModel = pedModel(ped)
            self.nextModelCheck = now + MODEL_POLL
        elseif now >= self.nextModelCheck then
            self.nextModelCheck = now + MODEL_POLL
            local model = pedModel(ped)
            if model ~= nil and self.lastModel ~= nil and model ~= self.lastModel then
                self:onPedChange(ped, model)
            elseif model ~= nil then
                self.lastModel = model
            end
        end
    end

    local tx = self.pending
    if tx and now >= tx.deadline then
        self.pending = nil
        if tx.op == "add" or tx.op == "take" then
            self.ambiguous = {
                id = tx.id,
                op = tx.op,
                amount = tx.amount,
                sessionSeq = tx.sessionSeq,
                pedSeq = tx.pedSeq,
                at = now,
            }
            log("leonida-account tx timeout (ambiguous; settlement locked) op=" .. tx.op .. " id=" .. tostring(tx.id) .. " amount=" .. tostring(tx.amount))
        else
            log("leonida-account tx timeout op=" .. tx.op .. " id=" .. tostring(tx.id))
        end
        self:_unlink("tx timeout")
        if type(tx.cb) == "function" then
            local ok, err = pcall(tx.cb, {
                v = 1,
                id = tx.id,
                op = tx.op,
                ok = false,
                timeout = true,
                ambiguous = tx.op == "add" or tx.op == "take",
                who = "",
                amount = 0,
                balance = 0,
                error = "timeout",
            })
            if not ok then log("leonida-account timeout callback error: " .. tostring(err)) end
        end
    end

    local amb = self.ambiguous
    if amb and amb.id == id then
        self.ambiguous = nil
        if amb.sessionSeq ~= self.sessionSeq then return end
        local who = if type(e.who) == "string" then e.who else ""
        local bal = if validBalance(e.balance) then clampDisplay(e.balance) else nil
        if e.ok == true then
            self.linked = true
            self.errCount = 0
            self.lastSeen = self.now
            if amb.pedSeq == self.pedSeq then
                self.refreshing = false
                self.nextPoll = self.now + (if self.overlay then POLL_OVERLAY else POLL_BG)
                if who ~= "" then self.who = who end
                if bal ~= nil then self.rawBalance = bal end
            else
                self.refreshing = true
                self:pollBalance()
            end
        elseif who == "" then
            self:_unlink("no active account")
        else
            self.lastSeen = self.now
            self.errCount = 0
            if amb.pedSeq == self.pedSeq then
                self.who = who
                if bal ~= nil then self.rawBalance = bal end
            else
                self.refreshing = true
                self:pollBalance()
            end
        end
        log("leonida-account late reply resolved op=" .. amb.op .. " id=" .. tostring(id) .. " ok=" .. tostring(e.ok == true))
        if type(self.onLateReply) == "function" then
            local ok, err = pcall(self.onLateReply, amb, e)
            if not ok then log("leonida-account late reply callback error: " .. tostring(err)) end
        end
        self:_notify()
        return
    end

    local req = self.balanceReq
    if req and now >= req.deadline then
        self.balanceReq = nil
        if self.refreshing then
            self:_unlink("refresh timeout")
        else
            self.errCount += 1
            if self.errCount >= MAX_CONSECUTIVE_ERRS then
                self:_unlink("poll timeout")
            end
        end
    end

    if self.linked and now - self.lastSeen > LINK_TTL then
        self:_unlink("TTL expired")
    end

    if not self.linked then
        if now >= self.nextHello then
            self.nextHello = now + HELLO_INTERVAL
            self:sendHello()
        end
    else
        if not self.pending and not self.balanceReq and now >= self.nextPoll then
            self.nextPoll = now + (if self.overlay then POLL_OVERLAY else POLL_BG)
            self:pollBalance()
        end
    end
end

return Account
