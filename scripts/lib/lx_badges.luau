local images = require("lx_badge_images")
local motors = require("lx_badge_motors")
local extra = require("lx_badge_extra")
local custom = require("lx_badge_custom")
local Badges = {}
local sprites, large, slots = {}, {}, {}
local nextSlot = 1

local function decode(image, offset)
    local colors = {}
    for i, color in image[offset] do
        colors[string.char(32+i)] = string.pack("<I4",color)
    end
    local indices=image[offset+1]
    if image[3] then
        indices=string.gsub(indices,"~(..)",function(pair)
            return string.rep(string.sub(pair,2),string.byte(pair)-32)
        end)
    end
    return buffer.fromstring((string.gsub(indices,".",colors)))
end

function Badges.image(ticker)
    local image=images[ticker] or motors[ticker] or extra[ticker] or custom[ticker]
    if not image then return nil end
    if not sprites[ticker] then sprites[ticker]=decode(image,1) end
    return sprites[ticker]
end

function Badges.hasArtwork(ticker)
    local image=images[ticker] or motors[ticker] or extra[ticker] or custom[ticker]
    return image and image[3]~=nil
end

-- Keep HD artwork bounded even after browsing the entire market.
function Badges.imageHD(ticker)
    local image=images[ticker] or motors[ticker] or extra[ticker] or custom[ticker]
    if not image or not image[3] then return nil end
    local sprite=large[ticker]
    if not sprite then
        sprite=decode(image,3)
        if slots[nextSlot] then large[slots[nextSlot]]=nil end
        large[ticker],slots[nextSlot]=sprite,ticker
        nextSlot=nextSlot%12+1
    end
    return sprite
end

function Badges.drawHD(pixels,ticker,x,y)
    local sprite=Badges.imageHD(ticker)
    if not sprite then return false end
    x,y=math.round(x*2),math.round(y*2)
    local left,right=math.max(0,-x),math.min(96,1024-x)
    if left<right then
        for row=math.max(0,-y),math.min(95,2047-y) do
            buffer.copy(pixels,((y+row)*1024+x+left)*4,sprite,(row*96+left)*4,(right-left)*4)
        end
    end
    return true
end

return Badges
