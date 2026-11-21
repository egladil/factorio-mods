
local order = {}

order.sequence = {}

order.sequence.n256 = {
     55,  74, 224, 159, 154,  81,  73, 235, 247, 186, 130,  37, 103,  43, 109,
     75, 231, 192,  26,  99,  10, 157, 250, 106, 141,  77, 190,  72,  38,   0,
     58, 115,  19, 142, 124, 221, 148, 202,  64, 214, 101, 170,   5,  67, 253,
    215, 195, 172, 119,  24,  44, 123, 216, 199, 188, 181, 254,  16,  85,   4,
    194,  98, 149,  96,  97, 173, 237, 177, 104, 249, 184,  11, 174,  62, 144,
    151, 138, 243,  21, 178,  12,  15,  14, 121, 163, 198, 207,  39, 236, 126,
    118,  27,  50, 100,  56, 189, 143, 112,  79,  32, 150,  71,  92, 113,  65,
    191,   8,  83,   2, 132, 229,  25, 196,  30, 244,  29, 225, 210, 155, 167,
    213,  18,  60, 248, 161, 135,  48, 228, 162, 175,  28, 137, 246,  13, 203,
     52, 223, 185, 105,  34,  76,  22, 205,   1,  36, 208,  35,  90, 183,  23,
     63, 117, 209,  80,  42, 145, 111, 251, 134, 241, 217,   7,  93, 120,  59,
     46,  41, 122, 230,  33,  31,   3, 227, 242, 240, 252,   6, 164, 218, 127,
    108,  68, 160, 200,  20, 171, 212, 131, 176,  89,  45,  86, 153, 201,  47,
     40,  84, 233,  69, 182, 193,  88, 107, 220, 179,  78, 165, 110, 114,  91,
    239, 146,  94, 169,  53,  49, 102,  95, 125, 140, 129, 222, 152, 116, 234,
     61,  51, 255, 168,  57, 128,  66, 156,  87, 166,  54, 245, 219, 204, 238,
    180, 82, 211, 9, 147, 139, 136, 226, 206, 17, 158, 133, 232, 197, 187, 70,
}

order.sequence.n64 = {
    43, 46, 48, 61,  4, 16,  3, 27,
    63,  0,  9, 55, 13,  8, 53, 11,
    33, 62, 21,  2, 35, 47, 14, 10,
    15, 40, 19, 52, 25, 26, 31, 44,
    56, 49, 60, 32, 38, 42, 50, 29,
     7,  6, 58, 23, 36,  1, 39, 20,
    45, 34, 24, 18, 41, 57, 17, 37,
    22, 54, 59, 28, 51, 12,  5, 30,
}

order.sequence.n49 = {
    41, 35,  1, 29,  3, 37, 36,
    38, 10, 17, 25,  7, 14, 34,
    47, 27, 20,  9,  8, 43, 42,
    23, 19, 26,  2, 12, 40,  4,
    15, 11, 18, 32, 48, 45,  0,
    13,  5, 33,  6, 30, 46, 31,
    44, 39, 16, 21, 28, 22, 24,
}

order.sequence.n36 = {
     5,  6,  9,  2,  8, 30,
    13,  4, 32, 31, 17,  0,
    29, 12, 11, 10, 21, 33,
    27,  3, 34, 35, 23, 22,
    26,  1, 16, 15, 28, 25,
    18, 20, 24, 14, 19,  7,
}

order.sequence.n25 = {
     6, 18,  8, 24,  1,
    13,  5, 23, 16,  9,
    10, 14, 19,  4, 11,
     2, 20, 12,  3,  0,
    21, 17, 15, 22,  7,
}

order.sequence.n16 = {
     0,  7, 10,  6,
    12,  9, 11, 15,
    14,  5,  8,  2,
    13,  1,  3,  4,
}

order.sequence.n9 = {
    0, 7, 8,
    1, 4, 2,
    5, 6, 3,
}

order.sequence.n4 = {
    3, 1,
    0, 2,
}

local function positions(tbl)
    local side = math.sqrt(#tbl)
    local result = {}

    for i, v in pairs(tbl) do
        result[i] = {x = math.floor(v / side), y = v % side}
    end

    return result
end

order.positions = {}
order.positions.square16x16 = positions(order.sequence.n256)
order.positions.square8x8 = positions(order.sequence.n64)
order.positions.square7x7 = positions(order.sequence.n49)
order.positions.square6x6 = positions(order.sequence.n36)
order.positions.square5x5 = positions(order.sequence.n25)
order.positions.square4x4 = positions(order.sequence.n16)
order.positions.square3x3 = positions(order.sequence.n9)
order.positions.square2x2 = positions(order.sequence.n4)

local function circle(tbl)
    local radius = math.sqrt(#tbl) / 2
    local result = {}

    local i = 1
    for _, pos in pairs(tbl) do
        local x = pos.x - radius
        local y = pos.y - radius
        if (x * x + y * y) <= radius * radius then
            result[i] = pos
            i = i + 1
        end
    end

    return result
end

order.positions.circle16x16 = circle(order.positions.square16x16)
order.positions.circle8x8 = circle(order.positions.square8x8)
order.positions.circle7x7 = circle(order.positions.square7x7)
order.positions.circle6x6 = circle(order.positions.square6x6)
order.positions.circle5x5 = circle(order.positions.square5x5)
order.positions.circle4x4 = circle(order.positions.square4x4)

return order
