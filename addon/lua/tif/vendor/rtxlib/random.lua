local RANDOM = rtxlib.random
local bit = bit
local band, bor, bxor, lshift, rshift, tobit = bit.band, bit.bor, bit.bxor, bit.lshift, bit.rshift, bit.tobit
local floor, sqrt, log, cos, pi = math.floor, math.sqrt, math.log, math.cos, math.pi

local TWO32 = 4294967296

local function Mul32(a, b)
    local aLo, aHi = band(a, 0xFFFF), rshift(a, 16)
    local bLo, bHi = band(b, 0xFFFF), rshift(b, 16)
    return tobit(aLo * bLo + lshift(tobit(aHi * bLo + aLo * bHi), 16))
end

local function Mix(h)
    h = bxor(h, rshift(h, 16))
    h = Mul32(h, 0x85EBCA6B)
    h = bxor(h, rshift(h, 13))
    h = Mul32(h, 0xC2B2AE35)
    return bxor(h, rshift(h, 16))
end

local function ToInt(x)
    if x == floor(x) and x > -2147483649 and x < 4294967296 then return tobit(x) end
    local hi = floor(x / TWO32)
    return bxor(tobit(x - hi * TWO32), tobit(hi))
end

function RANDOM.Hash(a, b, c)
    local h = Mix(ToInt(a or 0))
    if b then h = Mix(bxor(h, ToInt(b) + 0x9E3779B9)) end
    if c then h = Mix(bxor(h, ToInt(c) + 0x7F4A7C15)) end
    return (h % TWO32) / TWO32
end

local Rng = {}
Rng.__index = Rng

function RANDOM.New(seed)
    local self = setmetatable({}, Rng)
    self:Seed(seed or 1)
    return self
end

function Rng:Seed(seed)
    local s = Mix(ToInt(seed))
    if s == 0 then s = tobit(0x9E3779B9) end
    self.s = s
    self.spare = nil
end

function Rng:Next()
    local s = self.s
    s = bxor(s, lshift(s, 13))
    s = bxor(s, rshift(s, 17))
    s = bxor(s, lshift(s, 5))
    self.s = s
    return s % TWO32
end

function Rng:Float()
    return self:Next() / TWO32
end

function Rng:Range(lo, hi)
    return lo + (hi - lo) * self:Next() / TWO32
end

function Rng:Int(lo, hi)
    return lo + floor(self:Next() / TWO32 * (hi - lo + 1))
end

function Rng:Bool(chance)
    return self:Next() / TWO32 < (chance or 0.5)
end

function Rng:Sign()
    return self:Next() < 2147483648 and -1 or 1
end

function Rng:Normal(mean, deviation)
    local z = self.spare
    if z then
        self.spare = nil
    else
        local u1 = (self:Next() + 1) / (TWO32 + 1)
        local u2 = self:Next() / TWO32
        local r = sqrt(-2 * log(u1))
        z = r * cos(2 * pi * u2)
        self.spare = r * math.sin(2 * pi * u2)
    end
    return (mean or 0) + z * (deviation or 1)
end

function Rng:Pick(list)
    local n = #list
    if n == 0 then return end
    return list[self:Int(1, n)]
end

function Rng:Shuffle(list)
    for i = #list, 2, -1 do
        local j = self:Int(1, i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

local Noise = {}
Noise.__index = Noise

function RANDOM.Noise(seed)
    local self = setmetatable({ perm = {} }, Noise)
    local rng = RANDOM.New(seed or 0)
    local p = {}
    for i = 0, 255 do p[i + 1] = i end
    rng:Shuffle(p)
    for i = 0, 511 do self.perm[i] = p[band(i, 255) + 1] end
    return self
end

local function Fade(t)
    return t * t * t * (t * (t * 6 - 15) + 10)
end

local function Lerp(t, a, b)
    return a + t * (b - a)
end

local function Grad1(h, x)
    return band(h, 1) == 0 and x or -x
end

local function Grad2(h, x, y)
    h = band(h, 7)
    local u = h < 4 and x or y
    local v = h < 4 and y or x
    return (band(h, 1) == 0 and u or -u) + (band(h, 2) == 0 and v or -v) * 0.5
end

local function Grad3(h, x, y, z)
    h = band(h, 15)
    local u = h < 8 and x or y
    local v = h < 4 and y or ((h == 12 or h == 14) and x or z)
    return (band(h, 1) == 0 and u or -u) + (band(h, 2) == 0 and v or -v)
end

function Noise:Get1(x)
    local perm = self.perm
    local xi = floor(x)
    local xf = x - xi
    xi = band(xi, 255)
    return Lerp(Fade(xf), Grad1(perm[xi], xf), Grad1(perm[xi + 1], xf - 1)) * 2
end

function Noise:Get2(x, y)
    local perm = self.perm
    local xi, yi = floor(x), floor(y)
    local xf, yf = x - xi, y - yi
    xi, yi = band(xi, 255), band(yi, 255)
    local u, v = Fade(xf), Fade(yf)
    local a, b = perm[xi] + yi, perm[xi + 1] + yi
    return Lerp(v,
        Lerp(u, Grad2(perm[a], xf, yf), Grad2(perm[b], xf - 1, yf)),
        Lerp(u, Grad2(perm[a + 1], xf, yf - 1), Grad2(perm[b + 1], xf - 1, yf - 1)))
end

function Noise:Get3(x, y, z)
    local perm = self.perm
    local xi, yi, zi = floor(x), floor(y), floor(z)
    local xf, yf, zf = x - xi, y - yi, z - zi
    xi, yi, zi = band(xi, 255), band(yi, 255), band(zi, 255)
    local u, v, w = Fade(xf), Fade(yf), Fade(zf)
    local a = perm[xi] + yi
    local aa, ab = perm[a] + zi, perm[a + 1] + zi
    local b = perm[xi + 1] + yi
    local ba, bb = perm[b] + zi, perm[b + 1] + zi
    return Lerp(w,
        Lerp(v, Lerp(u, Grad3(perm[aa], xf, yf, zf), Grad3(perm[ba], xf - 1, yf, zf)),
            Lerp(u, Grad3(perm[ab], xf, yf - 1, zf), Grad3(perm[bb], xf - 1, yf - 1, zf))),
        Lerp(v, Lerp(u, Grad3(perm[aa + 1], xf, yf, zf - 1), Grad3(perm[ba + 1], xf - 1, yf, zf - 1)),
            Lerp(u, Grad3(perm[ab + 1], xf, yf - 1, zf - 1), Grad3(perm[bb + 1], xf - 1, yf - 1, zf - 1))))
end

function Noise:Fbm(x, y, z, octaves, lacunarity, gain)
    octaves, lacunarity, gain = octaves or 4, lacunarity or 2, gain or 0.5
    local sum, amp, freq, norm = 0, 1, 1, 0
    for _ = 1, octaves do
        if z then
            sum = sum + self:Get3(x * freq, y * freq, z * freq) * amp
        elseif y then
            sum = sum + self:Get2(x * freq, y * freq) * amp
        else
            sum = sum + self:Get1(x * freq) * amp
        end
        norm = norm + amp
        amp, freq = amp * gain, freq * lacunarity
    end
    return sum / norm
end
