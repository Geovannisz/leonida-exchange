-- Trading Desk. Values in cents except for the whole-dollar BuckMe handoff.
-- The ticket is a draft. Nothing in the drawing path is allowed to place an order.
local Market = require("lx_market")
local Dividends = require("lx_dividends")
local UI = {}
local labels = {"td_trade","td_positions","td_pending","history","pr_tab"}
local entries = {"market","limit","stop","stoplimit","oco","recurring","alert"}
local exits = {"limit","stop","stoplimit","oco"}
local actions = {close="close_position",stop="stop_loss",take="take_profit",trail="td_trail",
    be="td_be",add="td_addmargin",remove="td_reduce",increase="td_add",exit="td_exit",chart="chart"}
local names = {market="market_order",limit="td_limit",stop="td_stop",stoplimit="td_stoplimit",
    recurring="td_recurring",alert="price_alert",oco="td_oco"}
local sortNames={"td_value","pnl_open","td_symbol","td_secs","long","short"}
local C, dateTime

function UI.setup(colors,stamp)
    C,dateTime=colors,stamp
end

local function wrap(value,n)
    return (value-1)%math.max(n,1)+1
end

local function rotate(value,list,step)
    return list[wrap((table.find(list,value) or 1)+step,#list)]
end

local function sign(value)
    return if not value or value==0 then C.white elseif value>0 then C.green else C.red
end

local function sideName(l,side)
    return l:t(if side==1 then "long" else "short")
end

local function duration(l,minutes)
    if not minutes then return "--" end
    return l:t("minute",l:number(math.max(0,minutes),0))
end

local function units(l,value)
    return if value then l:number(value,4,"shares") else "--"
end

local function money(l,value,signed)
    return if value then l:money(value,signed) else "--"
end

local function pct(l,value,signed)
    return if value then l:percent(value,2,signed) else "--"
end

local function draft(app,p)
    local a=if p then app.market.symbols[p.ticker] else app.market.assets[app.asset]
    return {ticker=a.ticker,kind=if p then "limit" else "market",side=if p then -p.side else 1,
        margin=if p then p.margin else app.amounts[1]*100,leverage=if p then p.leverage else 1,
        stop=if p then 0 else 15,take=if p then 0 else 25,trail=0,ttl=0,count=4,period=1440,
        position=p and p.id}
end

local function state(app)
    local s=app.desk
    if not s then
        s={page=1,row=1,wallet=1,sort=1,mode=1,portAction=1,step=1}
        app.desk=s
    end
    if not s.ticket or s.ticket.ticker~=app.market.assets[app.asset].ticker then
        s.ticket=draft(app)
        s.row=1
    end
    return s
end

local function find(list,id)
    if id then
        for _,item in list do if item.id==id then return item end end
    end
end

local function reset(s)
    s.manage,s.exit,s.review,s.pending,s.receipt,s.detail=nil,nil,nil,nil,nil,nil
    s.walletStats,s.headline,s.row,s.edit,s.liveHistory=nil,nil,1,nil,nil
    s.step,s.breakdown=1,nil
end

function UI.leave(app)
    if app.desk then reset(app.desk) end
end

function UI.back(app)
    local s=app.desk
    if not s then return false end
    if s.review then s.review=nil
    elseif s.headline then s.headline=nil
    elseif s.exit then s.exit,s.row=nil,s.manageRow or 1
    elseif s.manage then s.manage,s.row=nil,s.listRow or 1
    elseif s.pending then s.pending=nil
    elseif s.receipt then s.receipt=nil
    elseif s.detail then s.detail=nil
    elseif s.breakdown then s.breakdown,s.row=nil,1
    elseif s.walletStats then s.walletStats=nil
    else return false end
    app.held,app.invalidate,app.message={},true,nil
    return true
end

function UI.switch(app,delta)
    local s=state(app)
    if s.review then return end
    reset(s)
    s.page=wrap(s.page+delta,#labels)
    app.invalidate,app.message,app.held=true,nil,{}
end

local function related(m,a)
    for _,h in m.headlines do
        if not h.archived and h.key~="position_result" and h.key~="alert_hit" and
            (h.ticker==a.ticker or h.origin==a.ticker) and (not h.minute or not m.gameMinute or h.minute<=m.gameMinute) then
            return h
        end
    end
end

local function setLevels(t,a)
    local dir=t.side
    local function price(pct)
        return math.clamp(math.round(a.mark*(1+dir*pct/100)),1,999999999)
    end
    t.trigger=if t.kind=="alert" then math.min(999999999,math.max(a.mark+1,price(5))) else price(3)
    t.limit=price(if t.kind=="stoplimit" then 4 else -3)
end

local function ticketFor(t)
    local r=table.clone(t)
    if t.kind=="recurring" then
        r.side,r.leverage,r.stop,r.take,r.trail,r.ttl=1,1,0,0,0,0
    else
        r.period,r.count=nil,nil
    end
    if t.kind=="market" then r.ttl=0 end
    if t.kind~="stop" and t.kind~="alert" and t.kind~="stoplimit" and t.kind~="oco" then r.trigger=nil end
    if t.kind~="limit" and t.kind~="stoplimit" and t.kind~="oco" then r.limit=nil end
    return r
end

local function fields(t)
    local list={"kind"}
    if not t.position then table.insert(list,"symbol") end
    local recurring=t.kind=="recurring"
    local alert=t.kind=="alert"
    if not t.position and not recurring and not alert then table.insert(list,"side") end
    if t.kind=="stop" or t.kind=="oco" or t.kind=="stoplimit" or alert then table.insert(list,"trigger") end
    if t.kind=="limit" or t.kind=="oco" or t.kind=="stoplimit" then table.insert(list,"limit") end
    if not t.position and not alert then
        table.insert(list,"margin")
        if recurring then
            table.insert(list,"period")
            table.insert(list,"count")
        else
            for _,key in {"leverage","stop","take","trail","mode"} do table.insert(list,key) end
        end
    end
    if t.kind~="market" and not recurring and not alert then table.insert(list,"ttl") end
    table.insert(list,"frame")
    table.insert(list,"news")
    return list
end

local function stepTake(cur, dir, stepMode, maxVal)
    local step
    if stepMode == 3 then
        step = 1
    elseif stepMode == 2 then
        step = 5
    else
        if cur < 100 or (dir < 0 and cur == 100) then step = 5
        elseif cur < 500 or (dir < 0 and cur == 500) then step = 25
        elseif cur < 2000 or (dir < 0 and cur == 2000) then step = 100
        elseif cur < 10000 or (dir < 0 and cur == 10000) then step = 500
        else step = 2500 end
    end
    return math.clamp(cur + dir * step, 0, maxVal)
end

local function adjustTicket(app,s,t,key,n)
    local m=app.market
    local a=m.symbols[t.ticker]
    if key=="kind" then
        t.kind=rotate(t.kind,if t.position then exits else entries,n)
        setLevels(t,a)
    elseif key=="side" then
        t.side=-t.side
        t.take=math.min(t.take,Market.targetLimit(t))
        setLevels(t,a)
    elseif key=="symbol" then
        app.asset=rotate(app.asset,m.alphabetical,n)
        t.ticker=m.assets[app.asset].ticker
        setLevels(t,m.assets[app.asset])
    elseif key=="margin" then t.margin=100*rotate(t.margin/100,app.amounts,n)
    elseif key=="leverage" then
        t.leverage=rotate(t.leverage,{1,2,5,10},n)
        t.take=math.min(t.take,Market.targetLimit(t))
    elseif key=="trigger" or key=="limit" then
        local steps={math.max(1,math.round(a.mark/100)),math.max(1,math.round(a.mark/1000)),1}
        t[key]=math.clamp(t[key]+n*steps[s.step],1,999999999)
    elseif key=="take" then
        t.take=stepTake(t.take,n,s.step,Market.targetLimit(t))
    elseif key=="stop" or key=="trail" then
        t[key]=math.clamp(t[key]+n*(if key=="trail" or s.step>1 then 1 else 5),0,95)
    elseif key=="period" then t.period=rotate(t.period,{1440,10080},n)
    elseif key=="count" then t.count=math.clamp(t.count+n,1,52)
    elseif key=="ttl" then t.ttl=rotate(t.ttl,{0,1440,10080},n)
    elseif key=="mode" then s.mode=wrap(s.mode+n,3)
    elseif key=="frame" then app.frame=wrap(app.frame+n,#Market.frames) end
end

local function editable(p)
    local rows={"close"}
    if not p.quick then
        for _,key in {"stop","take","trail","be","increase"} do table.insert(rows,key) end
        if p.leverage>1 then table.insert(rows,"add") table.insert(rows,"remove") end
    end
    for _,key in {"exit","chart","frame"} do table.insert(rows,key) end
    return rows
end

local function openPosition(app,s,p)
    s.manage,s.listRow,s.row=p.id,s.row,1
    local amount=app.amounts[1]*100
    s.edit={close=100,stop=p.stop,take=p.take,trail=p.trail or 0,add=amount,remove=amount,
        increase=amount,be=not p.be}
end

local function pendingList(m)
    local items=table.clone(m.desk.orders)
    for _,a in m.alerts do table.insert(items,a) end
    return items
end

local function pendingItem(m,s)
    local ref=s.pending
    if not ref then return end
    if ref.id then return find(m.desk.orders,ref.id) end
    for _,item in m.alerts do
        if item.ticker==ref.ticker and item.target==ref.target then return item end
    end
end

local function recover(app,s)
    local m=app.market
    if (s.manage and not find(m.positions,s.manage)) or (s.pending and not pendingItem(m,s)) then
        reset(s)
        app.invalidate=true
    end
end

local function holdings(m,s)
    local summary=m:portfolioSummary()
    local list={}
    if s.sort==4 then
        for sector,value in summary.sectors do
            table.insert(list,{sector=sector,equity=value,weight=100*value/math.max(summary.equity,1)})
        end
    else
        for _,row in summary.rows do
            if (s.sort~=5 or row.long>0) and (s.sort~=6 or row.short>0) then table.insert(list,row) end
        end
    end
    table.sort(list,function(a,b)
        local field=if s.sort==2 then "pnl" else "equity"
        if s.sort~=3 and a[field]~=b[field] then return a[field]>b[field] end
        return (a.ticker or a.sector)<(b.ticker or b.sector)
    end)
    -- Prices reorder the list while a detail sheet is open. Keep its ticker pinned.
    if s.detail then
        local active
        for i,r in list do if r.ticker==s.detail then active=i break end end
        if active then s.wallet=active else s.detail=nil end
    end
    s.wallet=math.clamp(s.wallet,1,math.max(1,#list))
    return summary,list
end

local function review(app,s,action,item,ticket,value)
    local m=app.market
    local a=m.symbols[item.ticker]
    local preview
    if action=="place" then
        preview=m:preview(ticket)
        if not preview then app:rejectOrder("order_rejected") return end
    elseif action=="manage" then
        preview=m:managePreview(item.id,ticket,value)
        if not preview then app:rejectOrder("order_rejected") return end
    end
    s.review={action=action,ticker=item.ticker,mark=a.mark,id=item.id,ticket=ticket,value=value,
        target=item.target,preview=preview,margin=item.margin,entry=item.entry,paused=item.paused,
        reserved=item.reserved,kind=item.kind}
end

local function commit(app,s,sound)
    if app.linkPending then
        app:rejectOrder("trade_wait")
        return
    end
    if app:bankLocked() then
        app:rejectOrder("bank_locked")
        return
    end
    local m,r=app.market,s.review
    local a=m.symbols[r.ticker]
    local t=r.ticket
    local row=s.row
    local listRow=s.listRow
    local focus=s.manage
    local function changed()
        s.review=nil
        app:rejectOrder("td_dirty")
    end
    local function finish(ok)
        if not ok then return end
        local opened=r.action=="place" and t.kind=="market" and not t.position
        local closed=(r.action=="manage" and t=="close") or (r.action=="place" and t.kind=="market" and t.position~=nil)
        reset(s)
        if r.action=="manage" then
            local remaining=find(m.positions,focus)
            s.row=math.clamp(listRow or 1,1,math.max(1,#m.positions))
            if remaining then
                openPosition(app,s,remaining)
                s.row=math.min(row,#editable(remaining))
            end
        elseif r.action=="cancel" or r.action=="pause" or r.action=="removeAlert" then
            s.row=math.clamp(row,1,math.max(1,#m.desk.orders+#m.alerts))
        end
        app.invalidate=true
        sound(if opened then "buy" elseif closed then "sell" else "select")
        app:messageFor(if r.action=="alert" then "alert_armed"
            elseif opened or closed then "order_filled" else "td_done")
    end
    local p=find(m.positions,r.id)
    if (r.action=="manage" or r.action=="place" or r.action=="alert") and r.mark~=a.mark then
        -- A stale confirmation refreshes the quote. A separate edge is required to book it.
        if r.id and (not p or p.entry~=r.entry or p.margin~=r.margin) then return changed() end
        s.review=nil
        review(app,s,r.action,p or t,t,r.value)
        if s.review then app:messageFor("td_dirty") end
        return
    end
    if r.action=="manage" or r.action=="place" then
        if r.id and (not p or r.margin~=p.margin or r.entry~=p.entry) then return changed() end
        if r.action=="place" then
            local current=m:preview(t)
            if not current or current.cost~=r.preview.cost then return changed() end
            local zh=app.locale.tag=="zh-CN"
            local note=if t.position and t.kind=="market" then (if zh then "平仓 " else "Close ")..r.ticker
                elseif t.kind=="market" then (if zh then "开仓 " else "Open ")..r.ticker
                else (if zh then "下单 " else "Order ")..r.ticker
            app:trade(current.cost,function() return m:place(t) end,false,finish,note)
        else
            local cost=if t=="add" or t=="increase" then r.value/100 else 0
            local zh=app.locale.tag=="zh-CN"
            local note=if t=="close" then (if zh then "平仓 " else "Close ")..r.ticker
                elseif t=="add" then (if zh then "追加保证金 " else "Add margin ")..r.ticker
                elseif t=="increase" then (if zh then "加仓 " else "Increase ")..r.ticker
                elseif t=="remove" then (if zh then "提取保证金 " else "Remove margin ")..r.ticker
                else (if zh then "交易结算" else "Trade settlement")
            app:trade(cost,function() return m:manage(r.id,t,r.value) end,false,finish,note)
        end
    elseif r.action=="cancel" or r.action=="pause" then
        local o=pendingItem(m,s)
        if not o or o.reserved~=r.reserved or o.paused~=r.paused then return changed() end
        local zh=app.locale.tag=="zh-CN"
        local note=if r.action=="cancel" then (if zh then "取消订单 " else "Cancel order ")..r.ticker else nil
        app:trade(0,function()
            if r.action=="cancel" then return m:cancel(r.id) end
            return m:pause(r.id)
        end,false,finish,note)
    elseif r.action=="alert" then
        app:trade(0,function() return m:alert(r.ticker,t.trigger) end,false,finish)
    elseif r.action=="removeAlert" then
        app:trade(0,function()
            for i,item in m.alerts do
                if item.ticker==r.ticker and item.target==r.target then
                    return m:removeAlert(i)
                end
            end
            return false
        end,false,finish)
    end
end

local detailActions={"open_chart","td_manage","dividends","report","td_trade"}
local function walletMove(app,s,up,dx,select)
    local m=app.market
    local function remember()
        app.origin={tab=5,asset=app.asset,frame=app.frame,filter=app.filter,parent=app.origin,desk=table.clone(s)}
    end
    if s.walletStats then
        if select then s.walletStats=nil else s.row=wrap(s.row+up+dx,2) end
        return
    end
    if dx~=0 and not s.detail then
        s.wallet,s.sort=1,wrap(s.sort+dx,#sortNames)
    end
    local detail=s.detail
    local _,list=holdings(m,s)
    if detail and not s.detail then return end
    s.wallet=wrap(s.wallet+up,#list)
    local item=list[s.wallet]
    if item and s.detail then s.detail=item.ticker end
    if not item then s.detail=nil return end
    if not s.detail then
        if select then
            if item.sector then
                remember()
                app.tab,app.filter,app.asset=3,table.find(m.filters,item.sector),m:filtered(table.find(m.filters,item.sector))[1]
            else s.detail,s.portAction=item.ticker,1 end
        end
        return
    end
    s.portAction=wrap(s.portAction+dx,#detailActions)
    if not select then return end
    if s.portAction==5 then
        remember()
        app.tab,app.asset,s.page=2,item.index,1
        reset(s)
    elseif s.portAction==2 then
        for i,p in m.positions do
            if p.ticker==item.ticker then
                remember()
                app.tab,s.page=2,2
                reset(s)
                s.row=i
                openPosition(app,s,p)
                break
            end
        end
    else
        app:openChart(item.index)
        if s.portAction>=3 then app.report,app.incomeReport=true,s.portAction==3 end
    end
end

function UI.toggleStats(app)
    local s=state(app)
    if app.tab~=5 or s.review or s.headline then return end
    s.walletStats,s.row=not s.walletStats,1
    app.invalidate=true
end

local function adjustPosition(app,s,p,action,dx)
    local e=s.edit
    local x=e[action]
    if action=="close" then
        e.close=math.clamp(x+dx*(if s.step==1 then 25 else 1),1,100)
    elseif action=="take" then
        e.take=stepTake(x,dx,s.step,Market.targetLimit(p))
    elseif action=="stop" or action=="trail" then
        e[action]=math.clamp(x+dx*(if s.step==1 and action~="trail" then 5 else 1),0,95)
    elseif action=="be" then e.be=not e.be
    elseif action=="increase" or action=="add" or action=="remove" then
        e[action]=rotate(x/100,app.amounts,dx)*100
    elseif action=="frame" then app.frame=wrap(app.frame+dx,#Market.frames) end
end

local function ticketMove(app,s,t,up,dx,select)
    local m=app.market
    local list=fields(t)
    s.row=wrap(s.row+up,#list)
    local key=list[s.row]
    if dx~=0 then adjustTicket(app,s,t,key,dx) end
    if not select then return end
    if key=="news" then
        s.headline=related(m,m.symbols[t.ticker])
        if not s.headline then app:messageFor("no_bulletins") end
    elseif key=="frame" then app.frame=wrap(app.frame+1,#Market.frames)
    else
        local item=if t.position then find(m.positions,t.position) else t
        if item then review(app,s,if t.kind=="alert" then "alert" else "place",item,ticketFor(t)) end
    end
end

function UI.precision(app)
    local s=state(app)
    if s.review or s.headline then return end
    s.step=wrap(s.step+1,3)
    app.invalidate=true
end

function UI.move(app,up,dx,select,sound)
    local m,s=app.market,state(app)
    app.invalidate=true
    if s.review then
        if select and dx==0 and up==0 then commit(app,s,sound) end
        return
    end
    if app.tab==2 and s.page==5 then
        if select then
            sound("select")
            if not s.breakdown then s.breakdown,s.row=true,1
            elseif s.row==1 then s.row=2
            else s.breakdown,s.row=nil,1 end
        end
        return
    end
    if select then sound("select") elseif up~=0 then sound("market") elseif dx~=0 then sound("scale") end
    if s.headline then
        if select then
            local asset=m.symbols[(s.exit or s.ticket).ticker]
            if asset then app:openChart(asset.index) end
        end
    elseif app.tab==5 then walletMove(app,s,up,dx,select)
    elseif s.page==1 or s.exit then ticketMove(app,s,s.exit or s.ticket,up,dx,select)
    elseif s.page==2 then
        if s.manage then
            local p=find(m.positions,s.manage)
            if not p then recover(app,s) return end
            local list=editable(p)
            s.row=wrap(s.row+up,#list)
            local action=list[s.row]
            if dx~=0 then adjustPosition(app,s,p,action,dx) end
            if select then
                if action=="exit" then
                    s.exit,s.manageRow,s.row=draft(app,p),s.row,1
                    setLevels(s.exit,m.symbols[p.ticker])
                elseif action=="chart" then app:openChart(m.symbols[p.ticker].index)
                elseif action=="frame" then adjustPosition(app,s,p,action,1)
                else review(app,s,"manage",p,action,s.edit[action]) end
            end
        else
            s.row=wrap(s.row+up,#m.positions)
            local p=m.positions[s.row]
            if p and select then openPosition(app,s,p)
            elseif p and dx~=0 then app.frame=wrap(app.frame+dx,#Market.frames) end
        end
    elseif s.page==3 then
        if s.pending then
            local o=pendingItem(m,s)
            if not o then recover(app,s) return end
            if dx~=0 and o.kind=="recurring" then s.pause=not s.pause end
            if select then review(app,s,if o.target then "removeAlert" elseif s.pause then "pause" else "cancel",o) end
        else
            local list=pendingList(m)
            s.row=wrap(s.row+up,#list)
            local o=list[s.row]
            if o and select then s.pending,s.pause=table.clone(o),o.kind=="recurring"
            elseif dx~=0 then app.frame=wrap(app.frame+dx,#Market.frames) end
        end
    elseif s.page==4 then
        if s.receipt then
            if select then
                local a=m.symbols[s.receipt.ticker]
                if a then app:openChart(a.index) end
            end
        else
            local list=m.desk.history
            s.row=math.clamp((table.find(list,s.liveHistory) or s.row)+up+dx*6,1,math.max(1,#list))
            s.liveHistory=if s.row>1 then list[s.row] else nil
            if select then s.receipt=list[s.row] end
        end
    end
end

-- Reusable text and data primitives in logical phone pixels.
local function right(v,x,y,w,text,size,color)
    local width=0
    for _,entry in v.font:layout(text,size,w,false).entries do width+=entry[2] end
    v:text(x+math.max(0,w-width),y,text,size,color,w)
end

local function metric(v,x,y,w,label,value,color,size)
    v:text(x,y,label,2,C.dim,w)
    v:text(x,y+24,value,size or 3,color or C.white,w)
end

local function pair(v,y,label,value,color)
    v:text(29,y+2,label,2,C.dim,220)
    right(v,251,y,231,value,3,color or C.white)
end

local function window(row,n,count)
    local first=math.clamp(row-math.floor(count/2),1,math.max(1,n-count+1))
    return first,math.min(n,first+count-1)
end

local function scroll(v,first,n,count,y,height)
    if n<=count then return end
    v:rect(491,y,3,height,C.grid)
    v:rect(491,y+math.floor((first-1)*height/n),3,math.max(3,math.floor(count*height/n)),C.mint)
end

local function empty(v,l,key,y)
    y=y or 392
    v:round(218,y-76,76,62,14,C.panel)
    v:logo(243,y-58,C.mint)
    v:center(25,y,462,l:t(key),3,C.dim)
end

local function rail(v,app,s)
    local l=app.locale
    local left=18
    for i,key in labels do
        local active=i==s.page
        local width=if active then 126 else 86
        if active then
            v:round(left,73,width,39,11,C.focus)
            v:round(left+width/2-10,110,20,3,1,C.mint)
        end
        v:center(left+4,83,width-8,l:section(key,active),2,if active then C.green else C.dim)
        left+=width+1
    end
end

local function instrument(v,app,a,y)
    local l=app.locale
    v:badge(a,20,y)
    v:text(80,y-4,a.ticker,4,C.white,121)
    v:text(80,y+29,l:t(Market.sectors[a.sector]),2,C.dim,202)
    right(v,238,y-3,252,l:money(a.mark),4,C.white)
    right(v,290,y+29,200,l:t("live").."   ·   "..l:t(Market.frames[app.frame].label),2,C.blue)
end

-- The quote history anchors the price scale. Far-off levels stay labelled
-- at the edges. Sort and pack the labels independently from the lines.
local function mini(v,app,a,preview,t,focus)
    local m,l=app.market,app.locale
    local data=m:candles(a,app.frame,0,true)
    local high,low=a.mark,a.mark
    for _,b in data do high,low=math.max(high,b.c),math.min(low,b.c) end
    local levels={}
    local function add(key,price,color,field)
        if not price then return end
        table.insert(levels,{value=price,label=l:level(key),tint=color,active=focus==field,order=#levels+1})
    end
    add("live",a.mark,C.blue,"mark")
    if preview then
        add("td_entry",preview.entry,C.white,"entry")
        add("take_profit",preview.takePrice,C.green,"take")
        add("stop_loss",preview.stopPrice,C.red,"stop")
        add("td_trail",preview.trailPrice,C.rose,"trail")
        add("liquidation",preview.liquidation,C.orange,"leverage")
    end
    if t then
        add(if t.kind=="alert" then "price_alert" else "td_trigger",t.trigger or t.target,C.violet,"trigger")
        if t.limit and (not preview or t.limit~=preview.entry or focus=="limit") then
            add("td_limit",t.limit,C.amber,"limit")
        end
    end
    local pad=math.max(2,high-low,a.mark*0.006)
    local topEdge,bottomEdge=high+pad*1.3,low-pad*1.3
    for _,r in levels do
        if r.value<=topEdge and r.value>=bottomEdge then high,low=math.max(high,r.value),math.min(low,r.value) end
    end
    high,low=high+pad*0.18,low-pad*0.18
    local top,bottom=198,375
    local function yOf(p)
        return math.round(top+(bottom-top)*math.clamp((high-p)/(high-low),0,1))
    end
    v:round(18,185,476,204,12,C.panel)
    local function zone(p1,p2,color)
        if not p1 or not p2 then return end
        local y1,y2=yOf(p1),yOf(p2)
        if math.abs(y1-y2)>2 then v:rect(27,math.min(y1,y2),274,math.abs(y1-y2),color) end
    end
    if preview then
        zone(preview.entry,preview.takePrice,C.rewardZone)
        zone(preview.entry,preview.stopPrice,C.riskZone)
    end
    for i=0,4 do v:rect(28+i*68,top,1,bottom-top,C.guide) end
    table.sort(levels,function(a,b)
        return a.value>b.value or (a.value==b.value and a.order<b.order)
    end)
    local cursor=top
    for i,r in levels do
        local y=yOf(r.value)
        r.y=math.clamp(y,cursor,bottom-24*(#levels-i))
        cursor=r.y+24
        local clipped=if r.value>high then "↑ " elseif r.value<low then "↓ " else ""
        local tint=r.tint
        if clipped=="" then
            local stride=if r.active then 9 else 13
            for x=27,293,stride do v:rect(x,y,if r.active then 7 else 5,if r.active then 2 else 1,tint) end
        end
        v:line(301,y,312,r.y,tint)
        if r.active then v:round(314,r.y-11,175,23,6,tint) end
        local fg=if r.active then C.ink else tint
        v:text(317,r.y-9,r.label,2,fg,79)
        right(v,398,r.y-9,88,clipped..l:number(r.value/100,2),2,fg)
    end
    local x,y
    for i,b in data do
        local bx=28+math.round((i-1)*270/math.max(1,#data-1))
        local by=yOf(if i==#data then a.mark else b.c)
        if x then
            v:trace(x,y,bx,by,C.blue)
        end
        x,y=bx,by
    end
    if x then v:round(x-4,y-4,9,9,4,C.blue) v:round(x-2,y-2,5,5,2,C.ink) end
    if data[1].indicative then
        v:text(28,373,l:t("indicative"),1,C.dim,260)
    end
end

local function riskPanel(v,l,p)
    if not p then
        v:center(20,420,472,l:t("order_rejected"),2,C.amber)
        return
    end
    local c=if (p.risk or 0)>70 then C.red elseif (p.risk or 0)>40 then C.amber else C.green
    metric(v,22,398,144,l:t("td_exposure"),money(l,p.exposure))
    metric(v,176,398,136,l:t("div_shares"),units(l,p.units))
    metric(v,326,398,161,l:t("td_risk").."  "..l:number(p.risk or 0,0).."/100",
        if p.reward then "1 / "..l:number(p.reward,2) else "--",c)
    v:round(22,451,467,5,2,C.panel)
    v:round(22,451,math.max(5,math.round(467*(p.risk or 0)/100)),5,2,c)
end

-- Keep long third-party stories readable. The font returns complete glyphs
-- even in the sandbox where the utf8 library is not available.
local function story(v,x,y,w,text,size,maxRows)
    local run=v.font:layout(text,size,w,false)
    local first=1
    for row=1,maxRows do
        if first>#run.entries then break end
        local last,space,width=first,nil,0
        for i=first,#run.entries do
            local e=run.entries[i]
            if width+e[2]>w then break end
            width+=e[2]
            if e[3] then space=i end
            last=i
        end
        if last<#run.entries and space and last-space<12 then last=space end
        local parts={}
        for i=first,last do table.insert(parts,run.entries[i][4]) end
        if row==maxRows and last<#run.entries then
            for _=1,math.min(3,math.max(0,#parts-1)) do table.remove(parts) end
            table.insert(parts,"...")
        end
        v:text(x,y+(row-1)*(run.size+4),table.concat(parts),size,C.white,w)
        first=last+1
    end
end

local function notice(v,app,a)
    local m,l=app.market,app.locale
    local event=false
    for _,c in m.economy.cases do
        if not c.pending and (c.ticker==a.ticker or (c.links and c.links[a.index])) then event=true break end
    end
    local h=related(m,a)
    local cut=a.dividend and a.dividend.target>0 and m.gameMinute and Dividends.nextCut(a.dividend,m.gameMinute)
    local soon=cut and cut-m.gameMinute<=Dividends.lead
    local due=a.dividend and a.dividend.due>0 and a.dividend.cut+Dividends.delay
    local vol=a.variance>2 or (a.impactAt and m.clock-a.impactAt<60)
    local delta=a.trend+m.economy.confidence*0.01
    local key=if delta>0.001 then "td_up" elseif delta< -0.001 then "td_down" else "td_flat"
    local text=l:t("td_sentiment").." · "..l:t(key)
    v:text(21,754,text,2,sign(if key=="td_flat" then 0 else delta),231)
    if event or vol then
        right(v,256,754,235,l:t(if vol then "td_vol" else "td_event"),2,C.amber)
    elseif cut and not soon and not due then right(v,254,754,237,l:t("div_cut").."  "..dateTime(l,cut),2,if soon then C.rose else C.dim) end
    if due then
        v:text(21,782,l:t("div_due").."  "..l:money(Dividends.net(m.dividends,a.dividend.due)).."   ·   "..l:t("div_pay").."  "..dateTime(l,due),2,C.mint,466)
    elseif soon then v:text(21,782,l:t("div_cut").."  "..dateTime(l,cut).."   ·   "..l:t("div_share").."  "..l:money(a.dividend.dps),2,C.rose,466)
    elseif h then story(v,21,778,470,l:headline(h),2,2)
    else v:text(21,780,l:t("td_help"),2,C.dim,469,true) end
end

local fieldNames={kind="td_type",symbol="symbol",side="direction",margin="margin",leverage="leverage",stop="stop_loss",
    take="take_profit",trail="td_trail",mode="td_basis_mode",limit="td_limit",trigger="td_trigger",
    ttl="td_expiry",period="td_every",count="td_count",frame="period",news="td_news"}

local function threshold(l,p,field,pctValue,mode)
    if pctValue==0 then return l:t("off") end
    local level=p and p[field.."Price"]
    local value=p and (if field=="take" then p.gain elseif field=="trail" then p.trailLoss else p.stopLoss)
    if mode==2 then return money(l,level) end
    if mode==3 then return money(l,value) end
    return l:percent(pctValue)
end

local function fieldValue(app,t,key,p,mode)
    local l=app.locale
    if key=="kind" then return l:t(names[t.kind]),C.mint end
    if key=="symbol" then return t.ticker end
    if key=="side" then return sideName(l,t.side),sign(t.side) end
    if key=="margin" or key=="trigger" or key=="limit" then return l:money(t[key]) end
    if key=="leverage" then return t.leverage.."×" end
    if key=="stop" or key=="take" or key=="trail" then
        return threshold(l,p,key,t[key],mode),if key=="take" then C.green elseif key=="stop" then C.red else C.rose
    end
    if key=="mode" then return if mode==1 then "% · "..l:t("margin") elseif mode==2 then l:t("td_price") else l:t("amount") end
    if key=="ttl" then return l:t(if t.ttl==0 then "td_gtc" elseif t.ttl==1440 then "td_today" else "td_week") end
    if key=="period" then return l:t(if t.period==1440 then "td_daily" else "td_weekly") end
    if key=="count" then return t.count.."×" end
    if key=="frame" then return l:t(Market.frames[app.frame].label) end
    return l:t("news").." →"
end

local function formRow(v,y,active,label,value,tint)
    if active then
        v:round(18,y,467,43,9,C.focus)
        v:round(18,y+5,5,33,2,C.green)
        v:text(260,y+11,"←",2,C.mint)
        v:text(457,y+11,"→",2,C.mint)
    else v:rect(27,y+43,451,1,C.panel) end
    v:text(31,y+12,label,2,if active then C.white else C.dim,222)
    local scale=if v.font:layout(value,3,173,false).lines[1][3]<0.77 then 2 else 3
    v:center(281,if scale==3 then y+9 else y+12,173,value,scale,tint or C.white)
end

local function ticketView(v,app,s)
    local m,l=app.market,app.locale
    local t=ticketFor(s.exit or s.ticket)
    local a=m.symbols[t.ticker]
    local list=fields(t)
    s.row=math.clamp(s.row,1,#list)
    local p=if t.kind~="alert" then m:preview(t) else nil
    instrument(v,app,a,126)
    mini(v,app,a,p,t,list[s.row])
    if t.kind=="alert" then
        metric(v,22,403,226,l:t("price_alert"),l:money(t.trigger),C.amber)
        metric(v,260,403,231,l:t("td_distance"),pct(l,100*(t.trigger/a.mark-1),true),C.blue)
    elseif t.kind=="recurring" then
        metric(v,22,403,226,l:t("td_held"),l:money(t.count*t.margin),C.amber)
        metric(v,260,403,231,l:t("div_est").." · "..l:t("div_shares"),units(l,p and p.units),C.mint)
    elseif s.exit then
        metric(v,22,403,210,l:t("td_exit"),l:t("td_full"),C.amber)
        metric(v,260,403,231,l:t("td_linked"),"#"..s.manage,C.white)
    else riskPanel(v,l,p) end
    local first,last=window(s.row,#list,6)
    for i=first,last do
        local key=list[i]
        local label=l:t(fieldNames[key])
        if t.kind=="recurring" and key=="margin" then label=l:t("amount") end
        if key=="stop" or key=="take" then
            if s.mode==1 then label=l:t(key.."_margin") end
        elseif key=="trail" and s.mode==1 then label=label.." · %" end
        formRow(v,467+(i-first)*46,i==s.row,label,fieldValue(app,t,key,p,s.mode))
    end
    scroll(v,first,#list,6,469,269)
    notice(v,app,a)
end

local function management(v,app,s,p)
    local m,l=app.market,app.locale
    local a=m.symbols[p.ticker]
    local list=editable(p)
    s.row=math.clamp(s.row,1,#list)
    local key=list[s.row]
    local current=m:positionPreview(p)
    local preview=if s.edit[key]~=nil then m:managePreview(p.id,key,s.edit[key]) else nil
    instrument(v,app,a,126)
    mini(v,app,a,if key=="close" then current else preview or current,nil,key)
    local pnl=m:pnl(p)
    metric(v,23,399,142,sideName(l,p.side).." · "..l:number(current.effective or p.leverage,if p.notional then 2 else 0).."×",l:money(pnl,true),sign(pnl))
    metric(v,177,399,145,l:t("margin"),money(l,p.margin))
    metric(v,334,399,154,l:t("td_exposure"),money(l,current.exposure))
    local first,last=window(s.row,#list,5)
    for i=first,last do
        local k=list[i]
        local x=s.edit[k]
        local value=if k=="close" then l:percent(x) elseif k=="stop" or k=="take" or k=="trail"
            then (if x==0 then l:t("off") else l:percent(x))
            elseif k=="be" then (if x then l:money(p.entry) else l:t("off"))
            elseif k=="frame" then l:t(Market.frames[app.frame].label)
            elseif x then l:money(x) else "→"
        formRow(v,461+(i-first)*45,i==s.row,l:t(actions[k] or "period"),value,if k=="close" then C.rose else nil)
    end
    scroll(v,first,#list,5,462,220)
    if key=="close" and preview then
        pair(v,702,l:t("td_value"),money(l,preview.credit),C.mint)
        pair(v,740,l:t("pnl_real"),money(l,preview.realized,true),sign(preview.realized))
        if a.dividend and a.dividend.dps>0 and p.side==1 and p.leverage==1 then
            if a.dividend.due>0 then
                pair(v,778,l:t("div_due"),l:money(Dividends.net(m.dividends,a.dividend.due)),C.mint)
            else
                v:text(27,778,l:t("td_warning"),2,C.amber,461,true)
            end
        end
    elseif preview then
        pair(v,702,l:t("td_entry"),money(l,preview.entry))
        pair(v,740,l:t("margin"),money(l,preview.margin))
        pair(v,778,l:t("liquidation"),money(l,preview.liquidation),C.orange)
    elseif s.edit[key]~=nil then
        v:center(21,734,470,l:t("order_rejected"),2,C.amber)
    else notice(v,app,a) end
end

local function positionView(v,app,s)
    local m,l=app.market,app.locale
    if #m.positions==0 then return empty(v,l,"td_none") end
    s.row=math.clamp(s.row,1,#m.positions)
    local p=m.positions[s.row]
    local a=m.symbols[p.ticker]
    local current=m:positionPreview(p)
    instrument(v,app,a,126)
    mini(v,app,a,current)
    local age=p.opened and m.gameMinute and m.gameMinute-p.opened
    metric(v,22,402,138,l:t("td_age"),duration(l,age))
    metric(v,169,402,150,l:t("td_peak"),money(l,p.peak,true),C.green)
    metric(v,331,402,158,l:t("td_trough"),money(l,p.trough,true),C.red)
    pair(v,462,l:t("pnl_real"),money(l,p.realized,true),sign(p.realized))
    if current.liquidation then
        pair(v,499,l:t("liquidation").." · %",pct(l,current.distance),C.orange)
    else pair(v,499,l:t("div_shares"),units(l,current.units)) end
    local first,last=window(s.row,#m.positions,4)
    for i=first,last do
        local item=m.positions[i]
        local gain=m:pnl(item)
        local y=543+(i-first)*68
        v:round(18,y,467,62,10,if i==s.row then C.focus else C.panel)
        if i==s.row then v:rect(18,y+9,4,44,C.green) end
        v:text(31,y+5,item.ticker,3,C.white,95)
        v:text(133,y+8,if item.quick then l:t("div_equity") else sideName(l,item.side).." · "..item.leverage.."×",2,sign(item.side),152)
        v:text(31,y+35,l:t("td_entry").."  "..l:money(item.entry),2,C.dim,247)
        right(v,284,y+4,190,l:money(gain,true),3,sign(gain))
        right(v,284,y+35,190,pct(l,100*gain/item.margin,true),2,sign(gain))
    end
    scroll(v,first,#m.positions,4,543,266)
end

local function orderName(l,o)
    return l:t(names[o.kind or "alert"])
end

local function pendingView(v,app,s)
    local m,l=app.market,app.locale
    local list=pendingList(m)
    if #list==0 then return empty(v,l,"td_wait") end
    s.row=math.clamp(s.row,1,#list)
    local item=pendingItem(m,s) or list[s.row]
    local a=m.symbols[item.ticker]
    instrument(v,app,a,126)
    mini(v,app,a,if item.target then nil else m:preview(item),item)
    if s.pending then
        pair(v,414,l:t("td_type"),orderName(l,item),C.mint)
        pair(v,456,l:t("td_held"),money(l,item.reserved))
        if item.period then
            pair(v,498,l:t("td_every"),l:t(if item.period==1440 then "td_daily" else "td_weekly"))
        else pair(v,498,l:t("td_expiry"),if item.expires and item.expires>0 then dateTime(l,item.expires) else l:t("td_gtc")) end
        if item.kind=="recurring" then
            pair(v,540,l:t("td_next"),if item.paused then l:t("td_paused") else dateTime(l,item.due))
            pair(v,582,l:t("td_count"),l:number(item.count,0))
            pair(v,624,l:t("amount"),l:money(item.margin))
        elseif item.target then pair(v,540,l:t("price_alert"),l:money(item.target))
        else
            pair(v,540,l:t("direction"),sideName(l,item.side))
            if item.trigger then pair(v,582,l:t("td_trigger"),l:money(item.trigger)) end
            if item.limit then pair(v,624,l:t("td_limit"),l:money(item.limit)) end
            if item.position then pair(v,666,l:t("td_linked"),"#"..item.position) end
        end
        local action=l:t(if s.pause then (if item.paused then "td_resume" else "td_pause") else "td_cancel")
        v:round(18,741,476,67,11,C.focus)
        v:center(25,759,462,if item.kind=="recurring" then "←   "..action.."   →" else action,4,C.white)
        return
    end
    local first,last=window(s.row,#list,6)
    for i=first,last do
        local o=list[i]
        local y=403+(i-first)*69
        v:round(18,y,467,63,10,if i==s.row then C.focus else C.panel)
        if i==s.row then v:rect(18,y+10,4,43,C.mint) end
        v:text(31,y+4,o.ticker,3,C.white,86)
        v:text(120,y+7,orderName(l,o),2,C.dim,193)
        v:text(31,y+35,if o.target then l:t("price_alert") elseif o.position then l:t("td_exit") else sideName(l,o.side),2,C.dim,198)
        right(v,319,y+5,152,money(l,o.target or o.limit or o.trigger or o.margin),3,C.white)
        right(v,222,y+35,249,l:t(if o.paused then "td_paused" elseif o.armed then "td_triggered" else "td_armed"),2,if o.paused then C.amber else C.mint)
    end
    scroll(v,first,#list,6,403,406)
end

local function receipt(v,app,h)
    local m,l=app.market,app.locale
    local a=m.symbols[h.ticker]
    v:round(18,135,476,665,21,C.panel)
    v:logo(38,159,C.mint)
    v:text(80,156,l:t("td_receipt"),4,C.white,365)
    v:rect(35,213,440,1,C.grid)
    v:badge(a,38,240)
    v:text(101,232,a.ticker,4,C.white,116)
    v:text(101,272,l:name(a),2,C.dim,358)
    right(v,229,239,240,l:t(h.kind),3,C.mint)
    local amount=h.pnl or h.amount
    v:center(32,331,446,l:money(amount,h.pnl~=nil),5,if h.pnl then sign(h.pnl) else C.white)
    v:center(32,390,446,l:t(if h.pnl then "td_result" else "amount"),2,C.dim)
    for x=39,471,14 do v:rect(x,449,8,2,C.grid) end
    pair(v,486,l:t("td_time"),dateTime(l,if h.minute~=0 then h.minute else nil))
    pair(v,535,l:t("direction"),sideName(l,h.side).." · "..h.leverage.."×")
    pair(v,584,l:t("td_price"),money(l,h.mark))
    pair(v,633,l:t("amount"),money(l,h.amount))
    v:rect(35,696,440,1,C.grid)
    v:text(35,729,l:brand(),3,C.dim,257)
    right(v,300,729,165,if h.id>0 then "#"..h.id else "--",3,C.white)
end

local function historyView(v,app,s)
    if s.receipt then return receipt(v,app,s.receipt) end
    local l,list=app.locale,app.market.desk.history
    if #list==0 then return empty(v,l,"td_empty") end
    s.row=math.clamp(table.find(list,s.liveHistory) or s.row,1,#list)
    v:text(20,134,l:t("td_lifetime"),2,C.dim,341)
    right(v,365,134,124,s.row.." / "..#list,2,C.mint)
    local first,last=window(s.row,#list,8)
    for i=first,last do
        local h=list[i]
        local y=173+(i-first)*80
        v:round(18,y,467,74,11,if i==s.row then C.focus else C.panel)
        if i==s.row then v:rect(18,y+11,4,52,C.green) end
        v:text(31,y+8,h.ticker,3,C.white,87)
        v:text(123,y+11,l:t(h.kind),2,C.dim,157)
        v:text(31,y+44,dateTime(l,if h.minute~=0 then h.minute else nil),2,C.dim,208)
        right(v,286,y+7,187,money(l,h.pnl or h.amount,h.pnl~=nil),3,sign(h.pnl))
        right(v,240,y+44,232,l:t("td_price").."  "..money(l,h.mark),2,C.dim)
    end
    scroll(v,first,#list,8,173,633)
end

local function trend(v,values,x,y,w,h,color)
    if #values<2 then return end
    local lo,hi=math.huge,-math.huge
    for _,n in values do lo,hi=math.min(lo,n),math.max(hi,n) end
    local px,py
    for i,n in values do
        local bx=x+math.round((i-1)*w/(#values-1))
        local by=y+math.round(if hi==lo then h/2 else h*(hi-n)/(hi-lo))
        if px then v:trace(px,py,bx,by,color) end
        px,py=bx,by
    end
    v:round(px-3,py-3,7,7,3,C.white)
end

local function profileView(v,app)
    local m,l=app.market,app.locale
    local p,st=m:profile(),m:stats()
    local rate=if st.count>0 then st.wins/st.count else nil
    local function share(x) return if x then l:percent(x*100,0) else "--" end
    local color=({pr_world=C.amber,pr_div=C.mint,pr_wide=C.blue,pr_focus=C.violet})[p.style] or C.green
    v:round(18,130,476,156,15,C.panel)
    v:round(33,150,5,48,2,color)
    v:text(51,147,l:t("pr_style"),2,C.dim,263)
    v:text(51,174,l:t(p.style),4,color,271)
    v:text(36,228,l:t("td_trades"),2,C.dim,280)
    v:text(36,250,l:number(st.count,0),3,C.white,280)
    -- Radial ticks leave the hit rate and sample size legible at phone scale.
    for i=0,39 do
        local a=math.pi*i/20
        v:round(math.round(403+48*math.sin(a)),math.round(190-48*math.cos(a)),6,6,3,
            if rate and i<math.round(rate*40) then C.green else C.grid)
    end
    v:center(368,179,76,share(rate),3,C.white)
    v:center(324,252,163,l:t("td_win"),2,C.dim)
    v:text(25,306,l:t("pr_results"),3,C.white,334)
    v:rect(18,343,475,1,C.grid)
    metric(v,27,358,219,l:t("td_return"),pct(l,st.returnPct,true),sign(st.returnPct))
    metric(v,268,358,215,"LDX",pct(l,st.ldxPct,true),sign(st.ldxPct))
    metric(v,27,424,219,l:t("pnl_real"),money(l,st.result,true),sign(st.result))
    metric(v,268,424,215,l:t("td_dd"),pct(l,st.drawdown),C.rose)
    v:round(18,495,476,310,14,C.panel)
    local function bar(y,key,value,tint,group)
        local caption=share(value)
        if value then
            local band=math.clamp(math.floor(math.round(value*100)/20)+1,1,5)
            local rank=string.split(l:t("pr_band"..group)," ")[band]
            caption=rank.."  "..caption
        end
        v:text(35,y,l:t(key),2,C.white,235)
        right(v,276,y,199,caption,2,if value then tint else C.dim)
        v:round(35,y+31,440,9,4,C.grid)
        if value and value>0 then
            local width=math.max(2,math.round(440*value))
            v:round(35,y+31,width,9,math.min(4,math.floor(width/2)),tint)
        end
    end
    bar(516,"pr_spread",p.spread,C.blue,1)
    bar(578,"pr_income",p.income,C.mint,2)
    bar(640,"pr_recent",p.timing,C.amber,3)
    v:rect(35,703,440,1,C.grid)
    metric(v,35,723,218,l:t("pr_sample"),p.events.." / "..p.entries,C.amber)
    metric(v,267,723,208,l:t("dividends"),money(l,p.book.earned),C.mint)
end

local function statsView(v,app,s)
    local m,l=app.market,app.locale
    local st=m:stats()
    local page=wrap(s.row,2)
    v:text(21,132,l:t("td_stats"),4,C.white,367)
    right(v,395,140,92,page.." / 2",2,C.green)
    v:round(18,183,476,98,11,C.panel)
    metric(v,32,201,215,l:t("td_return"),pct(l,st.returnPct,true),sign(st.returnPct),4)
    metric(v,264,201,214,"LDX",pct(l,st.ldxPct,true),sign(st.ldxPct),4)
    if st.count==0 and not st.returnPct and st.result==0 then return empty(v,l,"td_data",502) end
    local rows
    if page==1 then
        rows={
            {"td_trades",l:number(st.count,0)},
            {"td_win",pct(l,if st.count>0 then st.wins*100/st.count else nil)},
            {"td_best",money(l,st.best,true),sign(st.best)},
            {"td_worst",money(l,st.worst,true),sign(st.worst)},
            {"td_average",money(l,st.average,true),sign(st.average)},
            {"td_age",duration(l,st.minutes)},
            {"td_streak",l:number(st.streak,0)},
            {"td_dd",pct(l,st.drawdown),C.rose},
            {"td_loss",money(l,st.liquidated),C.red},
        }
    else
        local summary=m:portfolioSummary()
        rows={
            {"pnl_real",money(l,st.result,true),sign(st.result)},
            {"long",money(l,st.long,true),sign(st.long)},
            {"short",money(l,st.short,true),sign(st.short)},
            {"td_topasset",if st.company then l:name(m.symbols[st.company] or st.company) else "--"},
            {"td_topsector",if st.sector then l:t(Market.sectors[st.sector]) else "--"},
            {"dividends",money(l,summary.earned),C.mint},
            {"div_est",money(l,summary.forecast),C.blue},
            {"pnl_open",money(l,summary.pnl,true),sign(summary.pnl)},
            {"td_exposure",money(l,summary.exposure)},
        }
    end
    for i,r in rows do
        local y=305+(i-1)*52
        pair(v,y,l:t(r[1]),r[2],r[3])
        v:rect(26,y+39,460,1,C.panel)
    end
    v:center(24,783,464,l:t(if page==1 then "td_return_hint" else "td_lifetime"),2,C.dim)
end

local function holdingDetail(v,app,s,r)
    local l,m=app.locale,app.market
    local a=m.symbols[r.ticker]
    instrument(v,app,a,128)
    local base=r.cost+r.margin
    v:round(18,199,476,99,11,C.panel)
    metric(v,29,215,209,l:t("td_value"),money(l,r.equity),C.white,4)
    metric(v,255,215,226,l:t("pnl_open").."  "..pct(l,if base>0 then 100*r.pnl/base else nil,true),l:money(r.pnl,true),sign(r.pnl),4)
    local rows={
        {"div_shares",if r.units>0 then units(l,r.units) else "--"},
        {"td_avg",if r.units>0 then money(l,r.entry) else "--"},
        {"td_basis",l:money(r.cost)},
        {"margin",l:money(r.margin)},
        {"td_exposure",l:money(r.exposure)},
        {"long",l:money(r.long)},
        {"short",l:money(r.short)},
        {"pnl_real",money(l,r.realized,true),sign(r.realized)},
        {"div_total",l:money(r.earned),C.mint},
        {"div_est",l:money(r.forecast),C.blue},
        {"td_weight",pct(l,r.weight)},
    }
    for i,line in rows do pair(v,318+(i-1)*37,l:t(line[1]),line[2],line[3]) end
    v:round(18,745,476,65,12,C.focus)
    v:center(30,762,452,"←   "..l:t(detailActions[s.portAction]).."   →",4,C.green)
end

local function walletView(v,app,s)
    local m,l=app.market,app.locale
    local r=app.receiptReview
    if r then
        v:round(18,110,476,580,16,C.panel)
        v:center(30,144,452,l:t("bank_pending"),4,C.amber)
        local rows={
            {if l.tag=="zh-CN" then "元交账户" else "BuckMe",l:money(r.total*100)},
            {l:t("div_funds"),l:money(r.stack*100)},
            {l:t("receipt_expected"),l:money(r.expected*100)}
        }
        for i,row in rows do pair(v,180+i*52,row[1],row[2]) end
        v:center(30,417,452,l:t("receipt_check"),2,C.white)
        v:center(30,455,452,l:t("receipt_unlock"),2,C.amber)
        v:center(30,552,452,"F7   "..l:t("confirm"),3,C.green)
        v:center(30,606,452,"Esc   "..l:t("td_cancel"),2,C.dim)
        r.shown=r.shown or app.time
        return
    end
    if s.walletStats then return statsView(v,app,s) end
    local b,list=holdings(m,s)
    v:text(19,76,l:t("td_portfolio"),4,C.white,348)
    right(v,374,83,114,if #list>0 then s.wallet.." / "..#list else "0",2,C.mint)
    if s.detail and list[s.wallet] then return holdingDetail(v,app,s,list[s.wallet]) end
    v:round(18,126,476,155,16,C.panel)
    local locked=(app.account and app.account:locked()) or app.bankFault or app.accountSaveFault
    local buckPending=m.dividends.transfer or m.desk.booking
    local pending=buckPending or app.linkPending or locked
    local ready=buckPending and buckPending.reviewAt and app.time>=buckPending.reviewAt
    local eqLabel=if ready then (if l.tag=="zh-CN" then "F6  元交账户" else "F6  BuckMe") else l:t("td_equity")
    metric(v,32,140,259,eqLabel,if locked then l:t("bank_locked") elseif pending then l:t("bank_pending") else money(l,app.bankBalance and app.bankBalance*100+b.total),
        if pending then C.amber else C.white,if pending then 3 else 4)
    v:text(32,213,l:t("div_funds"),2,C.dim,239)
    v:text(32,238,money(l,not pending and app.spendable and app.spendable*100),3,C.green,232)
    if #b.curve>1 then
        trend(v,b.curve,305,158,164,81,C.mint)
        v:center(302,247,172,l:t("td_committed"),2,C.dim)
    else
        metric(v,300,141,179,l:t("td_committed"),l:money(b.equity),C.mint)
        v:text(300,215,l:t("td_data"),2,C.dim,175,true)
    end
    metric(v,22,298,148,l:t("pnl_open"),money(l,b.pnl,true),sign(b.pnl))
    metric(v,184,298,150,l:t("pnl_real"),money(l,b.realized,true),sign(b.realized))
    metric(v,346,298,145,l:t("dividends"),money(l,b.earned),C.mint)
    metric(v,22,360,148,l:t("margin"),money(l,b.margin))
    metric(v,184,360,150,l:t("td_held"),money(l,b.reserved))
    metric(v,346,360,145,l:t("div_wait"),money(l,b.pending))
    if #list==0 then
        empty(v,l,"td_none",610)
        v:center(18,679,476,"←   "..l:t(sortNames[s.sort]).."   →",2,C.mint)
        return
    end
    local palette={C.mint,C.violet,C.blue,C.rose,C.amber,C.green,C.orange}
    local total=0
    v:round(21,426,470,12,4,C.grid)
    for i,r in list do
        local start=21+math.floor(total*4.7)
        total+=r.weight
        local width=21+math.floor(total*4.7)-start
        if width>2 then v:rect(start,426,width-2,12,palette[wrap(i,7)]) end
    end
    v:text(21,453,l:t("td_weight"),2,C.dim,189)
    right(v,218,453,273,"←   "..l:t(sortNames[s.sort]).."   →",2,C.mint)
    local first,last=window(s.wallet,#list,5)
    for i=first,last do
        local r=list[i]
        local y=484+(i-first)*67
        v:round(18,y,466,61,10,if i==s.wallet then C.focus else C.panel)
        v:rect(18,y+9,4,43,palette[wrap(i,7)])
        if r.sector then
            v:text(32,y+6,l:t(Market.sectors[r.sector]),3,C.white,225)
            v:text(32,y+35,pct(l,r.weight),2,C.mint,163)
        else
            v:badge(m.assets[r.index],29,y+6)
            v:text(88,y+4,r.ticker,3,C.white,89)
            v:text(179,y+8,l:percent(r.weight,1),2,C.mint,89)
            v:text(88,y+34,if r.units>0 then units(l,r.units).." × "..l:money(m.assets[r.index].mark)
                else l:t("margin").."  "..l:money(r.margin),2,C.dim,181)
        end
        right(v,274,y+4,198,l:money(r.equity),3,C.white)
        right(v,274,y+34,198,if r.sector then l:t("market").." →" else money(l,r.pnl,true),2,sign(r.pnl))
    end
    scroll(v,first,#list,5,484,329)
end

local function confirmView(v,app,s)
    local m,l,r=app.market,app.locale,s.review
    local a=m.symbols[r.ticker]
    local t,p=r.ticket,r.preview
    local label=if r.action=="place" then orderName(l,t) elseif r.action=="manage" then l:t(actions[t])
        elseif r.action=="pause" then l:t(if r.paused then "td_resume" else "td_pause")
        elseif r.action=="cancel" then l:t("td_cancel") elseif r.action=="removeAlert" then l:t("cancel_alert") else l:t("arm_alert")
    v:text(20,131,l:t("td_review"),4,C.white,199)
    right(v,224,138,265,label,3,C.mint)
    v:round(18,184,476,530,16,C.panel)
    v:badge(a,32,203)
    v:text(95,199,a.ticker,4,C.white,123)
    v:text(95,234,l:name(a),2,C.dim,369)
    right(v,219,201,257,l:money(r.mark),4,C.white)
    v:rect(31,271,450,1,C.grid)
    local rows={}
    local function row(key,value,color)
        table.insert(rows,{l:t(key),value,color})
    end
    if r.action=="place" then
        row("direction",sideName(l,t.side).."   "..t.leverage.."×",sign(t.side))
        if t.limit then row("td_limit",money(l,t.limit),C.amber) end
        if t.trigger then row("td_trigger",money(l,t.trigger),C.violet) end
        if t.position then
            row("td_linked","#"..t.position)
            row("td_exit",l:t("td_full"))
            row("pnl_real",money(l,p.realized,true),sign(p.realized))
            row("td_value",money(l,p.credit))
        elseif t.kind=="recurring" then
            row("td_every",l:t(if t.period==1440 then "td_daily" else "td_weekly"))
            row("td_count",t.count.."×")
            row("amount",money(l,t.margin))
            row("div_shares",units(l,p.units))
            row("td_held",money(l,t.count*t.margin),C.amber)
        else
            row("td_entry",money(l,p.entry))
            row("margin",money(l,p.margin))
            row("td_exposure",money(l,p.exposure))
            row("div_shares",units(l,p.units))
            if p.stopPrice then row("stop_loss",money(l,p.stopPrice).."  /  "..money(l,p.stopLoss and -p.stopLoss,true),C.red) end
            if p.takePrice then
                row("take_profit",money(l,p.takePrice).."  /  "..money(l,p.gain,true),C.green)
            elseif t.take and t.take>0 then
                row("take_profit",l:percent(t.take),C.green)
            end
            if p.trailPrice then row("td_trail",money(l,p.trailPrice).."  /  "..money(l,p.trailLoss and -p.trailLoss,true),C.rose) end
            if p.liquidation then
                row("liquidation",money(l,p.liquidation).."   "..pct(l,p.distance),C.orange)
            end
            row("td_ratio",if p.reward then l:number(p.reward,2) else "--")
            if app.bankBalance and not m.dividends.transfer and not m.desk.booking and not app.linkPending then
                local wealth=app.bankBalance*100+m:portfolioSummary().total
                if wealth>0 then
                    row("td_equity",pct(l,-100*p.loss/wealth,true).."  /  "..pct(l,p.gain and 100*p.gain/wealth,true))
                end
            end
        end
        if t.kind~="recurring" and t.kind~="market" then row("td_expiry",fieldValue(app,t,"ttl")) end
        row("td_funds",l:money(-p.cost*100,true),C.amber)
    elseif r.action=="manage" then
        row("td_linked","#"..r.id)
        if t=="close" then
            row("close_position",l:percent(r.value))
            row("pnl_real",money(l,p.realized,true),sign(p.realized))
        end
        row("td_entry",money(l,p.entry))
        row("margin",money(l,p.margin))
        if p.margin>0 and p.effective then row("leverage",l:number(p.effective,2).."×") end
        row("div_shares",units(l,p.units))
        row("stop_loss",money(l,p.stopPrice),C.red)
        local oldPos=find(m.positions,r.id)
        local takePct=if t=="take" then r.value elseif p.margin>0 and oldPos then oldPos.take else 0
        row("take_profit",if p.takePrice then money(l,p.takePrice) elseif takePct and takePct>0 then l:percent(takePct) else "--",C.green)
        row("td_trail",money(l,p.trailPrice),C.rose)
        row("liquidation",money(l,p.liquidation),C.orange)
        row("td_funds",money(l,p.credit,true),sign(p.credit))
    elseif r.action=="alert" or r.action=="removeAlert" then
        row("price_alert",money(l,if t then t.trigger else r.target),C.amber)
    else
        row("td_linked","#"..r.id)
        row("td_type",l:t(names[r.kind]))
        row("td_held",money(l,r.reserved))
    end
    local spacing=math.min(39,math.floor(418/#rows))
    for i,line in rows do pair(v,284+(i-1)*spacing,line[1],line[2],line[3]) end
    local stale=(r.action=="manage" or r.action=="place" or r.action=="alert") and r.mark~=a.mark
    local locked=(app.account and app.account:locked()) or app.bankFault or app.accountSaveFault
    local busy=app.linkPending~=nil
    v:text(26,724,l:t(if locked then "bank_locked" elseif busy then "trade_wait" elseif stale then "td_dirty" elseif r.action=="place" and t.kind~="market" then "td_gap" else "td_estimate"),2,if locked or busy or stale then C.amber else C.dim,462,true)
    v:round(18,772,476,43,11,if locked or busy or stale then C.amber else C.green)
    v:center(20,780,472,l:t(if locked then "bank_locked" elseif busy then "trade_wait" elseif stale then "td_review" else "confirm"),3,C.ink)
end

function UI.draw(v,app)
    local s=state(app)
    recover(app,s)
    if app.tab==5 then return walletView(v,app,s) end
    rail(v,app,s)
    if s.review then return confirmView(v,app,s) end
    if s.headline then
        local h=s.headline
        v:text(21,156,app.locale:t("td_news"),4,C.mint,465)
        v:text(22,225,app.locale:category(h),2,C.dim,462)
        v:text(22,266,dateTime(app.locale,h.minute),2,C.dim)
        v:rect(22,310,466,1,C.grid)
        story(v,22,340,466,app.locale:headline(h),3,17)
    elseif s.exit or s.page==1 then ticketView(v,app,s)
    elseif s.manage then management(v,app,s,find(app.market.positions,s.manage))
    elseif s.page==2 then positionView(v,app,s)
    elseif s.page==3 then pendingView(v,app,s)
    elseif s.page==4 then historyView(v,app,s)
    elseif s.breakdown then statsView(v,app,s)
    else profileView(v,app) end
end

function UI.guide(v,app)
    local l,pad,s=app.locale,app.pad,state(app)
    local function hint(x,y,w,key,button,label)
        v:hint(x,y,w,if pad then button else key,l:t(label),pad,app.sony)
    end
    v:round(18,823,476,108,12,C.panel)
    local label="select"
    if s.review then
        label="confirm"
        hint(27,840,220,"Enter","A","confirm")
        hint(265,840,219,"R","B","back")
        hint(27,883,338,"PgUp/Dn","LB/RB","tab")
        return
    end
    if s.headline and app.tab==2 then
        hint(27,840,220,"Enter","A","chart")
        hint(265,840,219,"R","B","back")
        hint(27,883,338,"PgUp/Dn","LB/RB","tab")
        return
    end
    if app.tab==5 then
        hint(27,829,234,"G",if app.sony then "R3" else "RS","td_stats")
        hint(269,829,213,"F","Y","div_record")
        hint(27,862,234,"←→","←→",if s.detail then "select" elseif s.walletStats then "td_next" else "td_sort")
        hint(269,862,209,"↑↓","↑↓","scroll")
        if s.detail then label=detailActions[s.portAction] end
    else
        local ticket=s.page==1 or s.exit
        local editing=ticket or s.manage
        local adjustable=editing and not s.headline
        if adjustable or s.pending then label="td_review"
        elseif s.page==2 then label="td_manage"
        elseif s.page==4 then label=if s.receipt then "chart" else "td_receipt" end
        hint(27,829,234,"Q/E","RS ←→","td_switch")
        hint(269,829,213,"F","Y","div_record")
        if s.page==5 then
            label=if not s.breakdown then "td_stats" elseif s.row==1 then "td_next" else "pr_tab"
        else
        hint(27,862,146,"↑↓","↑↓","scroll")
        hint(175,862,159,"←→","←→",if adjustable then "edit" elseif s.page==3 and s.pending then "select" elseif s.page>=4 then "td_next" else "period")
        end
        if adjustable then
            v:hint(345,862,141,if pad then (if app.sony then "R3" else "RS") else "I",l:t("td_precision").." "..s.step,pad,app.sony)
        end
    end
    hint(27,895,164,"PgUp/Dn","LB/RB","tab")
    hint(193,895,179,"Enter","A",label)
    hint(375,895,113,"R","B","back")
end

return UI
