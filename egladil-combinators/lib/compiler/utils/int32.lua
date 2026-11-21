local int32 = {}

--- @param v number
--- @return integer
function int32.to_int32(v)
    v = v % 4294967296
    if v >= 2147483648 then
        v = v - 4294967296
    end
    return v
end

local to_int32 = int32.to_int32

--- @param a integer
--- @param b integer
function int32.add(a, b) return to_int32(a + b) end
--- @param a integer
--- @param b integer
function int32.sub(a, b) return to_int32(a - b) end
--- @param a integer
--- @param b integer
function int32.mul(a, b)
    local b_low = b % 65536
    local b_high = (b - b_low) / 65536
    return to_int32(to_int32(a * b_high) * 65536 + a * b_low)
end
--- @param a integer
function int32.neg(a) return to_int32(-a) end
--- @param a integer
function int32.bnot(a) return to_int32(bit32.bnot(a)) end
--- @param a integer
--- @param b integer
function int32.band(a, b) return to_int32(bit32.band(a, b)) end
--- @param a integer
--- @param b integer
function int32.bor(a, b) return to_int32(bit32.bor(a, b)) end
--- @param a integer
--- @param b integer
function int32.bxor(a, b) return to_int32(bit32.bxor(a, b)) end

--- @param a integer
--- @param b integer
function int32.div(a, b)
    if b == 0 then
        return 0
    end
    local q = a / b
    q = (q >= 0) and math.floor(q) or math.ceil(q)
    if q > 2147483647 then
        return 0
    end
    return q
end

--- @param a integer
--- @param b integer
function int32.mod(a, b)
    if b == 0 then
        return 0
    end
    return to_int32(math.fmod(a, b))
end

--- @param a integer
--- @param n integer
function int32.shl(a, n)
    return to_int32(bit32.lshift(a, n % 32))
end

--- @param a integer
--- @param n integer
function int32.shr(a, n)
    return to_int32(bit32.arshift(a, n % 32))
end

--- @param a integer
--- @param b integer
function int32.pow(a, b)
    if b < 0 then
        if a == 1 then
            return 1
        elseif a == -1 then
            return (b % 2 == 0) and 1 or -1
        end
        return 0
    end
    local result = 1
    local base = a
    while b > 0 do
        if b % 2 == 1 then
            result = int32.mul(result, base)
        end
        base = int32.mul(base, base)
        b = math.floor(b / 2)
    end
    return result
end

return int32
