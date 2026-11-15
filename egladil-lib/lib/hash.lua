
local hash = {}

local prime = 0x1000193;

--- @param a integer
--- @param b integer
function hash.multiply32(a, b)
	a = a % 0x100000000
	b = b % 0x100000000
	local ah, al = math.floor(a / 0x10000), a % 0x10000
	local bh, bl = math.floor(b / 0x10000), b % 0x10000
	local high = ((ah * bl) + (al * bh)) % 0x10000
	return ((high * 0x10000) + (al * bl)) % 0x100000000
end

--- @param a integer
--- @param b integer
function hash.add32(a, b)
    return (a + b) % 0x100000000
end

--- @param data integer|string|flib.Array<integer>
--- @return integer
function hash.fnv1a(data)
    local result = 0x811c9dc5

    if type(data) == 'number' then
        result = bit32.bxor(result, data)
        result = hash.multiply32(result, prime)
    elseif type(data) == 'string' then
        for i = 1, #data do
            local value = data:byte(i)
            result = bit32.bxor(result, value)
            result = hash.multiply32(result, prime)
        end
    else
        --- @cast data table
        for _, value in ipairs(data) do
            result = bit32.bxor(result, value)
            result = hash.multiply32(result, prime)
        end
    end

    return result
end

return hash
