local Clock = {}
local starts = {0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334}
local lengths = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}

local function integer(value, min, max)
    return type(value) == "number" and value % 1 == 0 and value >= min and value <= max
end

local function leapYear(year)
    return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
end

local function startOfYear(year)
    local y = year - 1
    return y * 365 + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400)
end

-- Scarlett date setter accepts a one-based day, month 0..11 and year 1970..2499.
function Clock.minute(year, month, day, hour, minute)
    if not integer(year, 1970, 2499) or not integer(month, 0, 11)
        or not integer(hour, 0, 23) or not integer(minute, 0, 59) then return nil end
    local leap = leapYear(year)
    if not integer(day, 1, lengths[month + 1] + (if leap and month == 1 then 1 else 0)) then return nil end
    local days = startOfYear(year)
    days += starts[month + 1] + day - 1 + (if leap and month >= 2 then 1 else 0)
    return (days * 24 + hour) * 60 + minute
end

function Clock.dayAndMonth(minute)
    local day = math.floor(minute / 1440)
    local year = math.floor(day / 365.2425) + 1
    if startOfYear(year) > day then year -= 1 end
    if startOfYear(year + 1) <= day then year += 1 end
    local leap = leapYear(year)
    local ordinal, month = day - startOfYear(year), 12
    while month > 1 and ordinal < starts[month] + (if leap and month >= 3 then 1 else 0) do
        month -= 1
    end
    return ordinal - starts[month] + 1 - (if leap and month >= 3 then 1 else 0), month, year
end

function Clock.previousMonth(minute)
    local day, month, year = Clock.dayAndMonth(minute)
    month -= 1
    if month == 0 then month, year = 12, year-1 end
    local days = lengths[month] + (if month == 2 and leapYear(year) then 1 else 0)
    return minute - (days + math.max(0, day-days))*1440
end

return Clock
