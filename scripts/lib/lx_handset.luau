-- The render-target swap follows the 1.0.2.1 method documented by
-- Palmshift and Phone Kit. The pixels come directly from lx_view.
local Handset = {}
Handset.__index = Handset

local N = vise.native
-- VISE 0.6.0 ui_kit_draw, Scarlett 1.0.2.1. Draw one full-target sprite
-- without requiring the optional UI kit, font or atlas in the runner.
local SPRITE = "0x9F47B86CD5A28148"
local SPRITE_SIG = "u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->"
-- ETPF keys verified visually in Scarlett 1.0.2.1 ttdb_ui.ttpf.
-- Standalone 128x128 pictures use their own key as group (VISE #318).
local logos={
    FLC="0x7FFED07D662FFF76", SCO="0xB4D73C63634DC0F8", SPK="0xB50C50B42E291C8A", -- vise-validate: model-hash
    PAT="0xC9E309F58A11C506", TFS="0xAD96D22F42583DCC", PIN="0x50D32805B2B9EF06", -- vise-validate: model-hash
}
local PICTURE_SIG="u64,u64,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->"
local FRAME_COUNT = "0x030EFF3E882056A7" -- MISC::GET_FRAME_COUNT: stands still while paused
local MAX_FRAMES = 2
local WARM_DRAWS = 3 -- draws into a freshly allocated render target before first bind
local SETTLE = 0.5 -- keep deallocation delayed while the GPU finishes queued handset draws
local SETTLE_FRAMES = 4
local RESTORE_TIMEOUT = 2.0 -- max seconds to retry restoring stock screen on vehicle hand blips
local STOCK_WAIT = 0.6 -- max seconds to wait for stock RT ID when another mod is settling 32767
local SCRIPT_RT_ID = 32767 -- shared 1.0.2.1 script render-target ID; never save as original
local FORMAT_RGBA8 = 28 -- DXGI_FORMAT_R8G8B8A8_UNORM
local HANDS = {
    "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND",
    "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND",
}

local function validEntity(entity)
    return entity ~= nil and N.handle_valid(entity)
end

local function isStockTarget(id)
    return type(id) == "number" and id > 0 and id ~= SCRIPT_RT_ID
end

local function gameFrame()
    local ok, n = pcall(N.call, FRAME_COUNT, "->i32")
    return if ok and type(n) == "number" then n else nil
end

local function attachedPhone()
    local ped = N.call("PLAYER::PLAYER_PED_ID", "->h")
    if not N.handle_valid(ped) then return nil end
    local model = N.call("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u32", ped)
    if type(model) ~= "number" or model == 0 then return nil end
    for _, name in HANDS do
        local object = N.call(name, "h->h", ped)
        if N.handle_valid(object) and N.call("ENTITY::GET_ENTITY_MODEL", "h->u32", object) == model then
            return object
        end
    end
    return nil
end

local function target(entity)
    return N.call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", entity, 0)
end

local function replace(entity, id)
    return N.call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", entity, 0, id)
end

local function deallocate(id)
    if type(id) == "number" and id > 0 then
        pcall(N.call, "GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", id)
    end
end

local function otherOverlayBusy()
    local phone = vise.gameui and vise.gameui.phone
    if not phone or type(phone.screen_state) ~= "function" then return false end
    local ok, state = pcall(phone.screen_state)
    return ok and type(state) == "table" and state.native_overlay_busy == true
end

function Handset:isHeld(now)
    self.checkedAt,self.checkedEntity=nil,nil
    local ok, entity = pcall(attachedPhone)
    if not ok then return nil end
    self.checkedAt,self.checkedEntity=now,entity
    return entity ~= nil
end

function Handset.new()
    return setmetatable({
        heldLogos={}, requested={}, loaded={}, failed={}, nextLogo=0, frames = {}, lastStage = -1, visible = false,
        supported = type(vise.gameui.picture_rgba) == "function",
        namespace = string.format("lx_%x", math.random(1, 2147483647)),
        seq = 0, session = 0,
        draws = 0, attached = false, closing = nil,
        lastStockTarget = nil, lastStockEntity = nil, stockWaitAt = nil,
    }, Handset)
end

function Handset:badgeKey(ticker)
    local key=logos[ticker]
    if not key or self.failed[key] or not vise.gameui.texture_set or not vise.gameui.texture_set_release then return nil end
    if self.loaded[key] then return key end
    self.requested[key]=self.requested[key] or 0
    return nil
end

-- Limit requests to one per interval. Keep the fallback in the RGBA frame
-- until the loader has confirmed residency, including after a failed request.
function Handset:pollLogo(now)
    if now<self.nextLogo then return false end
    local key,tries=next(self.requested)
    if not key then return false end
    self.nextLogo=now+0.1
    local ok,ready=pcall(vise.gameui.texture_set,key)
    if ok and type(ready)=="boolean" then self.heldLogos[key]=true end
    if ok and ready==false and tries<19 then
        self.requested[key]=tries+1
        return false
    end
    self.requested[key]=nil
    if ok and ready==true then self.loaded[key]=true return true end
    self.failed[key]=true
    return false
end

function Handset:releaseLogos()
    for key in self.heldLogos do pcall(vise.gameui.texture_set_release,key) end
    table.clear(self.heldLogos)
    table.clear(self.requested)
    table.clear(self.failed)
    table.clear(self.loaded)
end

function Handset:endSession()
    self.visible = false
    self.session += 1
    self.lastStage = -1
end

function Handset:stage(now, pixels, badges, headlines)
    if not self.supported or now - self.lastStage < (if self.scrolling then 0.045 else 0.12) then return false end
    self:releaseFrames(now, false)
    if #self.frames >= MAX_FRAMES then return false end
    self.lastStage = now
    self.seq += 1
    local width = if buffer.len(pixels)==8388608 then 1024 else 512
    -- Darner can display earlier uploads when an allocation is recycled.
    -- Rotate texture dimensions and crop the padding in UV space. On VODKA
    -- (stripUploads == false), alternate two fixed slot names so LX holds
    -- at most two picture slots while open and zero after settle.
    local count=if self.stripUploads then 8 else 1
    local slot=nil
    local name
    if count==1 then
        local activeSlot=self.frames[#self.frames] and self.frames[#self.frames].slot
        slot=if activeSlot==1 then 2 else 1
        name=self.namespace.."_s"..slot
    else
        name=self.namespace.."_"..self.seq
    end
    local rows=width*2/count
    local w,h=width,rows
    local upload=pixels
    if count>1 then
        self.seed=self.seed or math.random(0,8191)
        local padSlot=(self.seed+self.seq*137)%8192
        w+=1+padSlot%128
        h+=math.floor(padSlot/128)
        upload=buffer.create(w*h*4)
    end
    local parts={}
    for i=1,count do
        if count>1 then
            for y=0,rows-1 do
                buffer.copy(upload,y*w*4,pixels,((i-1)*rows+y)*width*4,width*4)
            end
        end
        local tag=if count==1 then name else name.."_"..i
        local key,reason=vise.gameui.picture_rgba(tag,w,h,upload)
        if type(key)~="string" then
            for _,part in parts do pcall(vise.gameui.picture_release,part.key) end
            if reason=="not_supported" then self.supported=false end
            return false
        end
        parts[i]={key=key,sprite=vise.joaat(tag)}
    end
    self.width = width
    local old = self.frames[#self.frames]
    if old then old.expire = now + (if self.scrolling then 0.04 else 0.10) end
    self.frames[#self.frames + 1] = {key=parts[1].key, parts=parts, slot=slot, u=width/w, v=rows/h, session = self.session, badges=badges, headlines=headlines}
    return true
end

function Handset:releaseFrames(now, all, keepSession)
    for i = #self.frames, 1, -1 do
        if not all and self.closing and i == #self.frames then continue end
        local frame = self.frames[i]
        if (all and (not keepSession or frame.session ~= self.session)) or (frame.expire and now >= frame.expire) then
            for j=#frame.parts,1,-1 do
                local ok,done=pcall(vise.gameui.picture_release,frame.parts[j].key)
                if ok and done==true then table.remove(frame.parts,j) end
            end
            if #frame.parts==0 then
                table.remove(self.frames, i)
            end
        end
    end
end

function Handset:_tryRestoreClosing(now)
    local c = self.closing
    if not c or c.restored then return "stock restored" end
    if not isStockTarget(c.original) then
        c.restored = true
        c.restoredAt = now
        c.restoredFrame = gameFrame()
        return "no binding"
    end
    local targetEntity = nil
    if validEntity(c.entity) then
        targetEntity = c.entity
    else
        local okPhone, held = pcall(attachedPhone)
        if okPhone and validEntity(held) and (c.entity == nil or held == c.entity) then
            targetEntity = held
        end
    end
    if targetEntity then
        -- Always restore original when entity is valid; never bail out on transient target(entity).
        local okRep, res = pcall(replace, targetEntity, c.original)
        if okRep and res ~= 0 then
            c.entity = targetEntity
            c.restored = true
            c.restoredAt = now
            c.restoredFrame = gameFrame()
            return "stock restored"
        end
    end
    return "restore deferred"
end

function Handset:restore(now, keepSession)
    now = now or 0
    self.visible = false
    local oldId, oldWidth = self.id, self.rtWidth
    local entity, original = self.entity, self.original
    local wasAttached = self.attached == true
    self.id, self.rtWidth = nil, nil
    self.entity, self.original = nil, nil
    self.attached, self.draws, self.stockWaitAt = false, 0, nil
    self.checkedAt, self.checkedEntity = nil, nil
    if not keepSession then
        for _, frame in self.frames do
            frame.expire = math.max(frame.expire or 0, now + SETTLE + 0.1)
        end
    end
    if not oldId then
        if self.closing then
            self:service(now)
            return if self.closing and self.closing.restored then "stock restored" else "settling"
        end
        return "no binding"
    end
    if self.closing and self.closing.id and self.closing.id ~= oldId then
        deallocate(self.closing.id)
        self.closing = nil
    end
    local closing = {
        id = oldId,
        width = oldWidth,
        entity = entity,
        original = if isStockTarget(original) then original else nil,
        attached = wasAttached,
        restored = false,
        startedAt = now,
        restoredAt = nil,
        restoredFrame = nil,
    }
    self.closing = closing
    if not closing.attached or not closing.original then
        closing.restored = true
        closing.restoredAt = now
        closing.restoredFrame = gameFrame()
        return "no binding"
    end
    return self:_tryRestoreClosing(now)
end

-- Called every tick (including while closed) to finish deferred stock-screen
-- restores and delayed _DEALLOCATE_RENDER_TARGET after SETTLE.
function Handset:service(now)
    now = now or 0
    local c = self.closing
    if c then
        if not c.restored then
            self:_tryRestoreClosing(now)
            if not c.restored then
                local openOk, phoneOpen = pcall(vise.gameui.phone.is_open)
                local isOpen = openOk and phoneOpen == true
                local timedOut = (now - c.startedAt) >= RESTORE_TIMEOUT
                local entityGone = not validEntity(c.entity)
                if timedOut or (entityGone and not isOpen) then
                    c.restored = true
                    c.restoredAt = now
                    c.restoredFrame = gameFrame()
                elseif entityGone and isOpen then
                    local okP, held = pcall(attachedPhone)
                    if okP and validEntity(held) and held ~= c.entity then
                        -- Old handset was replaced by a new one; let ours settle without touching it.
                        c.restored = true
                        c.restoredAt = now
                        c.restoredFrame = gameFrame()
                    end
                end
            end
        end
        if c.restored and c.restoredAt then
            local settledTime = (now - c.restoredAt) >= SETTLE
            local f = gameFrame()
            local settledFrames = (f == nil or c.restoredFrame == nil or math.abs(f - c.restoredFrame) >= SETTLE_FRAMES)
            if settledTime and settledFrames then
                -- Never deallocate shared RT 32767 if another phone app has already taken it over.
                if not (c.id == SCRIPT_RT_ID and otherOverlayBusy()) then
                    deallocate(c.id)
                end
                self.closing = nil
                if not self.id then
                    self:releaseFrames(now, true, true)
                end
            end
        end
    elseif not self.id and #self.frames > 0 then
        self:releaseFrames(now, false)
    end
end

function Handset:tick(now, dt, opened, prime)
    if not self.id and not self.closing and #self.frames == 0 then return end
    if not opened or not self.supported then
        if self.id or self.entity then self:restore(now) end
        self:service(now)
        return
    end
    self:releaseFrames(now, false)
    local image = self.frames[#self.frames]
    if not image or image.session ~= self.session then return end
    local entity = if self.checkedAt==now then self.checkedEntity else attachedPhone()
    self.checkedAt,self.checkedEntity=nil,nil
    if not entity then
        -- Wait out transient vehicle/hand blips without tearing down the active RT.
        return
    end
    if self.entity and self.entity ~= entity then
        if self.attached and validEntity(self.entity) and isStockTarget(self.original) then
            pcall(replace, self.entity, self.original)
        end
        self.entity, self.original = entity, nil
        self.attached, self.visible, self.stockWaitAt = false, false, nil
    end
    if not self.id then
        -- Re-opening while our previous close is still settling: cancel pending
        -- deallocation and reuse the live RT cleanly, never capturing 32767 as original.
        if self.closing then
            local c = self.closing
            self.closing = nil
            if c.entity ~= entity and c.attached and not c.restored and validEntity(c.entity) and isStockTarget(c.original) then
                pcall(replace, c.entity, c.original)
            end
            if c.width == self.width and type(c.id) == "number" and c.id > 0 then
                self.id = c.id
                self.rtWidth = c.width
                self.entity = entity
                self.original = if c.entity == entity and isStockTarget(c.original) then c.original else nil
                self.attached = false
                self.visible = false
                self.draws = 0
                self.stockWaitAt = nil
            else
                deallocate(c.id)
            end
        end
        if not self.id then
            local id = N.call("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", self.width, self.width*2, FORMAT_RGBA8, false)
            if type(id) ~= "number" or id <= 0 then return end
            self.id = id
            self.rtWidth = self.width
            self.entity = entity
            self.original = nil
            self.attached = false
            self.visible = false
            self.draws = 0
            self.stockWaitAt = nil
        end
    end
    self.entity = entity
    -- Capture the genuine stock render target before binding. Reject shared RT 32767
    -- so another mod's unsettled close can never poison self.original.
    if not self.original then
        local okTarget, current = pcall(target, entity)
        if okTarget and isStockTarget(current) then
            self.original = current
            self.lastStockTarget = current
            self.lastStockEntity = entity
            self.stockWaitAt = nil
        end
    end
    -- Draw into our allocated render target every tick (warming WARM_DRAWS frames before bind).
    local output = self.id
    local default = N.call("HUD::GET_DEFAULT_SCRIPT_RENDERTARGET_RENDER_ID", "->i32")
    if type(default) ~= "number" then error("missing default render target") end
    local ok, err = pcall(function()
        N.call("HUD::SET_TEXT_RENDER_ID", "i32->", output)
        local count=#image.parts
        for i,part in image.parts do
            N.call(SPRITE, SPRITE_SIG, part.key, part.sprite,
                0.5, (i-0.5)/count, 1, 1/count, 0, 255, 255, 255, 255, 0, 0, image.u, image.v)
        end
        if image.badges then
            for _,badge in image.badges do
                local key=badge[1]
                if not self.failed[key] then
                    local drawn=pcall(N.call,"GRAPHICS::_DRAW_SPRITE_WITH_UV",PICTURE_SIG,key,key,
                        (badge[2]+24)/512,(badge[3]+24)/1024,48/512,48/1024,0,255,255,255,255,0,0,1,1)
                    if not drawn then self.failed[key]=true self.repaint=true end
                end
            end
        end
    end)
    N.call("HUD::SET_TEXT_RENDER_ID", "i32->", default)
    if not ok then error(err) end
    self.draws += 1
    if prime then return end
    if self.draws < WARM_DRAWS then
        self.visible = false
        return
    end
    if not self.original then
        self.stockWaitAt = self.stockWaitAt or now
        if now - self.stockWaitAt >= STOCK_WAIT and isStockTarget(self.lastStockTarget) then
            self.original = self.lastStockTarget
            self.stockWaitAt = nil
        else
            self.visible = false
            return
        end
    end
    -- Once warmed and stock target is captured, assert the RT bind unconditionally every tick.
    local okBind, bound = pcall(replace, entity, self.id)
    if okBind and bound ~= 0 then
        self.attached = true
        self.visible = true
    else
        self.visible = false
    end
    -- A staged frame can be superseded or fail before the phone displays it.
    if self.visible and image.headlines then
        local shown=image.headlines
        image.headlines=nil
        return shown
    end
end

function Handset:shutdown(now)
    now = now or 0
    if self.id or self.entity then
        pcall(self.restore, self, now)
    end
    if self.closing then
        local c = self.closing
        if not c.restored then
            pcall(self._tryRestoreClosing, self, now)
        end
        if not (c.id == SCRIPT_RT_ID and otherOverlayBusy()) then
            deallocate(c.id)
        end
        self.closing = nil
    end
    self:releaseLogos()
    self:releaseFrames(now, true)
end

function Handset:unload(now)
    self:shutdown(now)
end

return Handset
