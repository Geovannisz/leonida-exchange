local PhoneHud = {}
PhoneHud.__index = PhoneHud

local phone = vise.gameui.phone

function PhoneHud.new()
    return setmetatable({retryAt = 0, supported = type(phone.app_hud) == "function"}, PhoneHud)
end

function PhoneHud:update(tile, locale, now, nested)
    if not self.supported or not tile then return end
    if now < self.retryAt and self.locale == locale and self.nested == nested then return end
    self.nested = nested
    self.retryAt, self.locale = now + (if self.tile then 0.15 else 0.03), locale
    local exit = locale:t("back")
    local ok, result, reason = pcall(phone.app_hud, tile, nil, locale:t("select"), exit)
    if ok and result == true then
        self.tile = tile
    elseif reason == "not_supported" then
        self.supported = false
        vise.log("[LX] using stock phone prompts on this runtime")
    end
end

function PhoneHud:close()
    if not self.tile then return end
    local ok, cleared, reason = pcall(phone.app_hud, self.tile)
    if ok and (cleared == true or reason == "not_found") then
        self.tile, self.locale = nil, nil
        self.retryAt = 0
    end
end

return PhoneHud
