
local icons = {}

local base_path = '__egladil-lib__/graphics/icons/'

icons.level = function(lvl)
    if lvl == 1 then
        return {icon = base_path .. 'level-bars-1.png', icon_size = 64, icon_mipmaps = 4, tint = {r=1, g=1, b=0}}
    elseif lvl == 2 then
        return {icon = base_path .. 'level-bars-2.png', icon_size = 64, icon_mipmaps = 4, tint = {r=1, g=0, b=0}}
    elseif lvl == 3 then
        return {icon = base_path .. 'level-bars-3.png', icon_size = 64, icon_mipmaps = 4, tint = {r=0, g=0, b=1}}
    elseif lvl == 4 then
        return {icon = base_path .. 'level-bars-4.png', icon_size = 64, icon_mipmaps = 4, tint = {r=0, g=1, b=0}}
    end

    return nil
end

return icons
