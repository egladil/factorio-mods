table = require('__egladil-lib__.lib.table')
data_util = require('__egladil-lib__.lib.data-util')
prototype_util = require('__flib__.prototypes')
position = require('__flib__.position')
localisation = require('__egladil-lib__.lib.localisation')
color = require('__egladil-lib__.lib.color')
signal_utils = require('lib.signal-utils')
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

-- TODO:
-- Inventory sensor
--   spoilage, belt
-- Throughput combinator
--   belt, pump
-- Stack combinator
--   wagon?
-- Production/consumption
-- Technology
-- Multi-arithmetic/remap combinator
-- Delay combinator
-- Set/Reset
-- Expression parser
--  Arithmetic

require('prototypes.categories')
require('prototypes.entities.asteroid-combinator')
require('prototypes.entities.electric-network-sensor')
require('prototypes.entities.ghost-combinator')
require('prototypes.entities.inventory-sensor')
require('prototypes.entities.location-combinator')
require('prototypes.entities.platform-combinator')
require('prototypes.entities.property-combinator')
require('prototypes.entities.stack-combinator')
require('prototypes.entities.status-panel')
require('prototypes.entities.misc')
require('prototypes.fonts')
