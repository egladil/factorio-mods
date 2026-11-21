table = require('__egladil-lib__.lib.table')
data_util = require('__egladil-lib__.lib.data-util')
prototype_util = require('__flib__.prototypes')
position = require('__flib__.position')
localisation = require('__egladil-lib__.lib.localisation')
color_util = require('__egladil-lib__.lib.color')
meld = require('meld')

--- @param table table
--- @param from string
--- @param to string
function recursive_replace_filename(table, from, to)
    if not table or type(table) ~= 'table' then
        return
    end

    if table.filename == from then
        table.filename = to
    end

    for _,sub in pairs(table) do
        recursive_replace_filename(sub, from, to)
    end
end

require('prototypes.categories')
require('prototypes.entities.robo-hub')
require('prototypes.entities.logistic-chests')
require('prototypes.entities.misc')
