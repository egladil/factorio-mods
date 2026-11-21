local table = {}

for name, func in pairs(_G.table) do
    table[name] = func
end

for name, func in pairs(require('__flib__.table')) do
    table[name] = func
end

return table
