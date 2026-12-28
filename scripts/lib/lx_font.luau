local Font = {}
Font.__index = Font

local common = require("lx_glyphs_common")
local hd = vise.input and vise.input.lx_draw
local regions = {ja=1,ko=2,["zh-CN"]=3,["zh-TW"]=4}
local units = {14, 18, 23, 31, 42}
local hdUnits = {28, 36, 46, 62, 84}

local function loadRegional(tag)
    if tag == "zh-CN" then return require("lx_glyphs_zh_CN")
    elseif tag == "zh-TW" then return require("lx_glyphs_zh_TW")
    elseif tag == "ja" then return require("lx_glyphs_ja")
    elseif tag == "ko" then return require("lx_glyphs_ko")
    end
    return nil
end

-- 3-bit quantized alpha levels (0..7 -> 0..256 scale for exact bit32 blending).
local alphaLut = {[0] = 0, 37, 73, 110, 146, 183, 219, 256}
local alphaByte = {[0] = 0, 36, 73, 109, 146, 182, 219, 255}
local HD_CACHE_LIMIT = 320

function Font.new()
    return setmetatable({
        cache = {},
        cachedCount = 0,
        hdCache = {},
        hdSlots = {},
        hdNext = 1,
    }, Font)
end

function Font:select(tag)
    self.region = regions[tag] or 0
    self.regional = loadRegional(tag)
    if tag == "zh-CN" then
        local ok, hdMod = pcall(require, "lx_glyphs_zh_CN_hd")
        self.hdRegional = if ok and type(hdMod) == "table" then hdMod else nil
    else
        self.hdRegional = nil
    end
    self.cache = {}
    self.cachedCount = 0
    self.hdCache = {}
    self.hdSlots = {}
    self.hdNext = 1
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

-- Decode a supplemental 2x HD glyph string (5-byte ASCII header + 3-bit stroke RLE).
local function decodeHDGlyph(raw)
    local xoff, yoff, gw, gh, adv = string.byte(raw, 1, 5)
    xoff -= 35
    yoff -= 35
    gw -= 35
    gh -= 35
    adv -= 35
    local buf = buffer.create(gw * gh)
    if gw == 0 or gh == 0 then
        return {xoff = xoff, yoff = yoff, gw = gw, gh = gh, adv = adv, buf = buf}
    end
    local r, c, p, len = 0, 0, 6, #raw
    while p <= len and r < gh do
        local v = string.byte(raw, p) - 35
        p += 1
        if v <= 5 then
            buffer.writeu8(buf, r * gw + c, v + 1)
            c += 1
        elseif v <= 29 then
            local u = v - 6
            c += math.floor(u / 6) + 1
            buffer.writeu8(buf, r * gw + c, (u % 6) + 1)
            c += 1
        elseif v <= 53 then
            local u = v - 30
            local op = math.floor(u / 6) + 1
            local base = r * gw + c
            for k = 0, op - 1 do buffer.writeu8(buf, base + k, 7) end
            c += op
            buffer.writeu8(buf, r * gw + c, (u % 6) + 1)
            c += 1
        elseif v <= 69 then
            c += v - 53
        elseif v <= 81 then
            local op = v - 69
            local base = r * gw + c
            for k = 0, op - 1 do buffer.writeu8(buf, base + k, 7) end
            c += op
        elseif v <= 87 then
            local cnt = v - 81
            local srcOff = (r - 1) * gw
            for k = 0, cnt - 1 do
                buffer.copy(buf, (r + k) * gw, buf, srcOff, gw)
            end
            r += cnt
            c = 0
        elseif v == 88 then
            c = gw
        elseif v == 89 then
            c += string.byte(raw, p) - 35 + 17
            p += 1
        elseif v == 90 then
            local op = string.byte(raw, p) - 35 + 13
            p += 1
            local base = r * gw + c
            for k = 0, op - 1 do buffer.writeu8(buf, base + k, 7) end
            c += op
        end
        if c >= gw then
            c = 0
            r += 1
        end
    end
    return {xoff = xoff, yoff = yoff, gw = gw, gh = gh, adv = adv, buf = buf}
end

local function getDecodedHD(self, char, scale)
    local hdTable = self.hdRegional
    if not hdTable then return nil, 0 end
    local scaleTable = hdTable[scale]
    local srcScale = scale
    local raw = scaleTable and scaleTable[char]
    if not raw then
        -- Fall back to native scale 3 (46px) for smooth upscaling at scales 4 (62px) / 5 (84px).
        raw = hdTable[3] and hdTable[3][char]
        srcScale = 3
        if not raw then return nil, 0 end
    end
    local key = srcScale .. ":" .. char
    local decoded = self.hdCache[key]
    if not decoded then
        decoded = decodeHDGlyph(raw)
        local evicted = self.hdSlots[self.hdNext]
        if evicted then self.hdCache[evicted] = nil end
        self.hdCache[key] = decoded
        self.hdSlots[self.hdNext] = key
        self.hdNext = (self.hdNext % HD_CACHE_LIMIT) + 1
    end
    return decoded, srcScale
end

local function blendPixel(pixels, off, color, fgRB, fgG, alpha)
    if alpha >= 255 then
        buffer.writeu32(pixels, off, color)
        return
    end
    local inv = 256 - alpha
    local old = buffer.readu32(pixels, off)
    local rb = bit32.band(bit32.rshift(bit32.band(old, 0xFF00FF) * inv + fgRB * alpha + 0x800080, 8), 0xFF00FF)
    local g = bit32.band(bit32.rshift(bit32.band(old, 0xFF00) * inv + fgG * alpha + 0x8000, 8), 0xFF00)
    buffer.writeu32(pixels, off, 0xFF000000 + rb + g)
end

-- Render a supplemental HD glyph directly into the 1024x2048 RGBA8 pixels buffer (4096 bytes/row).
local function drawSupplementalHD(self, pixels, color, fgRB, fgG, pxX, pxY, char, scale, destW)
    local g, srcScale = getDecodedHD(self, char, scale)
    if not g or g.gw == 0 or g.gh == 0 then return end
    local xoff, yoff, gw, gh, adv, buf = g.xoff, g.yoff, g.gw, g.gh, g.adv, g.buf

    -- Fast path: exact scale and uncompressed cell width (95%+ of all draws).
    if srcScale == scale and destW == adv then
        local baseX = pxX + xoff
        local baseY = pxY + yoff
        local r0 = math.max(0, -baseY)
        local r1 = math.min(gh - 1, 2047 - baseY)
        local c0 = math.max(0, -baseX)
        local c1 = math.min(gw - 1, 1023 - baseX)
        if r0 > r1 or c0 > c1 then return end
        for row = r0, r1 do
            local rowOff = ((baseY + row) * 1024 + baseX) * 4
            local srcRow = row * gw
            for col = c0, c1 do
                local lvl = buffer.readu8(buf, srcRow + col)
                if lvl == 7 then
                    buffer.writeu32(pixels, rowOff + col * 4, color)
                elseif lvl > 0 then
                    local off = rowOff + col * 4
                    local alpha = alphaLut[lvl]
                    local inv = 256 - alpha
                    local old = buffer.readu32(pixels, off)
                    local rb = bit32.band(bit32.rshift(bit32.band(old, 0xFF00FF) * inv + fgRB * alpha + 0x800080, 8), 0xFF00FF)
                    local gch = bit32.band(bit32.rshift(bit32.band(old, 0xFF00) * inv + fgG * alpha + 0x8000, 8), 0xFF00)
                    buffer.writeu32(pixels, off, 0xFF000000 + rb + gch)
                end
            end
        end
        return
    end

    -- Horizontal squeeze at exact vertical scale (matches LeonidaExchange.asi mode 3 resampling).
    if srcScale == scale then
        local baseY = pxY + yoff
        local r0 = math.max(0, -baseY)
        local r1 = math.min(gh - 1, 2047 - baseY)
        local dx0 = math.max(0, -pxX)
        local dx1 = math.min(destW - 1, 1023 - pxX)
        if r0 > r1 or dx0 > dx1 then return end
        local stepX = adv / destW
        for row = r0, r1 do
            local rowOff = ((baseY + row) * 1024 + pxX) * 4
            local srcRow = row * gw
            for dx = dx0, dx1 do
                local gx = (dx + 0.5) * stepX - 0.5 - xoff
                local ix = math.floor(gx)
                local fx = gx - ix
                local a0 = if ix >= 0 and ix < gw then alphaByte[buffer.readu8(buf, srcRow + ix)] else 0
                local ix1 = ix + 1
                local a1 = if ix1 >= 0 and ix1 < gw then alphaByte[buffer.readu8(buf, srcRow + ix1)] else 0
                local alpha = math.round(a0 + (a1 - a0) * fx)
                if alpha > 0 then
                    blendPixel(pixels, rowOff + dx * 4, color, fgRB, fgG, alpha)
                end
            end
        end
        return
    end

    -- Smooth 2D bilinear upscale (with edge-preserving smoothstep) when rendering scales 4/5 from scale 3.
    local scaleY = hdUnits[scale] / hdUnits[srcScale]
    local scaleX = destW / math.max(1, adv)
    local invX, invY = 1 / scaleX, 1 / scaleY
    local dy0 = math.max(0, math.floor(yoff * scaleY) - 1, -pxY)
    local dy1 = math.min(hdUnits[scale] + 10, math.ceil((yoff + gh) * scaleY) + 1, 2047 - pxY)
    local dx0 = math.max(0, math.floor(xoff * scaleX) - 1, -pxX)
    local dx1 = math.min(destW - 1, math.ceil((xoff + gw) * scaleX) + 1, 1023 - pxX)
    if dy0 > dy1 or dx0 > dx1 then return end

    for dy = dy0, dy1 do
        local sy = (dy + 0.5) * invY - 0.5 - yoff
        local iy0 = math.floor(sy)
        local fy = sy - iy0
        local iy1 = iy0 + 1
        local validY0 = iy0 >= 0 and iy0 < gh
        local validY1 = iy1 >= 0 and iy1 < gh
        local row0 = iy0 * gw
        local row1 = iy1 * gw
        local dstRowOff = ((pxY + dy) * 1024 + pxX) * 4
        for dx = dx0, dx1 do
            local sx = (dx + 0.5) * invX - 0.5 - xoff
            local ix0 = math.floor(sx)
            local fx = sx - ix0
            local ix1 = ix0 + 1
            local validX0 = ix0 >= 0 and ix0 < gw
            local validX1 = ix1 >= 0 and ix1 < gw
            local a00 = if validY0 and validX0 then alphaByte[buffer.readu8(buf, row0 + ix0)] else 0
            local a10 = if validY0 and validX1 then alphaByte[buffer.readu8(buf, row0 + ix1)] else 0
            local a01 = if validY1 and validX0 then alphaByte[buffer.readu8(buf, row1 + ix0)] else 0
            local a11 = if validY1 and validX1 then alphaByte[buffer.readu8(buf, row1 + ix1)] else 0
            local top = a00 + (a10 - a00) * fx
            local bot = a01 + (a11 - a01) * fx
            local a = top + (bot - top) * fy
            if a > 28 then
                local t = math.clamp((a - 28) / 200, 0, 1)
                local sharp = math.round(t * t * (3 - 2 * t) * 255)
                if sharp > 0 then
                    blendPixel(pixels, dstRowOff + dx * 4, color, fgRB, fgG, sharp)
                end
            end
        end
    end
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

function Font:measure(value, scale, maxWidth)
    local width = 0
    for _, entry in self:layout(value, scale, maxWidth or 512, false).entries do
        width += entry[2]
    end
    return width
end

function Font:draw(pixels, brush, x, y, value, scale, maxWidth, twoLines)
    local run = self:layout(value, scale, maxWidth, twoLines)
    local hdColor, fgRB, fgG, hdSupp
    if hd then
        hdColor = buffer.readu32(brush, 0)
        fgRB = bit32.band(hdColor, 0xFF00FF)
        fgG = bit32.band(hdColor, 0xFF00)
        hdSupp = self.hdRegional and self.hdRegional[1]
    end
    for row, line in run.lines do
        local first, last, fit = table.unpack(line)
        local rowY = y + (row - 1) * (run.size + 2)
        local origin = rowY * 512
        local left, widthRatio = 0, run.ratio * fit
        for i = first, last do
            local glyph, step = run.entries[i][1], run.entries[i][2]
            if hd then
                local entry = run.entries[i]
                if not entry[3] then
                    local a = math.round(left*2)
                    local b = math.round((left+step*fit)*2)
                    if b>a then
                        local ch = entry[4]
                        if hdSupp and hdSupp[ch] then
                            drawSupplementalHD(self, pixels, hdColor, fgRB, fgG, math.round(x * 2) + a, math.round(rowY * 2), ch, scale, b - a)
                        else
                            hd(pixels,3,hdColor,x+a/2,rowY,ch,scale,entry[5],(b-a)/2)
                        end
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
