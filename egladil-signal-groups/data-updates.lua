table = require('__egladil-lib__.lib.table')
data_util = require('__egladil-lib__.lib.data-util')
prototype_util = require('__flib__.prototypes')
position_util = require('__flib__.position')
localisation = require('__egladil-lib__.lib.localisation')
color_util = require('__egladil-lib__.lib.color')
meld = require('meld')

local misc_group = 'signals'
local modified_signals = {}
local modified_subgroups = {}

local function update_misc_signal(signal, mod)
    if not signal then
        return
    end
    if modified_signals[signal.name] then
        return
    end

    local subgroup = 'egladil-' .. mod
    if not data.raw['item-subgroup'][subgroup] then
        data:extend({
            {
                type = 'item-subgroup',
                name = subgroup,
                group = misc_group,
                order = 'z[' .. mod .. ']'
            },
        })
    end
    modified_subgroups[subgroup] = true

    signal.subgroup = subgroup
    modified_signals[signal.name] = true
end

local function update_misc_subgroup(subgroup, mod)
    if not subgroup then
        return
    end
    if modified_subgroups[subgroup.name] then
        return
    end
    
    subgroup.group = misc_group
    subgroup.order = 'z[' .. mod .. ']-' .. subgroup.order

    modified_subgroups[subgroup.name] = true
end


if mods['aai-signals'] then
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-utility'], 'aai')
end

if mods['compaktcircuit'] then
    update_misc_subgroup(data.raw['item-subgroup']['compaktcircuit-signal'], 'compaktcircuit')
end

if mods['Dectorio'] then
    update_misc_subgroup(data.raw['item-subgroup']['arrow'], 'Dectorio')
    update_misc_subgroup(data.raw['item-subgroup']['misc'], 'Dectorio')
end

if mods['energy-combinator'] then
    update_misc_signal(data.raw['virtual-signal']['power-consumption'], 'energy-combinator')
    update_misc_signal(data.raw['virtual-signal']['power-production'], 'energy-combinator')
    update_misc_signal(data.raw['virtual-signal']['power-max-consumption'], 'energy-combinator')
    update_misc_signal(data.raw['virtual-signal']['power-max-production'], 'energy-combinator')
    update_misc_signal(data.raw['virtual-signal']['power-factor'], 'energy-combinator')
end

if mods['informatron'] then
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-utility'], 'aai')
end

if mods['Inventory Sensor'] then
    update_misc_subgroup(data.raw['item-subgroup']['sensor-signals'], 'Inventory Sensor')
end

if mods['inventory-sensor-improved'] then
    update_misc_subgroup(data.raw['item-subgroup']['sensor-signals'], 'inventory-sensor-improved')
end

if mods['lo-virtual-signals'] then
    for i=0,6 do
        update_misc_signal(data.raw['virtual-signal']['lo-gauge' .. tostring(i)], 'lo-virtual-signals')
    end
end

if mods['more-colour-signals'] then
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-color-2'], 'more-colour-signals')
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-color-3'], 'more-colour-signals')
end

if mods['more-hearts'] then
    update_misc_subgroup(data.raw['item-subgroup']['more-hearts'], 'more-hearts')
end

if mods['more_circuit_signals_UPDATED'] then
    update_misc_subgroup(data.raw['item-subgroup']['more-signals-blue'], 'more_circuit_signals_UPDATED')
    update_misc_subgroup(data.raw['item-subgroup']['more-signals-red'], 'more_circuit_signals_UPDATED')
    update_misc_subgroup(data.raw['item-subgroup']['more-signals-green'], 'more_circuit_signals_UPDATED')
    update_misc_subgroup(data.raw['item-subgroup']['more-signals-yellow'], 'more_circuit_signals_UPDATED')
end

if mods['Nexus-Threat'] then
    for _,name in pairs({'shield_energy', 'nexus_charge'}) do
        update_misc_signal(data.raw['virtual-signal'][name], 'Nexus-Threat')
    end
end

if mods['SchallVirtualSignal'] then
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-color-tertiary'], 'SchallVirtualSignal')    
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-letter-greek'], 'SchallVirtualSignal')
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-mathematical'], 'SchallVirtualSignal')
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-arrow'], 'SchallVirtualSignal')
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-map-icon'], 'SchallVirtualSignal')
end

if mods['space-platform-flow-monitor'] then
    for _,signal in pairs(data.raw['virtual-signal']) do
        if signal.name:sub(1, 5) == 'spfm-' and not modified_signals[signal.name] then
            update_misc_signal(signal, 'space-platform-flow-monitor')
        end
    end
end

if mods['speaker-signals-2'] then
    local signals = data.raw['item-group']['signals']
    local group = 'egladil-speaker-signals-2'
    data:extend({
        table.deep_merge({
            table.deep_copy(signals),
            {
                name = group,
                order = signals.order .. '-2',
            }
        })
    })

    for _,subgroup in pairs(data.raw['item-subgroup']) do
        if subgroup.name:sub(1,17) == 'speaker-signals-2' then
            subgroup.group = group
            modified_subgroups[subgroup.name] = true
        end
    end
end

if mods['SpidertronPatrols'] then
    update_misc_subgroup(data.raw['item-subgroup']['virtual-signal-spidertron'], 'SpidertronPatrols')
end

if mods['virtual-signals2'] then
    for _,subgroup in pairs(data.raw['item-subgroup']) do
        if subgroup.name:sub(1,18) == 'virtual-signal-vs2' then
            update_misc_subgroup(subgroup, 'virtual-signals2')
        end
    end
end
