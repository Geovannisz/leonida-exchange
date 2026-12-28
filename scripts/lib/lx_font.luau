local Font = {}
Font.__index = Font

local common = require("lx_glyphs_common")
local fonts = {
    ja = "lx_glyphs_ja", ko = "lx_glyphs_ko",
    ["zh-CN"] = "lx_glyphs_zh_CN", ["zh-TW"] = "lx_glyphs_zh_TW",
}
local hd = vise.input and vise.input.lx_draw
local regions = {ja=1,ko=2,["zh-CN"]=3,["zh-TW"]=4}
local units = {14, 18, 23, 31, 42}

function Font.new()
    return setmetatable({cache = {}, cachedCount = 0}, Font)
end

function Font:select(tag)
    self.region = regions[tag] or 0
    local module = fonts[tag]
    self.regional = if module then require(module) else nil
    self.cache = {}
    self.cachedCount = 0
end

-- VISE's Luau sandbox does not expose the utf8 library. Invalid byte sequences
-- become the same replacement glyph used for unsupported provider characters.
local function nextCharacter(value, at)
    local byte = string.byte(value, at)
    local space = byte == 32
    if byte < 128 then return string.sub(value, at, at), at + 1, space end
    local count = if byte >= 0xC2 and byte <= 0xDF then 2
        elseif byte >= 0xE0 and byte <= 0xEF then 3
        elseif byte >= 0xF0 and byte <= 0xF4 then 4 else 1
    local last = at + count - 1
    for i = at + 1, last do
        local continuation = string.byte(value, i)
        if not continuation or continuation < 128 or continuation > 191 then return "?", at + 1, false end
    end
    return string.sub(value, at, last), last + 1, false
end

local function advance(glyph, ratio)
    return math.max(1, math.round((string.byte(glyph) - 33) * ratio))
end

function Font:layout(value, scale, maxWidth, twoLines)
    local cacheKey = scale .. ":" .. maxWidth .. ":" .. (if twoLines then "2:" else "1:") .. value
    local cached = self.cache[cacheKey]
    if cached then return cached end
    local size = units[scale]
    local base = if scale == 1 then 14 else 18
    local regional = if self.regional then self.regional[base] else common[base]
    local latin = common[base]
    local ratio = size / base
    local at, width, lastSpace, split = 1, 0, 0, nil
    local entries = {}
    while at <= #value do
        local char, nextAt, space = nextCharacter(value, at)
        local glyph = regional[char] or latin[char] or latin["?"]
        local step = advance(glyph, ratio)
        if twoLines and not split and width + step > maxWidth and #entries > 0 then
            split = if lastSpace > 0 and #entries - lastSpace < 12 then lastSpace else #entries
        end
        width += step
        entries[#entries + 1] = {glyph, step, space, if regional[char] or latin[char] then char else "?",
            if self.regional and regional[char] then self.region else 0}
        if space then lastSpace = #entries end
        at = nextAt
    end
    local lines = {}
    local function line(first, last)
        while first <= last and entries[first][3] do first += 1 end
        while first <= last and entries[last][3] do last -= 1 end
        local lineWidth = 0
        for i = first, last do lineWidth += entries[i][2] end
        lines[#lines + 1] = {first, last, math.min(1, maxWidth / math.max(1, lineWidth))}
    end
    if split then line(1, split) line(split + 1, #entries) else line(1, #entries) end
    local run = {entries = entries, lines = lines, ratio = ratio, size = size}
    if #entries>52 then return run end
    if self.cachedCount >= 360 then
        self.cache = {}
        self.cachedCount = 0
    end
    self.cache[cacheKey] = run
    self.cachedCount += 1
    return run
end

function Font:draw(pixels, brush, x, y, value, scale, maxWidth, twoLines)
    local run = self:layout(value, scale, maxWidth, twoLines)
    for row, line in run.lines do
        local first, last, fit = table.unpack(line)
        local origin = (y + (row - 1) * (run.size + 2)) * 512
        local left, widthRatio = 0, run.ratio * fit
        for i = first, last do
            local glyph, step = run.entries[i][1], run.entries[i][2]
            if hd then
                local entry = run.entries[i]
                if not entry[3] then
                    local a = math.round(left*2)
                    local b = math.round((left+step*fit)*2)
                    if b>a then
                        hd(pixels,3,buffer.readu32(brush,0),x+a/2,y+(row-1)*(run.size+2),entry[4],scale,entry[5],(b-a)/2)
                    end
                end
            elseif widthRatio == 1 and run.ratio == 1 then
                local start = (origin + x + left - 33 * 513) * 4
                for j = 2, #glyph, 3 do
                    local gx, gy, n = string.byte(glyph, j, j + 2)
                    buffer.copy(pixels, start + gy * 2048 + gx * 4, brush, 0, (n - 33) * 4)
                end
            else
                for j = 2, #glyph, 3 do
                    local gx, gy, n = string.byte(glyph, j, j + 2)
                    local start = math.floor(left + (gx - 33) * widthRatio)
                    local right = math.max(start + 1, math.floor(left + (gx + n - 66) * widthRatio))
                    local top = math.floor((gy - 33) * run.ratio)
                    local bottom = math.round((gy - 32) * run.ratio) - 1
                    local columns = (math.min(maxWidth, right) - start) * 4
                    if columns > 0 then
                        local dest = (origin + x + start) * 4
                        for py = top, bottom do buffer.copy(pixels, dest + py * 2048, brush, 0, columns) end
                    end
                end
            end
            left += step * fit
        end
    end
end

return Font
