
local damage_scale = 3
local size_scale = 1.5

local technology = {
    type = 'technology',
    name = 'promethium-ammo',
    icon = '__base__/graphics/technology/uranium-ammo.png',
    icon_size = 256,
    effects = {},
    prerequisites = {'uranium-ammo', 'promethium-science-pack'},
    unit = {
        ingredients = {
            {'automation-science-pack', 1},
            {'logistic-science-pack', 1},
            {'military-science-pack', 1},
            {'chemical-science-pack', 1},
            {'production-science-pack', 1},
            {'utility-science-pack', 1},
            {'space-science-pack', 1},
            {'metallurgic-science-pack', 1},
            {'electromagnetic-science-pack', 1},
            {'agricultural-science-pack', 1},
            {'cryogenic-science-pack', 1},
            {'promethium-science-pack', 1}
        },
        time = 60,
        count = 500
    }
}

--- @param source AmmoItemPrototype
local function make_promethium_ammo(source)
    local prototype = table.deep_copy(source)
    prototype.name = source.name:gsub('uranium', 'promethium')
    prototype.order = source.order and source.order:gsub('c%[uranium', 'cz[promethium') or nil

    if prototype.ammo_type and prototype.ammo_type.action then
        local action_delivery = prototype.ammo_type.action.action_delivery
        if action_delivery and action_delivery.type == 'projectile' then
            action_delivery.projectile = action_delivery.projectile:gsub('uranium', 'promethium')
        end
    end

    local recipe = {
        type = 'recipe',
        name = prototype.name,
        energy_required = 10.0,
        enabled = false,
        ingredients = {
            {type='item', name=source.name, amount=1},
            {type='item', name='promethium-asteroid-chunk', amount=1}
        },
        results = {{type='item', name=prototype.name, amount=1}}
    }

    data:extend({prototype, recipe})
    if projectile then
        data:extend({projectile})
    end

    table.insert(technology.effects, {
        type = 'unlock-recipe',
        recipe = recipe.name,
    })
end

make_promethium_ammo(data.raw['ammo']['uranium-rounds-magazine'])
make_promethium_ammo(data.raw['ammo']['uranium-cannon-shell'])
make_promethium_ammo(data.raw['ammo']['explosive-uranium-cannon-shell'])

data:extend({
    technology,
    {
        type = 'projectile',
        name = 'promethium-cannon-projectile',
        flags = {'not-on-map'},
        hidden = true,
        collision_box = {{-0.3, -1.1}, {0.3, 1.1}},
        acceleration = 0,
        direction_only = true,
        piercing_damage = 2200 * damage_scale,
        action = {
            type = 'direct',
            action_delivery = {
                type = 'instant',
                target_effects = {
                    {
                        type = 'damage',
                        damage = {amount = 2000 * damage_scale, type = 'physical'},
                    },
                    {
                        type = 'damage',
                        damage = {amount = 200 * damage_scale, type = 'explosion'},
                    },
                    {
                        type = 'create-entity',
                        entity_name = 'uranium-cannon-explosion',
                    },
                },
            },
        },
        final_action = {
            type = 'direct',
            action_delivery = {
                type = 'instant',
                target_effects = {
                    {
                        type = 'create-entity',
                        entity_name = 'small-scorchmark-tintable',
                        check_buildability = true,
                    },
                },
            },
        },
        animation = {
            filename = '__base__/graphics/entity/bullet/bullet.png',
            draw_as_glow = true,
            width = 3,
            height = 50,
            priority = 'high',
        },
    },
    {
        type = 'projectile',
        name = 'explosive-promethium-cannon-projectile',
        flags = {'not-on-map'},
        hidden = true,
        collision_box = {{-0.3, -1.1}, {0.3, 1.1}},
        acceleration = 0,
        piercing_damage = 150 * damage_scale,
        action = {
            type = 'direct',
            action_delivery = {
                type = 'instant',
                target_effects = {
                    {
                        type = 'damage',
                        damage = {amount = 350 * damage_scale, type = 'physical'},
                    },
                    {
                        type = 'create-entity',
                        entity_name = 'uranium-cannon-explosion',
                    }
                }
            }
        },
        final_action = {
            type = 'direct',
            action_delivery = {
                type = 'instant',
                target_effects = {
                    {
                        type = 'create-entity',
                        entity_name = 'uranium-cannon-shell-explosion',
                    },
                    {
                        type = 'nested-result',
                        action = {
                            type = 'area',
                            radius = 4.25 * size_scale,
                            action_delivery = {
                                type = 'instant',
                                target_effects = {
                                    {
                                        type = 'damage',
                                        damage = {amount = 315 * damage_scale, type = 'explosion'},
                                    },
                                    {
                                        type = 'create-entity',
                                        entity_name = 'uranium-cannon-explosion',
                                    }
                            }
                            }
                        }
                    },
                    {
                        type = 'create-entity',
                        entity_name = 'medium-scorchmark-tintable',
                        check_buildability = true,
                    },
                    {
                        type = 'invoke-tile-trigger',
                        repeat_count = 1,
                    },
                    {
                        type = 'destroy-decoratives',
                        from_render_layer = 'decorative',
                        to_render_layer = 'object',
                        include_soft_decoratives = true,
                        include_decals = false,
                        invoke_decorative_trigger = true,
                        decoratives_with_trigger_only = false,
                        radius = 3.25 * size_scale,
                    },
                },
            },
        },
        animation = {
            filename = '__base__/graphics/entity/bullet/bullet.png',
            draw_as_glow = true,
            width = 3,
            height = 50,
            priority = 'high',
        }
    },
})
