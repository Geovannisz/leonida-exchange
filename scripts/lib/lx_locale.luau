local Locale = {}
Locale.__index = Locale

-- 1.0.2.1: GET_CURRENT_LANGUAGE returns the game's 32-bit locale key.
-- The engine hashes the lowercase locale tag and can fall back to its base tag.
local variants = {
    en = {"en", "en-us", "en-gb"},
    fr = {"fr", "fr-fr", "fr-ca"},
    de = {"de", "de-de"},
    it = {"it", "it-it"},
    ["es-ES"] = {"es", "es-es"},
    ["es-MX"] = {"es-mx", "es-419", "es-la", "es-us", "es-ar", "es-cl", "es-co"},
    ["pt-BR"] = {"pt", "pt-br"},
    ["pt-PT"] = {"pt-pt"},
    pl = {"pl", "pl-pl"},
    ru = {"ru", "ru-ru"},
    ko = {"ko", "ko-kr"},
    ja = {"ja", "ja-jp"},
    ["zh-CN"] = {"zh", "zh-cn", "zh-sg", "zh-hans"},
    ["zh-TW"] = {"zh-tw", "zh-hk", "zh-mo", "zh-hant"},
}

local function localeHash(tag)
    local hash = 0
    for i = 1, #tag do
        hash = bit32.band(hash + string.byte(tag, i), 0xFFFFFFFF)
        hash = bit32.band(hash + bit32.lshift(hash, 10), 0xFFFFFFFF)
        hash = bit32.bxor(hash, bit32.rshift(hash, 6))
    end
    hash = bit32.band(hash + bit32.lshift(hash, 3), 0xFFFFFFFF)
    hash = bit32.bxor(hash, bit32.rshift(hash, 11))
    return bit32.band(hash + bit32.lshift(hash, 15), 0xFFFFFFFF)
end

local byHash = {}
for tag, aliases in variants do
    for _, alias in aliases do byHash[localeHash(alias)] = tag end
end

local formats = {
    en = {".", ",", false, ""}, ja = {".", ",", false, ""}, ko = {".", ",", false, ""},
    ["zh-CN"] = {".", ",", false, ""}, ["zh-TW"] = {".", ",", false, ""},
    ["es-MX"] = {".", ",", false, ""}, ["pt-BR"] = {",", ".", false, " "},
    fr = {",", " ", true, " "}, pl = {",", " ", true, " "}, ru = {",", " ", true, " "},
    ["pt-PT"] = {",", " ", true, " "},
    de = {",", ".", true, " "}, it = {",", ".", true, " "}, ["es-ES"] = {",", ".", true, " "},
}

function Locale.resolve(id)
    if type(id) ~= "number" or id % 1 ~= 0 then return nil end
    return byHash[bit32.band(id, 0xFFFFFFFF)]
end

function Locale.new(tag)
    local suffix = string.gsub(tag, "-", "_")
    local messages = require("lx_messages_" .. suffix)
    local ok, names = pcall(require, "lx_names_" .. suffix)
    if not ok or type(names) ~= "table" then names = nil end
    return setmetatable({tag = tag, messages = messages, names = names, format = formats[tag]}, Locale)
end

function Locale:brand()
    return if self.tag == "zh-CN" then "雷奥尼达交易所" else "Leonida Exchange"
end

function Locale:name(asset)
    if not asset then return "" end
    local assets = self.names and self.names.assets
    if type(asset) == "string" then
        if assets and assets[asset] then return assets[asset] end
        return asset
    end
    if assets and assets[asset.ticker] then return assets[asset.ticker] end
    if asset.ticker == "CVX" then return self:t("index_convenience") end
    if asset.ticker == "JWX" then return self:t("index_jewelry") end
    return asset.name or asset.ticker or ""
end

Locale.assetName = Locale.name

function Locale:region(area)
    if not area or area == "" then return area or "" end
    local regions = self.names and self.names.regions
    if regions and regions[area] then return regions[area] end
    return area
end

local function assetByEnglishName(self)
    if self._assetByName ~= nil then return self._assetByName end
    local map = {}
    local assets = self.names and self.names.assets
    if assets then
        local ok, catalog = pcall(require, "lx_catalog")
        if ok and type(catalog) == "table" then
            for _, record in catalog do
                local ticker, enName = record[1], record[2]
                if enName and assets[ticker] then map[enName] = assets[ticker] end
            end
        end
    end
    self._assetByName = map
    return map
end

function Locale:outlet(outlet)
    if not outlet or outlet == "" then return outlet or "" end
    local names = self.names
    if names and names.outlets and names.outlets[outlet] then return names.outlets[outlet] end
    if self.tag == "zh-CN" and outlet == "Leonida News" then return "雷奥尼达新闻" end
    if names and names.regions and names.regions[outlet] then return names.regions[outlet] end
    local left, right = string.match(outlet, "^(.-) / (.+)$")
    if left and right then
        local leftLabel = (names and names.outlets and names.outlets[left])
            or (if self.tag == "zh-CN" and left == "Leonida News" then "雷奥尼达新闻" else nil)
            or assetByEnglishName(self)[left]
            or (names and names.assets and names.assets[left])
            or (names and names.regions and names.regions[left])
            or left
        return leftLabel .. " / " .. self:region(right)
    end
    return outlet
end

function Locale:t(key, ...)
    local value = assert(self.messages[key], key)
    if select("#", ...) == 0 then return value end
    local args = {...}
    return (string.gsub(value, "{([1-9])}", function(index)
        return tostring(assert(args[tonumber(index)], key))
    end))
end

function Locale:number(value, decimals, style, signed)
    local decimal, group, suffix, space = table.unpack(self.format)
    local n = math.abs(value)
    local whole, fraction = string.match(string.format("%." .. decimals .. "f", n), "^(%d+)%.?(%d*)$")
    local chunks = {}
    for i = #whole, 1, -3 do
        chunks[#chunks + 1] = string.sub(whole, math.max(1, i - 2), i)
    end
    local parts = {}
    for i = #chunks, 1, -1 do parts[#parts + 1] = chunks[i] end
    local result = table.concat(parts, group)
    -- Trim only after display rounding. Never change the held quantity.
    if style=="shares" then fraction=string.gsub(fraction,"0+$","") end
    if fraction~="" then result ..= decimal .. fraction end
    if style == "money" then
        result = if suffix then result .. space .. "$" else "$" .. space .. result
    elseif style == "percent" then
        result ..= (if self.tag == "fr" or self.tag == "de" or self.tag == "es-ES" then " " else "") .. "%"
    end
    if value < 0 then return "-" .. result end
    return if signed then "+" .. result else result
end

function Locale:money(cents, signed)
    return self:number(cents / 100, 2, "money", signed)
end

function Locale:percent(value, decimals, signed)
    return self:number(value, decimals or 0, "percent", signed)
end

-- The price ladder has 79 logical pixels for each level name.
local chartLabels = {
    take_profit = "td_mini_profit", stop_loss = "td_mini_stop", td_trail = "td_mini_trail",
    liquidation = "td_mini_liq", price_alert = "td_mini_alert", td_trigger = "td_mini_trigger",
}

function Locale:level(key)
    return self:t(chartLabels[key] or key)
end

local compactTabs = {td_pending = "td_nav_pending", td_stats = "td_nav_stats"}

function Locale:section(key, active)
    return self:t(if active then key else compactTabs[key] or key)
end

function Locale:category(item)
    if item.key:sub(1,5)=="live_" then
        local label=self:t(item.category)
        if item.key~="live_hub" and item.key~="live_wind" and item.key~="live_storm" and item.key~="live_chase" and item.key~="live_vehicle"
            and item.key~="live_jacking" and item.key~="live_car" and item.key~="live_cargo" and item.key~="live_fire" and item.key~="live_fuel" then
            label=self:t("simulated") .. " · " .. label
        end
        return if item.outlet then label .. " / " .. self:outlet(item.outlet) else label
    end
    if item.outlet then
        local source = self:outlet(item.outlet)
        return if item.archived then self:t("archive", source) else source
    end
    return self:t(item.category)
end

function Locale:headline(item)
    local key, a = item.key, item.args
    if key == "desk_sleep" then return self:t(key, item.count) end
    if item.desk then
        local reason = self:t(key)
        if key == "desk_liquidation" then
            if item.category == "death_liquidation" or item.category == "arrest_liquidation" then
                reason = self:t(item.category)
            elseif item.category == "liquidation" then
                reason ..= " · " .. self:t("margin")
            end
        end
        return reason .. " · " .. self:money(item.mark) .. " · " .. self:money(item.amount, true)
    end
    if item.category=="dividends" then
        if key=="div_split" or key=="div_buyback" then return item.ticker.." · "..self:t(key) end
        return (if item.ticker then item.ticker.." · " else "")..self:t(key).."  "..self:money(a[1])
    end
    if item.move then
        local symbol = if item.ticker then item.ticker .. " " else ""
        return symbol .. self:percent(item.move,2,true) .. " · " .. self:t(key)
    end
    local template = if item.variant == 2 and self.messages[key .. "_alt"] then key .. "_alt" else key
    if key:sub(1,5)=="live_" then
        local source = item.origin or item.ticker
        if item.origin and item.ticker and item.origin~=item.ticker then source=item.origin .. " → " .. item.ticker end
        return (if source then source .. " · " else "") .. self:t(template)
    end
    if key == "external" then return a[1][self.tag] or a[1].en end
    if key == "alert_hit" then return self:t(template, a[1], self:money(a[2])) end
    if key == "position_result" then return self:t(template, a[1], self:t(a[2]), self:money(a[3], true)) end
    if key == "impact_drop" then
        local amount = if a[2] < 0.01 then "<" .. self:percent(0.01, 2) else self:percent(a[2], 2)
        return self:t(template, a[1], amount)
    end
    if key == "rival_move" then return self:t(template, a[1], self:percent(a[2], 1), a[3]) end
    return self:t(template)
end

-- Some HUD layouts expose only the body. Identify the affected party there.
function Locale:notice(item,symbols)
    local asset=symbols[item.ticker or (item.key=="alert_hit" and item.args[1])]
    local source=symbols[item.origin]
    local category=item.category or "market"
    local scope=if self.messages[category] then self:t(category) else self:t("market")
    local subject=if asset then self:name(asset) else scope
    local title=if asset then asset.ticker.." · "..scope else scope
    local line=self:headline(item)
    if item.desk and asset then
        line = asset.ticker .. " · " .. line
    elseif item.move then
        local change=self:percent(item.move,2,true)
        line=subject.." "..change.." · "..self:t(item.key)
        title=if asset then asset.ticker.." · "..scope else self:brand()
    elseif item.key:sub(1,5)=="live_" then
        local alt=item.key.."_alt"
        local key=if item.variant==2 and self.messages[alt] then alt else item.key
        if source and source~=asset then subject=self:name(source).." → "..subject end
        line=subject.." · "..self:t(key)
        title=self:category(item)
    else
        if item.key=="impact_drop" or item.key=="position_result" then
            title=self:category(item)
        end
        if not string.find(line,subject,1,true) then line=subject.." · "..line end
    end
    if item.grouped then line ..= " ×"..item.grouped end
    return title,line,asset or source
end

return Locale
