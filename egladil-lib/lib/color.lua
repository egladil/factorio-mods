
local hsx = require('lib.hsx')


--- @class HsvColor
--- @field h float
--- @field s float
--- @field v float
--- @field a? float

local color = {}

--- @param clr data.Color|Color
function color.canonical(clr)
    if clr.r ~= nil or clr.g ~= nil or clr.b ~= nil or clr.a ~= nil then
        return {
            r = clr.r or 0,
            g = clr.g or 0,
            b = clr.b or 0,
            a = clr.a or 1,
        }
    else
        return {
            r = clr[1] or 0,
            g = clr[2] or 0,
            b = clr[3] or 0,
            a = clr[4] or 1,
        }
    end
end

--- @param rgb data.Color|Color
--- @return HsvColor
function color.rgb2hsv(rgb)
    local h, s, v = hsx.rgb2hsv(rgb.r or rgb[1] or 0, rgb.g or rgb[2] or 0, rgb.b or rgb[3] or 0)
    return {
        h = h,
        s = s,
        v = v,
        a = rgb.a or rgb[4]
    }
end

--- @param hsv HsvColor
--- @return data.Color|Color
function color.hsv2rgb(hsv)
    local r, g, b = hsx.hsv2rgb(hsv.h, hsv.s, hsv.v)
    return {
        r = r,
        g = g,
        b = b,
        a = hsv.a
    }
end

--- @param rgb data.Color|Color
--- @param s float?
--- @return data.Color|Color
function color.saturate(rgb, s)
    local hsv = color.rgb2hsv(rgb)
    hsv.s = (s ~= nil) and s or 1
    return color.hsv2rgb(hsv)
end

--- @param rgb data.Color|Color
--- @param v float?
--- @return data.Color|Color
function color.valueify(rgb, v)
    local hsv = color.rgb2hsv(rgb)
    hsv.v = (v ~= nil) and v or 1
    return color.hsv2rgb(hsv)
end

return color
