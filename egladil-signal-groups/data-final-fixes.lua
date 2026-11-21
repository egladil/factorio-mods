table = require('__egladil-lib__.lib.table')
data_util = require('__egladil-lib__.lib.data-util')
prototype_util = require('__flib__.prototypes')
position_util = require('__flib__.position')
localisation = require('__egladil-lib__.lib.localisation')
color_util = require('__egladil-lib__.lib.color')
meld = require('meld')

if mods['Dectorio'] then
    -- Restore these to default
    local check = data.raw['virtual-signal']['signal-check']
    if check then
        check.subgroup = 'virtual-signal'
        check.order = 'a[checked]'
    end
    local info = data.raw['virtual-signal']['signal-info']
    if info then
        info.subgroup = 'virtual-signal'
        info.order = 'i[info]'
    end
    local dot = data.raw['virtual-signal']['signal-dot']
    if dot then
        dot.subgroup = 'virtual-signal'
        dot.order = 'm[dot]'
    end
end
