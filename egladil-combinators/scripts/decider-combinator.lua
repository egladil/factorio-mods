
local compiler = {
    utils = require('lib.compiler.utils'),
    parser = require('lib.compiler.parser'),
    resolver = require('lib.compiler.resolver'),
    optimizer = require('lib.compiler.optimizer'),
    codegen = require('lib.compiler.codegen.decider-combinator'),
}


--- @param entity LuaEntity
--- @param visualiser LuaGuiElement
--- @param err LuaGuiElement
local function update_visualiser(entity, visualiser, err)
    local code = entity.combinator_description
    code = compiler.utils.strip_formatting_tags(code)

    --- @param err_msg  CompilerError
    local function update_err(err_msg)
        if type(err_msg) == 'table' then
            if err_msg.pos then
                visualiser.caption = compiler.utils.add_error_formatting(code, err_msg.pos)
            else
                visualiser.caption = code
            end
            if err_msg.message then
                err.caption = err_msg.message
            else
                err.caption = serpent.line(err_msg)
            end
        else
            visualiser.caption = code
            err.caption = tostring(err_msg)
        end
    end

    local ok, ast = pcall(function() return compiler.parser.parse(code) end)
    if not ok then
        update_err(ast --[[@as CompilerError]])
        return
    end

    ok, ast = pcall(function() return compiler.resolver:visit(ast) end)
    if not ok then
        update_err(ast --[[@as CompilerError]])
        return
    end

    visualiser.caption = compiler.utils.syntax_highlight(code, ast)

    ok, ast = pcall(function() return compiler.optimizer.optimize(ast) end)
    if not ok then
        update_err(ast --[[@as CompilerError]])
        return
    end

    if true then
        local ok, behavior = pcall(function()
            local behavior = compiler.codegen(ast)
            local first
            for _,signal in pairs(behavior.signals) do
                first = signal
                break
            end
            if first then
                error({
                    message = ('Unrealized signal %s'):format(compiler.utils.print_ast(first.node)),
                    pos = first.node.pos.extended,
                })
            end
            if next(behavior.rename_targets) then
                error({
                    message = 'output() with a non-constant value needs the blueprint compiler',
                    pos = ast.pos.extended,
                })
            end
            return behavior
        end)
        if not ok then
            update_err(behavior --[[@as CompilerError]])
            return
        end

        local ok, message = pcall(function()
            local control = entity.get_or_create_control_behavior() --[[@as LuaDeciderCombinatorControlBehavior]]
            control.parameters = {
                conditions = behavior.conditions,
                outputs = (#behavior.outputs > 0 and behavior.outputs or control.parameters.outputs),
                else_outputs = behavior.else_outputs,
            }
        end)
        if not ok then
            update_err(message --[[@as CompilerError]])
            return
        end
    end

    if false then
        local debug_code = compiler.utils.print_ast(ast)
        local ok, debug_ast = pcall(function() return compiler.parser.parse(debug_code) end)
        if ok then
            local ok, debug_ast2 = pcall(function() return compiler.resolver:visit(debug_ast) end)
            if ok then
                debug_ast = debug_ast2
            end
            err.caption = compiler.utils.syntax_highlight(debug_code, debug_ast)
        else
            err.caption = debug_code
        end
    else
        err.caption = ''
    end
end

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    local visualiser = frame.add{
        type = 'label',
        name = 'expression-visualiser',
    }
    visualiser.style.single_line = false

    frame.add{type='line', direction='horizontal'}

    local err = frame.add{
        type = 'label',
        name = 'expression-error',
    }
    err.style.single_line = false

    update_visualiser(entity, visualiser, err)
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

    if not window.visible then
        return
    end

    local visualiser = gui_utils.find_by_name(window, 'expression-visualiser')
    if not visualiser then
        return
    end

    local err = gui_utils.find_by_name(window, 'expression-error')
    if not err then
        return
    end

    update_visualiser(entity, visualiser, err)
end

---@type CombinatorInfo
return {
    name = 'decider-combinator',
    on_sidebar_opened=on_window_opened,
    update_window=update_window,
}
