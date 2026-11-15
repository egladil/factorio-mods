
local standard_icons = {
    gravity = {
        icon = '__base__/graphics/icons/signal/signal_G.png',
    },
    pressure = {
        icon = '__base__/graphics/icons/signal/signal_P.png',
    },
    ['solar-power'] = {
        icon = '__base__/graphics/icons/signal/signal-sun.png',
    },
    ['day-night-cycle'] = {
        icon = '__base__/graphics/icons/signal/signal-clock.png',
    },
    temperature = {
        icon = '__base__/graphics/icons/signal/signal-thermometer-blue.png',
    },
}

--- @param name string
--- @return flib.Array<data.IconData>
local function get_base_icons(name)
    local icon = standard_icons[name]
    if icon then
        return {icon}
    end

    for _,key in pairs({'item', 'fluid', 'virtual-signal', 'entity'}) do
        local prototype = prototype_util.find(key, name)
        if prototype then
            if prototype.icon then
                return {{icon = prototype.icon}}
            elseif prototype.icons then
                return table.deep_copy(prototype.icons)
            end
        end
    end

    local rgb = color.from_hash(name)
    local hsv = color.rgb2hsv(rgb)
    hsv.v = 0.1 + hsv.v * 0.9
    rgb = color.hsv2rgb(hsv)
    return {{
        icon = '__base__/graphics/icons/signal/signal_white.png',
        tint = rgb,
    }}
end

--- @param prototype data.Prototype
--- @return flib.Array<data.IconData>
local function make_icon(prototype)
    local icons = get_base_icons(prototype.name)

    table.insert(icons, {
        icon = '__base__/graphics/icons/signal/signal_black.png',
        scale = 0.3333,
        shift = {12, 12},
    })
    table.insert(icons, {
        icon = '__egladil-combinators__/graphics/icons/icons8-playlist-64-white.png',
        scale = 0.3333,
        shift = {12, 12},
    })

    return icons
end

signal_utils.add_signal_prototypes(
    data.raw['surface-property'],
    {
        subgroup = 'egladil-surface-property',
    },
    make_icon)
