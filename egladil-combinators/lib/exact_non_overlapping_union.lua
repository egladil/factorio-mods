-- exact_non_overlapping_union.lua
--
-- Converts an arbitrary set of overlapping floating-point AABBs into
-- a non-overlapping set of AABBs with exactly the same union.
--
-- Rectangle format:
--
-- {
--     x1 = number,
--     y1 = number,
--     x2 = number,
--     y2 = number,
-- }
--
-- Rectangles are interpreted as:
--
--     [x1, x2) x [y1, y2)

--- @class AABBRectangle
--- @field x1 number
--- @field y1 number
--- @field x2 number
--- @field y2 number

--- @alias AABBRectangleList flib.Array<AABBRectangle>

local M = {}

--- @param r AABBRectangle
--- @return AABBRectangle
local function normalize_rectangle(r)
    local x1 = math.min(r.x1, r.x2)
    local x2 = math.max(r.x1, r.x2)

    local y1 = math.min(r.y1, r.y2)
    local y2 = math.max(r.y1, r.y2)

    return {
        x1 = x1,
        y1 = y1,
        x2 = x2,
        y2 = y2,
    }
end

--- @param values flib.Array<number>
--- @return flib.Array<number>
local function unique_sorted(values)
    table.sort(values)

    local result = {}
    local previous = nil

    for _, value in ipairs(values) do
        if previous == nil or value ~= previous then
            result[#result + 1] = value
            previous = value
        end
    end

    return result
end

--- @param values flib.Array<number>
--- @return table<number, integer>
local function coordinate_indices(values)
    local result = {}

    for i, value in ipairs(values) do
        result[value] = i
    end

    return result
end

--- @generic T
--- @param height integer
--- @param width integer
--- @param value T
--- @return table<integer, table<integer, T>>
local function allocate_grid(height, width, value)
    local grid = {}

    for y = 1, height do
        local row = {}

        for x = 1, width do
            row[x] = value
        end

        grid[y] = row
    end

    return grid
end

--- @param rectangles AABBRectangleList
--- @return AABBRectangleList
function M.convert(rectangles)
    --- @type AABBRectangleList
    local normalized = {}
    --- @type flib.Array<number>
    local xs = {}
    --- @type flib.Array<number>
    local ys = {}

    --------------------------------------------------------------------------
    -- Normalize rectangles and collect all edge coordinates.
    --------------------------------------------------------------------------

    for _, input in ipairs(rectangles) do
        local r = normalize_rectangle(input)

        if r.x1 < r.x2 and r.y1 < r.y2 then
            normalized[#normalized + 1] = r

            xs[#xs + 1] = r.x1
            xs[#xs + 1] = r.x2

            ys[#ys + 1] = r.y1
            ys[#ys + 1] = r.y2
        end
    end

    if #normalized == 0 then
        return {}
    end

    xs = unique_sorted(xs)
    ys = unique_sorted(ys)

    local x_index = coordinate_indices(xs)
    local y_index = coordinate_indices(ys)

    local cell_width = #xs - 1
    local cell_height = #ys - 1

    if cell_width <= 0 or cell_height <= 0 then
        return {}
    end

    --------------------------------------------------------------------------
    -- Use a 2D difference array to mark the union efficiently.
    --
    -- Each input rectangle contributes four corner updates. After prefix
    -- summation, every compressed cell is marked as covered or uncovered.
    --------------------------------------------------------------------------

    local difference = allocate_grid(cell_height + 1, cell_width + 1, 0)

    local function add_difference(x, y, amount)
        difference[y][x] = difference[y][x] + amount
    end

    for _, r in ipairs(normalized) do
        local x1 = x_index[r.x1]
        local x2 = x_index[r.x2] - 1

        local y1 = y_index[r.y1]
        local y2 = y_index[r.y2] - 1

        -- Difference-array rectangle update.
        add_difference(x1,     y1,     1)
        add_difference(x2 + 1, y1,    -1)
        add_difference(x1,     y2 + 1, -1)
        add_difference(x2 + 1, y2 + 1, 1)
    end

    --------------------------------------------------------------------------
    -- Convert the difference array into a covered-cell grid.
    --------------------------------------------------------------------------

    local covered = allocate_grid(cell_height, cell_width, false)

    for y = 1, cell_height do
        for x = 1, cell_width do
            local value = difference[y][x]

            if x > 1 then
                value = value + difference[y][x - 1]
            end

            if y > 1 then
                value = value + difference[y - 1][x]
            end

            if x > 1 and y > 1 then
                value = value - difference[y - 1][x - 1]
            end

            difference[y][x] = value
            covered[y][x] = value > 0
        end
    end

    --------------------------------------------------------------------------
    -- Partition covered cells into non-overlapping rectangles.
    --
    -- The scan proceeds from bottom to top and left to right. At each
    -- uncovered covered-cell, it creates the largest rectangle that can be
    -- extended rightward and downward without including an uncovered or
    -- already-used cell.
    --------------------------------------------------------------------------

    local used = allocate_grid(cell_height, cell_width, false)

    local output = {}

    for y = 1, cell_height do
        local x = 1

        while x <= cell_width do
            if covered[y][x] and not used[y][x] then
                ------------------------------------------------------------------
                -- First find the maximum width in the current row.
                ------------------------------------------------------------------

                local max_width = 0

                while x + max_width <= cell_width do
                    local current_x = x + max_width

                    if not covered[y][current_x] or used[y][current_x] then
                        break
                    end

                    max_width = max_width + 1
                end

                ------------------------------------------------------------------
                -- Extend downward while the entire current width remains
                -- covered and unused.
                ------------------------------------------------------------------

                local height = 1

                while y + height <= cell_height do
                    local next_y = y + height
                    local valid_row = true

                    for current_x = x, x + max_width - 1 do
                        if not covered[next_y][current_x] or used[next_y][current_x] then
                            valid_row = false
                            break
                        end
                    end

                    if not valid_row then
                        break
                    end

                    height = height + 1
                end

                ------------------------------------------------------------------
                -- Mark the selected cells as used.
                ------------------------------------------------------------------

                for current_y = y, y + height - 1 do
                    for current_x = x, x + max_width - 1 do
                        used[current_y][current_x] = true
                    end
                end

                ------------------------------------------------------------------
                -- Convert compressed-cell bounds back into coordinates.
                ------------------------------------------------------------------

                output[#output + 1] = {
                    x1 = xs[x],
                    y1 = ys[y],
                    x2 = xs[x + max_width],
                    y2 = ys[y + height],
                }

                x = x + max_width
            else
                x = x + 1
            end
        end
    end

    return output
end

return M
