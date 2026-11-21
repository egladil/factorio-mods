table = require('__egladil-lib__.lib.table')
data_util = require('__egladil-lib__.lib.data-util')
prototype_util = require('__flib__.prototypes')
position = require('__flib__.position')
localisation = require('__egladil-lib__.lib.localisation')
color = require('__egladil-lib__.lib.color')
signal_utils = require('lib.signal-utils')
meld = require('meld')

require('prototypes.signals.routes')
require('prototypes.signals.surface-properties')
--require('prototypes.signals.tech')

for _, signal in pairs(data.raw['virtual-signal']) do
    signal.added_by_egladil_combinators = nil
end
