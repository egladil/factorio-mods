
local flib_array = require('__flib__.array')

local name = 'egladil-stack-combinator'
local hidden = hidden_composite.initialize(name, 32, 32)

--- @class StackCombinatorSignals
--- @field input SignalID?

--- @alias StackCombinatorOperation 'mult'|'div_up'|'div_down'|'round'|'round_up'|'round_down'
--- @alias StackCombinatorItemMode 'none'|'stack'|'rocket'
--- @alias StackCombinatorFluidMode 'none'|'pass'|'barrel'
--- @alias StackCombinatorVirtualMode 'none'|'pass'

--- @class StackCombinatorConfig
--- @field hidden_id uint32
--- @field operation StackCombinatorOperation
--- @field signals StackCombinatorSignals
--- @field item_mode StackCombinatorItemMode
--- @field fluid_mode StackCombinatorFluidMode
--- @field virtual_mode StackCombinatorVirtualMode

--- @class SerializedStackCombinatorConfig
--- @field signals StackCombinatorSignals
--- @field operation StackCombinatorOperation
--- @field item_mode StackCombinatorItemMode
--- @field fluid_mode StackCombinatorFluidMode
--- @field virtual_mode StackCombinatorVirtualMode

--- @class StackCombinatorPreparedSignals
--- @field fluid table<string, flib.Array<LogisticFilter>>
--- @field barrel table<string, flib.Array<LogisticFilter>>
--- @field unbarrel table<string, flib.Array<LogisticFilter>>
--- @field virtual table<string, flib.Array<LogisticFilter>>

local signal_order = {'input'}

local logic_blueprints = {
    mult = '0eNrdVdtu2zAM/Rc+FnLR+NI2/pWiMBSbTYjKkiHR6bLA/z5KbpNuSYZuCPYwGBBo8XZIHtp7WJkRB0+Wod4Dtc4GqJ/2EGhttYl3vBsQatiS51FuFFjdx4vZIutHwzQYajWTszApINvhN6gX07MCtExMOMdML7vGjv0KvRgcQuHa6I5MtnXUZdoTb3pkarPW9Suymp2XtIMLlFIIJgmf57eVgh3UWSk5BTd7Z5oVbvSWxF6MjoEaUXfJOUTFC/nAzZcrRN1uYl0BY5g/93MD+rk5NdyIlRt5GP8i/2fYjUV+c/411eOxg5r9iArWHlHyvGgT8FfIpz7J7OAUI0yTeA1G79A3HYbW0/COfEYtOE7mmB8AR/awtvz7wRUfgxNBsnXksZ31j+cHGWZ9+FkWQh2ZdhH2LEuxZ4AX5wkY0EgS579YRX6Bfp/HLl1pX7NA3xEuASXGPpxDWV5pTfJ/uyYfXEh7fp0ViOQ8aU91nfbc/QfducQsmxZXvsZvsmpxc54WaqFKVTwrkXJVqPJdkkekImkXIsmpKrET38hPCXb8XSjYog8pRXWfL8vlsnos7x/kmKYfcPYyuA==',
    div_up = '0eNrdVttu2zAM/Rc9DvI2X5P4V4rAUGw2IWpLhiQ7ywL/+yg5dbI2BrI2KIa8CDTFy9EhRevINnUHrUZpWX5kWCppWP50ZAa3UtROZw8tsJz1qG1HGs6kaJxitAgq7NGgkmzgDGUFv1geDvyWAF0bCK3V/sIzGtacgbRoEUYc/uNQyK7ZgKbQkzdsa1FhHfQKK4qDdteAxTIoVbNBKazSlKlVhkIROILhwkffU84OLA8yyklntVrVxQZ2okeyJ6NzoIK2K+9s3MYzamOLm1kBUe7cuQy4MP/up1rQYkTOfpCV6mzbfSD/JexCgt0r/eLPo6FiudUdcLbVAJTnWdQG3kJ+7+PNJicXYRjIq63FAXRRgSk1tifkI2rm2uFNHaPP1TF+rWPytXV018MKd1fCv2sUfLhGjr139MR3avP/hZ5v96Un+Rw9yYPTk062rxlv5IP6ZoYROsFEwlmm+TyN/PXsFBhlmh1XoGbXK2mgpiRK3zgFohnUlxwTD+VLYPA3sDmgaKEx11Au7nQdo8fst+V96Pn5AOzMdZb0/0F63OxR+5fNU8hDHvN4zUmKeMITkiIvRScpO+nik11MHgsvkQ1PvV3mdSFJtPIl7VIO18eU9Pyy46wH7R9peZpFq2S1SpdJtqBlGP4AQW91pw==',
    div_down = '0eNrdVdtu2zAM/Rc+DvK2+NI1/pUiMBSLTYjakkHJTtPA/z7KbtOsTYa0KPYwGBBo8XZIHtoHWDc9dkw2QHkAqp31UN4dwNPG6ibehX2HUMJAHHq5UWB1Gy9mi8TQQJ6chVEBWYOPUC5GdU0A43Y20cxud+KbjisFaAMFwhnJ9LKvbN+ukSX40R83jTbUJIMjI3EobFsMVCe1a9dkdXAsuTrnJZTAEyAxfPq9ULCHMsklp1Qb2DXVGrd6ILEXo9dAlajN5Oyj4p7Yh+rqvqCut7EujzHMx/1ch6xn5PBDrFwfuv4T+U9hVxbDzvHDVA+jgTJwjwo2jCh57nXj8S3k9z6T2dEpRhhH8eoavUeuDPqaqXtGPqOGSIg3c0yPgCPngrbh74PLXgYngmQzxFjP+tvzg/Sz3v8pC6GOLF1dhD3LUuwZ4Nl5AnpsJInjK6tIL9DvdOzSlfoh8fSEcAkoBWz9OZT5F61J+m/X5IUL056f9uLbp1cgkvNde4qvac/P/6A7l5hlp8WVr/FOVi1uzt1CLVSuspUSKVWZyp8leUTKJu1CJDlVIXbiG/kpwV5/MgoG5Ol/URY36TJfLovb/OaXHOP4G++dRGo=',
    round = '0eNrdVtuO2jAQ/Zd5rJy2uULyK2gVmWQWrE3syHagFOXfO3ZYWHUTiXajXhBSGMZzOT7HTHyGbdNjp4W0UJxBVEoaKDZnMGIneeN89tQhFHAQ2vbkYSB56xxjRNB3Qa2OMuBaqyMMDISs8RsU4fDEAKUVVuBY0v84lbJvt6gp4FoJdw2vRRMclKipjrD7Fq2ogkq1WyG5VZq6dspQKSUdJCofRZ9TBicogjX1JNhWq6bc4p4fBMVT0K1QScu1TzZu4VloY8u7N4i82rt9GXRlfj1Pdaj5iBw+UZTqbdf/Rv+3sEuJ9qj0i9+PxhoKq3tksNOI1OeZNwZ/hvw+x4ddk1yFYaCsruEn1GWNptKiuyAfUROOdzpGC+mY/Uc6fvn3dZxQKv6YUvGrUsmfVcrNJMvdgIqWUmGSnmShg/zX6AmXGjaT9KQfoyd5cHqya+xrxzv5oHMzwwjt4ErCzaY36e0VOzuvR5umwwTU1bSSBhtqovSdUyCaQf2WY+KhegmM+I4wB1RYbM0UyvVCf8foMc9bvgw9Xx+AnbmTJf2Nha6hR6H9HXQTspBFLH5iG/dNH7Ii8iXe5zwpS8iKvRVdrNXFF1/iEspYe4tiWObjVt4XkkVPltMq9XVnm4DcrtgMDqiNh5dmUZ7kebpOshU9huEHzPH/Fg==',
    round_up = '0eNrdVm1v2jAQ/i/3sXK25RXIX0FVZJIrWE3syHZgFOW/9+xQ6NZE69po6hBSOM738vh5Dscn2NQdtlpIC/kJRKmkgXx9AiO2ktfOZ48tQg57oW1HHgaSN87RtQHXWh2gZyBkhT8hD/t7BiitsAKHMv7HsZBds0FNAZds3Na8EnWwV6KiOsLuGrSiDErVbITkVmnq1CpDpZR0MKh8FH1LGRwhD5bUk6Barepigzu+FxRPQddCBS1XPtm4hQehjS3+vKkhIkBe7ty+DLoyf5+nWtR8QA53FKU623Yf6P8adiHRHpR+9PvRWEFudYcMthqR+jzw2uDvkN/m+LBLkqvQ95TV1vyIuqjQlFq0Z+QDasLxRsdoJh2z/0jH719fxxGl4s8pFb8olfxbpdw5ZLk7lMJfVQg+rMIoPclMg/xV6Lmbl570c/QkN05Pdol96fhOPmhuJhihHVxIuNr0Jr2+YifP68Gm02EE6mJcSYM1NVH6nadANIH6NcfEQ/kYGPGEMAVUWGzMGMrlTH/H6DbnbTUPPT9ugJ2pyZL+xkLX0IPQ/g66DlnIIhbfs7X7pg9ZEfkS73OelCVkxd6Kztbi7IvPcQllLL1FMSzzcQvvC8miJ1vRKvV1s01ArtdqBnvUxsNLs2iVrFbpMskW9Oj7Zz6i+oM=',
    round_down = '0eNrdVdtu2zAM/Rc+DnJXX9f4V4rCUGw2IWpLBiUnzQL/+yh7TbrV2Q3BsPXFoHg9FI+pI6zbAXsm46E8AtXWOCjvj+BoY3QbdP7QI5SwI/aDaBQY3QVFY/cm0sx2D6MCMg0+QxmPDwrQePKEc6LpcKjM0K2RxeEUj5tWN9RGO0uN5CG/7dBTHdW2W5PR3rLU6q2TVNYEIJI+vb3JFRygjAqpKWA927Za41bvSPzF6ZyoEnMzBbtgeCR2vvp5W7NHhLrehr4chjS/H2d7ZD0jhw/iZQffD39Q/zXsyqDfW36a+mFsoPQ8oIINI0qdR906/B7y25jJ7RQUMoyjRPWtPiBXDbqaqf+KfEYtON7MMTkBDpTx2vgfDy5+GVx6k0u1hhjr2X63PEg32923shDqzLSLsGdZml0Anl6JgNl/RMCP/z4BFyaVLU/KYSt0sPyLfEsuzOn1/Qh/66fI0WeES5Qij51b4lN+JT4lf5dPL3/ttJGvs6wWh1hc53pu38HtXGKWmVasvJt7WYphx93HKlapSh+USIlIiUjJSUrFmk9WOatMZSJlky4WSb6qEKvkC5yVAucXXsEO2U1l8yJZZatVfpcVn+Qzjl8Afu7JNw==',
}

local connector_names = table.inverted(defines.wire_connector_id)

--- @type StackCombinatorOperation[]
local operation_values = {'mult', 'div_up', 'div_down', 'round', 'round_up', 'round_down'}
--- @type StackCombinatorItemMode[]
local item_mode_values = {'none', 'stack', 'rocket'}
--- @type StackCombinatorFluidMode[]
local fluid_mode_values = {'none', 'pass', 'barrel'}
--- @type StackCombinatorVirtualMode[]
local virtual_mode_values = {'none', 'pass'}

local mode_dropdowns = {
    operation = {values = operation_values, reverse = table.inverted(operation_values)},
    item_mode = {values = item_mode_values, reverse = table.inverted(item_mode_values)},
    fluid_mode = {values = fluid_mode_values, reverse = table.inverted(fluid_mode_values)},
    virtual_mode = {values = virtual_mode_values, reverse = table.inverted(virtual_mode_values)},
}

--- @param type 'item'|'entity'|'fluid'|'virtual'
--- @param quality string?
local function get_all_signals(type, quality)
    local prots
    if type == 'item' then
        prots = prototypes.item
    elseif type == 'entity' then
        prots = prototypes.entity
    elseif type == 'fluid' then
        prots = prototypes.fluid
    elseif type == 'virtual' then
        prots = prototypes.virtual_signal
    else
        error(('Invalid type %s'):format(type))
    end

    --- @type LogisticFilter[]
    local result = {}
    if quality then
        for name,_ in pairs(prots) do
            table.insert(result, {
                value = {type = type, name = name, quality = quality},
                min = 1,
            })
        end
    else
        for name,_ in pairs(prots) do
            for quality, _ in pairs(prototypes.quality) do
                table.insert(result, {
                    value = {type = type, name = name, quality = quality},
                    min = 1,
                })
            end
        end
    end

    return result
end

--- @param quality string?
local function make_barrel_signals(quality)
    --- @type LogisticFilter[]
    local result = {}

    for name,_ in pairs(prototypes.fluid) do
        local barrel_recipe = prototypes.recipe[name .. '-barrel']
        if not barrel_recipe then
            goto continue
        end

        local amount
        for _, ingredient in pairs(barrel_recipe.ingredients) do
            if ingredient.name == name and ingredient.type == 'fluid' then
                amount = ingredient.amount
            end
        end

        if not amount then
            goto continue
        end

        if quality then
            table.insert(result, {
                value = {type = 'fluid', name = name, quality = quality},
                min = amount,
            })
        else
            for quality, _ in pairs(prototypes.quality) do
                table.insert(result, {
                    value = {type = 'fluid', name = name, quality = quality},
                    min = amount,
                })
            end
        end

        ::continue::
    end

    return result
end

--- @type StackCombinatorPreparedSignals
local prepared_signals = {
    fluid = {},
    barrel = {},
    unbarrel = {},
    virtual = {},

}
for _, type in pairs({'fluid', 'virtual'}) do
    local signals = prepared_signals[type]
    for quality, _ in pairs(prototypes.quality) do
        signals[quality] = get_all_signals(type, quality)
    end
    signals[1] = get_all_signals(type)
end

for quality, _ in pairs(prototypes.quality) do
    prepared_signals.barrel[quality] = make_barrel_signals(quality)
end
prepared_signals.barrel[1] = make_barrel_signals()


--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config StackCombinatorConfig
--- @return {input: LuaEntity, output: LuaEntity}
local function create_logic(entity, composite, config)
    local blueprint = logic_blueprints[config.operation]
    if not blueprint then
        error(('Missing logic blueprint: %s'):format(config.operation))
    end

    local logic = blueprint_utils.create_logic(hidden, config.hidden_id, composite, {
        string = blueprint,
        position = {16, 16},
        force = entity.force,
    })
    if not logic then
        error(('Could not create blueprint entities: %s'):format(config.operation))
    end

    if not logic.input or #logic.input == 0 then
        error(('Missing input: %s'):format(config.operation))
    end
    if not logic.output or #logic.output == 0 then
        error(('Missing output: %s'):format(config.operation))
    end
    if not logic.items or #logic.items == 0 then
        error(('Missing items: %s'):format(config.operation))
    end
    if not logic.scripted or #logic.scripted == 0 then
        error(('Missing scripted: %s'):format(config.operation))
    end


    local input_control = logic.input[1].get_or_create_control_behavior() --[[@as LuaArithmeticCombinatorControlBehavior]]
    input_control.parameters = meld.meld(input_control.parameters, {
        first_signal = meld.overwrite(config.signals.input),
        output_signal = meld.overwrite(config.signals.input),
    })


    local item_control = logic.items[1].get_or_create_control_behavior() --[[@as LuaSelectorCombinatorControlBehavior]]
    if config.item_mode == 'none' then
        hidden.destroy_entity(composite, config.hidden_id, logic.items[1])
    elseif config.item_mode == 'stack' then
        item_control.parameters = {operation = 'stack-size'}
    elseif config.item_mode == 'rocket' then
        item_control.parameters = {operation = 'rocket-capacity'}
    end


    local scripted_constants = {}

    if config.fluid_mode == 'pass' then
        table.insert(scripted_constants, prepared_signals.fluid.normal)
    elseif config.fluid_mode == 'barrel' then
        table.insert(scripted_constants, prepared_signals.barrel.normal)
    end

    if config.virtual_mode == 'pass' then
        table.insert(scripted_constants, prepared_signals.virtual.normal)
    end

    if #scripted_constants > 0 then
        local signals = flib_array.flatten(scripted_constants)
        signal_utils.set_signals(logic.scripted[1], signals)
    else
        hidden.destroy_entity(composite, config.hidden_id, logic.scripted[1])
    end


    return {input = logic.input[1], output = logic.output[1]}
end

--- @param entity LuaEntity
--- @param config StackCombinatorConfig
local function update_logic(entity, config)
    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    for _, other in pairs(table.deep_copy(composite.entities)) do
        if other ~= entity then
            hidden.destroy_entity(composite, config.hidden_id, other)
        end
    end

    if config.signals.input then
        if config.signals.input.name == 'signal-anything' or config.signals.input.name == 'signal-everything' then
            config.signals.input = nil
        end
    end

    local logic = create_logic(entity, composite, config)
    if not logic or not logic.input or not logic.output then
        return
    end

    entity.get_wire_connector(defines.wire_connector_id.combinator_input_red, true).connect_to(
        logic.input.get_wire_connector(defines.wire_connector_id.combinator_input_red, true),
        false, defines.wire_origin.script
    )
    entity.get_wire_connector(defines.wire_connector_id.combinator_input_green, true).connect_to(
        logic.input.get_wire_connector(defines.wire_connector_id.combinator_input_green, true),
        false, defines.wire_origin.script
    )

    entity.get_wire_connector(defines.wire_connector_id.combinator_output_red, true).connect_to(
        logic.output.get_wire_connector(defines.wire_connector_id.combinator_output_red, true),
        false, defines.wire_origin.script
    )
    entity.get_wire_connector(defines.wire_connector_id.combinator_output_green, true).connect_to(
        logic.output.get_wire_connector(defines.wire_connector_id.combinator_output_green, true),
        false, defines.wire_origin.script
    )
end

--- @param entity LuaEntity?
local function on_added(entity)
    if not entity or not entity.valid then
        return
    end

    local composite = composite_entities.create(entity)

    --- @type StackCombinatorSignals
    local signals = {
        input = {type = 'virtual', name = 'signal-each', quality = 'normal'},
    }

    local config = configuration.get(entity) --[[@as StackCombinatorConfig]]
    config.hidden_id = hidden.new_id()
    config.signals = signals
    config.operation = 'mult'
    config.item_mode = 'stack'
    config.fluid_mode = 'none'
    config.virtual_mode = 'none'

    update_logic(entity, config)
end

--- @param entity LuaEntity?
local function on_removed(entity)
    if not entity or not entity.valid then
        return
    end

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]

    composite_entities.remove(composite, entity)
    composite_entities.destroy(composite)

    if config then
        hidden.release_id(config.hidden_id)
    end

    configuration.remove(entity)
end

--- @param prefix string
--- @param array string[]
local function wrap_as_localised(prefix, array)
    --- @type LocalisedString[]
    local result = {}
    for _,str in pairs(array) do
        table.insert(result, {prefix .. str})
    end
    return result
end

---@param flow LuaGuiElement
---@param name string
---@param mode {values: string[], reverse: table<string, integer>}
---@param config StackCombinatorConfig
local function add_mode_dropdown(table, name, mode, config)
    local value = config[name] --[[@as string]]
    local name_with_prefix = 'egladil-interface.stack-combinator-' .. name

    table.add({type = 'label', caption = {name_with_prefix}})

    table.add({
        type = 'drop-down',
        name = name,
        items = wrap_as_localised(name_with_prefix .. '-', mode.values),
        selected_index = mode.reverse[value] or 0,
    })
end

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    local config = configuration.get(entity) --[[@as StackCombinatorConfig]]
    if not config then
        return
    end

    gui_utils.add_entity_preview(frame, entity)

    local flow = frame.add({type = 'flow', direction = 'horizontal'})

    local sub_flow = flow.add({type = 'flow', direction = 'vertical'})
    gui_utils.add_signal_selection_table(sub_flow, 'signals', config.signals, signal_order, 'status-panel')
    local operation_table = sub_flow.add({type = 'table', column_count = 2})
    add_mode_dropdown(operation_table, 'operation', mode_dropdowns['operation'], config)

    flow.add({type = 'line', direction = 'vertical'})

    local mode_table = flow.add({type = 'table', column_count = 2})
    for name, mode in pairs(mode_dropdowns) do
        if name ~= 'operation' then
            add_mode_dropdown(mode_table, name, mode, config)
        end
    end

    frame.add({type = 'line'})
    gui_utils.add_signals_previews(frame, 'signals-preview', entity, 'io')
end

--- @param player LuaPlayer
--- @param entity LuaEntity
--- @param window LuaGuiElement
local function on_window_opened(player, entity, window)
    rebuild_gui_content(window, entity)
end

--- @param player LuaPlayer
--- @param entity LuaEntity
--- @param window LuaGuiElement
local function update_window(player, entity, window)
    if not entity or not entity.valid then
        return
    end

    local signals = gui_utils.find_by_name(window, 'signals-preview')
    if not signals then
        return
    end

    gui_utils.update_signals_previews(signals, entity)
end

event_manager.register({
    defines.events.on_gui_click,
}, name, function(event) --- @param event EventData.on_gui_click
    local element = event.element
    if not element or not element.valid then
        return
    end

    local player = game.players[event.player_index]
    if not player then
        return
    end

    local window = gui_utils.find_parent_frame(element, name)
    if not window then
        return
    end

    local entity = get_player_data(player).selected_entity
    if not entity then
        return
    end

    local config = configuration.get(entity) --[[@as StackCombinatorConfig]]
    if not config then
        return
    end

    local refresh = false
    --if element.name == 'color-none' then
    --    config.color_mode = 'none'
    --    refresh = true
    --end

    if refresh then
        update_logic(entity, config)
        rebuild_gui_content(window, entity)
    end
end)

event_manager.register({
    defines.events.on_gui_elem_changed,
    defines.events.on_gui_selection_state_changed,
    defines.events.on_gui_switch_state_changed,
}, name, function(event) --- @param event EventData.on_gui_elem_changed|EventData.on_gui_selection_state_changed|EventData.on_gui_switch_state_changed
    local element = event.element
    if not element or not element.valid then
        return
    end

    local player = game.players[event.player_index]
    if not player then
        return
    end

    local window = gui_utils.find_parent_frame(element, name)
    if not window then
        return
    end

    local entity = get_player_data(player).selected_entity
    if not entity then
        return
    end

    local config = configuration.get(entity) --[[@as StackCombinatorConfig]]
    if not config then
        return
    end

    local refresh = false
    if gui_utils.on_signal_elem_changed(element, 'signals', config.signals) then
        refresh = true
    elseif mode_dropdowns[element.name] then
        local mode = mode_dropdowns[element.name]
        config[element.name] = mode.values[element.selected_index]
        refresh = true
    end

    if refresh then
        update_logic(entity, config)
        rebuild_gui_content(window, entity)
    end
end)

--- @param entity LuaEntity
--- @return SerializedStackCombinatorConfig?
local function serialize_config(entity)
    local config = configuration.get(entity) --[[@as StackCombinatorConfig]]
    if not config then
        return nil
    end

    --- @type SerializedStackCombinatorConfig
    local serialized = {
        signals = table.deep_copy(config.signals),
        operation = config.operation,
        item_mode = config.item_mode,
        fluid_mode = config.fluid_mode,
        virtual_mode = config.virtual_mode,
    }

    return serialized
end

--- @param entity LuaEntity
--- @param serialized SerializedStackCombinatorConfig
local function apply_config(entity, serialized)
    local config = configuration.get(entity) --[[@as StackCombinatorConfig]]
    if not config then
        return
    end

    config.signals = table.deep_copy(serialized.signals)
    config.operation = serialized.operation
    config.item_mode = serialized.item_mode
    config.fluid_mode = serialized.fluid_mode
    config.virtual_mode = serialized.virtual_mode

    update_logic(entity, config)
end

--- @param entity LuaEntity
--- @param source LuaEntity
local function copy_other(entity, source)
    local config = configuration.get(entity) --[[@as StackCombinatorConfig]]
    if not config then
        return
    end

    update_logic(entity, config)
end

---@type CombinatorInfo
return {
    name = name,
    on_added=function(event, entity) on_added(entity) end,
    on_removed=function(event, entity) on_removed(entity) end,
    serialize_config=serialize_config,
    apply_config=apply_config,
    copy_other=copy_other,
    on_window_opened=on_window_opened,
    update_window=update_window,
}
