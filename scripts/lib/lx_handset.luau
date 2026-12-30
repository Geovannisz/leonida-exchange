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
local MAX_FRAMES = 4
local FORMAT_RGBA8 = 28 -- DXGI_FORMAT_R8G8B8A8_UNORM
local HANDS = {
    "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND",
    "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND",
}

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

function Handset:isHeld(now)
    self.checkedAt,self.checkedEntity=nil,nil
    local ok, entity = pcall(attachedPhone)
    if not ok then return nil end
    self.checkedAt,self.checkedEntity=now,entity
    return entity ~= nil
end

local function replace(entity, id)
    return N.call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", entity, 0, id)
end

function Handset.new()
    return setmetatable({
        heldLogos={}, requested={}, loaded={}, failed={}, nextLogo=0, frames = {}, lastStage = -1, visible = false,
        supported = type(vise.gameui.picture_rgba) == "function",
        namespace = string.format("lx_%x", math.random(1, 2147483647)),
        seq = 0, session = 0,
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
    self.lastStage = now
    self:releaseFrames(now, false)
    if #self.frames >= MAX_FRAMES then return false end
    self.seq += 1
    local name = self.namespace .. "_" .. self.seq
    local width = if buffer.len(pixels)==8388608 then 1024 else 512
    -- Darner can display earlier uploads when an allocation is recycled.
    -- Rotate texture dimensions and crop the padding in UV space. Reuse
    -- one strip buffer to keep peak memory below a second HD framebuffer.
    local count=if self.stripUploads then 8 else 1
    local rows=width*2/count
    local w,h=width,rows
    local upload=pixels
    if count>1 then
        self.seed=self.seed or math.random(0,8191)
        local slot=(self.seed+self.seq*137)%8192
        w+=1+slot%128
        h+=math.floor(slot/128)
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
    if old then old.expire = now + (if self.scrolling then 0.135 else 0.5) end
    self.frames[#self.frames + 1] = {key=parts[1].key, parts=parts, u=width/w, v=rows/h, session = self.session, badges=badges, headlines=headlines}
    return true
end

function Handset:releaseFrames(now, all, keepSession)
    for i = #self.frames, 1, -1 do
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

-- Reported transient phone surface on Scarlett 1.0.2.1. Never cache it as stock.
local TRANSITION = 0x7fff
local function stable(id)
    return type(id)=="number" and id>0 and id~=TRANSITION
end

function Handset:restore(now, keepSession, owner)
    self.visible=false
    local entity,original=self.entity,self.original
    self.entity,self.original,self.confirmed=nil,nil,false
    self.checkedAt,self.checkedEntity=nil,nil
    if not keepSession then
        for _,frame in self.frames do
            frame.expire=math.max(frame.expire or 0,now+1)
        end
    end
    -- Keep one target for the session. Never inspect a cached entity on later ticks.
    if not self.id or not entity or not original then return "no binding" end
    if not stable(original) then return "no stock screen" end
    self.previousEntity,self.previousTarget=entity,original
    if not vise.gameui.phone.is_open() or attachedPhone()~=entity then return "detached" end
    local current=target(entity)
    local state=vise.gameui.phone.screen_state and vise.gameui.phone.screen_state()
    local token=state and state.overlay_token
    if token and token~=0 and token~=owner then return "foreign overlay" end
    if current~=self.id and current~=original then
        -- A zero read during close is inconclusive. Require both ownership and a successful bind.
        if current~=0 or not owner or owner~=token or not self.bound then return "foreign target" end
    end
    self.bound=false
    return if replace(entity,original)==1 then "stock restored" else "restore rejected"
end

function Handset:tick(now, dt, opened, prime)
    if not self.id and #self.frames == 0 then return end
    if not opened or not self.supported then
        self:restore(now)
        return
    end
    self:releaseFrames(now, false)
    local image = self.frames[#self.frames]
    if not image or image.session ~= self.session then return end
    local entity = if self.checkedAt==now then self.checkedEntity else attachedPhone()
    self.checkedAt,self.checkedEntity=nil,nil
    if not entity or (self.entity and self.entity ~= entity) then
        if self.id then self:restore(now, true) end
        return
    end
    if not self.entity then
        local surface=target(entity)
        if not stable(surface) then return end
        local reuse=self.previousEntity==entity and stable(self.previousTarget) and stable(self.id)
        if surface==self.id then
            if not reuse then return end
            surface=self.previousTarget
        end
        -- The ATM can invalidate a previously cached output between sessions.
        if not reuse or surface~=self.previousTarget then self.id=nil end
        self.original=surface
        self.bound=false
    end
    if not self.id then
        local id = N.call("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", self.width, self.width*2, FORMAT_RGBA8, false)
        if type(id) ~= "number" or id <= 0 or id==self.original then return end
        self.id=id
    end
    self.entity=entity
    -- Draw the first frame before binding, in the same tick. Keep that target
    -- attached through the splash and all subsequent texture updates.
    local output=self.id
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
    if prime then return end
    do
        local current = target(entity)
        -- VODKA 1.0.2.1 can report the original target even immediately
        -- after a successful per-frame override. Check the setter result.
        if current == self.id then
            if not self.original and self.previousEntity==entity then self.original=self.previousTarget end
            self.visible = self.original~=nil
        elseif type(current) == "number" and current > 0
            and (not self.original or current == self.original) then
            self.original = current
            self.visible = replace(entity, self.id) == 1
        else
            self.visible = false
            if self.confirmed then
                self:restore(now, true)
                return
            end
        end
        self.confirmed = self.confirmed or self.visible
        self.bound=self.confirmed
    end
    -- A staged frame can be superseded or fail before the phone displays it.
    if self.visible and image.headlines then
        local shown=image.headlines
        image.headlines=nil
        return shown
    end
end

function Handset:unload()
    if self.entity then pcall(self.restore,self,0) end
    self:releaseLogos()
    -- When unloaded mid-swap, the engine still has queued draws for this
    -- target. Retain their backing resources until process teardown.
    if not self.id then self:releaseFrames(0, true) end
end

return Handset
