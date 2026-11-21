local utils = {}

local function merge(module)
    for k, v in pairs(module) do
        utils[k] = v
    end
end

merge(require('lib.compiler.utils.operators'))
merge(require('lib.compiler.utils.signals'))
merge(require('lib.compiler.utils.ast'))
merge(require('lib.compiler.utils.ast-rewrite'))
merge(require('lib.compiler.utils.format'))
merge(require('lib.compiler.utils.env'))

utils.int32 = require('lib.compiler.utils.int32')

return utils
